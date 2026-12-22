class_name ArmClips
extends RefCounted
## The poses of Cal's first-person arms (FirstPersonArms), as timed keys.
##
## A clip: "length" in seconds, "keys" and "cues". Each key has a time "t"
## and any of:
## - "cam": [position, turn (pitch, yaw, roll in degrees)] of the eyes in the
##   frame of the "stand" target (-Z toward what Cal works at, +X their
##   right), "blend": 0 = the camera where the player has it, 1 = as keyed;
## - "r", "l" or "both": a hand. "in" names its frame ("cam", the default,
##   or a target), "at" is the wrist there and "aim" [fingers, palm] the way
##   the fingers point and the palm faces. "grip" is (curl 0 open to 1 fist,
##   spread -1 together to 1 splayed, thumb 0 out to 1 tucked). The left
##   hand's "cam" keys are mirrored (+X is outward), its keys against a
##   target are not; a "both" key is mirrored for the left hand either way;
## - "door": degrees the "door" target turns from its rest;
## - "hold": true to ease to a stop on this key (the first and last always do).
## Cues are [time, name, sound, volume dB, pitch]; FirstPersonArms acts on
## "dip", "scoop", "splash", "drip" (water), "grab" (takes "log" into the
## right hand) and "release" (lobs it onto "into"), and emits every cue
## (Hands makes the howl's noise at "howl").

const DOWN := Vector3(0.23, -0.56, 0.02)
const PALM_DOWN := Vector3(0, -1, 0)

## At the basin: bend over, scoop water in both hands, splash it on the face,
## then straighten up with the water running off.
## Targets: "stand" (Anchor_basin_stand), "water" (Anchor_basin_water).
const SPLASH_FACE := {
	"length": 3.3,
	"keys": [
		{"t": 0.0, "blend": 0.0, "cam": [Vector3(0, 1.62, 0), Vector3(-42, 0, 0)],
			"both": {"at": DOWN, "aim": [Vector3(0, 0.3, -1), PALM_DOWN], "grip": Vector3(0.25, 0, 0.3)}},
		{"t": 0.55, "blend": 1.0, "cam": [Vector3(0, 1.5, -0.14), Vector3(-52, 0, 0)],
			"both": {"in": "water", "at": Vector3(0.075, 0.16, 0.2), "aim": [Vector3(-0.15, -0.6, -1), PALM_DOWN], "grip": Vector3(0.2, -0.2, 0.2)}},
		{"t": 0.95, "hold": true, "cam": [Vector3(0, 1.34, -0.3), Vector3(-58, 0, 0)],
			"both": {"in": "water", "at": Vector3(0.05, 0.02, 0.1), "aim": [Vector3(-0.1, -0.35, -1), Vector3(-0.35, 1, 0)], "grip": Vector3(0.22, -0.9, 0.15)}},
		{"t": 1.2, "both": {"in": "water", "at": Vector3(0.045, 0.035, 0.05), "aim": [Vector3(-0.1, 0.15, -1), Vector3(-0.3, 1, 0)], "grip": Vector3(0.32, -1, 0.2)}},
		{"t": 1.3, "cam": [Vector3(0, 1.4, -0.26), Vector3(-54, 0, 0)]},
		{"t": 1.5, "both": {"in": "water", "at": Vector3(0.045, 0.24, 0.16), "aim": [Vector3(-0.1, 0.35, -1), Vector3(-0.3, 1, 0)], "grip": Vector3(0.32, -1, 0.2)}},
		{"t": 1.66, "both": {"at": Vector3(0.05, -0.1, -0.2), "aim": [Vector3(-0.05, 1, -0.6), Vector3(-0.25, 0.3, 1)], "grip": Vector3(0.25, -0.8, 0.25)}},
		{"t": 1.8, "hold": true, "cam": [Vector3(0, 1.33, -0.28), Vector3(-48, 0, 0)],
			"both": {"at": Vector3(0.045, -0.06, -0.13), "aim": [Vector3(-0.05, 1, -0.3), Vector3(-0.25, 0, 1)], "grip": Vector3(0.18, -0.6, 0.3)}},
		{"t": 2.05, "both": {"at": Vector3(0.08, -0.15, -0.2), "aim": [Vector3(-0.25, 1, -0.3), Vector3(-0.3, 0.2, 1)], "grip": Vector3(0.2, -0.1, 0.5)}},
		{"t": 2.1, "cam": [Vector3(0, 1.36, -0.26), Vector3(-42, 0, 1.5)]},
		{"t": 2.4, "both": {"at": Vector3(0.17, -0.33, -0.3), "aim": [Vector3(-0.2, -0.3, -1), Vector3(-0.7, -0.4, 0.2)], "grip": Vector3(0.25, 0.2, 0.4)}},
		{"t": 2.6, "blend": 1.0, "cam": [Vector3(0, 1.54, -0.1), Vector3(-14, 0, -2)]},
		{"t": 2.9, "both": {"at": DOWN, "aim": [Vector3(0, -0.5, -1), Vector3(-1, 0, 0)], "grip": Vector3(0.25, 0.1, 0.3)}},
		{"t": 3.3, "blend": 0.0, "cam": [Vector3(0, 1.62, 0), Vector3(-8, 0, 0)]},
	],
	"cues": [
		[0.9, "dip", "sfx/water_splash_01", -24.0, 1.5],
		[1.18, "scoop", "sfx/water_splash_01", -28.0, 1.25],
		[1.8, "splash", "sfx/water_splash_01", -8.0, 1.0],
		[2.3, "drip", "sfx/water_splash_01", -26.0, 1.7],
	],
}

