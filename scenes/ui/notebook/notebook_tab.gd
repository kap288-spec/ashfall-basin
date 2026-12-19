extends Control
## One notebook tab: a left and a right page column. Subclasses fill them in
## refresh(), which the notebook calls whenever the tab is shown or the
## notebook's contents change while it is open.

const UIStyle := preload("res://scenes/ui/common/ui_style.gd")
const PageKit := preload("res://scenes/ui/notebook/page_kit.gd")

var left: VBoxContainer
var right: VBoxContainer


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parts := PageKit.spread()
	var spread_box: HBoxContainer = parts[0]
	left = parts[1]
	right = parts[2]
	add_child(spread_box)


## Rebuilds both pages from the autoloads.
func refresh() -> void:
	pass


func _clear() -> void:
	PageKit.clear(left)
	PageKit.clear(right)
