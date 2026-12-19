class_name Grizzly
extends Bear
## M-31, "the Basin Boar": a big male grizzly made bold by bait piles. Huge,
## shoulder-humped, dish-faced and silver-tipped. Follows Bear's state
## table; it guards its food (feeding) and notices Cal from further off.


func _init() -> void:
	super()
	kind = "grizzly"
	model = "grizzly"
	walk_speed = 1.3
	run_speed = 11.0
	charge_speed = 12.5
	notice_range = 40.0
	feeding_notice_range = 48.0
	stress_range = 22.0
	charge_range = 12.0
	contact_range = 2.0
	photo_names = PackedStringArray(["bear"])


func default_state() -> StringName:
	return &"unaware"
