extends SceneTree
## Co-op check (docs/coop-plan.md): several headless games acting out the
## start of day 1 together. scripts/tools/coop_check.sh runs it; by hand:
##   godot --headless --path . -s scripts/tools/coop_check.gd -- --role=host --host --players=2 --name=Cal --port=24690
##   godot --headless --path . -s scripts/tools/coop_check.gd -- --role=crew --index=1 --join --name=Ana --port=24690
## The first crew member walks to June's gate, talks to June (making the
## choices) and reads the logbook; Cal walks to the cabin. Every game then
## checks it has the same progress and clues, and prints PASS or FAIL.
## `--quit_at=S` leaves the session after S seconds. Scratch saves only.
var t := 0.0
var started := false
var role := ""
var lines := 0
var phase := 0
var phase_t := 0.0
var next_status := 3.0
var crew_index := 0
var quit_at := 0.0
var left := false
var was_in_game := false

func _process(delta: float) -> bool:
	t += delta
	if not started:
		started = true
		var coop := root.get_node("/root/Coop")
		role = str(coop.call("arg", "role"))
		crew_index = int(coop.call("arg", "index"))
		quit_at = float(coop.call("arg", "quit_at"))
		root.get_node("/root/SaveSystem").set("path", "user://coopcheck_scratch_%s.json" % role)
		coop.set("save_path", "user://coopcheck_scratch_coop.json")
		root.get_node("/root/DialogueRunner").connect("line", func(speaker: String, text: String, _r: bool) -> void:
			lines += 1
			if lines <= 60:
				print("LINE[%s] %s: %s" % [role, speaker, text.left(60)]))
		root.get_node("/root/DialogueRunner").connect("choices_offered", func(c: Array, _t: float) -> void:
			var dr := root.get_node("/root/DialogueRunner")
			print("CHOICES[%s] %d, chooser_is_me=%s" % [role, c.size(), dr.call("chooser_is_me")])
			if dr.call("chooser_is_me"):
				(func() -> void: dr.call("choose", 0)).call_deferred())
		change_scene_to_file("res://scenes/ui/main_menu.tscn")
		return false
	var game := current_scene
	if quit_at > 0.0 and t >= quit_at and not left:
		left = true
		print("LEAVE[%s] at t=%.0f" % [role, t])
		root.get_node("/root/Coop").call("leave")
	if left and t >= quit_at + 2.0:
		quit(0)
		return false
	if was_in_game and game != null and not game.has_node("CoopSession") and game.get("_status") != null:
		print("MENU[%s] t=%.0f status='%s' active=%s" % [role, t, game.get("_status").text, root.get_node("/root/Coop").call("is_active")])
		quit(0)
		return false
	if game == null or not game.has_node("CoopSession"):
		if t > 60.0:
			print("FAIL[%s] no co-op game after 60 s" % role)
			quit(1)
		return false
	was_in_game = true
	var gs := root.get_node("/root/GameState")
	var tm := root.get_node("/root/TaskManager")
	var dr := root.get_node("/root/DialogueRunner")
	if t >= next_status:
		next_status = t + 3.0
		var avs := []
		for a in get_nodes_in_group("crew_avatar"):
			avs.append("%s@%s" % [a.get("player_name"), _v(a.global_position)])
		print("STATUS[%s] t=%.0f day=%s hour=%.2f busy=%s progress=%s clues=%d dlg=%s players=%d avatars=%s me=%s" % [
			role, t, gs.get("day"), root.get_node("/root/TimeOfDay").get("hour"), game.get("_busy"),
			tm.get("progress"), (root.get_node("/root/Notebook").get("clues") as Array).size(),
			dr.get("current_id"), root.get_node("/root/Coop").call("count"), avs, _v(game.get("player").global_position)])
	if game.get("_busy") or int(gs.get("day")) < 1:
		return false
	phase_t += delta
	var player: Node3D = game.get("player")
	match phase:
		0:
			if phase_t > 4.0 and not dr.call("is_running"):
				_next("morning is quiet")
		1:
			if role.begins_with("crew") and crew_index == 1:
				_go(game, "june_gate")
			_next("crew to june_gate")
		2:
			if phase_t > 3.0:
				if role.begins_with("crew") and crew_index == 1:
					var june: Node = game.get("spawner").get("nodes").get("june")
					var use := june.get_node_or_null("Use") if june else null
					print("ACT[%s] talk to June: %s" % [role, use != null])
					if use:
						use.call("use")
				_next("talk to june")
		3:
			if phase_t > 3.0 and not dr.call("is_running"):
				if role == "host":
					_go(game, "cabin_porch")
				_next("host to cabin")
		4:
			if phase_t > 3.0:
				if role.begins_with("crew") and crew_index == 1:
					_go(game, "cabin_porch")
					var book: Node = game.get("spawner").get("nodes").get("logbook")
					var use := book.get_node_or_null("Use") if book else null
					print("ACT[%s] read the logbook: %s" % [role, use != null])
					if use:
						use.call("use")
						game.get("ui").call("close_screens")
				_next("crew reads logbook")
		5:
			# The host stays on a while, so the crew's games finish first.
			if phase_t > (22.0 if role == "host" else 6.0):
				print("DONE[%s] progress=%s clues=%s lines=%d" % [role, tm.get("progress"), root.get_node("/root/Notebook").get("clues"), lines])
				var clues: Array = root.get_node("/root/Notebook").get("clues")
				var progress: Dictionary = tm.get("progress")
				var ok := int(progress.get("reach_cabin", 0)) == 3 and int(progress.get("settle_in", 0)) >= 1 \
					and "june_mine_warning" in clues and "danny_out_aug14" in clues and lines >= 10
				print("%s[%s]" % ["PASS" if ok else "FAIL", role])
				if quit_at <= 0.0:
					quit(0)
				phase += 1
	if t > 300.0:
		print("TIMEOUT[%s]" % role)
		quit(1)
	return false

func _next(what: String) -> void:
	print("PHASE[%s] %d %s at t=%.1f" % [role, phase, what, t])
	phase += 1
	phase_t = 0.0

func _go(game: Node, place: String) -> void:
	var places := load("res://scenes/game/places.gd")
	var at: Vector3 = places.call("position", place)
	game.call("_put_player", at + Vector3(0, 0.3, 0), 0.0)

func _v(p: Vector3) -> String:
	return "(%.0f,%.0f,%.0f)" % [p.x, p.y, p.z]
