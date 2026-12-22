class_name Spawner
extends Node3D
## Builds and clears the things a day puts in the world (the day JSON's
## "spawns"): people, props, collars, animals, samples, photo subjects and
## pickups. Several spawns at one place, or a spawn on top of a building, are
## spread out to free ground nearby. The cabin logbook lies on its desk every
## day (data/logbook.json "desk") unless the day places it itself.
##
## A prop with "from_item" is put up by Cal from their kit: until then a
## flagged stake marks its place (FlaggedPost), and E there with one of the
## items puts it up (one fewer of them), records it (GameState.placed), runs
## its effects and counts as using it. What Cal put up stays: every later day
## it stands where they put it, and a later spawn with its id (day 5's card
## swap) is that same thing.

signal animal_spawned(animal: Node3D, encounter: String)
signal talked(npc_id: String)
## A book prop ("read" in its spawn) was used: show the book's pages.
signal read_requested(book: String)
## E on a flagged stake without the item that goes up there.
signal put_up_refused(item: String)
## E on a flagged stake while putting_up_by_hand is on: whoever listens shows
## Cal's hands doing it and calls post.put_up() (at once if they can't).
signal put_up_by_hand(post: FlaggedPost)

const PAINTERLY := preload("res://art/shaders/painterly/painterly_object.gdshader")
## The trigger type a flagged stake's E reports itself: none matches, since it
## only counts (as "interact") once the thing is up.
const PUT_UP_USE := "put_up"

var nodes: Dictionary[String, Node3D] = {}
## Ids of today's one-time things used and people talked to (for mid-day saves).
var used_today: Dictionary = {}
## The flagged stakes in the world today, by spawn id.
var posts: Dictionary[String, FlaggedPost] = {}
## The basin's trails (Path3D children), so a camera can look across the
## nearest one. Set by the game.
var trails: Node3D
## When on, E on a flagged stake emits put_up_by_hand instead of putting the
## thing up at once (the game shows Cal's hands strapping it).
var putting_up_by_hand: bool = false
var _per_place: Dictionary[String, int] = {}


func _ready() -> void:
	GameState.placed_changed.connect(_sync_posts)


func clear() -> void:
	used_today.clear()
	for node: Node3D in nodes.values():
		if is_instance_valid(node):
			node.queue_free()
	nodes.clear()
	posts.clear()
	_per_place.clear()
	for child in get_children():
		child.queue_free()


func spawn_day(spawns: Array) -> void:
	clear()
	# What Cal put up on earlier days stands where it is; first, so it keeps
	# its place's own spot.
	for id: String in GameState.placed:
		if not _spawns_id(spawns, id):
			var thing: Dictionary = GameState.placed[id]
			var post := _build_post(id, str(thing.get("scene", "")), str(thing.get("place", "")))
			if post:
				post.set_up(true)
				post.name = id.validate_node_name()
				nodes[id] = post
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
	if spec.has("from_item") or GameState.is_placed(id):
		return _post(spec, place)
	var node := PropFactory.build(str(spec.get("scene", "")))
	_add(node, _spot(place, 0.8))
	node.rotation.y = randf() * TAU
	_use_prop(node, spec, _middle_height(node))
	return node


## E on a prop: its "interact" prompt, effects, "once" and "read" (a book).
func _use_prop(node: Node3D, spec: Dictionary, height: float) -> void:
	var id := str(spec.get("id", "prop"))
	var text := str(spec.get("interact", ""))
	if text != "":
		var effects: Array = spec.get("effects", [])
		var it := _interactable(node, id, text, "interact", height)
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


