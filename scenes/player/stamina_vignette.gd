class_name StaminaVignette
extends ColorRect
## Darkens the edges of the screen as stamina runs low, instead of a bar.

@export var stamina: Stamina
## The vignette starts to show below this stamina ratio.
@export var start_ratio: float = 0.35
@export var max_intensity: float = 0.55

var _intensity: float = 0.0


func _process(delta: float) -> void:
	var target := clampf((start_ratio - stamina.ratio) / start_ratio, 0.0, 1.0) * max_intensity
	_intensity = move_toward(_intensity, target, delta * 0.8)
	(material as ShaderMaterial).set_shader_parameter(&"intensity", _intensity)
	visible = _intensity > 0.001
