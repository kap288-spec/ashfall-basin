extends "res://scenes/ui/minigames/minigame.gd"
## Danny's infected leg wound: light the stove and wait for the water to
## boil, rub the wound clean with a cloth, then wrap the dressing on.

const STOVE := Vector2(400, 226)
const BOIL_SECONDS := 6.5
const HIP := Vector2(90, 188)
const ANKLE := Vector2(640, 200)
const LEG_WIDTH := 100.0
const WOUND := Vector2(380, 196)
const WOUND_RADII := Vector2(74, 30)
const CELL := 11.0
const CLOTH_RADIUS := 26.0
## Rubbing this many canvas units over a spot cleans it.
const RUB_TO_CLEAN := 70.0
const WRAPS: Array[float] = [318.0, 380.0, 442.0]

var lit: bool = false
var heat: float = 0.0
var wrapped: Array[bool] = [false, false, false]

## Dirt per cell over the wound: Vector2 cell center -> amount 0..1.
var _dirt: Dictionary[Vector2, float] = {}
var _dirt_total: float = 1.0
var _boiled_wait: float = -1.0


func _init() -> void:
	step_titles = ["Boil water", "Clean the wound", "Dress it"]
	var danny := str(Content.character("danny").get("name", "Danny"))
	done_text = "%s's wound is clean and dressed." % danny
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var y := WOUND.y - WOUND_RADII.y * 1.3
	while y <= WOUND.y + WOUND_RADII.y * 1.3:
		var x := WOUND.x - WOUND_RADII.x * 1.3
		while x <= WOUND.x + WOUND_RADII.x * 1.3:
			var p := Vector2(x, y)
			var d := Vector2((x - WOUND.x) / (WOUND_RADII.x * 1.25), (y - WOUND.y) / (WOUND_RADII.y * 1.25)).length()
			if d <= 1.0:
				_dirt[p] = rng.randf_range(0.7, 1.0)
			x += CELL
		y += CELL
	_dirt_total = 0.0
	for v: float in _dirt.values():
		_dirt_total += v


## How clean the wound is, 0..1.
func cleanliness() -> float:
	var left := 0.0
	for v: float in _dirt.values():
		left += v
	return 1.0 - left / maxf(_dirt_total, 0.001)


func _enter_step(index: int) -> void:
	match index:
		0:
			instruct("Click the stove to light it.")
		1:
			instruct("Hold the mouse button and rub the cloth over the wound until it is clean.")
		2:
			instruct("Click the three marks to wrap the dressing.")


func _tick(delta: float) -> void:
	if step != 0 or not lit:
		return
	heat = minf(heat + delta / BOIL_SECONDS, 1.0)
	if heat < 1.0:
		return
	if _boiled_wait < 0.0:
		instruct("The water is boiling.")
		_boiled_wait = 0.9
		return
	_boiled_wait -= delta
	if _boiled_wait <= 0.0:
		next_step()


func _press(at: Vector2) -> void:
	match step:
		0:
			if not lit and Rect2(STOVE - Vector2(110, 40), Vector2(220, 110)).has_point(at):
				light_stove()
		1:
			_rub(at, 6.0)
		2:
			for i in WRAPS.size():
				if not wrapped[i] and at.distance_to(_wrap_point(i)) < 28.0:
					wrapped[i] = true
					if not wrapped.has(false):
						next_step()
					break


func _move(at: Vector2, relative: Vector2) -> void:
	if step == 1 and pressing:
		_rub(at, relative.length())


## Lights the stove (the click on it).
func light_stove() -> void:
	if step != 0 or lit:
		return
	lit = true
	instruct("Wait for the water to boil.")


## Rubs the cloth at `at`, as far as `distance` canvas units.
func rub(at: Vector2, distance: float) -> void:
	_rub(at, distance)


func _rub(at: Vector2, distance: float) -> void:
	if step != 1:
		return
	var amount := distance / RUB_TO_CLEAN
	for p: Vector2 in _dirt.keys():
		if _dirt[p] > 0.0 and p.distance_to(at) <= CLOTH_RADIUS:
			_dirt[p] = maxf(_dirt[p] - amount, 0.0)
	if cleanliness() >= 0.93:
		for p: Vector2 in _dirt.keys():
			_dirt[p] = 0.0
		next_step()


func _wrap_point(i: int) -> Vector2:
	var t := (WRAPS[i] - HIP.x) / (ANKLE.x - HIP.x)
	return Vector2(WRAPS[i], lerpf(HIP.y, ANKLE.y, t))


func _paint() -> void:
	var mat := StyleBoxFlat.new()
	mat.bg_color = Color("4f5547")
	mat.set_corner_radius_all(18)
	draw_style_box(mat, Rect2(Vector2.ZERO, CANVAS))
	for i in 9:
		draw_line(Vector2(0, 40 + i * 40), Vector2(CANVAS.x, 40 + i * 40), Color(0, 0, 0, 0.05), 1.0)
	if step == 0:
		_paint_stove()
	else:
		_paint_leg()