## At the stove: crouch, take the split log off the stove wood, open the
## door with the left hand, lob the log in with the right, push the door to
## and stand up. Targets: "stand" (Anchor_stove_stand), "log" (the loose
## log), "door" (StoveDoor) and "handle" (its Handle), "into"
## (Anchor_stove_mouth) and "land_in" (the cabin, which keeps the log).
const TOSS_WOOD := {
	"length": 3.9,
	"keys": [
		{"t": 0.0, "blend": 0.0, "cam": [Vector3(0, 1.62, 0), Vector3(-25, 0, 0)], "door": 0.0,
			"both": {"at": DOWN, "aim": [Vector3(0, 0.3, -1), PALM_DOWN], "grip": Vector3(0.25, 0, 0.3)}},
		{"t": 0.5, "blend": 1.0, "cam": [Vector3(0.2, 1.1, -0.38), Vector3(-38, -26, 0)]},
		{"t": 0.62, "r": {"in": "log", "at": Vector3(-0.09, 0.25, -0.1), "aim": [Vector3(0.6, -0.6, 0.5), Vector3(0.3, -1, 0)], "grip": Vector3(0.1, 0.4, 0.1)}},
		{"t": 0.95, "hold": true, "cam": [Vector3(0.26, 1.0, -0.5), Vector3(-42, -28, 0)],
			"r": {"in": "log", "at": Vector3(-0.055, 0.15, -0.07), "aim": [Vector3(0.6, -0.6, 0.5), Vector3(0.3, -1, 0)], "grip": Vector3(0.74, -0.35, 0.8)}},
		{"t": 1.35, "cam": [Vector3(0.02, 0.98, -0.22), Vector3(-40, 5, 0)],
			"r": {"in": "stand", "at": Vector3(0.15, 0.72, -0.4), "aim": [Vector3(-0.5, -0.2, -1), PALM_DOWN], "grip": Vector3(0.74, -0.35, 0.8)}},
		{"t": 1.5, "l": {"at": DOWN, "aim": [Vector3(0, 0.3, -1), PALM_DOWN], "grip": Vector3(0.25, 0, 0.3)}},
		{"t": 1.6, "l": {"in": "handle", "at": Vector3(0.0, 0.1, -0.14), "aim": [Vector3(0, -0.3, 1), Vector3(0, -1, 0.2)], "grip": Vector3(0.2, 0.1, 0.3)}},
		{"t": 1.75, "hold": true, "cam": [Vector3(-0.22, 0.93, -0.08), Vector3(-44, 28, 0)], "door": 0.0,
			"l": {"in": "handle", "at": Vector3(0.0, 0.06, -0.05), "aim": [Vector3(0, -0.3, 1), Vector3(0, -1, 0.2)], "grip": Vector3(0.68, -0.4, 0.5)}},
		{"t": 1.9, "r": {"in": "stand", "at": Vector3(0.05, 0.62, -0.28), "aim": [Vector3(-0.5, 0.1, -1), Vector3(0.1, -1, 0)], "grip": Vector3(0.74, -0.35, 0.8)}},
		{"t": 2.0, "door": -34.0, "l": {"in": "handle", "at": Vector3(0.0, 0.06, -0.05), "aim": [Vector3(0, -0.3, 1), Vector3(0, -1, 0.2)], "grip": Vector3(0.68, -0.4, 0.5)}},
		{"t": 2.12, "l": {"in": "handle", "at": Vector3(0.02, 0.1, -0.13), "aim": [Vector3(0, -0.3, 1), Vector3(0, -1, 0.2)], "grip": Vector3(0.15, 0.3, 0.2)}},
		{"t": 2.25, "door": -78.0, "r": {"in": "stand", "at": Vector3(0.08, 0.68, -0.22), "aim": [Vector3(-0.6, 0.3, -1), Vector3(0, -1, 0.3)], "grip": Vector3(0.74, -0.35, 0.8)}},
		{"t": 2.45, "door": -70.0, "l": {"in": "stand", "at": Vector3(-0.4, 0.5, 0.0), "aim": [Vector3(0.3, -0.2, -1), PALM_DOWN], "grip": Vector3(0.3, 0, 0.3)}},
		{"t": 2.5, "cam": [Vector3(-0.25, 0.92, -0.1), Vector3(-46, 31, 0)],
			"r": {"in": "stand", "at": Vector3(-0.28, 0.55, -0.33), "aim": [Vector3(-0.7, -0.2, -1), PALM_DOWN], "grip": Vector3(0.3, 0.2, 0.4)}},
		{"t": 2.75, "r": {"in": "stand", "at": Vector3(-0.18, 0.5, -0.18), "aim": [Vector3(-0.5, -0.3, -1), PALM_DOWN], "grip": Vector3(0.2, 0.3, 0.2)}},
		{"t": 2.85, "door": -70.0, "l": {"in": "handle", "at": Vector3(0.03, -0.03, 0.11), "aim": [Vector3(0, 1, 0), Vector3(0, 0, -1)], "grip": Vector3(0.18, -0.6, 0.35)}},
		{"t": 3.2, "cam": [Vector3(-0.2, 0.98, -0.06), Vector3(-40, 30, 0)]},
		{"t": 3.25, "hold": true, "door": 0.0, "l": {"in": "handle", "at": Vector3(0.03, -0.03, 0.11), "aim": [Vector3(0, 1, 0), Vector3(0, 0, -1)], "grip": Vector3(0.18, -0.6, 0.35)}},
		{"t": 3.4, "r": {"at": DOWN, "aim": [Vector3(0, -0.5, -1), Vector3(-1, 0, 0)], "grip": Vector3(0.25, 0.1, 0.3)}},
		{"t": 3.55, "blend": 1.0, "cam": [Vector3(-0.1, 1.35, 0.0), Vector3(-20, 15, 0)]},
		{"t": 3.6, "l": {"at": DOWN, "aim": [Vector3(0, -0.5, -1), Vector3(-1, 0, 0)], "grip": Vector3(0.25, 0.1, 0.3)}},
		{"t": 3.9, "blend": 0.0, "cam": [Vector3(0, 1.62, 0), Vector3(-10, 0, 0)], "door": 0.0},
	],
	"cues": [
		[0.9, "reach", "sfx/cloth_rustle_01", -20.0, 1.1],
		[1.0, "grab", "sfx/body_thud_01", -24.0, 1.8],
		[1.72, "door", "sfx/metal_clink_01", -12.0, 1.1],
		[1.85, "creak", "sfx/door_creak_01", -26.0, 1.7],
		[2.48, "release", "sfx/cloth_rustle_01", -24.0, 1.3],
		[3.22, "shut", "sfx/metal_clink_01", -14.0, 1.25],
	],
}


