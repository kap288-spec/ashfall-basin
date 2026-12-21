extends GutTest
## Baked animal bodies (art/models/animals/*.glb): every model with a baked
## model builds a BakedAnimalBody that keeps the template's size, every pose
## plays a clip the model has (or plain standing), the gaits follow the
## speed, and models without one keep the procedural body.

const MODELS: Array[String] = [
	"grizzly", "black_bear", "cougar", "wolf_grey", "wolf_black", "wolf_pale", "wolverine",
	"elk_cow", "elk_bull", "moose", "moose_cow", "mule_deer", "mountain_goat", "raven",
	"rattlesnake",
]


func _baked_models() -> Array[String]:
	var out: Array[String] = []
	for model in MODELS:
		if BakedAnimalLibrary.has(model):
			out.append(model)
	return out


func _build(model: String) -> AnimalBody:
	var holder := Node3D.new()
	add_child_autofree(holder)
	var body := AnimalModels.build(model)
	holder.add_child(body)
	for i in 5:
		body.animate(0.05)
	return body


func test_some_models_are_baked() -> void:
	assert_gt(_baked_models().size(), 0, "art/models/animals/ has baked models")


func test_baked_models_build_baked_bodies() -> void:
	for model in _baked_models():
		var body := _build(model)
		assert_true(body is BakedAnimalBody, "%s builds a BakedAnimalBody" % model)
		var baked := body as BakedAnimalBody
		assert_not_null(baked.skeleton, "%s has a skeleton" % model)
		assert_not_null(baked.mesh, "%s has a mesh" % model)
		assert_gt(baked.mesh.mesh.get_surface_count(), 0, "%s mesh has surfaces" % model)
		assert_eq(body.head_height(), float(AnimalModels.params(model)["head_pos"].y),
			"%s keeps the template's head height" % model)
		var shells := baked.skeleton.get_node_or_null(^"FurShells") as MeshInstance3D
		var furred: bool = baked.info.get("plan", "quadruped") == "quadruped"
		assert_eq(shells != null, furred, "%s has fur shells only if it has fur" % model)
		if shells != null:
			assert_eq(shells.get_node_or_null(shells.skeleton), baked.skeleton,
				"%s fur shells follow the skeleton" % model)
			assert_eq(shells.skin, baked.mesh.skin, "%s fur shells use the body's skin" % model)


func test_models_without_a_bake_keep_the_procedural_body() -> void:
	for model in MODELS:
		if BakedAnimalLibrary.has(model):
			continue
		var body := _build(model)
		assert_false(body is BakedAnimalBody, "%s keeps the procedural body" % model)


func test_every_pose_maps_to_clips_the_model_has() -> void:
	for model in _baked_models():
		var baked := _build(model) as BakedAnimalBody
		var poses: Dictionary = baked.info.get("poses", {})
		for pose in BakedPoseMap.POSES:
			var entry := BakedPoseMap.resolve(poses, pose)
			for key in ["clip", "in", "out"]:
				if entry.has(key):
					assert_true(baked.tree.has_animation(StringName(entry[key])),
						"%s: pose %s plays %s %s" % [model, pose, key, entry[key]])
			baked.pose = pose
			for i in 30:
				baked.animate(0.05)
			if pose != &"stand":
				assert_almost_eq(baked.pose_time, 1.5, 0.001, "%s: pose %s restarts pose_time" % [model, pose])


func test_warning_poses_have_their_own_clips() -> void:
	var wanted := {
		"grizzly": [&"huff", &"rear", &"charge"], "black_bear": [&"huff", &"rear", &"scratch"],
		"cougar": [&"crouch", &"hiss", &"pounce"], "wolf_grey": [&"howl", &"alert"],
		"rattlesnake": [&"rattle", &"alert", &"strike"], "elk_bull": [&"bugle", &"lowered"],
		"mountain_goat": [&"stomp", &"lowered"], "mule_deer": [&"stomp", &"alert"],
	}
	for model: String in wanted:
		if not BakedAnimalLibrary.has(model):
			continue
		var poses: Dictionary = BakedAnimalLibrary.info(model).get("poses", {})
		for pose: StringName in wanted[model]:
			assert_true(poses.has(String(pose)), "%s has its own %s" % [model, pose])


func test_gait_follows_speed() -> void:
	for model in _baked_models():
		var baked := _build(model) as BakedAnimalBody
		if baked.info.get("plan", "quadruped") != "quadruped":
			continue
		baked.speed = 0.0
		for i in 20:
			baked.animate(0.05)
		assert_eq(baked._gait, "idle", "%s stands still at speed 0" % model)
		baked.speed = 9.0
		for i in 40:
			baked.animate(0.05)
		assert_ne(baked._gait, "idle", "%s runs at 9 m/s" % model)
		assert_ne(baked._gait, "walk", "%s does not walk at 9 m/s" % model)


func test_breathing_and_looking_are_set_up() -> void:
	for model in _baked_models():
		var baked := _build(model) as BakedAnimalBody
		assert_gt(baked._live.look_bones.size(), 0, "%s turns its head" % model)
		baked.looking = true
		baked.look_point = baked.global_position + Vector3(5.0, 1.0, -5.0)
		baked.breath_rate = 4.5
		baked.animate(0.05)
		assert_eq(baked._live.breath_rate, 4.5, "%s breathes at the body's rate" % model)
		assert_true(baked._live.looking, "%s looks" % model)