func _paint_stove() -> void:
	# Burner and legs.
	var base := STOVE + Vector2(0, 44)
	draw_line(base + Vector2(-60, 0), base + Vector2(-80, 40), Color("2b2d2b"), 6.0, true)
	draw_line(base + Vector2(60, 0), base + Vector2(80, 40), Color("2b2d2b"), 6.0, true)
	ellipse(base, Vector2(78, 16), Color("3a3d3a"))
	ellipse(base + Vector2(0, -4), Vector2(40, 8), Color("232523"))
	if lit:
		for i in 7:
			var x := base.x - 36.0 + i * 12.0
			var flicker := 0.7 + 0.3 * sin(time * 17.0 + i * 1.7)
			var tip := Vector2(x, base.y - 18.0 - 10.0 * flicker)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 5, base.y - 4), tip, Vector2(x + 5, base.y - 4)]), Color("6fa4ff", 0.85))
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2.5, base.y - 5), tip + Vector2(0, 7), Vector2(x + 2.5, base.y - 5)]), Color("ffd68a", 0.9))
	# Pot.
	var pot := Rect2(STOVE - Vector2(80, 70), Vector2(160, 96))
	var pot_style := StyleBoxFlat.new()
	pot_style.bg_color = Color("9aa0a3")
	pot_style.corner_radius_bottom_left = 14
	pot_style.corner_radius_bottom_right = 14
	draw_style_box(pot_style, pot)
	draw_rect(Rect2(pot.position + Vector2(12, 0), Vector2(14, pot.size.y - 10)), Color(1, 1, 1, 0.18))
	ellipse(pot.position + Vector2(80, 0), Vector2(80, 14), Color("7d8487"))
	ellipse(pot.position + Vector2(80, 2), Vector2(72, 10), Color("5d7f8f").lerp(Color("88a9b5"), heat))
	draw_line(pot.position + Vector2(-4, 24), pot.position + Vector2(-26, 18), Color("2b2d2b"), 6.0, true)
	# Bubbles and steam.
	if heat > 0.55:
		for i in 9:
			var phase := fmod(time * (1.2 + i * 0.13) + i * 0.37, 1.0)
			var bx := pot.position.x + 20.0 + fmod(i * 53.0, 120.0)
			draw_circle(Vector2(bx, pot.position.y + 2.0 - phase * 3.0), 2.0 + 2.5 * phase * heat, Color(1, 1, 1, 0.7 * (1.0 - phase)), true, -1.0, true)
	if heat > 0.75:
		for i in 4:
			var phase := fmod(time * 0.5 + i * 0.25, 1.0)
			var sx := pot.position.x + 40.0 + i * 28.0 + sin(time * 2.0 + i) * 8.0
			ellipse(Vector2(sx, pot.position.y - 20.0 - phase * 80.0), Vector2(14, 9) * (1.0 + phase), Color(1, 1, 1, 0.22 * (1.0 - phase) * heat))
	if not lit:
		text_at(STOVE + Vector2(0, -104), "Click to light", 14, Color(UIStyle.CREAM, 0.9))
		target_ring(base + Vector2(0, -4), 22.0)
	meter(Rect2(260, 338, 280, 12), heat, Color("e0703f"), "Water")


func _paint_leg() -> void:
	limb(HIP, ANKLE, LEG_WIDTH, Color("d1aa8a"), Color("b08a6c"))
	ellipse(ANKLE + Vector2(46, -6), Vector2(36, 46), Color("6b5440"), 0.1)
	var cuff := PackedVector2Array([Vector2(20, 126), Vector2(160, 128), Vector2(170, 188), Vector2(160, 252), Vector2(20, 254)])
	draw_colored_polygon(cuff, Color("8a7a56"))
	draw_line(Vector2(160, 128), Vector2(160, 252), Color("6e6043"), 3.0, true)
	# Inflamed skin and the wound.
	ellipse(WOUND, WOUND_RADII * 1.35, Color(0.8, 0.32, 0.26, 0.28))
	ellipse(WOUND, WOUND_RADII, Color("a8433a"))
	ellipse(WOUND + Vector2(-4, 1), WOUND_RADII * Vector2(0.62, 0.42), UIStyle.BLOOD)
	# Dirt and infection.
	for p: Vector2 in _dirt.keys():
		var amount: float = _dirt[p]
		if amount <= 0.0:
			continue
		var tone := Color("6b5a2a").lerp(Color("b59a3c"), fmod(p.x * 0.37 + p.y * 0.11, 1.0))
		draw_circle(p, CELL * 0.75, Color(tone, 0.85 * amount), true, -1.0, true)
	if step == 1:
		draw_set_transform(_offset + pointer * _scale, 0.25, Vector2(_scale, _scale))
		var cloth := StyleBoxFlat.new()
		cloth.bg_color = Color("f5f3ec")
		cloth.set_corner_radius_all(5)
		cloth.shadow_color = Color(0, 0, 0, 0.3)
		cloth.shadow_size = 6
		draw_style_box(cloth, Rect2(Vector2(-CLOTH_RADIUS, -CLOTH_RADIUS * 0.8), Vector2(CLOTH_RADIUS * 2.0, CLOTH_RADIUS * 1.6)))
		draw_line(Vector2(-CLOTH_RADIUS + 6, -4), Vector2(CLOTH_RADIUS - 6, -4), Color(0, 0, 0, 0.08), 1.0)
		draw_set_transform(_offset, 0.0, Vector2(_scale, _scale))
		meter(Rect2(260, 334, 280, 12), cleanliness() / 0.93, Color("8fbf7a"), "Clean")
	if step >= 2:
		var pad := StyleBoxFlat.new()
		pad.bg_color = Color("fbfaf6")
		pad.set_corner_radius_all(6)
		pad.shadow_color = Color(0, 0, 0, 0.2)
		pad.shadow_size = 4
		draw_style_box(pad, Rect2(WOUND - WOUND_RADII - Vector2(10, 6), (WOUND_RADII + Vector2(10, 6)) * 2.0))
		for i in WRAPS.size():
			var p := _wrap_point(i)
			if wrapped[i]:
				band(p.x, p.y + 2.0, LEG_WIDTH + 6.0, Color("efe8d6"), 7.0)
			else:
				target_ring(p, 15.0)
