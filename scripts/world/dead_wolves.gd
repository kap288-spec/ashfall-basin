class_name DeadWolves
extends RefCounted
## Dead wolves made from the baked wolf models (BakedAnimalLibrary, the same
## models and coats as the live pack): each one a still skinned mesh, its
## skeleton posed limp (legs splayed, neck and tail laid out, jaw slack,
## ears flat) and rolled onto its left side. Nothing animates them.

## Day 9's heap in the ravine: [model, position, yaw, roll tilt, size,
## posing seed]. The fourth lies thrown across the first two.
const HEAP: Array = [
	["wolf_grey", Vector3(-0.25, 0.0, 0.6), 8.0, 0.0, 1.0, 1],
	["wolf_pale", Vector3(0.2, 0.0, -0.3), 172.0, 0.0, 0.97, 2],
	["wolf_black", Vector3(-0.45, 0.0, -1.1), -14.0, 0.0, 1.02, 3],
	["wolf_grey", Vector3(0.05, 0.24, 0.1), 96.0, 10.0, 0.95, 4],
	["wolf_grey", Vector3(1.05, 0.0, 1.0), 58.0, 0.0, 0.9, 5],
]
## Which of HEAP has the yellow ear tag (AF-5).
const TAGGED := 3
## Where the coat stops being drawn.
const VIEW_RANGE := 160.0
## The coat's brightness against a live wolf's: matted, dirty and blooded,
## and lying flank-up to the sun, a dead coat would otherwise read pale.
const COAT_TONE := 0.6

## The darker fur layers per model, made once (first of the chain).
static var _shells: Dictionary = {}
const TAG := Color("e0b422")


## True when the baked wolves are there to use.
static func available() -> bool:
	return BakedAnimalLibrary.has("wolf_grey")


## Adds HEAP's wolves to `parent`.
static func add_heap(parent: Node3D) -> void:
	for i in HEAP.size():
		var d: Array = HEAP[i]
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(d[2]))) * Basis(Vector3.RIGHT, deg_to_rad(float(d[3]))), d[1])
		t = t.scaled_local(Vector3.ONE * float(d[4]))
		var wolf := dead_wolf(String(d[0]), int(d[5]), i == TAGGED)
		wolf.name = "DeadWolf%d" % (i + 1)
		wolf.transform = t
		parent.add_child(wolf)


## One dead wolf of baked `model`, lying on its left side along its holder's
## Z (head toward -Z, back toward -X, legs toward +X), on the ground at the
## holder's origin. `seed_value` varies the limbs; `tagged` puts a yellow
## tag in its upper ear.
static func dead_wolf(model: String, seed_value: int, tagged: bool = false) -> Node3D:
	var holder := Node3D.new()
	holder.name = "DeadWolf"
	var body := BakedAnimalLibrary.scene(model).instantiate() as Node3D
	body.name = "Model"
	holder.add_child(body)
	var player := body.find_child("AnimationPlayer", true, false)
	if player:
		player.get_parent().remove_child(player)
		player.free()
	var skel := body.find_child("Skeleton3D", true, false) as Skeleton3D
	var mesh := body.find_child("Body", true, false) as MeshInstance3D
	var mats := BakedAnimalLibrary.variant_materials(model, "dead", _darken)
	for i in mini(mesh.mesh.get_surface_count(), mats.size()):
		mesh.set_surface_override_material(i, mats[i])
	mesh.visibility_range_end = VIEW_RANGE
	mesh.visibility_range_end_margin = 10.0
	mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	_add_shells(model, skel, mesh)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	skel.reset_bone_poses()
	_lay_limp(skel, rng)
	if tagged:
		_tag_ear(skel, "earR")
	# On its left side: the skeleton's -X is down. The torso (about 0.67 m
	# up when standing, 0.27 m across) comes to rest on its flank.
	var size: Dictionary = BakedAnimalLibrary.info(model).get("size", {})
	var half_width := float(size.get("width", 0.27)) * 0.5
	body.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.67, half_width - 0.01, 0.0))
	return holder


## The realistic style's fur layers, as on a live animal (BakedAnimalBody).
static func _add_shells(model: String, skel: Skeleton3D, mesh: MeshInstance3D) -> void:
	var shells := MeshInstance3D.new()
	shells.name = "FurShells"
	shells.mesh = BakedAnimalLibrary.shell_mesh(model, mesh.mesh as ArrayMesh)
	shells.skin = mesh.skin
	shells.skeleton = ^".."
	shells.material_override = _dead_shells(model)
	shells.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shells.visibility_range_end = BakedAnimalLibrary.SHELL_RANGE
	shells.visible = BakedAnimalLibrary.realistic()
	shells.add_to_group(BakedAnimalLibrary.SHELL_GROUP)
	skel.add_child(shells)


## Darkens the coat copy (its first material; the eyes are left alone).
static func _darken(list: Array[ShaderMaterial]) -> void:
	list[0].set_shader_parameter(&"painterly_tone", COAT_TONE)
	list[0].set_shader_parameter(&"realistic_tone", COAT_TONE)


