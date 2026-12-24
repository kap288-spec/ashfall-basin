class_name ScreenDoor
extends Node3D
## The research cabin's screen door: a light frame with insect screen, hung
## on a spring outside the plank door. It swings out as Cal (or in co-op
## another player) comes up to the doorway from either side and slaps shut
## behind them (so going in and out
## still takes one E, for the plank door). While it stands open it has no
## collider, so it never shoves anyone. On night 2 the black bear tears it
## off (set_torn), and it lies in the grass by the porch from then on.
##
## This node sits at the hinge (on the right-hand jamb seen from the porch);
## "Swing" turns about it and holds the frame, the screen and the collider,
## reaching across the doorway toward -X.

const OPEN_DEG := 100.0
## Flat meters from the middle of the doorway at which it swings open.
const NEAR := 1.6
## Seconds Cal must be away before it slaps shut.
const SHUT_DELAY := 0.5
const FRAME_COLOR := Color("8a6a48")
const SCREEN_COLOR := Color(0.1, 0.11, 0.1, 0.5)

var width: float = 1.22
var height: float = 2.15
var torn: bool = false
var is_open: bool = false

var _swing: Node3D
var _shape: CollisionShape3D
var _tween: Tween
var _away: float = 0.0


## A screen door `w` wide and `h` tall, shut.
static func make(w: float, h: float) -> ScreenDoor:
	var door := ScreenDoor.new()
	door.name = "ScreenDoor"
	door.width = w
	door.height = h
	door._build()
	return door


func _build() -> void:
	_swing = Node3D.new()
	_swing.name = "Swing"
	add_child(_swing)
	var frame := MeshInstance3D.new()
	frame.name = "Frame"
	var w := width
	var h := height
	frame.mesh = PropKit.mesh("research_screen_door", func() -> ArrayMesh: return _frame_mesh(w, h))
	_swing.add_child(frame)
	# The screen: two dark see-through panels that cast no shadow.
	var screen := StandardMaterial3D.new()
	screen.albedo_color = SCREEN_COLOR
	screen.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	screen.cull_mode = BaseMaterial3D.CULL_DISABLED
	screen.roughness = 1.0
	var rails := _rail_heights()
	for i in 2:
		var panel := MeshInstance3D.new()
		panel.name = "Screen%d" % i
		var quad := QuadMesh.new()
		quad.size = Vector2(w - 0.16, rails[i + 1] - rails[i] - 0.1)
		panel.mesh = quad
		panel.material_override = screen
		panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		panel.position = Vector3(-w * 0.5, (rails[i] + rails[i + 1]) * 0.5, 0.0)
		_swing.add_child(panel)
	var body := AnimatableBody3D.new()
	body.name = "Body"
	body.set_meta(&"surface", "wood")
	body.sync_to_physics = false
	_shape = CollisionShape3D.new()
	_shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(w - 0.04, h - 0.02, 0.05)
	_shape.shape = box
	_shape.position = Vector3(-w * 0.5, h * 0.5, 0.0)
	body.add_child(_shape)
	_swing.add_child(body)


## Bottom, push-bar and top rail heights.
func _rail_heights() -> Array[float]:
	return [0.09, 1.0, height - 0.05]


static func _frame_mesh(w: float, h: float) -> ArrayMesh:
	var k := MeshKit.new(31)
	var wood := Rustic.wood(k, FRAME_COLOR)
	for x: float in [-0.045, -(w - 0.045)]:
		k.box(MeshKit.xf(Vector3(x, h * 0.5, 0.0)), Vector3(0.09, h, 0.035), wood)
	for y: float in [0.09, 1.0, h - 0.05]:
		var tall := 0.16 if y < 0.5 else 0.1
		k.box(MeshKit.xf(Vector3(-w * 0.5, y, 0.0)), Vector3(w - 0.09, tall, 0.035), wood.darkened(0.05))
	# A corner bracket at each top corner, and a pull on the porch side.
	for sx: float in [-1.0, 1.0]:
		var cx := -w * 0.5 + sx * (w * 0.5 - 0.16)
		k.box(MeshKit.xf(Vector3(cx, h - 0.16, 0.0), Vector3(0, 0, sx * 45.0)), Vector3(0.2, 0.035, 0.03), wood)
	var iron := Color("2a2622")
	k.cyl_between(Vector3(-(w - 0.1), 0.92, 0.03), Vector3(-(w - 0.1), 1.08, 0.03), 0.012, 0.012, 5, iron)
	for y: float in [0.25, h - 0.3]:
		k.box(MeshKit.xf(Vector3(-0.02, y, -0.02)), Vector3(0.05, 0.09, 0.012), iron)
	return k.commit()


func _physics_process(delta: float) -> void:
	if torn:
		return
	var near := false
	if is_inside_tree():
		var middle := to_global(Vector3(-width * 0.5, 0.0, 0.0))
		near = _someone_near(&"player", middle) or _someone_near(&"crew_avatar", middle)
	if near:
		_away = 0.0
		if not is_open:
			swing(true)
	elif is_open:
		_away += delta
		if _away >= SHUT_DELAY:
			swing(false)


## Someone in `group` (Cal, or in co-op another player's figure) at the
## doorway's middle.
func _someone_near(group: StringName, middle: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group(group):
		var who := node as Node3D
		if who == null or not who.is_visible_in_tree():
			continue
		var d := who.global_position - middle
		if Vector2(d.x, d.z).length() < NEAR and absf(d.y) < 2.2:
			return true
	return false


## Swings it open (no collider) or shut (collider back once it's closed).
func swing(open: bool, instant: bool = false) -> void:
	if torn:
		return
	is_open = open
	if _tween and _tween.is_valid():
		_tween.kill()
	var target := deg_to_rad(OPEN_DEG if open else 0.0)
	if open:
		_shape.disabled = true
	if instant or not is_inside_tree():
		_swing.rotation.y = target
		_shape.disabled = open
		return
	var where := to_global(Vector3(-width * 0.5, 1.0, 0.0))
	_tween = create_tween().set_trans(Tween.TRANS_SINE)
	if open:
		_sfx("sfx/door_creak_01", where, -16.0, 3.0)
		_tween.set_ease(Tween.EASE_OUT).tween_property(_swing, "rotation:y", target, 0.35)
	else:
		_tween.set_ease(Tween.EASE_IN).tween_property(_swing, "rotation:y", target, 0.28)
		_tween.tween_callback(func() -> void:
			_shape.disabled = false
			_sfx("sfx/door_close_01", where, -10.0, 3.0))


## Torn off and lying at `rest` (a global transform for the hinge corner), or
## hung back on its hinge. `quiet` skips the wrench and the clatter.
func set_torn(on: bool, rest: Transform3D = Transform3D.IDENTITY, quiet: bool = true) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	torn = on
	is_open = false
	_away = 0.0
	_shape.disabled = on
	if on:
		if not quiet:
			var where := to_global(Vector3(-width * 0.5, 1.0, 0.0))
			_sfx("sfx/board_pry_01", where, -2.0, 6.0)
			_sfx("sfx/metal_clink_01", where, -6.0, 5.0)
		_swing.global_transform = rest
	else:
		_swing.transform = Transform3D.IDENTITY


## Through the AudioDirector autoload, looked up when it plays: buildings are
## also built by tools that run without the game's autoloads.
func _sfx(sound: String, at: Vector3, volume_db: float, unit_size: float) -> void:
	var audio := get_node_or_null(^"/root/AudioDirector")
	if audio:
		audio.call(&"play_sfx_at", sound, at, volume_db, unit_size)
