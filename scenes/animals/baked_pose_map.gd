class_name BakedPoseMap
extends RefCounted
## Turns an AnimalBody pose into what a baked model plays for it. A model's
## sidecar lists the poses it was baked with: a posture clip (with optional
## _in and _out clips), a one-shot clip, or a locomotion style (charge, flee,
## crouch: their own gait loops). Any other pose takes the nearest pose the
## model has, from NEAREST, and in the end plain standing.

## Every pose an AnimalBody knows.
const POSES: Array[StringName] = [
	&"stand", &"charge", &"alert", &"flee", &"crouch", &"lie", &"stomp", &"lowered",
	&"hiss", &"graze", &"fly", &"peck", &"huff", &"bugle", &"swipe", &"strike", &"sniff",
	&"sit", &"scratch", &"rear", &"rattle", &"pounce", &"howl", &"hop", &"ground",
	&"glide", &"feed", &"coiled",
]

## Stand-ins, nearest first, for a pose a model was not baked with.
const NEAREST: Dictionary[StringName, Array] = {
	&"charge": [&"lowered"],
	&"alert": [],
	&"flee": [],
	&"crouch": [&"lowered", &"alert"],
	&"lie": [&"sit", &"coiled"],
	&"stomp": [&"huff", &"lowered", &"alert"],
	&"lowered": [&"huff", &"charge"],
	&"hiss": [&"huff", &"rattle", &"crouch", &"lowered"],
	&"graze": [&"feed", &"peck", &"sniff"],
	&"fly": [&"glide"],
	&"peck": [&"graze", &"feed"],
	&"huff": [&"stomp", &"lowered", &"hiss", &"alert"],
	&"bugle": [&"howl", &"alert"],
	&"swipe": [&"strike", &"pounce", &"charge"],
	&"strike": [&"swipe", &"pounce", &"charge"],
	&"sniff": [&"graze", &"feed", &"alert"],
	&"sit": [&"lie", &"coiled"],
	&"scratch": [&"rear", &"sniff"],
	&"rear": [&"alert"],
	&"rattle": [&"hiss", &"alert"],
	&"pounce": [&"strike", &"swipe", &"charge"],
	&"howl": [&"bugle", &"alert"],
	&"hop": [&"ground"],
	&"ground": [],
	&"glide": [&"fly"],
	&"feed": [&"graze", &"peck", &"sniff"],
	&"coiled": [&"lie"],
}


## What `model_poses` (a sidecar's "poses") plays for `pose`: a Dictionary
## with any of clip, in, out, once, style; empty means plain standing.
static func resolve(model_poses: Dictionary, pose: StringName) -> Dictionary:
	var key := String(pose)
	if model_poses.has(key):
		return model_poses[key]
	for other: StringName in NEAREST.get(pose, []):
		if model_poses.has(String(other)):
			return model_poses[String(other)]
	return {}
