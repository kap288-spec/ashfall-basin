class_name QuadWater
extends RefCounted
## How deep the water is over a point on the ground, for the quad: the river
## (the basin's World/River path, whose points sit at the water level, with
## the water RiverCurrent.HALF_WIDTH meters to either side) and the lakes
## (flat discs of water in the group "water").

var river: Path3D
var lakes: Array[MeshInstance3D] = []


## Finds the river and the lakes in `tree`'s current world.
static func from_world(tree: SceneTree, river_path: Path3D) -> QuadWater:
	var water := QuadWater.new()
	water.river = river_path
	for node in tree.get_nodes_in_group(&"water"):
		var disc := node as MeshInstance3D
		if disc != null and disc.mesh is CylinderMesh:
			water.lakes.append(disc)
	return water


## Meters of water over `ground` (a point on the ground or a bridge deck);
## zero or less where it is dry.
func depth_at(ground: Vector3) -> float:
	var deepest := -INF
	if river != null and river.curve != null and river.curve.point_count > 1:
		var local := river.to_local(ground)
		var centre := river.curve.sample_baked(river.curve.get_closest_offset(local))
		if Vector2(local.x - centre.x, local.z - centre.z).length() < RiverCurrent.HALF_WIDTH:
			deepest = maxf(deepest, centre.y - local.y)
	for lake in lakes:
		if not is_instance_valid(lake):
			continue
		var cylinder := lake.mesh as CylinderMesh
		var radius := maxf(cylinder.top_radius, cylinder.bottom_radius) * lake.global_basis.get_scale().x
		var at := lake.global_position
		if Vector2(ground.x - at.x, ground.z - at.z).length() < radius:
			deepest = maxf(deepest, at.y + cylinder.height * 0.5 - ground.y)
	return deepest if deepest > -INF else 0.0
