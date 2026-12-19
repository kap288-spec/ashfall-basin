class_name Animals
extends RefCounted
## Builds every animal of the basin in code (no scene files):
## `Animals.create("grizzly")` returns a ready node to add to the world, then
## place it and call setup() (the Spawner does both).
##
## Single animals are Animal (CharacterBody3D) nodes; "wolf_pack", "elk",
## "mountain_goat" and "raven_flock" are AnimalGroup holders with their
## members as children; "bats" is a BatSwarm.

const KINDS: Array[String] = [
	"grizzly", "black_bear", "cougar", "wolf", "wolf_pack", "elk", "moose", "raven_flock",
	"mule_deer", "wolverine", "rattlesnake", "mountain_goat", "bats",
]


## A new animal, herd, pack or flock of `kind`, or null for an unknown kind.
static func create(kind: String) -> Node3D:
	var node: Node3D = null
	match kind:
		"grizzly", "m31", "M-31":
			node = Grizzly.new()
		"black_bear":
			node = BlackBear.new()
		"cougar":
			node = Cougar.new()
		"wolf":
			node = Wolf.new(["wolf_grey", "wolf_grey", "wolf_black", "wolf_pale"].pick_random())
		"wolf_pack":
			node = WolfPack.new()
		"elk":
			node = Herd.new("elk")
		"bull_elk":
			node = Elk.new(true)
		"moose":
			node = Moose.new()
		"raven_flock", "ravens":
			node = RavenFlock.new()
		"mule_deer":
			node = MuleDeer.new()
		"wolverine":
			node = Wolverine.new()
		"rattlesnake":
			node = Rattlesnake.new()
		"mountain_goat":
			node = Herd.new("mountain_goat")
		"bats":
			node = BatSwarm.new()
		_:
			push_warning("Animals: unknown kind '%s'" % kind)
			return null
	node.name = kind.to_pascal_case()
	return node


## Every kind create() knows.
static func kinds() -> PackedStringArray:
	return PackedStringArray(KINDS)
