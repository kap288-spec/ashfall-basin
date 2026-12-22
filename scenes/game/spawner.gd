class_name Spawner
extends Node3D
## Builds and clears the things a day puts in the world (the day JSON's
## "spawns"): people, props, collars, animals, samples, photo subjects and
## pickups. Several spawns at one place, or a spawn on top of a building, are
## spread out to free ground nearby. The cabin logbook lies on its desk every
## day (data/logbook.json "desk") unless the day places it itself.

signal animal_spawned(animal: Node3D, encounter: String)
signal talked(npc_id: String)
## A book prop ("read" in its spawn) was used: show the book's pages.
signal read_requested(book: String)

const PAINTERLY := preload("res://art/shaders/painterly/painterly_object.gdshader")

var nodes: Dictionary[String, Node3D] = {}
## Ids of today's one-time things used and people talked to (for mid-day saves).
var used_today: Dictionary = {}
var _per_place: Dictionary[String, int] = {}


func clear() -> void:
	used_today.clear()
	for node: Node3D in nodes.values():
		if is_instance_valid(node):
			node.queue_free()
	nodes.clear()
	_per_place.clear()
	for child in get_children():
		child.queue_free()


func spawn_day(spawns: Array) -> void:
	clear()
	var all := spawns.duplicate()
	var desk := Content.standing_logbook()
	if not desk.is_empty() and not _spawns_id(spawns, str(desk["id"])):
		all.push_front(desk)
	for spec: Dictionary in all:
		var node := _spawn(spec)
		if node == null:
			continue
		var id := str(spec.get("id", spec.get("kind", "spawn")))
		node.name = id.validate_node_name()
		nodes[id] = node


static func _spawns_id(spawns: Array, id: String) -> bool:
	for spec: Variant in spawns:
		if spec is Dictionary and str((spec as Dictionary).get("id", "")) == id:
			return true
	return false


## Where the collar with this id is, or null.
func collar_position(collar_id: String) -> Variant:
	for node in get_tree().get_nodes_in_group(&"collar"):
		var collar := node as Collar
		if collar and collar.collar_id == collar_id:
			return collar.global_position
	return null


func _spawn(spec: Dictionary) -> Node3D:
	var place := str(spec.get("place", ""))
	if not Places.exists(place):
		push_warning("Spawner: %s has unknown place %s" % [spec.get("id", "?"), place])
		return null
	match str(spec.get("type", "")):
		"npc":
			return _npc(spec, place)
		"prop":
			return _prop(spec, place)
		"collar":
			return _collar(spec, place)
		"animal":
			return _animal(spec, place)
		"sample":
			return _sample(spec, place)
		"subject":
			return _subject(spec, place)
		"pickup":
			return _pickup(spec, place)
	push_warning("Spawner: unknown spawn type %s" % spec.get("type"))
	return null


## A free spot at a place: the place itself for the first spawn, then a ring
## around it, skipping spots that overlap buildings or other props.
func _spot(place: String, radius: float = 0.7) -> Vector3:
	var center := Places.position(place)
	var index: int = _per_place.get(place, 0)
	_per_place[place] = index + 1
	var in_building := Content.place(place).has("y")
	if in_building or Places.in_mine(place):
		# Inside a building or the mine the anchor is the spot: furniture and
		# walls are all round it, so open ground can't be searched for (that
		# pushed the logbook off the desk and into the wall). Later spawns at
		# the same place sit just beside it.
		if index == 0:
			return center
		var turn := float(index) * 2.39996
		return center + Vector3(cos(turn), 0.0, sin(turn)) * (0.35 + 0.25 * sqrt(float(index)))
	for attempt in 24:
		var k := index + attempt
		var p := center
		if k > 0:
			var angle := float(k) * 2.39996
			var r := 2.5 + 1.1 * sqrt(float(k)) * 1.6
			p = center + Vector3(cos(angle) * r, 0.0, sin(angle) * r)
			if not in_building and not Places.in_mine(place):
				p.y = Places.ground(p.x, p.z)
		if _is_free(p, radius):
			return p
	return center


func _is_free(p: Vector3, radius: float) -> bool:
	var space := get_world_3d().direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, radius + 0.35, 0.0))
	for hit: Dictionary in space.intersect_shape(query, 4):
		var body: Object = hit.get("collider")
		if body is StaticBody3D or body is CharacterBody3D:
			return false
	return true


func _face_player_or_trail(node: Node3D) -> void:
	node.rotation.y = randf() * TAU


func _add(node: Node3D, at: Vector3) -> void:
	add_child(node)
	node.global_position = at


