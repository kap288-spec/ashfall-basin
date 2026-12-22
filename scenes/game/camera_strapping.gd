class_name CameraStrapping
extends Node
## Cal's hands strapping a trail camera to its flagged stake (FirstPersonArms,
## the "strap_camera" clip of ArmClips): Spawner asks (put_up_by_hand) and
## the camera goes up at the clip's "strap" cue. Where Cal can't get to the
## spot they'd stand at, it goes up at once, as without hands.

## Farthest Cal steps to the spot they strap from, and the most it may be
## above or below them.
const MAX_STEP := 3.0
const MAX_CLIMB := 1.0

var spawner: Spawner
var arms: FirstPersonArms
## The post being strapped up, until its camera is on.
var _post: FlaggedPost


func _ready() -> void:
	spawner.putting_up_by_hand = true
	spawner.put_up_by_hand.connect(strap)
	arms.cue.connect(_on_cue)


## Cal straps the camera to `post`. Returns when done, with the camera up.
func strap(post: FlaggedPost) -> void:
	if not _can_play(post):
		post.put_up(true)
		return
	_post = post
	await arms.play(&"strap_camera", {"stand": post.stand, "mount": post.mount})
	# A clip cut short still sends its cues, but make sure it's up.
	_camera_on()


func _on_cue(cue_name: StringName) -> void:
	if cue_name == &"strap":
		_camera_on()


func _camera_on() -> void:
	var post := _post
	_post = null
	if post and is_instance_valid(post):
		post.put_up()


## True if the arms are free and Cal can step straight to the stand: close
## enough, not much above or below them, nothing solid between their eyes
## and where their eyes will be.
func _can_play(post: FlaggedPost) -> bool:
	if arms == null or arms.is_playing() or arms.player == null or arms.camera == null:
		return false
	if not arms.is_inside_tree() or post.stand == null or not post.stand.is_inside_tree():
		return false
	var player := arms.player
	var from := player.global_position
	var to := post.stand.global_position
	if Vector2(from.x - to.x, from.z - to.z).length() > MAX_STEP or absf(from.y - to.y) > MAX_CLIMB:
		return false
	var query := PhysicsRayQueryParameters3D.create(from + Vector3.UP * player.eye_height, to + Vector3.UP * player.eye_height)
	var skip: Array[RID] = [player.get_rid()]
	for body: Node in post.find_children("*", "CollisionObject3D", true, false):
		skip.append((body as CollisionObject3D).get_rid())
	query.exclude = skip
	return arms.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
