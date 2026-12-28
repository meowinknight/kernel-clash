class_name Hud
extends Control

var duel: Duel
var bars := []
var trails := [100.0, 100.0]
var combos := []
var losses := []     # the moves Tux removed
var timer: Label
var overlay := Overlay.new()
var you := -1        # online: which fighter is yours
var players := ["", ""]
var banner: Label
var last_banner := ""

func setup(d: Duel, faces: Dictionary) -> void:
	duel = d
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.duel = d
	overlay.faces = faces
	add_child(overlay)   # first, so the health bars stay readable
	for i in 2:
		var left := i == 0
		var bar := Control.new()
		Ui.place(self, bar, Rect2(-530, 26, 460, 80) if left else Rect2(70, 26, 460, 80))
		bar.draw.connect(draw_bar.bind(bar, i))
		bars.append(bar)
		var f: Fighter = d.fighters[i]
		var face := TextureRect.new()
		face.texture = faces[f.id]
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.flip_h = not left
		Ui.panel(self, Rect2(-622, 18, 84, 84) if left else Rect2(538, 18, 84, 84), Ui.style(Ui.GRAY))
		Ui.place(self, face, Rect2(-618, 22, 76, 76) if left else Rect2(542, 22, 76, 76))
		Ui.label(self, f.info.name + ("  (you)" if i == you else ""), 22, Rect2(-524, 70, 250, 30) if left else Rect2(274, 70, 250, 30), Vector2(0.5, 0),
			HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT)
		Ui.label(self, players[i], 17, Rect2(-524, 98, 300, 26) if left else Rect2(224, 98, 300, 26), Vector2(0.5, 0),
			HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, Chat.COLORS[i])
		losses.append(Ui.label(self, "", 17, Rect2(-524, 122, 460, 26) if left else Rect2(64, 122, 460, 26), Vector2(0.5, 0),
			HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, Color(1, 0.4, 0.35)))
		combos.append(Ui.label(self, "", 34, Rect2(40, 170, 420, 60) if left else Rect2(-460, 170, 420, 60), Vector2(0 if left else 1, 0),
			HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT))
	timer = Ui.label(self, "", 46, Rect2(-60, 16, 120, 60))
	banner = Ui.label(self, "", 110, Rect2(-620, 190, 1240, 160))
	banner.pivot_offset = Vector2(620, 80)

func rect(c: Control, x: float, y: float, w: float, h: float, color: Color) -> void:
	c.draw_rect(Rect2(x, y, w, h), color)

func draw_bar(bar: Control, i: int) -> void:
	var f: Fighter = duel.fighters[i]
	var w := bar.size.x
	rect(bar, -5, -4, w + 10, 36, Color(Ui.INK, 0.92))
	rect(bar, 0, 0, w, 28, Color(0.25, 0.25, 0.25))
	var hurt := f.hp <= 25
	var color: Color = f.info.color
	if hurt:
		color = Color(1, 0.25, 0.2).lerp(Color(1, 0.6, 0.4), absf(sin(duel.clock * 6)))
	for part in [[trails[i], Color(1, 0.95, 0.85)], [float(f.hp), color]]:
		var fill: float = w * part[0] / Fighter.MAX_HP
		var x := w - fill if i == 0 else 0.0   # both drain towards the centre
		rect(bar, x, 0, fill, 28, part[1])
	# Guard, then special cooldown.
	var g := w * 0.5 * f.guard / Fighter.MAX_GUARD
	rect(bar, w * 0.5 if i == 0 else 0.0, 35, w * 0.5, 6, Color(Ui.INK, 0.8))
	rect(bar, w - g if i == 0 else 0.0, 35, g, 6, Color(0.6, 0.85, 1))
	var ready: float = 1.0 - float(f.cooldown) / f.special().cooldown
	var s := w * 0.5 * clampf(ready, 0, 1)
	rect(bar, w * 0.5 if i == 0 else 0.0, 45, w * 0.5, 8, Color(Ui.INK, 0.8))
	rect(bar, w - s if i == 0 else 0.0, 45, s, 8, Color.WHITE if ready >= 1.0 else Color(0.55, 0.55, 0.55))
	# Ultimate meter: yellow when full.
	var u := w * 0.5 * f.meter / Fighter.MAX_METER
	rect(bar, w * 0.5 if i == 0 else 0.0, 57, w * 0.5, 8, Color(Ui.INK, 0.8))
	rect(bar, w - u if i == 0 else 0.0, 57, u, 8, Color(1, 0.85, 0.2) if f.meter >= Fighter.MAX_METER else Color(0.6, 0.5, 0.25))
	for n in duel.needed:   # round wins
		var at := Vector2(w - 14 - n * 26, 80) if i == 0 else Vector2(14 + n * 26, 80)
		bar.draw_circle(at, 9, Ui.INK)
		bar.draw_circle(at, 6, Color.WHITE if duel.wins[i] > n else Ui.GRAY)

func refresh() -> void:
	overlay.queue_redraw()
	# After the last knock-out only what it left on the screen, and the menu.
	var over := duel.finished()
	var bare := over != null and (duel.phase == "match" or over.id == "puffy" and duel.since_ko() > Fighter.LEAK_GONE + 4 or over.id == "tux" and duel.since_ko() > Fighter.PANIC_AT + 4)
	for c in get_children():
		if c != overlay:
			c.visible = not bare
	for i in 2:
		var hp: float = duel.fighters[i].hp
		trails[i] = hp if hp > trails[i] else move_toward(trails[i], hp, 0.6 if duel.fighters[i].state != "hit" else 0.0)
		bars[i].queue_redraw()
		var f: Fighter = duel.fighters[i]
		losses[i].text = "" if f.removed.is_empty() else "removed: " + ", ".join(f.removed.map(f.move_name))
		combos[i].text = duel.combo_text[i]
		combos[i].modulate.a = clampf(2.0 - duel.combo_age[i] / 45.0, 0, 1)
	timer.text = "∞" if duel.training or duel.round_time == 0 else str(ceili(maxi(duel.time_left, 0) / 60.0))
	var text := ""
	match duel.phase:
		"intro": text = "FINAL ROUND" if mini(duel.wins[0], duel.wins[1]) == duel.needed - 1 else "ROUND %d" % (duel.wins[0] + duel.wins[1] + 1)
		"fight": text = "FIGHT!" if duel.phase_frame < 40 else ""
		"over":
			var leaving: bool = duel.lost() != null and duel.dump < Duel.DUMP_WAIT and duel.fighters.any(func(f): return f.flung)
			text = duel.last_result if not leaving or duel.phase_frame < 20 else ""   # do not cover the one who flies
		"match": text = "%s WINS!" % duel.fighters[0 if duel.wins[0] > duel.wins[1] else 1].info.name
	if text != last_banner:
		last_banner = text
		banner.text = text
		banner.scale = Vector2.ONE * 1.6
	banner.scale = banner.scale.lerp(Vector2.ONE, 0.2)
