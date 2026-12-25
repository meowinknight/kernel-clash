class_name Mqtt
# A tiny MQTT 3.1.1 client over TLS: just enough to pass short messages through a public broker.
# Call poll() often. It reconnects by itself and subscribes again.

signal message(topic: String, data: PackedByteArray)
signal changed(what: String)

const PORT := 8883
const RETRY := 5000          # ms to wait after a failure
const PATIENCE := 15000      # ms each step of connecting may take
const KNOCK := 3000          # ms for one address to answer; then the next one is tried
const ALIVE := 25000         # ms between keep-alive pings
const BIGGEST := 8192        # anything longer is not ours

var host := ""
var state := "wait"          # wait, resolve, tcp, tls, hello, ready
var since := 0               # when this state began
var retry_at := 0
var lookup := -1
var addresses := []          # not tried yet
var tcp: StreamPeerTCP
var tls: StreamPeerTLS
var inbox := PackedByteArray()
var topics := []
var last_ping := 0
var heard := 0

func _init(broker: String) -> void:
	host = broker

func ready() -> bool: return state == "ready"

func go(to: String) -> void:
	state = to
	since = Time.get_ticks_msec()

func close() -> void:
	if tls and state == "ready":
		tls.put_data(PackedByteArray([0xE0, 0]))
	if lookup >= 0:
		IP.erase_resolve_item(lookup)
		lookup = -1
	tls = null
	if tcp:
		tcp.disconnect_from_host()
		tcp = null
	inbox.clear()

func fail() -> void:
	changed.emit("failed during " + state)
	close()
	retry_at = Time.get_ticks_msec() + RETRY
	go("wait")

func poll() -> void:
	var now := Time.get_ticks_msec()
	if state not in ["wait", "ready"] and now - since > PATIENCE:
		fail()
	match state:
		"wait":
			if now >= retry_at:
				lookup = IP.resolve_hostname_queue_item(host)
				go("resolve")
		"resolve":
			var s := IP.get_resolve_item_status(lookup)
			if s == IP.RESOLVER_STATUS_DONE:
				addresses = IP.get_resolve_item_addresses(lookup)
				# IPv4 first: IPv6 is often there but leads nowhere.
				addresses = addresses.filter(func(a): return "." in a) + addresses.filter(func(a): return "." not in a)
				IP.erase_resolve_item(lookup)
				lookup = -1
				knock()
			elif s != IP.RESOLVER_STATUS_WAITING:
				fail()
		"tcp":
			tcp.poll()
			if tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED:
				tls = StreamPeerTLS.new()
				if tls.connect_to_stream(tcp, host) != OK:
					fail()
				else:
					go("tls")
			elif tcp.get_status() != StreamPeerTCP.STATUS_CONNECTING or now - since > KNOCK:
				knock()
		"tls":
			tls.poll()
			if tls.get_status() == StreamPeerTLS.STATUS_CONNECTED:
				var id := "c" + Crypto.new().generate_random_bytes(10).hex_encode()
				put(0x10, text("MQTT") + PackedByteArray([4, 2, 0, 60]) + text(id))
				go("hello")
			elif tls.get_status() != StreamPeerTLS.STATUS_HANDSHAKING:
				fail()
		"hello", "ready":
			tls.poll()
			if tls.get_status() != StreamPeerTLS.STATUS_CONNECTED:
				fail()
				return
			var n := tls.get_available_bytes()
			if n > 0:
				heard = now
				inbox.append_array(tls.get_data(n)[1])
				while state != "wait" and unpack():
					pass
			if state == "ready":
				if now - last_ping > ALIVE:
					last_ping = now
					put(0xC0, PackedByteArray())
				if now - heard > ALIVE * 2:
					fail()

# Try the next address.
func knock() -> void:
	while not addresses.is_empty():
		if tcp:
			tcp.disconnect_from_host()
		tcp = StreamPeerTCP.new()
		if tcp.connect_to_host(addresses.pop_front(), PORT) == OK:
			go("tcp")
			return
	fail()

func subscribe(topic: String) -> void:
	if topic not in topics:
		topics.append(topic)
		if ready():
			ask(topic)

func ask(topic: String) -> void:
	put(0x82, PackedByteArray([0, 1]) + text(topic) + PackedByteArray([0]))

func publish(topic: String, data: PackedByteArray) -> void:
	if ready():
		put(0x30, text(topic) + data)

static func text(s: String) -> PackedByteArray:
	var b := s.to_utf8_buffer()
	return PackedByteArray([b.size() >> 8, b.size() & 255]) + b

func put(kind: int, body: PackedByteArray) -> void:
	var out := PackedByteArray([kind])
	var n := body.size()
	while true:
		var b := n % 128
		n = n >> 7
		out.append(b | (128 if n > 0 else 0))
		if n == 0:
			break
	tls.put_data(out + body)

# Takes one whole packet out of the inbox. False if there is none yet.
func unpack() -> bool:
	var size := 0
	var at := 1
	while true:
		if at >= inbox.size():
			return false
		size |= (inbox[at] & 127) << (7 * (at - 1))
		at += 1
		if inbox[at - 1] < 128:
			break
		if at > 4:
			fail()
			return false
	if size > BIGGEST:
		fail()
		return false
	if inbox.size() < at + size:
		return false
	var kind := inbox[0] >> 4
	var body := inbox.slice(at, at + size)
	inbox = inbox.slice(at + size)
	if kind == 2:   # connection accepted, or not
		if size != 2 or body[1] != 0:
			fail()
			return false
		go("ready")
		changed.emit("ready")
		last_ping = since
		heard = since
		for t in topics:
			ask(t)
	elif kind == 3 and size >= 2:
		var n := (body[0] << 8) | body[1]
		if size >= 2 + n:
			message.emit(body.slice(2, 2 + n).get_string_from_utf8(), body.slice(2 + n))
	return true