func _interactable(owner_node: Node3D, id: String, prompt: String, type: String, height: float) -> Interactable:
	var it := Interactable.new()
	it.name = "Use"
	it.target_id = id
	it.prompt = prompt
	it.trigger_type = type
	owner_node.add_child(it)
	it.position = Vector3(0.0, height, 0.0)
	it.used.connect(func() -> void:
		if it.once or type == "talk":
			used_today[id] = true)
	return it


## Puts back what was used before a mid-day save: one-time things stay
## used (pickups and samples gone), people remember being talked to.
func restore_used(ids: Array) -> void:
	for id: Variant in ids:
		used_today[str(id)] = true
	for it: Interactable in find_children("*", "Interactable", true, false):
		if not used_today.has(it.target_id):
			continue
		var owner_node := it.get_parent() as Node3D
		if it.trigger_type == "talk":
			owner_node.set_meta(&"talked", true)
			continue
		if not it.once:
			continue
		it.enabled = false
		if owner_node.has_meta(&"hide_when_used"):
			var gone := owner_node.get_node_or_null(owner_node.get_meta(&"hide_when_used") as NodePath) as Node3D
			if gone:
				gone.hide()


func _npc(spec: Dictionary, place: String) -> Node3D:
	var id := str(spec.get("id", "npc"))
	var look := str(spec.get("look", "hiker"))
	# Indoors a long gun is put down by the door, not carried.
	var indoors := Content.place(place).has("y")
	var figure := PropFactory.build_npc(look, not indoors)
	_add(figure, _spot(place, 0.6))
	if indoors and NpcLooks.has(NpcLooks.look(look), "shotgun"):
		_rest_gun(figure.global_position)
	_face_player_or_trail(figure)
	figure.add_to_group(&"npc")
	figure.set_meta(&"npc_id", id)
	figure.add_to_group(&"photo_subject")
	figure.set_meta(&"subjects", PackedStringArray([id]))
	var talk := str(spec.get("talk", ""))
	if talk == "":
		return figure
	var character := Content.character(id)
	var who := str(character.get("name", id.capitalize()))
	var it := _interactable(figure, id, "Talk to " + who, "talk", 1.5)
	it.reach = 3.2
	it.used.connect(func() -> void:
		if not figure.get_meta(&"talked", false) or _talk_step_live(id):
			figure.set_meta(&"talked", true)
			DialogueRunner.start(talk)
		talked.emit(id))
	return figure


## Leans a shotgun at the nearest "gun_rest" marker (June's cabin, by the
## door) within 8 m of `near`.
func _rest_gun(near: Vector3) -> void:
	var best: Node3D = null
	for node in get_tree().get_nodes_in_group(&"gun_rest"):
		var rest := node as Node3D
		if rest and rest.global_position.distance_to(near) < 8.0 \
				and (best == null or rest.global_position.distance_to(near) < best.global_position.distance_to(near)):
			best = rest
	if best == null:
		return
	var gun := PropsItems.leaning_shotgun()
	gun.name = "LeaningShotgun"
	add_child(gun)
	gun.global_transform = best.global_transform


func _talk_step_live(npc_id: String) -> bool:
	for entry: Dictionary in TaskManager.current_steps():
		var trigger: Dictionary = (entry.get("step", {}) as Dictionary).get("trigger", {})
		if trigger.get("type", "") == "talk" and trigger.get("npc", "") == npc_id:
			return true
	return false


func _prop(spec: Dictionary, place: String) -> Node3D:
	var id := str(spec.get("id", "prop"))
	var node := PropFactory.build(str(spec.get("scene", "")))
	_add(node, _spot(place, 0.8))
	node.rotation.y = randf() * TAU
	var text := str(spec.get("interact", ""))
	if text != "":
		var effects: Array = spec.get("effects", [])
		var it := _interactable(node, id, text, "interact", _middle_height(node))
		var book := str(spec.get("read", ""))
		if book != "":
			# A book can be read again and again; its effects run the first
			# time only (used_today remembers that across a mid-day save).
			it.used.connect(func() -> void:
				var first := not used_today.has(id)
				used_today[id] = true
				read_requested.emit(book)
				if first:
					GameState.apply(effects))
		else:
			it.once = bool(spec.get("once", not effects.is_empty()))
			it.used.connect(func() -> void: GameState.apply(effects))
			if effects.is_empty():
				# A thing that only counts for a step (the north rise's log):
				# used too early, it says what comes first.
				it.use_finished.connect(func(mattered: bool) -> void:
					if not mattered and TaskManager.names_target(id):
						TaskManager.explain_not_yet())
	return node