## A copy of `model`'s chain of fur layer materials at COAT_TONE.
static func _dead_shells(model: String) -> ShaderMaterial:
	if not _shells.has(model):
		var first: ShaderMaterial = null
		var prev: ShaderMaterial = null
		var src := BakedAnimalLibrary.shell_material(model)
		while src:
			var m := src.duplicate() as ShaderMaterial
			m.next_pass = null
			m.set_shader_parameter(&"tone", COAT_TONE)
			if prev:
				prev.next_pass = m
			else:
				first = m
			prev = m
			src = src.next_pass as ShaderMaterial
		_shells[model] = first
	return _shells[model]


## Poses the skeleton dead, in its own space (+Y up, -Z ahead, -X its left
## side, which will be the ground): the upper legs fall to the ground, front
## legs reach forward and hind legs back, the neck lies out flat with the
## head on the ground, the jaw hangs open, the ears lie back, and the tail
## lies out behind.
static func _lay_limp(skel: Skeleton3D, rng: RandomNumberGenerator) -> void:
	var fore := rng.randf_range(22.0, 42.0)
	var hind := rng.randf_range(22.0, 42.0)
	for side: String in ["L", "R"]:
		var drop := -rng.randf_range(12.0, 20.0) if side == "R" else -rng.randf_range(0.0, 5.0)
		_bend(skel, "humerus" + side, Vector3.BACK, drop)
		_bend(skel, "humerus" + side, Vector3.RIGHT, fore + rng.randf_range(-8.0, 8.0))
		_bend(skel, "radius" + side, Vector3.RIGHT, rng.randf_range(-12.0, 6.0))
		_bend(skel, "femur" + side, Vector3.BACK, drop)
		_bend(skel, "femur" + side, Vector3.RIGHT, -hind + rng.randf_range(-8.0, 8.0))
		_bend(skel, "tibia" + side, Vector3.RIGHT, rng.randf_range(-6.0, 14.0))
		_bend(skel, "ear" + side, Vector3.RIGHT, -28.0)
	_bend(skel, "spine2", Vector3.UP, rng.randf_range(-7.0, 7.0))
	_bend(skel, "neck1", Vector3.RIGHT, -38.0)
	_bend(skel, "neck2", Vector3.UP, rng.randf_range(8.0, 16.0))
	_bend(skel, "head", Vector3.RIGHT, -rng.randf_range(6.0, 14.0))
	_bend(skel, "head", Vector3.UP, rng.randf_range(6.0, 12.0))
	_bend(skel, "jaw", Vector3.RIGHT, -rng.randf_range(8.0, 16.0))
	_bend(skel, "tail0", Vector3.RIGHT, -22.0)
	_bend(skel, "tail0", Vector3.BACK, -rng.randf_range(18.0, 28.0))
	_bend(skel, "tail3", Vector3.UP, rng.randf_range(-14.0, 14.0))


## Turns bone `bone_name`, and everything hanging from it, about its own
## joint by `deg` degrees round `axis` (in the skeleton's space).
static func _bend(skel: Skeleton3D, bone_name: String, axis: Vector3, deg: float) -> void:
	var i := skel.find_bone(bone_name)
	if i < 0:
		return
	var g := _global_pose(skel, i)
	var turned := Transform3D(Basis(axis.normalized(), deg_to_rad(deg)) * g.basis, g.origin)
	var parent := skel.get_bone_parent(i)
	var local := (_global_pose(skel, parent).affine_inverse() if parent >= 0 else Transform3D.IDENTITY) * turned
	skel.set_bone_pose_rotation(i, local.basis.get_rotation_quaternion())


## A bone's pose in the skeleton's space, from the poses up its chain (this
## works before the skeleton is in the tree).
static func _global_pose(skel: Skeleton3D, bone: int) -> Transform3D:
	var t := Transform3D.IDENTITY
	var i := bone
	while i >= 0:
		t = skel.get_bone_pose(i) * t
		i = skel.get_bone_parent(i)
	return t


## A small yellow tag through the ear (the collar's twin: AF-5's).
static func _tag_ear(skel: Skeleton3D, ear: String) -> void:
	if skel.find_bone(ear) < 0:
		return
	var at := BoneAttachment3D.new()
	at.name = "EarTag"
	at.bone_name = ear
	skel.add_child(at)
	var tag := MeshInstance3D.new()
	tag.name = "Tag"
	tag.mesh = PropKit.mesh("wolf_ear_tag", func() -> ArrayMesh:
		var k := MeshKit.new(5)
		k.box(MeshKit.xf(Vector3(0.0, 0.035, 0.0)), Vector3(0.012, 0.035, 0.03), TAG)
		k.cyl_between(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.02, 0.0), 0.004, 0.004, 5, TAG.darkened(0.3))
		return k.commit())
	at.add_child(tag)
