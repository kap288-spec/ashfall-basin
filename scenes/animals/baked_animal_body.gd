class_name BakedAnimalBody
extends AnimalBody
## An animal body from a baked model (BakedAnimalLibrary): a skinned mesh
## with clips recorded from the procedural-animals library's own gaits and
## actions. It keeps the AnimalBody interface, so animals drive it the same
## way:
##
## - `speed` picks the locomotion loop (idle, walk, trot, canter, gallop;
##   `gait_style` &"bound" stots) and plays it time-scaled to the speed, so
##   the feet keep pace with the ground.
## - `pose` maps to a posture clip (entry, held loop, exit), a one-shot clip
##   or a style of the gait loops, by BakedPoseMap; postures hold while the
##   animal stands, the gait takes over while it moves.
## - `look_point` / `looking` turn the neck and head, and `breath_rate`
##   drives the breathing (AnimalLiveModifier).
##
## The model is scaled and lined up to the old procedural model's size, so
## colliders, head height and speeds stay as they were.

## Below this fraction of the walk loop's speed the animal stands.
const STAND_BELOW := 0.3
## How fast a posture blends in and out over the gait, per second.
const POSE_BLEND := 4.0

## Poses whose head carriage is the sign itself (a lowered head, a stretched
## neck): the head may turn toward what it watches, but not tip up or down.
const LEVEL_HEAD: Array[StringName] = [
	&"huff", &"lowered", &"charge", &"crouch", &"hiss", &"graze", &"feed", &"sniff",
	&"howl", &"bugle", &"stomp", &"pounce", &"swipe", &"strike", &"peck",
]

enum Stage { NONE, IN, MAIN, OUT, ONCE }

var model: String = ""
var info: Dictionary = {}
var skeleton: Skeleton3D
var mesh: MeshInstance3D
var tree: AnimationTree
## Uniform scale fitting the baked model to the template's size.
var fit: float = 1.0

var _gaits: Array[Dictionary] = []
var _clip_len: Dictionary = {}
var _live: AnimalLiveModifier
var _applied: StringName = &""
var _entry: Dictionary = {}
var _pending: Dictionary = {}
var _stage: Stage = Stage.NONE
var _stage_time: float = 0.0
var _pose_w: float = 0.0
var _gait: String = ""
var _style: String = ""


## A body for `model`, sized to the procedural template's `template_params`.
static func create(p_model: String, template_params: Dictionary) -> BakedAnimalBody:
	var b := BakedAnimalBody.new()
	b.name = "Body"
	b.model = p_model
	b.params = template_params
	b.info = BakedAnimalLibrary.info(p_model)
	b._build()
	return b


func _build() -> void:
	var root := BakedAnimalLibrary.scene(model).instantiate() as Node3D
	root.name = "Model"
	add_child(root)
	skeleton = root.find_child("Skeleton3D", true, false) as Skeleton3D
	mesh = root.find_child("Body", true, false) as MeshInstance3D
	var mats := BakedAnimalLibrary.materials(model)
	for i in mini(mesh.mesh.get_surface_count(), mats.size()):
		mesh.set_surface_override_material(i, mats[i])
	var view_range: float = params.get("view_range", 450.0)
	mesh.visibility_range_end = view_range
	mesh.visibility_range_end_margin = 10.0
	mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	if info.get("plan", "quadruped") == "quadruped":
		_add_shells()
	_fit(root)
	_build_tree(root)
	_build_modifiers()
	for c: Dictionary in info.get("clips", []):
		_clip_len[String(c["name"])] = float(c.get("length", 1.0))
		if c.has("gait"):
			_gaits.append(c)
	_rng.randomize()
	_time = _rng.randf() * 10.0


## The fur layers: a shadowless copy of the coat on the same skeleton, drawn
## near the camera in the realistic style. Only furred bodies get them (not
## the raven's feathers or the snake's scales).
func _add_shells() -> void:
	var shells := MeshInstance3D.new()
	shells.name = "FurShells"
	shells.mesh = BakedAnimalLibrary.shell_mesh(model, mesh.mesh as ArrayMesh)
	shells.skin = mesh.skin
	shells.skeleton = ^".."
	shells.material_override = BakedAnimalLibrary.shell_material(model)
	shells.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shells.visibility_range_end = BakedAnimalLibrary.SHELL_RANGE
	shells.visible = BakedAnimalLibrary.realistic()
	shells.add_to_group(BakedAnimalLibrary.SHELL_GROUP)
	skeleton.add_child(shells)


## Scales the model to the template's length and height (their geometric
## mean) and centres its body where the template's was.
func _fit(root: Node3D) -> void:
	var size: Dictionary = info.get("size", {})
	root.position = Vector3(0.0, 0.0, -float(info.get("center_z", 0.0)))
	if not size.get("fit", true):
		return
	var bl := float(size.get("length", 1.0))
	var bh := float(size.get("height", 1.0))
	var tl := float(params.get("length", bl))
	var th := float(params.get("height", bh))
	fit = clampf(sqrt((tl / maxf(bl, 0.01)) * (th / maxf(bh, 0.01))), 0.6, 1.6)
	root.scale = Vector3.ONE * fit
	root.position = Vector3(0.0, 0.0, -float(info.get("center_z", 0.0)) * fit)


