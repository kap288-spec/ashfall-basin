class_name FlickerLight
extends OmniLight3D
## A light that flickers like a flame (campfires, lanterns, stoves). It can
## also make flame meshes dance with it: list them in `flames`.

## Energy around which the light flickers.
@export var base_energy := 1.5
## How far the energy dips and rises, as a fraction of base_energy.
@export var amount := 0.25
## Flicker speed; higher is more nervous.
@export var speed := 1.0
## Flame meshes to stretch and sway with the flicker.
@export var flames: Array[Node3D] = []
## How far the fire has caught, 0 to 1: scales the light and the flames, so a
## fire can grow from a lick of flame instead of popping on.
@export var strength := 1.0

var _time := 0.0
var _phase := 0.0
var _flame_scales: Array[Vector3] = []


func _ready() -> void:
	_phase = randf() * 100.0
	for flame in flames:
		_flame_scales.append(flame.scale)


func _process(delta: float) -> void:
	_time += delta * speed
	var t := _time + _phase
	var wobble := sin(t * 7.3) * 0.5 + sin(t * 13.1 + 1.3) * 0.3 + sin(t * 23.7 + 2.1) * 0.2
	var grown := clampf(strength, 0.02, 1.0)
	light_energy = base_energy * grown * (1.0 + amount * wobble)
	var girth := lerpf(0.45, 1.0, grown)
	for i in flames.size():
		var flame := flames[i]
		var k := float(i) * 1.7
		var stretch := 1.0 + 0.18 * sin(t * 9.0 + k) + 0.08 * sin(t * 17.0 + k * 2.0)
		var base := _flame_scales[i]
		flame.scale = Vector3(base.x * girth * (1.0 - 0.06 * sin(t * 11.0 + k)), base.y * stretch * grown, base.z * girth)
		flame.rotation.z = 0.08 * sin(t * 5.0 + k)
		flame.rotation.x = 0.06 * sin(t * 6.3 + k * 1.3)