## At a flagged stake (FlaggedPost): lean in, hold the trail camera up
## against the stake at chest height, run the strap round behind the stake,
## cinch it from the front and press the camera on, then step back.
## Targets: "stand" (the post's Stand, facing the stake) and "mount" (its
## Mount: the stake's axis at the camera's height, -Z into the stake, +X
## Cal's right; the camera is at +Z 0.08). The camera goes up at "strap".
const STRAP_CAMERA := {
	"length": 2.7,
	"keys": [
		{"t": 0.0, "blend": 0.0, "cam": [Vector3(0, 1.62, 0), Vector3(-22, 0, 0)],
			"both": {"at": DOWN, "aim": [Vector3(0, 0.3, -1), PALM_DOWN], "grip": Vector3(0.25, 0, 0.3)}},
		{"t": 0.25, "both": {"at": Vector3(0.14, -0.32, -0.3), "aim": [Vector3(-0.3, 0.3, -1), Vector3(-1, 0, 0)],
			"grip": Vector3(0.35, -0.2, 0.3)}},
		{"t": 0.45, "blend": 1.0, "cam": [Vector3(0, 1.55, -0.14), Vector3(-36, 0, 0)]},
		{"t": 0.5, "hold": true, "both": {"in": "mount", "at": Vector3(0.085, -0.01, 0.12),
			"aim": [Vector3(-0.35, 0, -1), Vector3(-1, 0, 0)], "grip": Vector3(0.3, -0.4, 0.25)}},
		{"t": 0.75, "l": {"in": "mount", "at": Vector3(-0.085, -0.01, 0.12), "aim": [Vector3(0.35, 0, -1), Vector3(1, 0, 0)],
			"grip": Vector3(0.3, -0.4, 0.25)}},
		{"t": 0.85, "r": {"in": "mount", "at": Vector3(0.075, 0.0, -0.02), "aim": [Vector3(-0.6, 0, -1), Vector3(-1, 0, 0.3)],
			"grip": Vector3(0.45, -0.3, 0.4)}},
		{"t": 1.1, "hold": true, "r": {"in": "mount", "at": Vector3(0.02, 0.0, -0.06), "aim": [Vector3(-1, 0, -0.1), Vector3(0, 0, 1)],
			"grip": Vector3(0.55, -0.3, 0.5)}},
		{"t": 1.15, "l": {"in": "mount", "at": Vector3(-0.07, 0.0, -0.02), "aim": [Vector3(0.6, 0, -1), Vector3(1, 0, 0.3)],
			"grip": Vector3(0.45, -0.3, 0.4)}},
		{"t": 1.3, "hold": true, "l": {"in": "mount", "at": Vector3(-0.045, 0.0, -0.055), "aim": [Vector3(1, 0, -0.1), Vector3(0, 0, 1)],
			"grip": Vector3(0.65, -0.3, 0.5)}},
		{"t": 1.35, "r": {"in": "mount", "at": Vector3(0.08, -0.01, 0.06), "aim": [Vector3(-0.5, 0, -1), Vector3(-1, 0, 0.2)],
			"grip": Vector3(0.6, -0.3, 0.5)}},
		{"t": 1.6, "hold": true, "both": {"in": "mount", "at": Vector3(0.085, -0.02, 0.09), "aim": [Vector3(-0.6, 0, -1), Vector3(-1, 0, 0.2)],
			"grip": Vector3(0.75, -0.3, 0.6)}},
		{"t": 1.85, "r": {"in": "mount", "at": Vector3(0.035, 0.03, 0.2), "aim": [Vector3(-0.15, -0.1, -1), Vector3(0, -1, 0)],
			"grip": Vector3(0.55, -0.2, 0.8)}},
		{"t": 1.95, "l": {"at": DOWN, "aim": [Vector3(0, -0.5, -1), Vector3(-1, 0, 0)], "grip": Vector3(0.25, 0.1, 0.3)}},
		{"t": 2.0, "hold": true, "r": {"in": "mount", "at": Vector3(0.03, 0.03, 0.175), "aim": [Vector3(-0.15, -0.1, -1), Vector3(0, -1, 0)],
			"grip": Vector3(0.55, -0.2, 0.8)}},
		{"t": 2.1, "blend": 1.0, "cam": [Vector3(0, 1.6, -0.02), Vector3(-24, 0, 0)]},
		{"t": 2.3, "r": {"at": DOWN, "aim": [Vector3(0, -0.5, -1), Vector3(-1, 0, 0)], "grip": Vector3(0.25, 0.1, 0.3)}},
		{"t": 2.7, "blend": 0.0, "cam": [Vector3(0, 1.62, 0), Vector3(-12, 0, 0)]},
	],
	"cues": [
		[0.5, "strap", "sfx/metal_clink_01", -16.0, 1.6],
		[0.95, "wrap", "sfx/cloth_rustle_01", -18.0, 1.2],
		[1.6, "cinch", "sfx/zipper_01", -9.0, 1.4],
		[1.98, "on", "sfx/metal_clink_01", -20.0, 2.2],
	],
}


