class_name HingedDoor
extends Node3D
## A door that opens and shuts on its hinge (the drill camp's office
## trailer): this node is the hinge, turning about +Y, with rotation 0 shut
## and `open_deg` open. It holds the leaf's mesh, reaching `width` along +X,
## and an AnimatableBody3D, so it blocks Cal and animals however it stands.
## WorldBuilder gives it its E and keeps it in step in co-op.

## It started to open (true) or shut.
signal moved(open: bool)

var open_deg: float = -95.0
var is_open: bool = false
var width: float = 0.9
var _tween: Tween


## A shut door named `node_name` with `leaf` as its look, `width` x `height`
## m, swinging to `open_deg`; `surface` is what Cal's steps hear on it.
static func make(node_name: String, leaf: Mesh, door_width: float, height: float, open_angle: float, surface: String) -> HingedDoor:
	var door := HingedDoor.new()
	door.name = node_name
	door.open_deg = open_angle
	door.width = door_width
	var mesh := MeshInstance3D.new()
	mesh.name = "Leaf"
	mesh.mesh = leaf
	door.add_child(mesh)
	var body := AnimatableBody3D.new()
	body.name = "Body"
	body.set_meta(&"surface", surface)
	# Follow the hinge (and the building being placed) straight away.
	body.sync_to_physics = false
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(door_width - 0.04, height - 0.02, 0.07)
	shape.shape = box
	shape.position = Vector3(door_width * 0.5, height * 0.5, 0.0)
	body.add_child(shape)
	door.add_child(body)
	return door


## Swings it open or shut, with a creak or a thud (`instant`: just there).
func set_open(open: bool, instant: bool = false) -> void:
	var changed := open != is_open
	is_open = open
	if _tween and _tween.is_valid():
		_tween.kill()
	var target := deg_to_rad(open_deg if open else 0.0)
	if instant or not is_inside_tree():
		rotation.y = target
		if changed:
			moved.emit(open)
		return
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "rotation:y", target, 0.6 if open else 0.45)
	var where := to_global(Vector3(width * 0.5, 1.0, 0.0))
	_sfx("sfx/door_creak_01", where, -6.0)
	if not open:
		_tween.tween_callback(func() -> void: _sfx("sfx/door_close_01", where, -3.0))
	if changed:
		moved.emit(open)


## Through the AudioDirector autoload, looked up when it plays: buildings are
## also built by tools that run without the game's autoloads.
func _sfx(sound: String, at: Vector3, volume_db: float) -> void:
	var audio := get_node_or_null(^"/root/AudioDirector")
	if audio:
		audio.call(&"play_sfx_at", sound, at, volume_db, 4.0)