## A prop Cal puts up from their kit ("from_item"), or one they already put
## up (a later day's spawn with its id, which keeps its own prompt and
## effects): a flagged stake, with the prop on it once it's up.
func _post(spec: Dictionary, place: String) -> FlaggedPost:
	var id := str(spec.get("id", "prop"))
	var post := _build_post(id, str(spec.get("scene", "")), place)
	if post == null:
		return null
	var item := str(spec.get("from_item", ""))
	if item == "":
		post.set_up(true)
		_use_prop(post, spec, FlaggedPost.MOUNT_HEIGHT)
		var use := post.get_node_or_null("Use") as Node3D
		if use:
			use.position = post.use_point()
		return post
	post.set_meta(&"from_item", item)
	var it := _interactable(post, id, str(spec.get("interact", "")), PUT_UP_USE, FlaggedPost.MOUNT_HEIGHT)
	it.position = post.use_point()
	it.used.connect(_on_post_used.bind(post, item))
	post.went_up.connect(_on_post_went_up.bind(spec))
	_sync_post(id, post)
	return post


## A flagged stake for the spawn `id` at `place`, its lens turned across the
## nearest trail. Not up yet.
func _build_post(id: String, scene: String, place: String) -> FlaggedPost:
	if not Places.exists(place):
		push_warning("Spawner: %s has unknown place %s" % [id, place])
		return null
	var post := FlaggedPost.new()
	post.setup(scene)
	# The place is the stake's spot (the trail passes beside it); anything
	# else spawned there today is spread round it.
	_per_place[place] = _per_place.get(place, 0) + 1
	var at := Places.position(place)
	_add(post, at)
	post.face(_across_trail(at))
	posts[id] = post
	return post


## E on a flagged stake: with one of its item, it goes up (by Cal's hands if
## the game shows them); without, put_up_refused.
func _on_post_used(post: FlaggedPost, item: String) -> void:
	if post.is_up() or post.strapping:
		return
	if GameState.item_count(item) <= 0:
		put_up_refused.emit(item)
		return
	var it := post.get_node_or_null("Use") as Interactable
	if it:
		it.enabled = false
	if putting_up_by_hand:
		post.strapping = true
		put_up_by_hand.emit(post)
	else:
		post.put_up(true)


## The thing is up: one fewer of the item, the record, the spawn's effects,
## and the use counts for any step that names it.
func _on_post_went_up(spec: Dictionary) -> void:
	var id := str(spec.get("id", "prop"))
	if GameState.is_placed(id):
		return
	GameState.use_one(str(spec.get("from_item", "")))
	used_today[id] = true
	GameState.place_thing(id, str(spec.get("scene", "")), str(spec.get("place", "")))
	GameState.apply(spec.get("effects", []))
	TaskManager.notify("interact", {"target": id})


## Keeps today's flagged stakes as the record has them (a save or a
## checkpoint put back): up, and done with, or flagged and waiting for Cal.
func _sync_posts() -> void:
	for id: String in posts:
		var post := posts[id]
		if is_instance_valid(post) and post.has_meta(&"from_item"):
			_sync_post(id, post)


func _sync_post(id: String, post: FlaggedPost) -> void:
	if post.strapping:
		return
	var up := GameState.is_placed(id)
	post.set_up(up)
	var it := post.get_node_or_null("Use") as Interactable
	if it:
		it.enabled = not up
	if up:
		used_today[id] = true
	else:
		used_today.erase(id)


## Which way a camera at `at` looks: across the nearest of the basin's
## trails, angled along it (FlaggedPost.lens_direction).
func _across_trail(at: Vector3) -> Vector3:
	var nearest := Vector3.INF
	var along := Vector3.ZERO
	if trails:
		for child in trails.get_children():
			var path := child as Path3D
			if path == null or path.curve == null or path.curve.point_count < 2:
				continue
			var curve := path.curve
			var offset := curve.get_closest_offset(path.to_local(at))
			var point := path.to_global(curve.sample_baked(offset))
			if nearest == Vector3.INF or point.distance_to(at) < nearest.distance_to(at):
				nearest = point
				along = path.to_global(curve.sample_baked(offset + 1.5)) - path.to_global(curve.sample_baked(offset - 1.5))
	return FlaggedPost.lens_direction(at, nearest, along)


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
