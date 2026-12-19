class_name Herd
extends AnimalGroup
## A herd of grazers that feed, drift and run together.
##
## - "elk": 6 to 10 cows and one bull. The bull keeps to one side of the
##   cows; in the rut he guards them (see Elk).
## - "mountain_goat": 3 or 4 goats, one of them a kid. The lead nanny holds
##   the ledge (see MountainGoat).
##
## When one animal takes fright, all of them run, and the herd gathers again
## well away from Cal.

const DRIFT_RADIUS := 50.0

var home: Vector3 = Vector3.INF
var spread: float = 14.0
var _center: Vector3 = Vector3.INF
var _drift: float = 60.0
var _calm_in: float = 0.0
var _grazers: Array[Grazer] = []


func _init(p_kind: String = "elk") -> void:
	kind = p_kind


func _spawn_members() -> void:
	match kind:
		"mountain_goat":
			spread = 6.0
			var count := randi_range(3, 4)
			for i in count:
				var goat := MountainGoat.new(i == count - 1)
				goat.holds_ledge = i == 0
				_add(goat, "Goat%d" % (i + 1))
		_:
			spread = 14.0
			for i in randi_range(6, 10):
				_add(Elk.new(false), "Cow%d" % (i + 1))
			var bull := Elk.new(true)
			_add(bull, "Bull")
			bull.herd_offset = Vector3(spread + 6.0, 0.0, randf_range(-6.0, 6.0))
			bull.position = bull.herd_offset


func _add(grazer: Grazer, node_name: String) -> void:
	grazer.name = node_name
	grazer.in_herd = true
	grazer.snap_from_above = true
	var offset := Vector3(randf_range(-spread, spread), 0.0, randf_range(-spread, spread) * 0.7)
	grazer.herd_offset = offset
	add_member(grazer, offset)
	grazer.alarmed.connect(_on_alarm)
	_grazers.append(grazer)


func _process(delta: float) -> void:
	super(delta)
	if home == Vector3.INF:
		home = global_position
		_set_center(home)
	if _calm_in > 0.0:
		_calm_in -= delta
		if _calm_in <= 0.0:
			set_state(&"unaware")
	_drift -= delta
	if _drift <= 0.0:
		_drift = randf_range(60.0, 150.0)
		var c := _center + Vector3(randf_range(-20.0, 20.0), 0.0, randf_range(-20.0, 20.0))
		if flat(c - home).length() > DRIFT_RADIUS:
			c = home + flat(c - home).normalized() * DRIFT_RADIUS
		_set_center(c)


func _set_center(c: Vector3) -> void:
	_center = c
	for g: Grazer in _grazers:
		if is_instance_valid(g):
			g.herd_center = c


## One animal took fright: the herd runs and regroups beyond Cal's reach.
func _on_alarm(from: Vector3) -> void:
	if not first_hearing(from, &"alarm", 4.0):
		return
	set_state(&"fleeing")
	var c := center()
	var away := flat(c - from)
	away = away.normalized() if away.length() > 0.5 else Vector3.FORWARD
	_set_center(c + away * 90.0)
	_drift = randf_range(90.0, 160.0)
	for g: Grazer in _grazers:
		if is_instance_valid(g):
			g.alarm(from)
	_calm_in = 12.0


func photo_subjects() -> PackedStringArray:
	var names := super()
	if kind == "elk":
		names.append("herd")
	return names