## Cal's howl (Hands, H): the sound, how loud and at what pitch it plays.
const HOWL_SOUND := "animals/wolf_howl_02"
const HOWL_VOLUME := -10.0
const HOWL_PITCH := 0.82
## When the hands reach the mouth and the howl starts ("howl" cue).
const HOWL_AT := 0.55
## Hands cupped round the mouth: wrists low beside the jaw, palms facing
## each other and tipped up a little, fingers together, pointing forward and
## curved in round the mouth with a gap between the tips for the howl, thumbs
## on top meeting under the nose. Pushed a little forward of a real mouth so
## they show at the bottom of the view, above the hotbar. Then drawn in a
## touch as it swells.
const CUPPED := {"at": Vector3(0.075, -0.155, -0.105), "aim": [Vector3(-0.02, 0.4, -1), Vector3(-1, 0.1, -0.3)],
	"grip": Vector3(0.3, -0.8, 0.6)}
const CUPPED_TIGHT := {"at": Vector3(0.073, -0.152, -0.105), "aim": [Vector3(-0.025, 0.42, -1), Vector3(-1, 0.1, -0.28)],
	"grip": Vector3(0.32, -0.88, 0.62)}


## Howling: both hands come up and cup round the mouth, the head tips back
## toward the sky, and Cal holds it as long as the howl lasts, then lowers
## their hands and looks back where they were. No targets: the view is keyed
## in the frame of the camera as it was ("cam" keys), so it plays anywhere.
## `pitch_deg` is how far above the horizon Cal looks as it starts (below is
## negative), `seconds` how long the howl is (0: the sound's own length).
static func howl(pitch_deg: float = 0.0, seconds: float = 0.0) -> Dictionary:
	if seconds <= 0.0:
		seconds = howl_seconds()
	var tilt := howl_tilt(pitch_deg)
	# The head tips back about the neck: the eyes rise and move back a little.
	var back := Vector3(0.0, 0.02, 0.04) * minf(tilt / 30.0, 1.6)
	var up := Vector3(tilt, 0.0, 0.0)
	# The hands come down as the howl tails off.
	var lower := HOWL_AT + maxf(seconds - 0.2, 0.6)
	var length := lower + 0.85
	var swell := HOWL_AT + (lower - HOWL_AT) * 0.55
	return {
		"length": length,
		"keys": [
			{"t": 0.0, "blend": 0.0, "cam": [Vector3.ZERO, Vector3.ZERO],
				"both": {"at": DOWN, "aim": [Vector3(0, 0.3, -1), PALM_DOWN], "grip": Vector3(0.25, 0, 0.3)}},
			{"t": 0.12, "hold": true, "blend": 1.0},
			{"t": 0.3, "both": {"at": Vector3(0.15, -0.33, -0.08), "aim": [Vector3(-0.1, 0.8, -0.6), Vector3(-0.8, -0.2, 0.2)],
				"grip": Vector3(0.3, -0.3, 0.3)}},
			{"t": 0.35, "hold": true, "cam": [Vector3.ZERO, Vector3.ZERO]},
			{"t": HOWL_AT, "hold": true, "both": CUPPED},
			{"t": HOWL_AT + 0.8, "hold": true, "cam": [back, up]},
			{"t": swell, "both": CUPPED_TIGHT, "cam": [back * 1.1, up + Vector3(3.0, 0.0, 0.8)]},
			{"t": lower, "hold": true, "both": CUPPED_TIGHT, "cam": [back, up + Vector3(2.0, 0.0, 0.3)]},
			{"t": lower + 0.3, "both": {"at": Vector3(0.16, -0.34, -0.06), "aim": [Vector3(0, -0.2, -1), Vector3(-0.7, -0.6, 0)],
				"grip": Vector3(0.25, 0.1, 0.3)}},
			{"t": lower + 0.62, "both": {"at": DOWN, "aim": [Vector3(0, -0.5, -1), Vector3(-1, 0, 0)], "grip": Vector3(0.25, 0.1, 0.3)}},
			{"t": length - 0.12, "hold": true, "blend": 1.0, "cam": [Vector3.ZERO, Vector3.ZERO]},
			{"t": length, "blend": 0.0, "cam": [Vector3.ZERO, Vector3.ZERO]},
		],
		"cues": [
			[HOWL_AT, "howl", HOWL_SOUND, HOWL_VOLUME, HOWL_PITCH],
		],
	}


## How long the howl sounds at its pitch (seconds).
static func howl_seconds() -> float:
	var path := "res://audio/%s.ogg" % HOWL_SOUND
	var stream := load(path) as AudioStream if ResourceLoader.exists(path) else null
	return stream.get_length() / HOWL_PITCH if stream else 4.6


## How far the head tips back to howl from a view `pitch_deg` above the
## horizon: about 30°, more from a look at the ground so the howl still goes
## up at the sky, never past 80° up.
static func howl_tilt(pitch_deg: float) -> float:
	var tilt := clampf(maxf(28.0, 18.0 - pitch_deg), 0.0, 55.0)
	return clampf(minf(tilt, 80.0 - pitch_deg), 0.0, 55.0)


## A clip by name ({} if there is none).
static func get_clip(clip_name: StringName) -> Dictionary:
	match clip_name:
		&"splash_face":
			return SPLASH_FACE
		&"toss_wood":
			return TOSS_WOOD
		&"strap_camera":
			return STRAP_CAMERA
		&"howl":
			return howl()
	return {}
