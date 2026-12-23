extends SceneTree
## Co-op stage 3 check (docs/coop-plan.md): three headless games on day 3.
## scripts/tools/coop_party_check.sh runs it. Every game checks the world is
## set up for three (two quads, a second bunk); Cal drives the first quad
## with Crew1 behind, Crew2 drives the second; they park and get off; Cal
## finishes the day's tasks; all three lie down in the research cabin (two
## bunks: Cal and Crew1 in the first, Crew2 in the second) and every game
## must reach day 4 with everyone up again. Each game prints QPOS lines (the
## script compares them) and PASS or FAIL. Scratch saves only.
var t := 0.0
var started := false
var role := ""
var crew_index := 0
var phase := 0
var phase_t := 0.0
var next_status := 4.0
var failures: Array[String] = []
var start_spots: Array[Vector3] = []


func _process(delta: float) -> bool:
	t += delta
	if not started:
		started = true
		var coop := root.get_node("/root/Coop")
		role = str(coop.call("arg", "role"))
		crew_index = int(coop.call("arg", "index"))
		root.get_node("/root/SaveSystem").set("path", "user://coopcheck_scratch_%s.json" % role)
		coop.set("save_path", "user://coopcheck_scratch_coop.json")
		root.get_node("/root/DialogueRunner").connect("choices_offered", func(_c: Array, _t: float) -> void:
			var dr := root.get_node("/root/DialogueRunner")
			if dr.call("chooser_is_me"):
				(func() -> void: dr.call("choose", 0)).call_deferred())
		change_scene_to_file("res://scenes/ui/main_menu.tscn")
		return false
	if t > 420.0:
		print("TIMEOUT[%s] phase %d" % [role, phase])
		quit(1)
		return false
	var game := current_scene
	if game == null or not game.has_node("CoopSession"):
		if t > 90.0:
			print("FAIL[%s] no co-op game after 90 s" % role)
			quit(1)
		return false
	var gs := root.get_node("/root/GameState")
	var tm := root.get_node("/root/TaskManager")
	var dr := root.get_node("/root/DialogueRunner")
	var coop := root.get_node("/root/Coop")
	var keeper: Node = game.get("quad_keeper")
	if t >= next_status:
		next_status = t + 4.0
		print("STATUS[%s] t=%.0f phase=%d day=%s busy=%s players=%d party=%s quads=%d seats=%s asleep=%s sleepers=%s riding=%s" % [
			role, t, phase, gs.get("day"), game.get("_busy"), coop.call("count"), game.get("party_size"),
			(keeper.get("quads") as Array).size(), keeper.call("seats_table"), game.get("asleep"),
			game.get("sleepers"), keeper.get("riding")])
	if game.get("_busy") or int(gs.get("day")) < 3:
		return false
	phase_t += delta
	var quads: Array = keeper.get("quads")
	match phase:
		0:
			# The morning settles: every player in, no dialogue running.
			if phase_t > 5.0 and not dr.call("is_running") and int(coop.call("count")) >= 3:
				_check(int(game.get("party_size")) == 3, "the world is set up for three")
				_check(quads.size() == 2, "two quads for three players (%d)" % quads.size())
				var berths: Array = game.get("builder").call("berths", "cabin_bed")
				_check(berths.size() == 4, "two bunks, four berths (%d)" % berths.size())
				var labels := []
				for q: Node in quads:
					start_spots.append((q as Node3D).global_position)
					labels.append(q.get("map_label"))
				print("QUADS[%s] %s at %s" % [role, labels, start_spots])
				_next("the world fits the party")
		1:
			if role == "host" and phase_t > 1.0 and phase_t - delta <= 1.0:
				_check(bool(keeper.call("get_on_quad", quads[0])), "Cal gets on the first quad")
			if role == "crew1" and phase_t > 3.0 and phase_t - delta <= 3.0:
				keeper.call("get_on_quad", quads[0])
			if role == "crew2" and phase_t > 3.0 and phase_t - delta <= 3.0:
				keeper.call("get_on_quad", quads[1])
			if phase_t > 7.0:
				var names := _seat_names(keeper)
				_check(names == {0: ["Cal", "Crew1"], 1: ["Crew2", ""]}, "the seats on %s's game: %s" % [role, names])
				var mine := {"host": [0, 0], "crew1": [0, 1], "crew2": [1, 0]}
				var want: Array = mine.get(role, [-1, -1])
				_check(bool(keeper.get("riding")) and quads.find(keeper.get("ride")) == int(want[0])
					and int(keeper.get("seat")) == int(want[1]), "%s sits where they asked" % role)
				_next("on the quads")
		2:
			# The drivers go forward for three seconds, then stop.
			var driving := role == "host" or role == "crew2"
			if driving:
				if phase_t < 3.0:
					Input.action_press(&"move_forward")
				else:
					Input.action_release(&"move_forward")
			if phase_t > 7.0:
				for i in quads.size():
					var moved := (quads[i] as Node3D).global_position.distance_to(start_spots[i])
					_check(moved > 6.0, "quad %d moved on %s's game (%.1f m)" % [i, role, moved])
				if role == "crew1":
					var player: Node3D = game.get("player")
					var back: Node3D = quads[0].get("back_seat")
					var gap := Vector2(player.global_position.x - back.global_position.x,
						player.global_position.z - back.global_position.z).length()
					_check(gap < 0.5, "Crew1 rode along behind Cal (%.2f m)" % gap)
				_print_quads()
				_next("drove off")
		3:
			if phase_t > 0.5 and phase_t - delta <= 0.5:
				keeper.call("get_off")
			if phase_t > 6.0:
				_check(not bool(keeper.get("riding")), "%s got off" % role)
				_check((keeper.call("seats_table") as Dictionary).is_empty(), "every seat free on %s's game" % role)
				for q: Node in quads:
					_check(not bool(q.get("remote")), "a parked quad isn't following anyone")
				_print_quads()
				_next("parked")
		4:
			# Cal finishes the day's tasks (as F6 would), then waits for the
			# crew's games to hear.
			if role == "host":
				for i in 40:
					if bool(tm.call("all_done")):
						break
					game.call("_debug_complete_step")
			if phase_t > 5.0:
				_check(bool(tm.call("all_done")), "the day's tasks are done on %s's game" % role)
				_check(bool(tm.call("would_count", "interact", {"target": "cabin_bed"})),
					"the bunk would end the day on %s's game" % role)
				_next("tasks done")
		5:
			# Into the bunks one by one: Cal, then Crew1, then Crew2 in the
			# second bunk.
			var builder: Node = game.get("builder")
			var when := {"host": 1.0, "crew1": 3.0, "crew2": 7.0}
			var at := float(when.get(role, 99.0))
			if phase_t > at and phase_t - delta <= at:
				var bed: Node = builder.get("fixtures")["cabin_bed"]
				if role == "crew2":
					bed = builder.call("anchor_of", "research_cabin", "Anchor_bunk2").get_node("Bunk2/Sleep")
				_check(bool(game.call("_try_sleep", bed)), "%s lies down" % role)
				var berth: Dictionary = game.get("_berth")
				print("BERTH[%s] %s" % [role, berth.get("index", -1)])
				var want := {"host": 0, "crew1": 1, "crew2": 2}
				_check(int(berth.get("index", -1)) == int(want[role]), "%s has berth %s" % [role, want[role]])
			if phase_t > 5.5 and phase_t - delta <= 5.5:
				var sleepers: Dictionary = game.get("sleepers")
				_check(sleepers.size() == 2, "two asleep on %s's game (%d)" % [role, sleepers.size()])
				if role != "crew2":
					_check(bool(game.get("asleep")), "%s is lying down, waiting" % role)
					var status: Label = game.get("ui").get("_rest_status")
					_check(status.visible and status.text.contains("Crew2"), "waiting for Crew2: '%s'" % status.text)
				else:
					_check(int(gs.get("day")) == 3, "no one's slept yet")
			if int(gs.get("day")) == 4:
				_next("slept: day 4")
		6:
			if phase_t > 4.0:
				_check(not bool(game.get("asleep")), "%s is up on day 4" % role)
				_check((game.get("sleepers") as Dictionary).is_empty(), "nobody lying down on day 4")
				_check(game.get("player").get("seat") == null, "%s is on their feet" % role)
				_check(int(game.get("party_size")) == 3 and quads.size() == 2, "still set up for three")
				print("%s[%s] %s" % ["PASS" if failures.is_empty() else "FAIL", role, failures])
				phase += 1
				# The host stays a little longer, so the crew's games finish first.
				if role != "host":
					quit(0 if failures.is_empty() else 1)
		7:
			if phase_t > 10.0:
				quit(0 if failures.is_empty() else 1)
	return false


func _check(ok: bool, what: String) -> void:
	print("%s[%s] %s" % ["OK" if ok else "BAD", role, what])
	if not ok:
		failures.append(what)


func _next(what: String) -> void:
	print("PHASE[%s] %d %s at t=%.1f" % [role, phase, what, t])
	phase += 1
	phase_t = 0.0


## {quad index: [driver's name, passenger's name]} ("" for an empty seat).
func _seat_names(keeper: Node) -> Dictionary:
	var coop := root.get_node("/root/Coop")
	var out := {}
	var table: Dictionary = keeper.call("seats_table")
	for index: int in table:
		var pair: Array = table[index]
		out[index] = [coop.call("name_of", int(pair[0])) if int(pair[0]) != 0 else "",
			coop.call("name_of", int(pair[1])) if int(pair[1]) != 0 else ""]
	return out


func _print_quads() -> void:
	var spots := []
	for q: Node in current_scene.get("quad_keeper").get("quads"):
		var at := (q as Node3D).global_position
		spots.append("%.2f,%.2f" % [at.x, at.z])
	print("QPOS[%s] phase=%d %s" % [role, phase, " ".join(spots)])
