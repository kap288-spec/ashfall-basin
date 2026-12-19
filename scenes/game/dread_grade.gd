class_name DreadGrade
extends CanvasLayer
## The game's colour grade: a full-screen pass over the 3D view, under the
## UI. Follows ThreatDirector: as an animal grows stressed or charges, the
## picture drains of colour and the vignette closes in and beats.

const SHADER := preload("res://art/shaders/painterly/dread_grade.gdshader")
## How far each threat level (0 calm .. 3 charging) pushes the grade.
const LEVEL_DREAD: Array[float] = [0.0, 0.25, 0.6, 1.0]

## Extra dread for story moments, added to the threat (0..1).
var story_dread: float = 0.0

var _material := ShaderMaterial.new()
var _dread: float = 0.0


func _ready() -> void:
	layer = 1
	_material.shader = SHADER
	var rect := ColorRect.new()
	rect.name = "Grade"
	rect.material = _material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(rect)


func _process(delta: float) -> void:
	var level := clampi(ThreatDirector.level, 0, LEVEL_DREAD.size() - 1)
	var target := LEVEL_DREAD[level]
	if ThreatDirector.predator_near:
		target = maxf(target, 0.12)
	target = clampf(target + story_dread, 0.0, 1.0)
	# Dread rises quickly and fades slowly.
	var rate := 2.5 if target > _dread else 0.35
	_dread = move_toward(_dread, target, rate * delta)
	_material.set_shader_parameter(&"dread", _dread)


## The current dread, 0 calm .. 1 an animal charging.
func current() -> float:
	return _dread


## Sets a shader parameter, e.g. for interiors or night.
func set_param(param: StringName, value: Variant) -> void:
	_material.set_shader_parameter(param, value)
