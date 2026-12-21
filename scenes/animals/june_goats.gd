class_name JuneGoats
extends AnimalGroup
## June Whitlock's goats in their paddock (GoatPen) behind her gate: the same
## seven every day, five does of mixed coats and two kids (ROSTER). They
## graze, wander, lie down and bleat, come to the fence to look at Cal, and
## scatter across the pen together when Cal runs at it or makes a racket.
## Tame farm animals: never a threat, never out of the pen (see FarmGoat).

## Each goat's look (FarmGoatLook): white, caramel, pied black and white,
## brown and black does, a pied kid and a black kid; small horns, horn buds
## or none; two Nubian-type does and the black kid with floppy ears.
const ROSTER: Array[Dictionary] = [
	{"coat": "white", "main": Color("ebe5d8"), "horns": 0.5, "horn": Color("a89470"),
		"ears": &"erect", "size": 0.84, "stocky": 0.6},
	{"coat": "caramel", "main": Color("b9763f"), "second": Color("6a3f22"),
		"areas": Vector4(0.0, 0.0, 0.7, 0.0), "horns": 0.0, "hoof": Color("3b322c"), "skin": Color("5a4034"),
		"ears": &"lop", "size": 0.87, "stocky": 0.5},
	{"coat": "pied", "main": Color("ece6da"), "second": Color("1d1a18"),
		"patches": Vector3(0.44, 5.0, 7.0), "horns": 0.4, "horn": Color("8e7a5c"), "hoof": Color("3a3330"),
		"beard": 0.45, "ears": &"erect", "size": 0.8, "stocky": 0.7},
	{"coat": "brown", "main": Color("6c3a22"), "second": Color("261a14"),
		"areas": Vector4(0.8, 0.0, 1.0, 0.6), "horns": 0.0, "hoof": Color("2e2622"), "skin": Color("3e302a"),
		"beard": 0.5, "ears": &"lop", "size": 0.88, "stocky": 0.6},
	{"coat": "black", "main": Color("231e1c"), "horns": 0.6, "horn": Color("6e6052"), "hoof": Color("252020"),
		"skin": Color("2e2826"), "beard": 0.6, "ears": &"erect", "size": 0.82, "stocky": 0.8},
	{"coat": "pied_kid", "main": Color("eee8dc"), "second": Color("8a5431"),
		"patches": Vector3(0.42, 6.0, 3.0), "horns": 0.15, "horn": Color("b4a07c"),
		"ears": &"erect", "kid": true, "size": 0.52, "stocky": 0.3},
	{"coat": "black_kid", "main": Color("27211e"), "second": Color("ece4d4"),
		"areas": Vector4(0.7, 0.0, 0.0, 0.0), "horns": 0.0, "hoof": Color("2a2422"), "skin": Color("333030"),
		"ears": &"lop", "kid": true, "size": 0.5, "stocky": 0.3},
]
## Shortest gap between two bleats from the herd (seconds).
const BLEAT_GAP := 7.0

var pen: GoatPen
var _quiet: float = 0.0


func _init(p_pen: GoatPen = null) -> void:
	kind = "farm_goats"
	id = "june_goats"
	pen = p_pen


func _ready() -> void:
	# Upright and unturned whatever the pen's turn: the goats' motor takes
	# their rotation.y as a world heading.
	top_level = true
	global_transform = Transform3D(Basis.IDENTITY, pen.global_position if pen else global_position)
	super()


func _process(delta: float) -> void:
	super(delta)
	_quiet = maxf(_quiet - delta, 0.0)


func _spawn_members() -> void:
	var spots: Array[Vector3] = []
	for i in ROSTER.size():
		var goat := FarmGoat.new(ROSTER[i])
		goat.name = "Goat%d" % (i + 1)
		goat.pen = pen
		goat.herd = self
		goat.in_pen_spot = _free_spot(spots)
		spots.append(goat.in_pen_spot)
		goat.snap_from_above = true
		goat.alarmed.connect(_on_alarm)
		add_member(goat, to_local(goat.in_pen_spot) if is_inside_tree() else goat.in_pen_spot)


## A spot in the pen at least a goat's length from the others.
func _free_spot(taken: Array[Vector3]) -> Vector3:
	var best := global_position if is_inside_tree() else Vector3.ZERO
	if pen == null:
		return best + Vector3(randf_range(-3.0, 3.0), 0.0, randf_range(-3.0, 3.0))
	for attempt in 12:
		var p := pen.random_spot()
		var clear := true
		for q in taken:
			if AnimalGroup.flat(p - q).length() < 1.6:
				clear = false
				break
		best = p
		if clear:
			break
	return best


## True if a goat may bleat now: the herd doesn't all bleat at once, and
## keeps quiet while someone is talking.
func may_bleat() -> bool:
	if _quiet > 0.0 or DialogueRunner.is_running():
		return false
	_quiet = BLEAT_GAP + randf() * 8.0
	return true


## One goat took fright: they all trot off to the far side of the pen.
func _on_alarm(from: Vector3) -> void:
	if not first_hearing(from, &"alarm", 3.0):
		return
	for m: Node3D in living():
		(m as FarmGoat).alarm(from)


func photo_subjects() -> PackedStringArray:
	return PackedStringArray(["goat", "farm_goat"])
