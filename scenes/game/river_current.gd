class_name RiverCurrent
extends Node
## Pushes Cal downstream while they wade the river, harder where it is deep
## and where the river drops steeply.
## Reads the river's centre line (the basin's World/River path, whose points
## sit at the water level); hands the result to the player each physics frame.

## Half the width of the water surface, in metres.
const HALF_WIDTH := 4.2
## Water at least this deep (metres) pushes with full strength.
const FULL_DEPTH := 0.7
## The push in calm stretches and the most it reaches on steep ones (m/s).
const CALM_SPEED := 0.8
const RAPID_SPEED := 1.6
## A drop of this many metres per metre of river counts as fully steep.
const STEEP_DROP := 0.06

var river: Path3D
var player: Player


func _physics_process(_delta: float) -> void:
	if river == null or player == null:
		return
	var push := Vector3.ZERO
	var wading := 0.0
	var curve := river.curve
	var local := river.to_local(player.global_position)
	var offset := curve.get_closest_offset(local)
	var centre := curve.sample_baked(offset)
	var across := Vector2(local.x - centre.x, local.z - centre.z).length()
	var depth := centre.y - local.y
	if across < HALF_WIDTH and depth > 0.05:
		var ahead := curve.sample_baked(minf(offset + 4.0, curve.get_baked_length()))
		var downstream := Vector3(ahead.x - centre.x, 0.0, ahead.z - centre.z)
		if downstream.length() > 0.01:
			wading = clampf(depth / FULL_DEPTH, 0.0, 1.0)
			var drop := maxf(centre.y - ahead.y, 0.0) / maxf(downstream.length(), 0.01)
			var speed := lerpf(CALM_SPEED, RAPID_SPEED, clampf(drop / STEEP_DROP, 0.0, 1.0))
			# Strongest mid-stream, easing off toward the banks.
			var middle := 1.0 - smoothstep(HALF_WIDTH * 0.5, HALF_WIDTH, across)
			push = river.global_basis * downstream.normalized() * speed * wading * lerpf(0.35, 1.0, middle)
	player.current_push = push
	player.wading = wading
