class_name Net
# Finds another player and connects to them, without a server of our own.
#
# 1. Lobbies are announced every few seconds through public MQTT brokers (BROKERS). Everyone who
#    looks at the list listens there. An announcement never contains an address.
# 2. Whoever joins sends their addresses, encrypted with the lobby's public key. The host answers
#    with its own, encrypted with a secret that came with the request.
# 3. Both send UDP packets to each other until some get through ("hole punching"). From then on
#    they talk directly, and every packet is signed with that secret.

signal linked
signal failed(why: String)
signal lost(why: String)
signal packet(kind: int, body: StreamPeerBuffer)

const VERSION := 9                 # raise it when old and new games can't play together
const HOME := "kernel-clash-game/"
const BROKERS := ["broker.emqx.io", "broker.hivemq.com"]
const STUN := [["stun.cloudflare.com", 3478], ["stun.l.google.com", 19302]]   # they tell us our public address
const COOKIE := 0x2112A442
const PORT := 47820                # tried first, so that it can be forwarded in a router
const ANNOUNCE := 3000             # everything in ms
const STALE := 10000
const REFRESH := 10000
const JOIN_AGAIN := 2000
const JOIN_LIMIT := 40000
const PUNCH := 100
const PUNCH_LIMIT := 15000
const SILENCE := 8000
const LONGEST_NAME := 16
const MOST := 8                    # addresses used of another player
const PING := 0                    # packet kinds below 16 are handled here
const PONG := 1
const BYE := 2

var state := "off"                 # off, browse, host, join, punch, linked
var me := 0                        # 0 hosts, 1 joined
var name := ""                     # ours
var them := "Player"               # theirs
var lobbies := {}                  # id: {"name", "rules", "locked", "key", "seen"}
var others := {}                   # lobbies of other versions of the game, id: {"newer", "seen"}
var code := ""                     # hosting: what others have to know to join. Joining: what we say
var tried := -9999                     # when somebody last came with a wrong one
var rtt := 0.0                     # ms there and back
var brokers := []
var id := ""
var card := {}                     # what our lobby announces
var crypto := Crypto.new()
var rsa: CryptoKey
var rsa_task := -1
var udp: PacketPeerUDP
var lookups := {}                  # STUN host: resolver id, then its address
var ask_id := PackedByteArray()
var public := []                   # [ip, port]
var secret := PackedByteArray()
var wanted := {}                   # the lobby being joined
var targets := []
var peer := []
var since := 0
var last := {}                     # when things were done last
var heard := 0
var was_host := false

# Two games only fight if all numbers are the same.
static func build() -> String:
	var all := Roster.DATA.duplicate()
	for id in Roster.mine:   # nobody else has these, and they can't be picked online
		all.erase(id)
	return "%d-%x" % [VERSION, hash(var_to_str(all))]

func root() -> String: return HOME + build() + "/"
func now() -> int: return Time.get_ticks_msec()

func due(what: String, every: int) -> bool:
	if last.has(what) and now() - last[what] < every:
		return false
	last[what] = now()
	return true

func go(to: String) -> void:
	if to != state:
		report(to)
	state = to
	since = now()

# For the log. Never an address: people share their logs.
func report(what: String) -> void:
	print("[%7.1f] online: %s" % [now() / 1000.0, what])

# ---- what the game calls ----

func browse() -> void:
	leave()
	go("browse")
	id = crypto.generate_random_bytes(8).hex_encode()
	connect_brokers(["lobby/+", "answer/" + id])
	for b in brokers:
		b.subscribe(HOME + "+/lobby/+")   # those of other versions, to tell people about them
	open_udp()

# rules: see Online.RULES. The code itself is never announced, only that there is one.
func host(rules: Dictionary, password := "") -> void:
	leave()
	me = 0
	go("host")
	id = crypto.generate_random_bytes(8).hex_encode()
	code = password
	card = {"id": id, "name": name, "rules": rules, "locked": code != "", "version": Updater.version()}
	connect_brokers(["join/" + id])
	open_udp()
	rsa_task = WorkerThreadPool.add_task(func(): rsa = crypto.generate_rsa(2048))

func join(lobby: String, password := "") -> void:
	if state != "browse" or not lobbies.has(lobby):
		return
	me = 1
	wanted = lobbies[lobby].duplicate()
	wanted.id = lobby
	them = wanted.name
	code = password
	secret = crypto.generate_random_bytes(32)
	last.erase("join")
	go("join")

