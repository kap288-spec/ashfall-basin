extends "res://scenes/ui/notebook/notebook_tab.gd"
## The Ashfall pack (data/pack.json): the six collared wolves with what each
## one is and its latest status on the left; the chosen wolf's role, notes
## and status on the right. Statuses follow the clues and flags found.

const STATUS_COLORS: Dictionary[String, Color] = {
	"alive": Color("4a6b4c"), "mortality": Color("b0552f"), "collar dark": Color("8a6a2a"),
	"killed": Color("7a2a22"),
}

var selected: String = ""


func refresh() -> void:
	_clear()
	var pack := Content.pack()
	var wolves: Array = pack.get("wolves", [])
	if wolves.is_empty():
		return
	if selected == "" or not wolves.any(func(w: Dictionary) -> bool: return w.get("id", "") == selected):
		selected = str((wolves[0] as Dictionary).get("id", ""))
	left.add_child(PageKit.heading(str(pack.get("title", "The pack"))))
	left.add_child(PageKit.subheading("%d collared wolves" % wolves.size()))
	left.add_child(PageKit.rule())
	for wolf: Dictionary in wolves:
		var id := str(wolf.get("id", ""))
		var status := Content.wolf_status(wolf)
		var tag := str(status.get("tag", ""))
		left.add_child(PageKit.list_row("%s  ·  %s" % [id, str(wolf.get("role", ""))], tag, status_color(tag),
			id == selected, _select.bind(id), 15))
	left.add_child(PageKit.gap(6))
	left.add_child(PageKit.note(str(pack.get("intro", ""))))
	for wolf: Dictionary in wolves:
		if str(wolf.get("id", "")) != selected:
			continue
		var status := Content.wolf_status(wolf)
		var tag := str(status.get("tag", ""))
		if tag != "":
			right.add_child(PageKit.tag(tag, status_color(tag)))
		right.add_child(PageKit.heading(selected, 28))
		right.add_child(PageKit.subheading(str(wolf.get("role", ""))))
		right.add_child(PageKit.rule(120))
		right.add_child(PageKit.gap(2))
		right.add_child(PageKit.body(str(wolf.get("about", "")), 17))
		right.add_child(PageKit.gap(8))
		right.add_child(PageKit.body(str(status.get("text", "")), 17, UIStyle.INK_SOFT))


static func status_color(tag: String) -> Color:
	return STATUS_COLORS.get(tag, UIStyle.INK_SOFT)


func _select(id: String) -> void:
	selected = id
	refresh.call_deferred()
