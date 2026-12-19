extends "res://scenes/ui/minigames/minigame.gd"
## Theo's mauled forearm: hold pressure on the wound until the bleeding
## slows, pack and cover it in the right order, then drag a splint along the
## arm and tie it at three points.

const ELBOW := Vector2(110, 196)
const WRIST := Vector2(500, 184)
const ARM_WIDTH := 84.0
const WOUND := Vector2(320, 190)
const PRESSURE_SECONDS := 4.0
## Tray order on screen, and the order they must be used in.
const TRAY: Array[String] = ["pad", "bandage", "gauze"]
const ORDER: Array[String] = ["gauze", "pad", "bandage"]
const TRAY_NAMES: Dictionary[String, String] = {"gauze": "Gauze roll", "pad": "Gauze pad", "bandage": "Bandage"}
const WRONG_HINTS: Dictionary[String, String] = {
	"gauze": "Pack the gauze roll into the wound first.",
	"pad": "Now cover the packing with a pad.",
	"bandage": "Wrap it with the bandage last.",
}
const SPLINT_START := Vector2(330, 322)
const SPLINT_TARGET := Vector2(305, 244)
const SPLINT_SIZE := Vector2(430, 22)
const TIES: Array[float] = [170.0, 300.0, 440.0]

var pressure: float = 0.0
var applied: int = 0
var splint_at: Vector2 = SPLINT_START
var splint_placed: bool = false
var tied: Array[bool] = [false, false, false]

var _shake: Dictionary[String, float] = {}
var _dragging_splint: bool = false
var _drag_offset: Vector2 = Vector2.ZERO


func _init() -> void:
	step_titles = ["Apply pressure", "Pack the wound", "Splint the arm"]
	var theo := str(Content.character("theo").get("name", "Theo"))
	done_text = "%s's arm is packed and splinted." % theo


func _enter_step(index: int) -> void:
	match index:
		0:
			instruct("Press and hold on the wound until the bleeding slows.")
		1:
			instruct("Pack the wound with the gauze roll, cover it with a pad, then wrap it with the bandage.")
		2:
			instruct("Drag the splint up along the underside of the arm.")


func _tick(delta: float) -> void:
	for key in _shake.keys():
		_shake[key] = maxf(_shake[key] - delta, 0.0)
	if step == 0:
		var holding := (pressing and pointer.distance_to(WOUND) < 85.0) or Input.is_action_pressed(&"advance_dialogue")
		if holding:
			pressure = minf(pressure + delta / PRESSURE_SECONDS, 1.0)
		else:
			pressure = maxf(pressure - delta * 0.2, 0.0)
		if pressure >= 1.0:
			next_step()


func _press(at: Vector2) -> void:
	match step:
		1:
			for i in TRAY.size():
				if _tray_rect(i).has_point(at):
					_use(TRAY[i])
		2:
			if not splint_placed and _splint_rect().grow(8.0).has_point(at):
				_dragging_splint = true
				_drag_offset = splint_at - at
			elif splint_placed:
				for i in TIES.size():
					if not tied[i] and at.distance_to(_tie_point(i)) < 26.0:
						tied[i] = true
						if not tied.has(false):
							next_step()
						break


func _release(_at: Vector2) -> void:
	if _dragging_splint:
		_dragging_splint = false
		if splint_at.distance_to(SPLINT_TARGET) < 55.0:
			splint_at = SPLINT_TARGET
			splint_placed = true
			instruct("Click the three marks to tie the splint on.")


func _move(at: Vector2, _relative: Vector2) -> void:
	if _dragging_splint:
		splint_at = (at + _drag_offset).clamp(Vector2(220, 60), Vector2(580, 340))


## Uses a tray item (by id); the wrong one just shakes.
func use_item(id: String) -> void:
	_use(id)


func _use(id: String) -> void:
	if applied >= ORDER.size() or ORDER.find(id) < applied:
		return
	if ORDER[applied] != id:
		_shake[id] = 0.45
		instruct(WRONG_HINTS[ORDER[applied]])
		return
	applied += 1
	if applied >= ORDER.size():
		next_step()
	else:
		instruct(WRONG_HINTS[ORDER[applied]])


func _tray_rect(i: int) -> Rect2:
	var r := Rect2(632, 42 + i * 96, 140, 80)
	var key := TRAY[i]
	if _shake.get(key, 0.0) > 0.0:
		r.position.x += sin(time * 60.0) * 6.0 * _shake[key] / 0.45
	return r


func _splint_rect() -> Rect2:
	return Rect2(splint_at - SPLINT_SIZE * 0.5, SPLINT_SIZE)


func _tie_point(i: int) -> Vector2:
	var t := (TIES[i] - ELBOW.x) / (WRIST.x - ELBOW.x)
	return Vector2(TIES[i], lerpf(ELBOW.y, WRIST.y, t) + 18.0)


