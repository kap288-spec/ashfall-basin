class_name Places
## Where the story's named places (data/places.json) are in the world: on the
## terrain, inside a building (whose anchors override the json position) or
## in the mine tunnels, which sit far below the map at MINE_ORIGIN.

const MINE_ORIGIN := Vector3(3000.0, -300.0, 0.0)
const MINE_ZONE := "mine_interior"

static var terrain: Terrain3D


static func exists(place_name: String) -> bool:
	return not Content.place(place_name).is_empty()


static func in_mine(place_name: String) -> bool:
	return Content.place(place_name).get("zone", "") == MINE_ZONE


## The ground position of a place.
static func position(place_name: String) -> Vector3:
	var p := Content.place(place_name)
	if p.is_empty():
		push_warning("Places: unknown place %s" % place_name)
		return Vector3.ZERO
	var x := float(p.get("x", 0.0))
	var z := float(p.get("z", 0.0))
	if p.has("y"):
		return Vector3(x, float(p["y"]), z)
	if p.get("zone", "") == MINE_ZONE:
		return MINE_ORIGIN + Vector3(x, 0.0, z)
	return Vector3(x, ground(x, z), z)


## Terrain height at a point (0 if the terrain isn't loaded).
static func ground(x: float, z: float) -> float:
	if terrain == null or terrain.data == null:
		return 0.0
	var h := terrain.data.get_height(Vector3(x, 0.0, z))
	return 0.0 if is_nan(h) else h


## Moves a place to a world position (a building's anchor); `yaw` (radians)
## turns what is spawned there first, as the anchor is turned.
static func override(place_name: String, at: Vector3, yaw: float = NAN) -> void:
	var p := Content.place(place_name)
	if p.is_empty():
		p = {"zone": "building"}
		Content.places()[place_name] = p
	p["x"] = at.x
	p["y"] = at.y
	p["z"] = at.z
	if is_nan(yaw):
		p.erase("yaw")
	else:
		p["yaw"] = yaw


## The turn a building's anchor gives the first spawn at a place, or NAN.
static func yaw(place_name: String) -> float:
	return float(Content.place(place_name).get("yaw", NAN))
