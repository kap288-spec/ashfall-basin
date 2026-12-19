extends "res://scenes/ui/notebook/notebook_tab.gd"
## Cal's journal notes by day: the days on the left, that day's notes in
## handwriting on the right.

var selected_day: int = -1


func refresh() -> void:
	_clear()
	var by_day: Dictionary[int, Array] = {}
	for n in Notebook.notes:
		var day := int(n.get("day", 1))
		if not by_day.has(day):
			by_day[day] = []
		by_day[day].append(str(n.get("text", "")))
	var days: Array[int] = []
	days.assign(by_day.keys())
	days.sort()
	if selected_day not in days:
		selected_day = days[-1] if not days.is_empty() else -1
	left.add_child(PageKit.heading("Journal"))
	left.add_child(PageKit.subheading("Cal's notes, day by day"))
	left.add_child(PageKit.rule())
	if days.is_empty():
		left.add_child(PageKit.note("Nothing written yet."))
		return
	for day in days:
		var count: int = by_day[day].size()
		left.add_child(PageKit.list_row("Day %d" % day, "%d note%s" % [count, "" if count == 1 else "s"],
			UIStyle.INK_FAINT, day == selected_day, _select.bind(day), 16))
	right.add_child(PageKit.heading("Day %d" % selected_day, 24))
	right.add_child(PageKit.rule(120))
	right.add_child(PageKit.gap(4))
	for text: Variant in by_day[selected_day]:
		var line := UIStyle.label(str(text), UIStyle.ink(18, Color("2b3a55"), "hand"), true)
		var pad := MarginContainer.new()
		pad.add_theme_constant_override(&"margin_bottom", 6)
		pad.add_child(line)
		right.add_child(pad)


func _select(day: int) -> void:
	selected_day = day
	refresh.call_deferred()