func _paint() -> void:
	var mat := StyleBoxFlat.new()
	mat.bg_color = Color("5b6150")
	mat.set_corner_radius_all(18)
	draw_style_box(mat, Rect2(Vector2.ZERO, CANVAS))
	for i in 9:
		draw_line(Vector2(0, 40 + i * 40), Vector2(CANVAS.x, 40 + i * 40), Color(0, 0, 0, 0.05), 1.0)
	var bleed := 1.0 - pressure if step == 0 else (0.15 if applied == 0 else 0.0)
	# Blood on the ground cloth.
	blob(Vector2(330, 268), 34.0 + 20.0 * bleed, Color(UIStyle.BLOOD, 0.75), 3)
	# Sleeve, arm and hand.
	limb(ELBOW, WRIST, ARM_WIDTH, UIStyle.SKIN, UIStyle.SKIN_SHADE)
	ellipse(Vector2(548, 182), Vector2(54, 40), UIStyle.SKIN_SHADE)
	ellipse(Vector2(546, 178), Vector2(50, 37), UIStyle.SKIN)
	ellipse(Vector2(536, 148), Vector2(24, 11), UIStyle.SKIN, -0.5)
	var sleeve := PackedVector2Array([Vector2(30, 136), Vector2(150, 140), Vector2(140, 160), Vector2(156, 178),
		Vector2(142, 198), Vector2(158, 220), Vector2(146, 256), Vector2(30, 258)])
	draw_colored_polygon(sleeve, Color("4a5c6a"))
	draw_polyline(sleeve.slice(1, 7), Color("33424e"), 2.0, true)
	# The wound.
	ellipse(WOUND + Vector2(0, 2), Vector2(50, 19), Color(UIStyle.BLOOD, 0.55))
	ellipse(WOUND, Vector2(42, 13), UIStyle.BLOOD, -0.04)
	ellipse(WOUND + Vector2(-6, -2), Vector2(24, 5), Color("3e0c0b"), -0.04)
	if bleed > 0.0:
		for d in 3:
			var x := WOUND.x - 24.0 + d * 22.0
			var drip_len := 16.0 + 40.0 * bleed * (0.6 + 0.4 * sin(time * 2.0 + d))
			draw_line(Vector2(x, WOUND.y + 8), Vector2(x - 2, WOUND.y + 8 + drip_len), Color(UIStyle.BLOOD, 0.9), 5.0, true)
	# Packing, pad and bandage, as applied.
	if applied >= 1:
		ellipse(WOUND, Vector2(44, 15), Color("efe2dc"))
		ellipse(WOUND + Vector2(6, 2), Vector2(20, 6), Color(UIStyle.BLOOD, 0.35))
	if applied >= 2:
		var pad := StyleBoxFlat.new()
		pad.bg_color = Color("fbfaf6")
		pad.set_corner_radius_all(6)
		pad.shadow_color = Color(0, 0, 0, 0.2)
		pad.shadow_size = 4
		draw_style_box(pad, Rect2(WOUND - Vector2(62, 27), Vector2(124, 54)))
		draw_rect(Rect2(WOUND - Vector2(54, 19), Vector2(108, 38)), Color(0, 0, 0, 0.05), false, 1.0)
	if applied >= 3:
		for i in 6:
			band(262.0 + i * 24.0, WOUND.y + 2.0, ARM_WIDTH + 4.0, Color("efe8d6"), 8.0)
	# Holding pressure.
	if step == 0:
		var holding := (pressing and pointer.distance_to(WOUND) < 85.0) or Input.is_action_pressed(&"advance_dialogue")
		var pad_at := WOUND + (Vector2(0, 3) if holding else Vector2(0, -36))
		var pad_style := StyleBoxFlat.new()
		pad_style.bg_color = Color("fbfaf6")
		pad_style.set_corner_radius_all(6)
		pad_style.shadow_color = Color(0, 0, 0, 0.3)
		pad_style.shadow_size = 3 if holding else 10
		draw_style_box(pad_style, Rect2(pad_at - Vector2(50, 22), Vector2(100, 44)))
		if pressure > 0.05:
			ellipse(pad_at + Vector2(4, 2), Vector2(26.0 * pressure, 9.0 * pressure), Color(UIStyle.BLOOD, 0.45))
		if holding:
			_draw_hand(pad_at + Vector2(0, -4))
		else:
			text_at(WOUND + Vector2(0, -70), "Hold here", 14, Color(UIStyle.CREAM, 0.9))
			target_ring(WOUND, 30.0)
		meter(Rect2(260, 320, 280, 12), pressure, Color("e0b05a"), "Pressure")
	if step == 1:
		_paint_tray()
	if step >= 2:
		_paint_splint()


