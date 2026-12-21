class_name AnimalModels
extends RefCounted
## Builds animal models procedurally, in the painterly style: simple shapes
## with vertex colors under the painterly object shader. Each model is built
## once and its meshes are shared by every animal that uses it. Models baked
## from the procedural-animals library (BakedAnimalLibrary) are used instead
## when there is one; the procedural template still gives their size.
##
## Models: grizzly, black_bear, cougar, wolf_grey, wolf_black, wolf_pale,
## wolverine, elk_cow, elk_bull, moose, mule_deer, mountain_goat, raven,
## rattlesnake. The bat swarm builds its own mesh (AnimalRecipesSmall.bat_mesh).

const SHADER_PATH := "res://art/shaders/painterly/painterly_object.gdshader"

static var _material: ShaderMaterial
static var _templates: Dictionary = {}


## The shared painterly material for animals.
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.resource_name = "painterly_animal"
		if ResourceLoader.exists(SHADER_PATH):
			_material.shader = load(SHADER_PATH)
	return _material


## A new animated model: the baked model (BakedAnimalBody) when
## art/models/animals/ has one, otherwise the procedural body. Unknown names
## fall back to the grey wolf.
static func build(model: String) -> AnimalBody:
	if not _templates.has(model):
		_templates[model] = _make(model)
	var template: Dictionary = _templates[model]
	if BakedAnimalLibrary.has(model):
		return BakedAnimalBody.create(model, template["params"])
	return AnimalBody.from_template(template)


## Model dimensions without building nodes: length, height, width, leg_len...
static func params(model: String) -> Dictionary:
	if not _templates.has(model):
		_templates[model] = _make(model)
	var template: Dictionary = _templates[model]
	return template["params"]


## Adds simple colliders for `model` to `owner`: an upright capsule that
## stands on the ground and climbs slopes, and a lying capsule along the
## torso that bumps into trunks and rocks at body height.
static func add_colliders(owner: CollisionObject3D, model: String, scale: float) -> void:
	var p := params(model)
	var length: float = float(p.get("length", 1.5)) * scale
	var height: float = float(p.get("height", 1.0)) * scale
	var width: float = float(p.get("width", 0.5)) * scale
	var body_y: float = float(p.get("body_y", height * 0.6)) * scale
	var feet := CollisionShape3D.new()
	feet.name = "Feet"
	var capsule := CapsuleShape3D.new()
	capsule.radius = clampf(width * 0.45, 0.08, 0.45)
	capsule.height = maxf(body_y + capsule.radius * 0.6, capsule.radius * 2.0 + 0.02)
	feet.shape = capsule
	feet.position = Vector3(0.0, capsule.height * 0.5, 0.0)
	owner.add_child(feet)
	var torso_r := clampf(height * 0.22, 0.06, 0.42)
	if body_y - torso_r > 0.12 and length > 0.8:
		var torso := CollisionShape3D.new()
		torso.name = "Torso"
		var tc := CapsuleShape3D.new()
		tc.radius = torso_r
		tc.height = maxf(length * 0.75, torso_r * 2.0 + 0.02)
		torso.shape = tc
		torso.rotation.x = PI * 0.5
		torso.position = Vector3(0.0, body_y, -length * 0.05)
		owner.add_child(torso)


static func _make(model: String) -> Dictionary:
	var b := AnimalRigBuilder.new()
	match model:
		"grizzly":
			AnimalRecipesPredators.grizzly(b)
		"black_bear":
			AnimalRecipesPredators.black_bear(b)
		"cougar":
			AnimalRecipesPredators.cougar(b)
		"wolf_black":
			AnimalRecipesPredators.wolf(b, &"black")
		"wolf_pale":
			AnimalRecipesPredators.wolf(b, &"pale")
		"wolverine":
			AnimalRecipesPredators.wolverine(b)
		"elk_cow":
			AnimalRecipesHoofed.elk(b, false)
		"elk_bull":
			AnimalRecipesHoofed.elk(b, true)
		"moose":
			AnimalRecipesHoofed.moose(b)
		"moose_cow":
			AnimalRecipesHoofed.moose(b, false)
		"mule_deer":
			AnimalRecipesHoofed.mule_deer(b)
		"mountain_goat":
			AnimalRecipesHoofed.mountain_goat(b)
		"raven":
			AnimalRecipesSmall.raven(b)
		"rattlesnake":
			AnimalRecipesSmall.rattlesnake(b)
		_:
			AnimalRecipesPredators.wolf(b, &"grey")
	return b.finish(material())
