class_name SurvivalBar
extends Control
## The survival challenge on the HUD: the multiplier in large type with the bar of the stage under it,
## and a banner with the rules for a few seconds at the start. Hidden outside the challenge. Built in
## code; the colours and the times are exports.

@export var banner_time := 6.0
@export var banner_fade := 0.8
@export var title_color := Color(1.0, 0.82, 0.4, 1.0)
@export var text_color := Color(0.98, 0.93, 0.8, 1.0)
@export var fill_color := Color(0.55, 0.85, 1.0, 1.0)
@export var back_color := Color(0.1098, 0.1216, 0.149, 0.85)
@export var frame_color := Color(0.7882, 0.6039, 0.2392, 1.0)
@export var bar_size := Vector2(460, 18)
## Where the wave counter stands in a normal run, which the multiplier takes the place of.
@export var top := 22.0

var _multiplier := Label.new()
var _bar := ProgressBar.new()
var _panel := VBoxContainer.new()
var _banner := VBoxContainer.new()
var _banner_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_bar()
	_build_banner()
	EventBus.survival_started.connect(_on_started)
	EventBus.survival_progress.connect(_on_progress)
	EventBus.survival_finished.connect(_on_finished)


func is_banner_shown() -> bool:
	return _banner.visible


func _build_bar() -> void:
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = -bar_size.x * 0.5
	_panel.offset_right = bar_size.x * 0.5
	_panel.offset_top = top
	_panel.offset_bottom = top + 100.0
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_constant_override(&"separation", 2)
	add_child(_panel)
	_multiplier.theme_type_variation = &"HudLabel"
	_multiplier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_multiplier.add_theme_font_size_override(&"font_size", 46)
	_multiplier.add_theme_color_override(&"font_color", title_color)
	_multiplier.add_theme_constant_override(&"outline_size", 8)
	_panel.add_child(_multiplier)
	_bar.show_percentage = false
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.custom_minimum_size = bar_size
	var back := StyleBoxFlat.new()
	back.bg_color = back_color
	back.set_border_width_all(2)
	back.border_color = frame_color
	back.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(5)
	_bar.add_theme_stylebox_override(&"background", back)
	_bar.add_theme_stylebox_override(&"fill", fill)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_bar)


func _build_banner() -> void:
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.anchor_top = 0.28
	_banner.anchor_bottom = 0.28
	_banner.offset_left = -520.0
	_banner.offset_right = 520.0
	_banner.offset_top = 0.0
	_banner.offset_bottom = 240.0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_constant_override(&"separation", 8)
	_banner.visible = false
	add_child(_banner)
	var title := Label.new()
	title.text = tr(&"survival.banner.title").to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 64)
	title.add_theme_color_override(&"font_color", title_color)
	title.add_theme_color_override(&"font_outline_color", Color.BLACK)
	title.add_theme_constant_override(&"outline_size", 10)
	_banner.add_child(title)
	for key in [&"survival.banner.line1", &"survival.banner.line2", &"survival.banner.line3"]:
		var line := Label.new()
		line.text = tr(key)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_font_size_override(&"font_size", 30)
		line.add_theme_color_override(&"font_color", text_color)
		line.add_theme_color_override(&"font_outline_color", Color.BLACK)
		line.add_theme_constant_override(&"outline_size", 6)
		_banner.add_child(line)


func _on_started() -> void:
	visible = true
	_show_progress(1.0, 0.0)
	_banner.visible = true
	_banner.modulate.a = 1.0
	if _banner_tween != null:
		_banner_tween.kill()
	_banner_tween = create_tween().set_ignore_time_scale()
	_banner_tween.tween_interval(banner_time)
	_banner_tween.tween_property(_banner, ^"modulate:a", 0.0, banner_fade)
	_banner_tween.tween_callback(_banner.hide)


func _on_progress(multiplier: float, _stage: int, stage_progress: float) -> void:
	_show_progress(multiplier, stage_progress)


func _on_finished(_multiplier_reached: float) -> void:
	visible = false


func _show_progress(multiplier: float, stage_progress: float) -> void:
	_multiplier.text = UiFormat.tr_fmt(&"survival.multiplier", {"mult": "%.1f" % (floorf(multiplier * 10.0 + 0.0001) / 10.0)})
	_bar.value = stage_progress
