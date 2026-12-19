extends Control
## A cold, foggy night over the basin for the main menu: a dark graded sky
## with a veiled moon, layered ridges sinking into drifting mist, pines and
## dead snags on the near ridges, one far cabin window, falling ash, and now
## and then a pair of eyes catching the light in the treeline. All drawn in
## code.

const SKY: Array[Color] = [Color("05080b"), Color("0b1218"), Color("17222a"), Color("2a363b"), Color("3a4446")]
const SKY_STOPS: Array[float] = [0.0, 0.25, 0.48, 0.66, 0.78]
const RIDGES: Array[Color] = [Color("323c40"), Color("273136"), Color("1c252a"), Color("131a1e"), Color("0b1013"), Color("050709")]
const MIST := Color("8e9a9c")
## Seconds between the eyes showing in the treeline.
const EYES_EVERY := Vector2(7.0, 15.0)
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
var _eyes_wait: float = 5.0
var _eyes_time: float = -1.0
var _eyes_at := Vector2.ZERO
## Per near ridge: x positions of dead snags.
var _snags: Array[PackedFloat32Array] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 2026
	var glow := Gradient.new()
	glow.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
	glow.colors = PackedColorArray([Color(0.85, 0.9, 0.92, 0.5), Color(0.7, 0.78, 0.82, 0.22),
		Color(0.5, 0.58, 0.62, 0.07), Color(0.4, 0.48, 0.52, 0.0)])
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
		var snags := PackedFloat32Array()
		if i >= 4:
			for j in 6 + i * 2:
				snags.append(_rng.randf())
		_snags.append(snags)
	for i in PARTICLES:
		_p_pos.append(Vector2(_rng.randf(), _rng.randf()))
		_p_ember.append(0)
		_p_vel.append(Vector2(_rng.randf_range(0.004, 0.018), _rng.randf_range(-0.012, 0.016)))
		_p_size.append(_rng.randf_range(0.8, 2.4))


func _process(delta: float) -> void:
	_time += delta
	if _eyes_time >= 0.0:
		_eyes_time += delta
		if _eyes_time > 3.2:
			_eyes_time = -1.0
			_eyes_wait = _rng.randf_range(EYES_EVERY.x, EYES_EVERY.y)
	else:
		_eyes_wait -= delta
		if _eyes_wait <= 0.0:
			_eyes_time = 0.0
			# Somewhere in the right half, in the nearest treeline.
			_eyes_at = Vector2(_rng.randf_range(0.58, 0.95), _rng.randf_range(0.0, 1.0))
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
	# A veiled moon and its cold glow.
	var moon := Vector2(w * 0.74, h * 0.24)
	var glow_r := h * 0.5
	draw_texture_rect(_glow, Rect2(moon - Vector2(glow_r, glow_r), Vector2(glow_r, glow_r) * 2.0), false)
	draw_circle(moon, h * 0.036, Color("c9d2d4"), true, -1.0, true)
	draw_circle(moon + Vector2(h * 0.012, -h * 0.006), h * 0.032, Color(0.02, 0.03, 0.04, 0.35), true, -1.0, true)
	# Cloud banks drifting over the moon.
	for i in 5:
		var cy := h * (0.16 + i * 0.06)
		var cx := w * fposmod(0.1 + i * 0.23 + _time * 0.0015 * (i + 1), 1.4) - w * 0.2
		var bank := PackedVector2Array()
		for k in 32:
			var a := TAU * k / 32.0
			var lump := 1.0 + 0.25 * sin(a * 3.0 + i) + 0.12 * sin(a * 7.0 + i * 2.0)
			bank.append(Vector2(cx + cos(a) * w * (0.2 + i * 0.03), cy + sin(a) * h * 0.03 * lump))
		draw_colored_polygon(bank, Color(0.05, 0.07, 0.09, 0.55 + 0.06 * i))
	# Ridges, far to near, each with haze at its feet.
	for i in RIDGES.size():
		var pts := PackedVector2Array()
		var ridge := _ridges[i]
		for s in SAMPLES:
			pts.append(Vector2(w * s / float(SAMPLES - 1), ridge[s] * h))
		_draw_pines(i, w, h)
		_draw_snags(i, w, h)
		pts.append(Vector2(w, h))
		pts.append(Vector2(0, h))
		draw_colored_polygon(pts, RIDGES[i])
		if i == 3:
			_draw_cabin_light(w, h)
		if i == RIDGES.size() - 2:
			_draw_eyes(w, h)
		if i < RIDGES.size() - 1:
			_draw_mist(i, w, h)
	# Shade the left side so the menu reads well.
	var shade := Color(0.01, 0.015, 0.02, 0.6)
	var clear := Color(0.01, 0.015, 0.02, 0.0)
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
			draw_circle(p, _p_size[i], Color(0.72, 0.74, 0.74, 0.28), true, -1.0, true)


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


