extends Control
## A painted dusk over the basin for the main menu: a graded sky with a low
## sun, layered mountain ridges fading into haze, pine silhouettes on the
## near ridges and slow drifting ash and embers. All drawn in code.

const SKY: Array[Color] = [Color("231e38"), Color("4a3153"), Color("8c4b5c"), Color("d27a5e"), Color("f2b06a")]
const SKY_STOPS: Array[float] = [0.0, 0.25, 0.48, 0.66, 0.78]
const RIDGES: Array[Color] = [Color("c98a77"), Color("a3646a"), Color("74485a"), Color("4a3044"), Color("2a1d2d"), Color("17111c")]
## Base height (fraction of screen from the top) and roughness of each ridge.
const RIDGE_BASE: Array[float] = [0.6, 0.66, 0.72, 0.78, 0.84, 0.9]
const RIDGE_AMP: Array[float] = [0.1, 0.12, 0.1, 0.09, 0.07, 0.06]
const SAMPLES := 96
const PARTICLES := 150

var _ridges: Array[PackedFloat32Array] = []
## Per near ridge: x positions (0..1) and heights of pines.
var _pines: Array[PackedVector2Array] = []
var _p_pos: PackedVector2Array = []
var _p_vel: PackedVector2Array = []
var _p_size: PackedFloat32Array = []
var _p_ember: PackedByteArray = []
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _glow: GradientTexture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 2026
	var glow := Gradient.new()
	glow.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
	glow.colors = PackedColorArray([Color(1.0, 0.9, 0.7, 0.75), Color(1.0, 0.78, 0.5, 0.4),
		Color(1.0, 0.62, 0.4, 0.12), Color(1.0, 0.55, 0.4, 0.0)])
	_glow = GradientTexture2D.new()
	_glow.gradient = glow
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 256
	_glow.height = 256
	for i in RIDGES.size():
		_ridges.append(_ridge(i))
	for i in RIDGES.size():
		var pines := PackedVector2Array()
		if i >= 3:
			var count := 40 + i * 16
			for j in count:
				pines.append(Vector2(_rng.randf(), _rng.randf_range(0.6, 1.0)))
		_pines.append(pines)
	for i in PARTICLES:
		_p_pos.append(Vector2(_rng.randf(), _rng.randf()))
		_p_ember.append(1 if _rng.randf() < 0.22 else 0)
		_p_vel.append(Vector2(_rng.randf_range(0.004, 0.018), _rng.randf_range(-0.012, 0.016)))
		_p_size.append(_rng.randf_range(0.8, 2.4))