## Cal's hand pressing down: a palm and four fingers, seen from above.
func _draw_hand(at: Vector2) -> void:
	var skin := Color("9a6a4c")
	var shade := Color("74503a")
	for i in 4:
		var x := at.x - 27.0 + i * 17.0
		var tip := Vector2(x + 2.0, at.y - 46.0 + absf(i - 1.5) * 6.0)
		draw_line(Vector2(x, at.y - 8.0), tip, shade, 15.0, true)
		draw_line(Vector2(x, at.y - 10.0), tip + Vector2(0, 1), skin, 12.0, true)
		draw_circle(tip + Vector2(0, 1), 6.0, skin, true, -1.0, true)
	ellipse(at + Vector2(0, 6), Vector2(40, 28), shade)
	ellipse(at + Vector2(0, 4), Vector2(37, 25), skin)
	ellipse(at + Vector2(38, 8), Vector2(18, 9), skin, 0.5)
	draw_line(at + Vector2(-34, 30), at + Vector2(-38, 60), skin, 30.0, true)


func _paint_tray() -> void:
	for i in TRAY.size():
		var id := TRAY[i]
		var used := ORDER.find(id) < applied
		var r := _tray_rect(i)
		var card := StyleBoxFlat.new()
		card.bg_color = Color(UIStyle.PARCHMENT, 0.35 if used else 0.95)
		card.set_corner_radius_all(8)
		card.shadow_color = Color(0, 0, 0, 0.25)
		card.shadow_size = 0 if used else 5
		if not used and r.has_point(pointer):
			card.border_color = UIStyle.OCHRE
			card.set_border_width_all(2)
		draw_style_box(card, r)
		var icon_at := r.position + Vector2(40, 40)
		var ink := Color(UIStyle.INK, 0.35 if used else 1.0)
		match id:
			"gauze":
				draw_circle(icon_at, 20.0, Color("fbfaf6"), true, -1.0, true)
				draw_circle(icon_at, 20.0, ink, false, 1.5, true)
				draw_circle(icon_at, 8.0, ink, false, 1.2, true)
			"pad":
				draw_rect(Rect2(icon_at - Vector2(22, 15), Vector2(44, 30)), Color("fbfaf6"))
				draw_rect(Rect2(icon_at - Vector2(22, 15), Vector2(44, 30)), ink, false, 1.5)
				draw_rect(Rect2(icon_at - Vector2(15, 9), Vector2(30, 18)), Color(ink, 0.4), false, 1.0)
			"bandage":
				draw_circle(icon_at, 19.0, Color("efe8d6"), true, -1.0, true)
				draw_circle(icon_at, 19.0, ink, false, 1.5, true)
				draw_line(icon_at + Vector2(10, 16), icon_at + Vector2(30, 30), Color("efe8d6"), 10.0)
		text_at(r.position + Vector2(70, 46), TRAY_NAMES[id], 13, ink, false)


func _paint_splint() -> void:
	if not splint_placed:
		var target := Rect2(SPLINT_TARGET - SPLINT_SIZE * 0.5, SPLINT_SIZE)
		var dash := Color("ffe0a0", 0.5 + 0.3 * sin(time * 4.0))
		for side in [[target.position, Vector2(target.end.x, target.position.y)], [Vector2(target.position.x, target.end.y), target.end],
				[target.position, Vector2(target.position.x, target.end.y)], [Vector2(target.end.x, target.position.y), target.end]]:
			draw_dashed_line(side[0], side[1], dash, 2.0, 8.0, true, true)
	var r := _splint_rect()
	if _dragging_splint:
		draw_rect(Rect2(r.position + Vector2(6, 10), r.size), Color(0, 0, 0, 0.25))
	var wood := StyleBoxFlat.new()
	wood.bg_color = Color("b48a58")
	wood.set_corner_radius_all(7)
	wood.border_color = Color("7d5a35")
	wood.set_border_width_all(2)
	draw_style_box(wood, r)
	for g in 3:
		var y := r.position.y + 6.0 + g * 5.0
		draw_line(Vector2(r.position.x + 14 + g * 30, y), Vector2(r.end.x - 20 - g * 24, y), Color("8e6a40", 0.6), 1.0)
	if not splint_placed and not _dragging_splint:
		text_at(r.position + Vector2(r.size.x * 0.5, 40), "Drag", 13, Color(UIStyle.CREAM, 0.8))
	if splint_placed:
		for i in TIES.size():
			var p := _tie_point(i)
			if tied[i]:
				band(p.x, p.y - 12.0, ARM_WIDTH + 44.0, Color("6b5a43"), 5.0)
				draw_circle(p + Vector2(0, 22), 7.0, Color("54452f"), true, -1.0, true)
			else:
				target_ring(p, 15.0)
