class_name CardGlow
extends ColorRect
## The bright border of a reward card that raises a held skill to a higher tier. It glows for as long as the card is
## shown: the halo swells and fades and two lights run round the edge, on real time, so slow time and a paused game
## do not touch it. Reduced motion holds it still and bright. It reaches over the card's edge on every side.

@export var margin := 28.0
## Seconds of one swell, and of one round of the running lights.
@export var swell_time := 1.1
@export var round_time := 2.4
## How far the tier's colour is lifted toward white.
@export var lift := 0.15

var _reduced_motion := false


func _ready() -> void:
	material = material.duplicate()
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			_reduced_motion = value == true)
	resized.connect(_fit)
	visibility_changed.connect(func() -> void: set_process(is_visible_in_tree()))
	_fit()
	set_process(is_visible_in_tree())


## Glows in the colour of the tier the card raises the skill to.
func light(tier: int) -> void:
	(material as ShaderMaterial).set_shader_parameter(&"glow_color", TierRing.color(tier).lerp(Color.WHITE, lift))
	show()
	_process(0.0)


## 0..1 through the swell.
func pulse() -> float:
	return 1.0 if _reduced_motion else 0.5 - 0.5 * cos(TAU * TimeManager.real_time / swell_time)


func _process(_delta: float) -> void:
	var mat := material as ShaderMaterial
	mat.set_shader_parameter(&"pulse", pulse())
	mat.set_shader_parameter(&"turn", fposmod(TimeManager.real_time / round_time, 1.0))
	mat.set_shader_parameter(&"run_light", 0.0 if _reduced_motion else 1.0)


func _fit() -> void:
	(material as ShaderMaterial).set_shader_parameter(&"rect_size", size)
	(material as ShaderMaterial).set_shader_parameter(&"margin", margin)