func _process(delta: float) -> void:
	_time += delta
	for i in PARTICLES:
		var p := _p_pos[i]
		var v := _p_vel[i]
		var sway := sin(_time * 0.6 + i) * 0.004
		if _p_ember[i] == 1:
			p += Vector2(v.x * 0.6 + sway, -absf(v.y) - 0.01) * delta
		else:
			p += Vector2(v.x + sway, absf(v.y) * 0.7 + 0.004) * delta
		if p.x > 1.05:
			p.x = -0.05
		if p.y > 1.05:
			p.y = -0.05
		elif p.y < -0.05:
			p.y = 1.05
		_p_pos[i] = p
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	# Sky.
	for i in SKY.size() - 1:
		var y0 := SKY_STOPS[i] * h
		var y1 := SKY_STOPS[i + 1] * h
		draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(w, y0), Vector2(w, y1), Vector2(0, y1)]),
			PackedColorArray([SKY[i], SKY[i], SKY[i + 1], SKY[i + 1]]))
	draw_rect(Rect2(0, SKY_STOPS[-1] * h, w, h), SKY[-1])
	# Sun and its glow.
	var sun := Vector2(w * 0.7, h * 0.5)
	var glow_r := h * 0.62
	draw_texture_rect(_glow, Rect2(sun - Vector2(glow_r, glow_r), Vector2(glow_r, glow_r) * 2.0), false)
	draw_circle(sun, h * 0.05, Color("fff3d6"), true, -1.0, true)
	# Soft cloud streaks.
	for i in 4:
		var cy := h * (0.36 + i * 0.07)
		var cx := w * fposmod(0.15 + i * 0.27 + _time * 0.002 * (i + 1), 1.3) - w * 0.15
		var streak := PackedVector2Array()
		for k in 24:
			var a := TAU * k / 24.0
			streak.append(Vector2(cx + cos(a) * w * (0.16 + i * 0.03), cy + sin(a) * h * 0.012))
		draw_colored_polygon(streak, Color(1.0, 0.86, 0.75, 0.1 + 0.03 * i))
	# Ridges, far to near, each with haze at its feet.
	for i in RIDGES.size():
		var pts := PackedVector2Array()
		var ridge := _ridges[i]
		for s in SAMPLES:
			pts.append(Vector2(w * s / float(SAMPLES - 1), ridge[s] * h))
		_draw_pines(i, w, h)
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		draw_colored_polygon(pts, RIDGES[i])
		if i < RIDGES.size() - 1:
			var haze_top := RIDGE_BASE[i] * h + h * 0.02
			var haze_bottom := RIDGE_BASE[i] * h + h * 0.12
			var haze := Color(SKY[-1].lerp(RIDGES[i], 0.4), 0.0)
			var haze_full := Color(haze, 0.35 - i * 0.05)
			draw_polygon(PackedVector2Array([Vector2(0, haze_top), Vector2(w, haze_top), Vector2(w, haze_bottom), Vector2(0, haze_bottom)]),
				PackedColorArray([haze, haze, haze_full, haze_full]))
	# Shade the left side so the menu reads well.
	var shade := Color(0.06, 0.03, 0.07, 0.5)
	var clear := Color(0.06, 0.03, 0.07, 0.0)
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.55, 0), Vector2(w * 0.55, h), Vector2(0, h)]),
		PackedColorArray([shade, clear, clear, shade]))
	# Ash and embers.
	for i in PARTICLES:
		var p := Vector2(_p_pos[i].x * w, _p_pos[i].y * h)
		if _p_ember[i] == 1:
			var flicker := 0.55 + 0.45 * sin(_time * 3.0 + i * 1.3)
			draw_circle(p, _p_size[i] * 2.6, Color(1.0, 0.55, 0.2, 0.12 * flicker), true, -1.0, true)
			draw_circle(p, _p_size[i] * 0.9, Color(1.0, 0.72, 0.4, 0.85 * flicker), true, -1.0, true)
		else:
			draw_circle(p, _p_size[i], Color(0.92, 0.88, 0.85, 0.35), true, -1.0, true)


func _draw_pines(layer: int, w: float, h: float) -> void:
	var pines := _pines[layer]
	if pines.is_empty():
		return
	var ridge := _ridges[layer]
	var scale_h := h * (0.025 + 0.018 * (layer - 3))
	for p in pines:
		var s := clampi(roundi(p.x * (SAMPLES - 1)), 0, SAMPLES - 1)
		var base := Vector2(p.x * w, ridge[s] * h + scale_h * 0.25)
		var tall := scale_h * p.y * 1.6
		var half := tall * 0.22
		var tree := PackedVector2Array([base + Vector2(0, -tall), base + Vector2(half * 0.55, -tall * 0.55),
			base + Vector2(half * 0.35, -tall * 0.55), base + Vector2(half, -tall * 0.1), base + Vector2(half * 0.3, -tall * 0.1),
			base + Vector2(half * 0.3, 0), base + Vector2(-half * 0.3, 0), base + Vector2(-half * 0.3, -tall * 0.1),
			base + Vector2(-half, -tall * 0.1), base + Vector2(-half * 0.35, -tall * 0.55), base + Vector2(-half * 0.55, -tall * 0.55)])
		draw_colored_polygon(tree, RIDGES[layer])


func _ridge(layer: int) -> PackedFloat32Array:
	var heights := PackedFloat32Array()
	var phases: Array[float] = []
	for k in 4:
		phases.append(_rng.randf() * TAU)
	for s in SAMPLES:
		var x := s / float(SAMPLES - 1)
		var y := 0.0
		y += sin(x * TAU * (0.6 + layer * 0.15) + phases[0]) * 0.55
		y += sin(x * TAU * (1.7 + layer * 0.3) + phases[1]) * 0.25
		y += sin(x * TAU * (4.3 + layer * 0.5) + phases[2]) * 0.12
		y += absf(sin(x * TAU * (9.0 + layer) + phases[3])) * 0.08
		heights.append(RIDGE_BASE[layer] - RIDGE_AMP[layer] * (y * 0.5 + 0.5))
	return heights
