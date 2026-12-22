extends "res://scenes/ui/notebook/notebook_tab.gd"
## Today's tasks and their steps (done ones struck through, the live one
## marked) on the left; today at a glance on the right.


func refresh() -> void:
	_clear()
	var day_data := TaskManager.day_data
	var day := int(day_data.get("day", GameState.day))
	var title := "Day %d" % day
	if str(day_data.get("date", "")) != "":
		title += "  ·  " + str(day_data["date"])
	left.add_child(PageKit.heading(title))
	if str(day_data.get("subtitle", "")) != "":
		left.add_child(PageKit.subheading(str(day_data["subtitle"])))
	left.add_child(PageKit.rule())
	left.add_child(PageKit.gap(4))
	var tasks := TaskManager.tasks()
	if tasks.is_empty():
		left.add_child(PageKit.note("No tasks today."))
	for task: Dictionary in tasks:
		left.add_child(_task_block(task))

	right.add_child(PageKit.heading("Today"))
	right.add_child(PageKit.rule())
	right.add_child(PageKit.gap(4))
	var next := TaskManager.next_objective()
	if next != "":
		right.add_child(PageKit.tag("Next", UIStyle.FOREST))
		right.add_child(PageKit.body(next, 18))
		right.add_child(PageKit.gap(8))
	var end: Dictionary = day_data.get("end", {})
	if str(end.get("text", "")) != "" and next != str(end["text"]):
		right.add_child(PageKit.tag("To end the day", UIStyle.SLATE))
		right.add_child(PageKit.body(str(end["text"]), 16, UIStyle.INK_SOFT))
		right.add_child(PageKit.gap(8))
	right.add_child(PageKit.rule())
	right.add_child(PageKit.gap(2))
	var today_bearings := 0
	for b in Notebook.bearings:
		if int(b.get("day", 0)) == GameState.day:
			today_bearings += 1
	for pair: Array in [["Time", TimeOfDay.format_clock(TimeOfDay.hour)], ["Clues found", str(Notebook.clues.size())],
			["Photos", str(Notebook.photos.size())], ["Bearings today", str(today_bearings)],
			["Questions solved", "%d of %d" % [_solved(), Content.questions().size()]]]:
		right.add_child(_fact(str(pair[0]), str(pair[1])))


func _task_block(task: Dictionary) -> Control:
	var done := TaskManager.is_task_done(task)
	# A task waiting on others ("after") has no live step yet.
	var current := int(TaskManager.progress.get(task.get("id", ""), 0)) if TaskManager.is_task_open(task) else -1
	var text := UIStyle.rich(17)
	var title := UIStyle.escape(str(task.get("text", "")))
	if done:
		text.append_text("[color=#%s][s]%s[/s][/color]  [color=#%s][font_size=13]done[/font_size][/color]" % [
			UIStyle.INK_FAINT.to_html(false), title, UIStyle.FOREST.to_html(false)])
	else:
		text.append_text("[b]%s[/b]" % title)
	var steps: Array = task.get("steps", [])
	for i in steps.size():
		var step: Dictionary = steps[i]
		var step_text := UIStyle.escape(str(step.get("text", "")))
		text.append_text("\n[font_size=15]")
		if done or i < current:
			text.append_text("[color=#%s]   –  [s]%s[/s][/color]" % [UIStyle.INK_FAINT.to_html(false), step_text])
		elif i == current:
			text.append_text("[color=#%s]   ›  [/color][color=#%s]%s[/color]" % [UIStyle.RUST.to_html(false),
				UIStyle.INK.to_html(false), step_text])
		else:
			text.append_text("[color=#%s]   –  %s[/color]" % [UIStyle.INK_SOFT.to_html(false), step_text])
		text.append_text("[/font_size]")
	var box := MarginContainer.new()
	box.add_theme_constant_override(&"margin_bottom", 10)
	box.add_child(text)
	return box


func _fact(caption: String, value: String) -> Control:
	var row := HBoxContainer.new()
	var n := UIStyle.label(caption, UIStyle.ink(15, UIStyle.INK_SOFT, "serif", 400, true))
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(n)
	row.add_child(UIStyle.label(value, UIStyle.ink(15, UIStyle.INK, "serif", 700)))
	return row


func _solved() -> int:
	var count := 0
	for q: Dictionary in Content.questions():
		var answer := str(Notebook.answers.get(q.get("id", ""), ""))
		if answer != "" and answer == str(q.get("correct", "")):
			count += 1
	return count
