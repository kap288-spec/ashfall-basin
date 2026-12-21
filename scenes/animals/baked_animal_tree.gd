class_name BakedAnimalTree
extends RefCounted
## The animation blend tree of a baked model, built once per model from its
## clip list and shared by all its animals (each AnimationTree keeps its own
## parameters):
##
##   gait (Transition of the locomotion loops) -> gait_speed (TimeScale) -+
##   pose (Transition of the posture and one-shot clips) -----------------+-> mix (Blend2)
##
## BakedAnimalBody picks the gait and its time scale from the speed, and the
## pose clip and the mix amount from the pose.

const GAIT := &"parameters/gait/transition_request"
const GAIT_SPEED := &"parameters/gait_speed/scale"
const POSE := &"parameters/pose/transition_request"
const MIX := &"parameters/mix/blend_amount"

static var _trees: Dictionary = {}


## The shared blend tree of `model`, from the sidecar's clips.
static func blend_tree(model: String, clips: Array) -> AnimationNodeBlendTree:
	if _trees.has(model):
		return _trees[model]
	var root := AnimationNodeBlendTree.new()
	var gait := AnimationNodeTransition.new()
	gait.xfade_time = 0.3
	var pose := AnimationNodeTransition.new()
	pose.xfade_time = 0.2
	root.add_node(&"gait", gait, Vector2(200, 0))
	root.add_node(&"pose", pose, Vector2(200, 200))
	var gait_inputs := 0
	var pose_inputs := 0
	for c: Dictionary in clips:
		var clip := String(c["name"])
		var anim := AnimationNodeAnimation.new()
		anim.animation = StringName(clip)
		if c.has("gait"):
			root.add_node(StringName("g_" + clip), anim, Vector2(0, gait_inputs * 60))
			gait.add_input(clip)
			root.connect_node(&"gait", gait_inputs, StringName("g_" + clip))
			gait_inputs += 1
		else:
			root.add_node(StringName("p_" + clip), anim, Vector2(0, 400 + pose_inputs * 60))
			pose.add_input(clip)
			pose.set_input_reset(pose_inputs, true)
			root.connect_node(&"pose", pose_inputs, StringName("p_" + clip))
			pose_inputs += 1
	if pose_inputs == 0:
		# (a model with gaits only: the pose side holds still)
		var still := AnimationNodeAnimation.new()
		still.animation = StringName(clips[0]["name"])
		root.add_node(&"p_none", still)
		pose.add_input("none")
		root.connect_node(&"pose", 0, &"p_none")
	root.add_node(&"gait_speed", AnimationNodeTimeScale.new(), Vector2(400, 0))
	root.connect_node(&"gait_speed", 0, &"gait")
	root.add_node(&"mix", AnimationNodeBlend2.new(), Vector2(600, 100))
	root.connect_node(&"mix", 0, &"gait_speed")
	root.connect_node(&"mix", 1, &"pose")
	root.connect_node(&"output", 0, &"mix")
	_trees[model] = root
	return root