func leave() -> void:
	if state == "linked":
		for i in 3:
			send(BYE)
	elif state == "host" and rsa:
		announce(true)
	if rsa_task >= 0:
		WorkerThreadPool.wait_for_task_completion(rsa_task)
		rsa_task = -1
	rsa = null
	drop_brokers()
	if udp:
		udp.close()
		udp = null
	for k in lookups:
		if lookups[k] is int:
			IP.erase_resolve_item(lookups[k])
	lookups = {}
	lobbies = {}
	others = {}
	last = {}
	public = []
	targets = []
	peer = []
	secret = PackedByteArray()
	rtt = 0.0
	was_host = false
	go("off")

func poll() -> void:
	if state == "off":
		return
	for b in brokers:
		b.poll()
	read_udp()
	match state:
		"browse":
			ask_public()
			for k in lobbies.keys():
				if now() - lobbies[k].seen > STALE:
					lobbies.erase(k)
			for k in others.keys():
				if now() - others[k].seen > STALE:
					others.erase(k)
		"host":
			ask_public()
			if rsa_task >= 0 and WorkerThreadPool.is_task_completed(rsa_task):
				WorkerThreadPool.wait_for_task_completion(rsa_task)
				rsa_task = -1
			if rsa_task < 0 and online() and address_ready() and due("announce", ANNOUNCE):
				announce(false)
		"join":
			ask_public()
			if address_ready() and online() and due("join", JOIN_AGAIN):
				var note := {"from": id, "key": Marshalls.raw_to_base64(crypto.encrypt(wanted.key, secret)), "box": seal(JSON.stringify({"name": name, "at": addresses(), "code": code}))}
				tell("join/" + wanted.id, note)
			if now() - since > JOIN_LIMIT:
				give_up("The host did not answer.")
		"punch":
			if due("punch", PUNCH):
				for t in targets:
					ping(t)
			if now() - since > PUNCH_LIMIT:
				give_up("No direct connection was possible. One of the two networks blocks it.")
		"linked":
			if due("ping", 500):
				ping(peer)
			if now() - heard > SILENCE:
				drop("The connection was lost.")

func searching() -> bool: return not online()

func online() -> bool:
	return brokers.any(func(b): return b.ready())

# ---- brokers ----

func connect_brokers(topics: Array) -> void:
	for h in BROKERS:
		var b := Mqtt.new(h)
		for t in topics:
			b.subscribe(root() + t)
		b.message.connect(on_message)
		b.changed.connect(func(s): report("%s %s" % [h, s]))
		brokers.append(b)

func drop_brokers() -> void:
	for b in brokers:
		b.close()
	brokers = []

func tell(topic: String, what: Dictionary) -> void:
	for b in brokers:
		b.publish(root() + topic, JSON.stringify(what).to_utf8_buffer())

func announce(closed: bool) -> void:
	var c := card.duplicate()
	if closed:
		c.closed = true
	else:
		c.key = rsa.save_to_string(true)
	tell("lobby/" + id, c)

# Anyone can write to a public broker, so nothing in a message is trusted.
func on_message(topic: String, data: PackedByteArray) -> void:
	var m = parse(data.get_string_from_utf8())
	if not m is Dictionary:
		return
	if not topic.begins_with(root()):
		if state == "browse":
			read_other(topic.trim_prefix(HOME).split("/"), m)
		return
	var part := topic.trim_prefix(root()).split("/")
	if part.size() != 2:
		return
	match part[0]:
		"lobby":
			if state in ["browse", "join"]:
				read_lobby(part[1], m)
		"join":
			if state in ["host", "punch"] and me == 0 and part[1] == id:
				read_join(m)
		"answer":
			if state == "join" and part[1] == id and m.get("box") is String:
				var list = parse(unseal(m.box))
				if list is Array:
					punch(list)
				elif list is Dictionary and list.get("no") == "code":
					give_up("That is not the code of this lobby." if code != "" else "This lobby needs a code.")

# A lobby we can't join. All we want to know is which of the two games is the older one.
func read_other(part: PackedStringArray, m: Dictionary) -> void:
	if part.size() != 3 or part[1] != "lobby" or part[2].length() != 16 or not part[2].is_valid_hex_number():
		return
	if m.get("closed") == true:
		others.erase(part[2])
		return
	var number := part[0].get_slice("-", 0)
	if not number.is_valid_int() or (others.size() >= 100 and not others.has(part[2])):
		return
	var newer := int(number) > VERSION
	if int(number) == VERSION and m.get("version") is String:
		newer = Updater.newer(m.version, Updater.version())
	others[part[2]] = {"newer": newer, "seen": now()}