func _build_tree(root: Node3D) -> void:
	var player := root.find_child("AnimationPlayer", true, false) as AnimationPlayer
	tree = AnimationTree.new()
	tree.name = "AnimationTree"
	root.add_child(tree)
	tree.root_node = tree.get_path_to(root)
	tree.add_animation_library(&"", player.get_animation_library(&""))
	root.remove_child(player)
	player.free()
	tree.tree_root = BakedAnimalTree.blend_tree(model, info.get("clips", []))
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true
	tree.set(BakedAnimalTree.GAIT, "idle")
	tree.set(BakedAnimalTree.MIX, 0.0)


func _build_modifiers() -> void:
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	var bones: Dictionary = info.get("bones", {})
	_live = AnimalLiveModifier.new()
	_live.name = "Live"
	var chain: Array = bones.get("neck", []).duplicate()
	chain.append(bones.get("head", "head"))
	var shares := [0.35, 0.35, 0.3] if chain.size() == 3 else []
	for i in chain.size():
		var idx := skeleton.find_bone(String(chain[i]))
		if idx >= 0:
			_live.look_bones.append(idx)
			_live.look_shares.append(shares[i] if shares.size() == chain.size() else 1.0 / chain.size())
	var depth := [0.6, 1.0]
	var breath: Array = bones.get("breath", [])
	for i in breath.size():
		var idx := skeleton.find_bone(String(breath[i]))
		if idx >= 0:
			_live.breath_bones.append(idx)
			_live.breath_depths.append(depth[mini(i, depth.size() - 1)])
	skeleton.add_child(_live)


func animate(delta: float) -> void:
	_time += delta
	pose_time += delta
	_speed = lerpf(_speed, speed, 1.0 - exp(-8.0 * delta))
	if pose != _applied:
		_change_pose(pose)
	_advance_stage(delta)
	_update_gait()
	var standing := _speed < _walk_speed() * fit * STAND_BELOW
	var want := 1.0 if _stage == Stage.ONCE or (_stage != Stage.NONE and standing) else 0.0
	_pose_w = move_toward(_pose_w, want, POSE_BLEND * delta)
	tree.set(BakedAnimalTree.MIX, _pose_w)
	_live.looking = looking
	_live.target = look_point
	_live.pitch_scale = 0.0 if LEVEL_HEAD.has(pose) else 1.0
	_live.breath_rate = breath_rate
	if is_inside_tree():
		tree.advance(delta)
		skeleton.advance(delta)


func _change_pose(next: StringName) -> void:
	_applied = next
	var entry := BakedPoseMap.resolve(info.get("poses", {}), next)
	_style = String(entry.get("style", ""))
	if not entry.has("clip"):
		entry = {}
	if entry.get("clip", "") == _entry.get("clip", "") and _stage != Stage.NONE and _stage != Stage.OUT:
		return
	if (_stage == Stage.IN or _stage == Stage.MAIN) and _entry.has("out") and _pose_w > 0.5:
		_pending = entry
		_play_pose(String(_entry["out"]), Stage.OUT)
		return
	_start(entry)


func _start(entry: Dictionary) -> void:
	_entry = entry
	_pending = {}
	if entry.is_empty():
		_stage = Stage.NONE
		return
	if entry.get("once", false):
		_play_pose(String(entry["clip"]), Stage.ONCE)
	elif entry.has("in") and _pose_w < 0.5:
		_play_pose(String(entry["in"]), Stage.IN)
	else:
		_play_pose(String(entry["clip"]), Stage.MAIN)


func _play_pose(clip: String, stage: Stage) -> void:
	_stage = stage
	_stage_time = 0.0
	tree.set(BakedAnimalTree.POSE, clip)


func _advance_stage(delta: float) -> void:
	_stage_time += delta
	match _stage:
		Stage.IN:
			if _stage_time >= _clip_len.get(_entry.get("in", ""), 0.0):
				_play_pose(String(_entry["clip"]), Stage.MAIN)
		Stage.OUT:
			if _stage_time >= _clip_len.get(_entry.get("out", ""), 0.0):
				var next := _pending
				_entry = {}
				_stage = Stage.NONE
				_pose_w = 0.0 if next.is_empty() else _pose_w
				if not next.is_empty():
					_start(next)


## Picks the locomotion loop nearest the speed (in the pose's style when it
## has one) and its time scale.
func _update_gait() -> void:
	var v := _speed / fit
	var best: Dictionary = {}
	var best_err := INF
	var idle := v < _walk_speed() * STAND_BELOW
	for c: Dictionary in _gaits:
		var gait := String(c.get("gait", ""))
		var style := String(c.get("style", ""))
		if style != "" and style != _style:
			continue
		if style == "" and _style != "" and _has_clip(_style + "_" + gait):
			continue
		if gait == "bound" and gait_style != &"bound":
			continue
		if idle != (gait == "idle"):
			continue
		var clip_v := float(c.get("speed", 0.0))
		var err := 0.0 if idle else absf(log(maxf(v, 0.01) / maxf(clip_v, 0.01)))
		if gait == "bound":
			err -= 0.3
		if String(c["name"]) == _gait:
			err -= 0.12
		if err < best_err:
			best_err = err
			best = c
	if best.is_empty():
		return
	var clip := String(best["name"])
	if clip != _gait:
		_gait = clip
		tree.set(BakedAnimalTree.GAIT, clip)
	var rate := 1.0 if idle else clampf(v / maxf(float(best.get("speed", 1.0)), 0.01), 0.45, 1.9)
	tree.set(BakedAnimalTree.GAIT_SPEED, rate)


func _has_clip(clip: String) -> bool:
	return _clip_len.has(clip)


func _walk_speed() -> float:
	for c: Dictionary in _gaits:
		if c.get("gait", "") == "walk" and c.get("style", "") == "":
			return float(c.get("speed", 1.0))
	return 1.0