## Mist lying in the valley in front of a ridge, slowly drifting.
func _draw_mist(layer: int, w: float, h: float) -> void:
	var top := RIDGE_BASE[layer] * h - h * 0.01
	var bottom := RIDGE_BASE[layer] * h + h * 0.13
	var strength := 0.42 - layer * 0.05
	var steps := 48
	for band in 2:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		for k in steps + 1:
			var x := w * k / float(steps)
			var drift := _time * (0.02 + band * 0.013) + layer * 1.7 + band * 2.3
			var wave := sin(k * 0.35 + drift) * 0.5 + sin(k * 0.11 - drift * 0.6) * 0.5
			pts.append(Vector2(x, top + h * 0.035 * wave + band * h * 0.03))
			cols.append(Color(MIST, 0.0))
		for k in range(steps, -1, -1):
			pts.append(Vector2(w * k / float(steps), bottom))
			cols.append(Color(MIST.darkened(0.35), strength * (0.6 if band == 0 else 0.4)))
		draw_polygon(pts, cols)


## Bare dead trees among the pines on the near ridges.
func _draw_snags(layer: int, w: float, h: float) -> void:
	var snags := _snags[layer]
	if snags.is_empty():
		return
	var ridge := _ridges[layer]
	var tall := h * (0.05 + 0.03 * (layer - 4))
	for x in snags:
		var s := clampi(roundi(x * (SAMPLES - 1)), 0, SAMPLES - 1)
		var base := Vector2(x * w, ridge[s] * h + tall * 0.1)
		var lean := sin(x * 91.0) * tall * 0.08
		var tip := base + Vector2(lean, -tall * (0.8 + 0.4 * fposmod(x * 13.0, 1.0)))
		draw_line(base, tip, RIDGES[layer], maxf(1.5, tall * 0.035), true)
		for b in 3:
			var at := base.lerp(tip, 0.45 + b * 0.17)
			var side := 1.0 if (b + int(x * 10.0)) % 2 == 0 else -1.0
			draw_line(at, at + Vector2(side * tall * 0.12, -tall * 0.07), RIDGES[layer], maxf(1.0, tall * 0.015), true)


## One warm window far off on a ridge, flickering like a lamp.
func _draw_cabin_light(w: float, h: float) -> void:
	var ridge := _ridges[3]
	var s := int(SAMPLES * 0.83)
	var at := Vector2(w * s / float(SAMPLES - 1), ridge[s] * h + h * 0.012)
	var flicker := 0.75 + 0.15 * sin(_time * 7.3) + 0.1 * sin(_time * 13.1)
	draw_circle(at, h * 0.012, Color(1.0, 0.62, 0.3, 0.12 * flicker), true, -1.0, true)
	draw_rect(Rect2(at - Vector2(1.5, 1.2), Vector2(3.0, 2.4)), Color(1.0, 0.76, 0.42, 0.9 * flicker))


## Two points of eyeshine low in the near trees: they open, blink and go.
func _draw_eyes(w: float, h: float) -> void:
	if _eyes_time < 0.0:
		return
	var open := smoothstep(0.0, 0.5, _eyes_time) * (1.0 - smoothstep(2.6, 3.2, _eyes_time))
	if absf(_eyes_time - 1.6) < 0.09:
		open = 0.0 # A blink.
	if open <= 0.0:
		return
	var layer := RIDGES.size() - 2
	var ridge := _ridges[layer]
	var s := clampi(roundi(_eyes_at.x * (SAMPLES - 1)), 0, SAMPLES - 1)
	var centre := Vector2(_eyes_at.x * w, ridge[s] * h + h * (0.02 + 0.03 * _eyes_at.y))
	var gap := h * 0.006
	for side in [-1.0, 1.0]:
		var eye := centre + Vector2(side * gap, 0.0)
		draw_circle(eye, h * 0.005, Color(0.75, 0.9, 0.55, 0.18 * open), true, -1.0, true)
		draw_circle(eye, h * 0.0018, Color(0.9, 1.0, 0.75, 0.95 * open), true, -1.0, true)
