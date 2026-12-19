class_name MuleDeer
extends Grazer
## A mule deer: big ears, black-tipped tail. It snorts and stamps when it
## spots Cal, and runs off in stiff-legged bounds (stotting).


func _init() -> void:
	super()
	kind = "mule_deer"
	model = "mule_deer"
	walk_speed = 1.0
	run_speed = 10.0
	flee_speed = 9.5
	notice_range = 40.0
	flight_range = 18.0
	sprint_range = 50.0
	alert_cue = &"snort"
	photo_names = PackedStringArray(["deer"])


func _ready() -> void:
	super()
	body.gait_style = &"bound"


func _enter_alert() -> void:
	super()
	body.pose = &"stomp"


func _tick_alert(delta: float) -> void:
	if state_time > 1.8 and body.pose == &"stomp":
		body.pose = &"alert"
	super(delta)