## The height of a prop's middle, so its prompt shows when Cal looks at the
## thing itself: a logbook on a desk, the hood of a truck.
func _middle_height(node: Node3D) -> float:
	var box := AABB()
	var found := false
	var to_local := node.global_transform.affine_inverse()
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var part := to_local * mesh_node.global_transform * mesh_node.get_aabb()
		box = part if not found else box.merge(part)
		found = true
	return clampf(box.get_center().y, 0.05, 1.2) if found else 0.8


func _collar(spec: Dictionary, place: String) -> Node3D:
	var collar := Collar.new()
	collar.collar_id = str(spec.get("id", ""))
	collar.moving = bool(spec.get("moving", false))
	collar.mortality = bool(spec.get("mortality", false))
	_add(collar, Places.position(place) + Vector3(0.0, 0.5, 0.0))
	collar.home = collar.global_position
	return collar


func _animal(spec: Dictionary, place: String) -> Node3D:
	var kind := str(spec.get("kind", ""))
	var node := Animals.create(kind)
	if node == null:
		return null
	var encounter := str(spec.get("encounter", ""))
	var id := str(spec.get("id", kind))
	if node.has_method("setup"):
		node.call("setup", kind, id, str(spec.get("state", "unaware")), encounter)
	var at := Places.position(place)
	add_child(node)
	node.global_position = at + Vector3(0.0, 0.3, 0.0)
	node.set_meta(&"encounter", encounter)
	node.set_meta(&"spawn_id", id)
	animal_spawned.emit(node, encounter)
	return node


func _sample(spec: Dictionary, place: String) -> Node3D:
	var id := str(spec.get("id", "sample"))
	var node := _sample_marker()
	_add(node, _spot(place, 0.4))
	var label := str(spec.get("label", "sample"))
	var it := _interactable(node, id, "Collect the sample: " + label, "collect", 0.4)
	it.reach = 2.4
	it.once = true
	var clue := str(spec.get("clue", ""))
	it.used.connect(func() -> void:
		if clue != "":
			GameState.apply([{"clue": clue}])
		AudioDirector.play_sfx("sfx/zipper_01", -6.0)
		node.get_node("Sample").hide())
	node.set_meta(&"hide_when_used", NodePath("Sample"))
	return node


func _subject(spec: Dictionary, place: String) -> Node3D:
	var id := str(spec.get("id", "subject"))
	var scene := str(spec.get("scene", "sign"))
	var node := PropFactory.build(scene)
	_add(node, _spot(place, 0.8))
	node.rotation.y = randf() * TAU
	node.add_to_group(&"photo_subject")
	node.set_meta(&"subjects", PackedStringArray([id, scene]))
	node.set_meta(&"clue", str(spec.get("clue", "")))
	return node


func _pickup(spec: Dictionary, place: String) -> Node3D:
	var id := str(spec.get("id", "pickup"))
	var node := PropFactory.build(str(spec.get("scene", "notebook")))
	_add(node, _spot(place, 0.3) if not Content.place(place).has("y") else Places.position(place) + Vector3(0.0, 0.8, 0.0))
	var effects: Array = spec.get("effects", [])
	var it := _interactable(node, id, str(spec.get("interact", "Pick it up")), "collect", 0.3)
	it.once = true
	it.used.connect(func() -> void:
		GameState.apply(effects)
		AudioDirector.play_sfx(str(spec.get("sound", "sfx/paper_page_01")), -4.0)
		node.hide())
	node.set_meta(&"hide_when_used", NodePath("."))
	return node


## A small orange pin flag over a dark lump: field samples are easy to spot.
func _sample_marker() -> Node3D:
	var root := Node3D.new()
	var lump := MeshInstance3D.new()
	lump.name = "Sample"
	var sphere := SphereMesh.new()
	sphere.radius = 0.09
	sphere.height = 0.1
	lump.mesh = sphere
	lump.material_override = _flat(Color("4a3826"))
	lump.position = Vector3(0.0, 0.03, 0.0)
	root.add_child(lump)
	var stake := MeshInstance3D.new()
	var stick := CylinderMesh.new()
	stick.top_radius = 0.006
	stick.bottom_radius = 0.006
	stick.height = 0.6
	stake.mesh = stick
	stake.material_override = _flat(Color("d8d2c0"))
	stake.position = Vector3(0.18, 0.3, 0.0)
	root.add_child(stake)
	var flag := MeshInstance3D.new()
	var quad := BoxMesh.new()
	quad.size = Vector3(0.14, 0.09, 0.005)
	flag.mesh = quad
	flag.material_override = _flat(Color("f06a1d"))
	flag.position = Vector3(0.25, 0.55, 0.0)
	root.add_child(flag)
	return root


func _flat(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = PAINTERLY
	mat.set_shader_parameter(&"base_color", color)
	return mat