func read_lobby(lobby: String, m: Dictionary) -> void:
	if m.get("closed") == true:
		lobbies.erase(lobby)
		return
	if lobby.length() != 16 or not lobby.is_valid_hex_number() or (lobbies.size() >= 100 and not lobbies.has(lobby)):
		return
	if not (m.get("name") is String and m.get("rules") is Dictionary and m.get("key") is String):
		return
	if lobbies.has(lobby):   # the key stays the one seen first
		lobbies[lobby].seen = now()
		return
	var key := CryptoKey.new()
	if not m.key.begins_with("-----BEGIN PUBLIC KEY-----") or m.key.length() > 1000 or key.load_from_string(m.key, true) != OK:
		return
	report("lobby found")
	lobbies[lobby] = {"name": read_name(m.name), "rules": Online.read_rules(m.rules), "locked": m.get("locked") == true, "key": key, "seen": now()}

static func read_name(s: String) -> String:
	var n := Chat.clean(s, LONGEST_NAME)
	return n if n != "" else "Player"

func read_join(m: Dictionary) -> void:
	if not (m.get("from") is String and m.get("key") is String and m.get("box") is String):
		return
	if not m.from.length() == 16 or not m.from.is_valid_hex_number():
		return
	if state == "punch" and m.from != wanted.get("id"):
		return   # busy with someone else
	var locked := Marshalls.base64_to_raw(m.key)
	if state == "host":
		if locked.size() != 256 or code != "" and now() - tried <= 1000:
			return
		secret = crypto.decrypt(rsa, locked)
		var note = parse(unseal(m.box)) if secret.size() == 32 else null
		if not (note is Dictionary and note.get("at") is Array and note.get("name") is String):
			return
		if code != "" and note.get("code") != code:
			tried = now()   # nobody can try many quickly
			tell("answer/" + m.from, {"box": seal(JSON.stringify({"no": "code"}))})
			return
		var list: Array = note.at
		them = read_name(note.name)
		wanted = {"id": m.from}
		punch(list)
	if state == "punch":
		tell("answer/" + m.from, {"box": seal(JSON.stringify(addresses()))})

static func parse(s: String):
	var j := JSON.new()
	return j.data if s != "" and j.parse(s) == OK else null

# ---- encryption ----

func subkey(what: String) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(secret + what.to_utf8_buffer())
	return h.finish()

func seal(plain: String) -> String:
	var data := plain.to_utf8_buffer()
	data.resize(ceili((data.size() + 1) / 16.0) * 16)   # filled up with zeros
	var iv := crypto.generate_random_bytes(16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, subkey("box"), iv)
	var out := iv + aes.update(data)
	aes.finish()
	return Marshalls.raw_to_base64(out + crypto.hmac_digest(HashingContext.HASH_SHA256, subkey("seal"), out))

func unseal(box: String) -> String:
	var data := Marshalls.base64_to_raw(box)
	if data.size() < 64 or data.size() % 16 != 0:
		return ""
	var body := data.slice(0, -32)
	if not crypto.constant_time_compare(crypto.hmac_digest(HashingContext.HASH_SHA256, subkey("seal"), body), data.slice(-32)):
		return ""
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_DECRYPT, subkey("box"), body.slice(0, 16))
	var out := aes.update(body.slice(16))
	aes.finish()
	return out.get_string_from_utf8()

# ---- addresses ----

func open_udp() -> void:
	udp = PacketPeerUDP.new()
	if udp.bind(PORT) != OK:
		udp = PacketPeerUDP.new()
		udp.bind(0)
	ask_id = crypto.generate_random_bytes(12)
	for s in STUN:
		lookups[s[0]] = IP.resolve_hostname_queue_item(s[0], IP.TYPE_IPV4)

