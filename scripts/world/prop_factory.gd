class_name PropFactory
extends RefCounted
## Builds every prop, building and NPC figure of the game at run time, out of
## simple painterly shapes (see MeshKit). Nothing is loaded from art files.
##
## Every node from build() has its origin on the ground at the object's
## center (or a sensible base point) and faces -Z, except research_cabin,
## whose door and porch face +Z. Solid things carry StaticBody3D colliders;
## tiny things (rifle_shell, letter, notebook, cut_collar, paw_bag) have none.
## A look_spot is nothing at all: a place to look at something the world
## already has (the drill camp's rig), for a day's E and its effects.
## Meshes are cached, so building the same kind twice is cheap.

## Props a day's spawns can name (docs/content-format.md, "Props available").
const PROPS := [
	"logbook", "cabin_radio", "bed", "notebook", "trail_camera", "bait_pile",
	"elk_carcass", "deer_cache", "wolf_carcasses", "collar_sack", "cut_collar",
	"paw_bag", "tent", "torn_tent", "campfire", "food_cache", "blood_trail",
	"skeleton", "letter", "raven_skull_note", "supply_crate", "helicopter",
	"truck", "drill_rig", "totem", "wind_chimes", "rifle_shell", "sign",
	"lantern", "snowed_elk", "food_bag", "log_seat", "survey_map", "card_reader",
	"look_spot", "raven_skull_door", "wolf_den", "totem_ring",
]
## Buildings and sets placed by the world, each with Marker3D anchors.
const BUILDINGS := [
	"research_cabin", "june_cabin", "rook_cabin", "outfitter_camp", "drill_camp",
	"helipad", "trailhead", "mine_portal", "mine_tunnels",
]


## True if build() knows `kind`.
static func has(kind: String) -> bool:
	return PROPS.has(kind) or BUILDINGS.has(kind)


## Every kind build() knows, props first, then buildings.
static func kinds() -> PackedStringArray:
	var out := PackedStringArray()
	for k: String in PROPS:
		out.append(k)
	for k: String in BUILDINGS:
		out.append(k)
	return out


## Builds a new node tree for `kind`. Unknown kinds warn and return a small
## placeholder box, so a typo in the content never crashes the game.
static func build(kind: String) -> Node3D:
	var node := _build_prop(kind)
	if node == null:
		node = _build_building(kind)
	if node == null:
		push_warning("PropFactory: unknown prop kind '%s', using a placeholder" % kind)
		node = _placeholder(kind)
	return node


## Builds a ~1.75 m person in one of the NPC looks (docs/content-format.md
## npc.look). Unknown looks fall back to "hiker". Indoors (`outdoors` false)
## nobody holds a gun.
static func build_npc(look: String, outdoors: bool = true) -> NpcFigure:
	var figure := NpcFigure.new()
	figure.setup(look, outdoors)
	return figure


static func _build_prop(kind: String) -> Node3D:
	match kind:
		"logbook": return PropsItems.logbook()
		"cabin_radio": return PropsItems.cabin_radio()
		"bed": return PropsItems.bed()
		"notebook": return PropsItems.notebook()
		"trail_camera": return PropsItems.trail_camera()
		"collar_sack": return PropsItems.collar_sack()
		"cut_collar": return PropsItems.cut_collar()
		"paw_bag": return PropsItems.paw_bag()
		"food_bag": return PropsItems.food_bag()
		"letter": return PropsItems.letter()
		"raven_skull_note": return PropsItems.raven_skull_note()
		"raven_skull_door": return PropsItems.raven_skull_door()
		"wolf_den": return PropsRemains.wolf_den()
		"totem_ring": return PropsCamp.totem_ring()
		"supply_crate": return PropsItems.supply_crate()
		"rifle_shell": return PropsItems.rifle_shell()
		"sign": return PropsItems.sign()
		"survey_map": return PropsPapers.survey_map()
		"card_reader": return PropsPapers.card_reader()
		"look_spot": return PropKit.root("look_spot")
		"lantern": return PropsItems.lantern()
		"bait_pile": return PropsBaitPile.build()
		"elk_carcass": return PropsRemains.elk_carcass()
		"deer_cache": return PropsRemains.deer_cache()
		"wolf_carcasses": return PropsRemains.wolf_carcasses()
		"blood_trail": return PropsRemains.blood_trail()
		"skeleton": return PropsRemains.skeleton()
		"snowed_elk": return PropsRemains.snowed_elk()
		"tent": return PropsCamp.tent()
		"torn_tent": return PropsCamp.torn_tent()
		"campfire": return PropsCamp.campfire()
		"food_cache": return PropsCamp.food_cache()
		"totem": return PropsCamp.totem()
		"wind_chimes": return PropsCamp.wind_chimes()
		"log_seat": return PropsCamp.log_seat()
		"helicopter": return PropsVehicles.helicopter()
		"truck": return PropsVehicles.truck()
		"drill_rig": return PropsVehicles.drill_rig()
	return null


static func _build_building(kind: String) -> Node3D:
	match kind:
		"research_cabin": return BuildingsCabins.research_cabin()
		"june_cabin": return BuildingsCabins.june_cabin()
		"rook_cabin": return BuildingsCabins.rook_cabin()
		"outfitter_camp": return BuildingsCamps.outfitter_camp()
		"drill_camp": return BuildingsCamps.drill_camp()
		"helipad": return BuildingsCamps.helipad()
		"trailhead": return BuildingsCamps.trailhead()
		"mine_portal": return MinePortal.build()
		"mine_tunnels": return MineTunnels.build()
	return null


static func _placeholder(kind: String) -> Node3D:
	var root := PropKit.root(kind if kind != "" else "unknown_prop")
	var m := PropKit.mesh("placeholder", _placeholder_mesh)
	PropKit.add_mesh(root, m)
	var sb := PropKit.body(root)
	PropKit.box(sb, MeshKit.xf(Vector3(0, 0.25, 0)), Vector3(0.5, 0.5, 0.5))
	return root


static func _placeholder_mesh() -> ArrayMesh:
	var k := MeshKit.new(7)
	k.box(MeshKit.xf(Vector3(0, 0.25, 0)), Vector3(0.5, 0.5, 0.5), Color("d0409a"))
	return k.commit()
