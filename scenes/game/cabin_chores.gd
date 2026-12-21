class_name CabinChores
extends Node
## Cal's hands at the research cabin's basin and stove (FirstPersonArms):
## splashing water on their face, and feeding a split log into the dead
## stove, which then catches slowly. Where Cal can't get to the spot they'd
## stand at (seen through a wall, say), it's done at once, as before.

## How long a fed fire takes to come up, in seconds.
const CATCH_SECONDS := 2.8
## Farthest Cal steps to the spot they work from.
const MAX_STEP := 2.2

var builder: WorldBuilder
var arms: FirstPersonArms
var _feeding: bool = false


func _ready() -> void:
	builder.feeding_stove_by_hand = true
	builder.stove_feeding_requested.connect(feed_stove)
	arms.cue.connect(_on_cue)


## Cal splashes water on their face at the basin. Returns when done.
func splash_face() -> void:
	var targets := {"stand": _anchor("Anchor_basin_stand"), "water": _anchor("Anchor_basin_water")}
	if not _can_play(targets):
		AudioDirector.play_sfx("sfx/water_splash_01", -8.0)
		return
	await arms.play(&"splash_face", targets)


## Cal takes a log off the stove wood and feeds it to the dead fire, which
## catches as it lands. Returns when done, with the stove lit.
func feed_stove() -> void:
	var cabin: Node3D = builder.buildings.get("research_cabin")
	if cabin == null:
		return
	var door := cabin.get_node_or_null("StoveDoor") as Node3D
	var targets := {
		"stand": _anchor("Anchor_stove_stand"),
		"log": cabin.get_node_or_null("StoveWood"),
		"door": door,
		"handle": door.get_node_or_null("Handle") if door else null,
		"into": _anchor("Anchor_stove_mouth"),
		"land_in": cabin,
	}
	if not _can_play(targets):
		builder.set_cabin_light("cabin_stove", true)
		return
	_feeding = true
	await arms.play(&"toss_wood", targets)
	_feeding = false
	if not builder.cabin_light_on("cabin_stove"):
		builder.set_cabin_light("cabin_stove", true)


func _on_cue(cue_name: StringName) -> void:
	if cue_name != &"landed" or not _feeding:
		return
	if arms.landed:
		# The stove keeps it until the fire burns down (WorldBuilder frees it).
		arms.landed.name = "StoveLog"
	builder.set_cabin_light("cabin_stove", true, false, CATCH_SECONDS)
	var mouth := _anchor("Anchor_stove_mouth")
	var at := mouth.global_position if mouth else arms.global_position
	AudioDirector.play_sfx_at("sfx/body_thud_01", at, -16.0, 3.0)
	AudioDirector.play_sfx_at("sfx/branch_snap_02", at, -18.0, 3.0)


func _anchor(anchor: String) -> Node3D:
	return builder.anchor_of("research_cabin", anchor)


## True if the arms are free, every target is there and Cal can step
## straight to the stand (nothing solid between their eyes and where their
## eyes will be).
func _can_play(targets: Dictionary) -> bool:
	if arms == null or arms.is_playing() or arms.player == null or arms.camera == null:
		return false
	for key: String in targets:
		if targets[key] == null:
			return false
	var stand: Node3D = targets["stand"]
	var player := arms.player
	var eye := player.global_position + Vector3.UP * player.eye_height
	var there := stand.global_position + Vector3.UP * player.eye_height
	if player.global_position.distance_to(stand.global_position) > MAX_STEP:
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, there)
	query.exclude = [player.get_rid()]
	return arms.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