func ask_public() -> void:
	for s in STUN:
		var l = lookups[s[0]]
		if l is int and IP.get_resolve_item_status(l) == IP.RESOLVER_STATUS_DONE:
			lookups[s[0]] = IP.get_resolve_item_address(l)
			IP.erase_resolve_item(l)
	# Often until there is an answer, then now and then so that the router keeps the way open.
	if due("stun", 500 if public.is_empty() else REFRESH):
		var b := StreamPeerBuffer.new()
		b.big_endian = true
		b.put_u16(1)
		b.put_u16(0)
		b.put_u32(COOKIE)
		b.put_data(ask_id)
		for s in STUN:
			if lookups[s[0]] is String:
				udp.set_dest_address(lookups[s[0]], s[1])
				udp.put_packet(b.data_array)

func address_ready() -> bool:
	return not public.is_empty() or now() - since > 4000   # without one, only the local network can work

func read_stun(data: PackedByteArray) -> void:
	if data.size() < 20 or data.slice(8, 20) != ask_id:
		return
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.data_array = data
	b.seek(20)
	while b.get_available_bytes() >= 4:
		var kind := b.get_u16()
		var size := b.get_u16()
		var at := b.get_position()
		if kind == 0x20 and size == 8 and b.get_available_bytes() >= 8 and data[at + 1] == 1:
			b.seek(at + 2)
			var port := b.get_u16() ^ (COOKIE >> 16)
			var ip := b.get_u32() ^ COOKIE
			if public.is_empty():
				report("public address found")
			public = ["%d.%d.%d.%d" % [ip >> 24, (ip >> 16) & 255, (ip >> 8) & 255, ip & 255], port]
			return
		at += size + posmod(-size, 4)
		if at > data.size():
			return
		b.seek(at)

# Every way to reach us: the public address, IPv6, and the local network.
func addresses() -> Array:
	var out := [public] if not public.is_empty() else []
	for ip in IP.get_local_addresses():
		var six := ":" in ip
		if out.size() < MOST and not ip.begins_with("127.") and not ip.begins_with("169.254.") and (not six or ip[0] in ["2", "3"]):
			out.append([ip, udp.get_local_port()])
	return out

# ---- the direct connection ----

func punch(list: Array) -> void:
	targets = []
	for t in list.slice(0, MOST):
		if t is Array and t.size() == 2 and t[0] is String and t[0].is_valid_ip_address() and (t[1] is float or t[1] is int) and t[1] > 0 and t[1] < 65536:
			targets.append([t[0], int(t[1])])
	was_host = me == 0
	go("punch")

func ping(to: Array) -> void:
	var b := StreamPeerBuffer.new()
	b.put_u32(now())
	send_to(to, PING, b.data_array)

func signature(data: PackedByteArray) -> PackedByteArray:
	return crypto.hmac_digest(HashingContext.HASH_SHA256, secret, data).slice(0, 8)

func send(kind: int, body := PackedByteArray()) -> void:
	if state == "linked":
		send_to(peer, kind, body)

func send_to(to: Array, kind: int, body: PackedByteArray) -> void:
	var data := PackedByteArray([me, kind]) + body
	udp.set_dest_address(to[0], to[1])
	udp.put_packet(signature(data) + data)

func read_udp() -> void:
	while udp and udp.get_available_packet_count() > 0:
		var data := udp.get_packet()
		var from := [udp.get_packet_ip(), udp.get_packet_port()]
		if state in ["browse", "host", "join"]:
			read_stun(data)
			continue
		if data.size() < 10 or data[8] != 1 - me or signature(data.slice(8)) != data.slice(0, 8):
			continue
		var kind := data[9]
		var b := StreamPeerBuffer.new()
		b.data_array = data.slice(10)
		if kind == PING and b.get_size() == 4:
			send_to(from, PONG, b.data_array)
		elif kind == PONG and b.get_size() == 4:
			var took := float(now() - b.get_u32())
			if state == "punch":   # there and back again: this way works
				peer = from
				rtt = took
				heard = now()
				go("linked")
				report("connected directly, %d ms there and back" % rtt)
				drop_brokers()
				linked.emit()
			else:
				rtt = lerpf(rtt, took, 0.15)
		elif state == "linked" and kind == BYE:
			drop("The other player left.")
		elif state == "linked" and kind >= 16:
			packet.emit(kind, b)
		if state == "linked":
			heard = now()

func give_up(why: String) -> void:
	report("gave up: " + why)
	if was_host:   # keep the lobby open for the next one
		was_host = false
		targets = []
		go("host")
		return
	leave()
	failed.emit(why)

func drop(why: String) -> void:
	report(why)
	leave()
	lost.emit(why)
