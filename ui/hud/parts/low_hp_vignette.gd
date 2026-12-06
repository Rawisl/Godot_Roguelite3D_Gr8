class_name LowHpVignette
extends TextureRect
## Red glow around the screen edges while the commander is low on HP. It breathes in and out; with
## reduced flashing it holds still. Draws only from EventBus signals.

@export var edge_color := Color(0.8, 0.03, 0.03, 0.45)
## Distance from the centre, as a share of the way to the edge middle, where the red starts.
@export_range(0.0, 0.99, 0.01) var inner := 0.85
## Distance where the red reaches full strength. The corners lie at about 1.41, so past 1 the edge
## middles stay faint and the red gathers in the corners.
@export_range(1.0, 1.41, 0.01) var outer := 1.3
## One full blink, in real seconds.
@export var blink_period := 0.9
## Opacity at the faint end of the blink.
@export_range(0.0, 1.0, 0.01) var faint_alpha := 0.3

var _blink: Tween
var _low := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([inner / outer, 1.0])
	gradient.colors = PackedColorArray([Color(edge_color, 0.0), edge_color])
	var glow := GradientTexture2D.new()
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(0.5 + 0.5 * outer, 0.5)
	glow.width = 256
	glow.height = 256
	texture = glow
	EventBus.commander_low_hp_changed.connect(_set_low)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.run_started.connect(_set_low.bind(false))
	EventBus.run_ended.connect(_set_low.bind(false).unbind(2))
	hide()


func is_pulsing() -> bool:
	return _blink != null and _blink.is_valid()


func _set_low(low: bool) -> void:
	_low = low
	_apply(bool(GameState.get_setting(&"reduce_flash", false)))


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_apply(bool(value))


func _apply(reduce_flash: bool) -> void:
	visible = _low
	if _blink != null:
		_blink.kill()
		_blink = null
	modulate.a = 1.0
	if _low and not reduce_flash:
		_blink = create_tween().set_ignore_time_scale().set_loops()
		_blink.tween_property(self, "modulate:a", faint_alpha, blink_period * 0.5)
		_blink.tween_property(self, "modulate:a", 1.0, blink_period * 0.5)
