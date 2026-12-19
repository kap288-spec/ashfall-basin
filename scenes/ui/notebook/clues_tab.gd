extends "res://scenes/ui/notebook/notebook_tab.gd"
## Every clue found, newest first, on the left; the chosen clue's kind,
## title and text on the right.

const KIND_COLORS: Dictionary[String, Color] = {
	"photo": Color("7d4a74"), "document": Color("4d6a85"), "sample": Color("8a6a2a"),
	"data": Color("2f7a75"), "testimony": Color("b0552f"), "object": Color("4a6b4c"),
}

var selected: String = ""


func refresh() -> void:
	_clear()
	var found: Array[String] = Notebook.clues.duplicate()
	found.reverse()
	if selected == "" or selected not in found:
		selected = found[0] if not found.is_empty() else ""
	left.add_child(PageKit.heading("Clues"))
	left.add_child(PageKit.subheading("%d found" % found.size()))
	left.add_child(PageKit.rule())
	if found.is_empty():
		left.add_child(PageKit.note("Nothing yet. Evidence you find in the field is kept here."))
	for id in found:
		var clue := Content.clue(id)
		var kind := str(clue.get("kind", ""))
		left.add_child(PageKit.list_row(str(clue.get("title", id)), kind, kind_color(kind), id == selected,
			_select.bind(id), 15))
	if selected == "":
		return
	var chosen := Content.clue(selected)
	var chosen_kind := str(chosen.get("kind", ""))
	if chosen_kind != "":
		right.add_child(PageKit.tag(chosen_kind, kind_color(chosen_kind)))
	right.add_child(PageKit.heading(str(chosen.get("title", selected)), 24))
	right.add_child(PageKit.rule(120))
	right.add_child(PageKit.gap(2))
	right.add_child(PageKit.body(str(chosen.get("text", "")), 17))


static func kind_color(kind: String) -> Color:
	return KIND_COLORS.get(kind, UIStyle.INK_SOFT)


func _select(id: String) -> void:
	selected = id
	refresh.call_deferred()
