extends "res://scenes/ui/notebook/notebook_tab.gd"
## The notebook's questions. Pick one on the left; on the right, choose an
## answer once its evidence is found. Answers are final: the chosen one is
## locked in and marked right or wrong.

var selected: String = ""
## The question answered just now, for the feedback line.
var _just_answered: String = ""


func refresh() -> void:
	_clear()
	var questions := Content.questions()
	if selected == "" and not questions.is_empty():
		selected = _first_open(questions)
	left.add_child(PageKit.heading("Questions"))
	left.add_child(PageKit.subheading("Answers are final. Gather the evidence first."))
	left.add_child(PageKit.rule())
	if questions.is_empty():
		left.add_child(PageKit.note("No questions yet."))
	for q: Dictionary in questions:
		var id := str(q.get("id", ""))
		var status := _status(q)
		var tag_color := UIStyle.FOREST if status == "solved" else (UIStyle.RUST if status == "wrong" else UIStyle.INK_FAINT)
		var tag_text := "" if status == "open" else status
		left.add_child(PageKit.list_row(str(q.get("text", id)), tag_text, tag_color, id == selected, _select.bind(id), 15))
	for q: Dictionary in questions:
		if str(q.get("id", "")) == selected:
			_show_question(q)


func _show_question(q: Dictionary) -> void:
	var id := str(q.get("id", ""))
	right.add_child(PageKit.heading(str(q.get("text", id)), 23))
	right.add_child(PageKit.rule(120))
	right.add_child(PageKit.gap(4))
	var given := str(Notebook.answers.get(id, ""))
	for a: Dictionary in q.get("answers", []):
		var answer_id := str(a.get("id", ""))
		right.add_child(_answer_row(q, answer_id, str(a.get("text", answer_id)), given))
	if given != "":
		var correct := given == str(q.get("correct", ""))
		var line := PageKit.body("That fits the evidence." if correct else "That doesn't fit the evidence.", 16,
			UIStyle.FOREST if correct else UIStyle.RUST)
		line.label_settings.font = UIStyle.serif(400, true)
		right.add_child(PageKit.gap(4))
		right.add_child(line)
		if _just_answered == id:
			line.modulate.a = 0.0
			line.create_tween().tween_property(line, "modulate:a", 1.0, 0.6)
			_just_answered = ""


func _answer_row(q: Dictionary, answer_id: String, text: String, given: String) -> Control:
	var locked := given != ""
	var available := Notebook.can_answer(q, answer_id)
	var is_given := given == answer_id
	var correct := answer_id == str(q.get("correct", ""))
	var row := PanelContainer.new()
	var fill := Color(UIStyle.PARCHMENT_DEEP, 0.85)
	var border := Color(UIStyle.PARCHMENT_EDGE, 0.9)
	if is_given:
		fill = Color(UIStyle.FOREST, 0.16) if correct else Color(UIStyle.RUST, 0.14)
		border = UIStyle.FOREST if correct else UIStyle.RUST
	elif locked or not available:
		fill = Color(UIStyle.PARCHMENT_DEEP, 0.35)
		border = Color(UIStyle.PARCHMENT_EDGE, 0.4)
	var normal := UIStyle.box(fill, 7, border, 2 if is_given else 1, 9)
	normal.content_margin_left = 14
	row.add_theme_stylebox_override(&"panel", normal)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var ink := UIStyle.INK if (available and not locked) or is_given else UIStyle.INK_FAINT
	var label := UIStyle.label(text, UIStyle.ink(17, ink, "serif", 700 if is_given else 400), true)
	col.add_child(label)
	if is_given:
		col.add_child(PageKit.tag("Your answer  ·  right" if correct else "Your answer  ·  wrong",
			UIStyle.FOREST if correct else UIStyle.RUST))
	elif not available and not locked:
		col.add_child(UIStyle.label("needs more evidence", UIStyle.ink(13, UIStyle.INK_FAINT, "serif", 400, true)))
	if available and not locked:
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var hover := UIStyle.box(Color("d9e0c9"), 7, UIStyle.FOREST, 1, 9)
		hover.content_margin_left = 14
		row.mouse_entered.connect(func() -> void: row.add_theme_stylebox_override(&"panel", hover))
		row.mouse_exited.connect(func() -> void: row.add_theme_stylebox_override(&"panel", normal))
		row.gui_input.connect(func(event: InputEvent) -> void:
			var click := event as InputEventMouseButton
			if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
				row.accept_event()
				_answer(str(q.get("id", "")), answer_id))
	else:
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override(&"margin_bottom", 2)
	wrap.add_child(row)
	return wrap


func _answer(question_id: String, answer_id: String) -> void:
	if Notebook.answers.has(question_id):
		return
	_just_answered = question_id
	Notebook.answer(question_id, answer_id)
	refresh.call_deferred()


func _status(q: Dictionary) -> String:
	var given := str(Notebook.answers.get(q.get("id", ""), ""))
	if given == "":
		return "open"
	return "solved" if given == str(q.get("correct", "")) else "wrong"


func _first_open(questions: Array) -> String:
	for q: Dictionary in questions:
		if _status(q) == "open":
			return str(q.get("id", ""))
	return str((questions[0] as Dictionary).get("id", ""))


func _select(id: String) -> void:
	selected = id
	refresh.call_deferred()
