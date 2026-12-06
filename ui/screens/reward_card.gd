class_name RewardCard
extends Button
## One REWARD_PICK card, drawn from the card dictionary that RewardOfferGenerator builds.
## The look comes from the theme: the card itself is the RewardCard variation, and the frame and
## the kind band take the variation of the card's kind, so the kind shows by colour and by its
## label. A card can show recipe hints (round icons right of the big icon), and a merge card has
## its own icon area: the two ingredients, an arrow and the result. The card grows a little on
## hover, dips on press and keeps a glow once picked; picking a merge card first plays the merge
## effect. The screen pauses the game, so these run on real time; Reduced motion turns them into
## instant changes.

## Sent the moment any card is pressed, before the merge effect and before `chosen`.
signal choosing(card: Dictionary)
signal chosen(card: Dictionary)

const KIND_KEYS := {
	&"ACTIVE": &"reward.kind.active",
	&"PASSIVE": &"reward.kind.passive",
	&"STAT": &"reward.kind.stat",
	&"MERGE": &"reward.kind.merge",
}
## Frame, band and band label variations per kind. The darker bands take the light label.
const KIND_STYLES := {
	&"ACTIVE": [&"RewardFrameActive", &"RewardKindActive", &"RewardKindLabel"],
	&"PASSIVE": [&"RewardFramePassive", &"RewardKindPassive", &"RewardKindLabelLight"],
	&"STAT": [&"RewardFrameStat", &"RewardKindStat", &"RewardKindLabelLight"],
	&"MERGE": [&"RewardFrameMerge", &"RewardKindMerge", &"RewardKindLabelLight"],
}
const STATE_STYLES: Array[StringName] = [&"normal", &"hover", &"pressed", &"disabled"]
const MERGE_KIND := &"MERGE"
const HINT_MATERIAL: ShaderMaterial = preload("res://art/materials/round_icon.tres")
const RING_MATERIAL: ShaderMaterial = preload("res://art/materials/skill_ring_progress.tres")

@export var hover_scale: float = 1.04
@export var press_scale: float = 0.98
@export var picked_scale: float = 1.06
## Seconds for each scale change, real time.
@export var anim_time: float = 0.12
## Frame and band strength while the card is greyed out.
@export var disabled_tint: Color = Color(1, 1, 1, 0.45)
@export_group("Recipe hints")
@export var hint_icon_size := Vector2(48, 48)
@export var tip_icon_size := Vector2(48, 48)
@export var tip_dot_radius: float = 4.0
@export var tip_dot_gap: float = 6.0
@export var tip_dot_color: Color = Color.WHITE
@export_group("Merge card")
## The result icon of a merge card; a little smaller than the single icon so a long description still fits.
@export var merge_result_size := Vector2(104, 104)
## Upper limit: the ingredients shrink to fit two of them and the plus sign in the height of the single icon.
@export var merge_ingredient_size := Vector2(36, 36)
@export_group("Merge animation")
## Every duration is in real seconds, like the other card effects.
@export var merge_shrink_time: float = 0.32
@export var merge_shrink_scale: float = 0.25
@export var merge_gather_time: float = 0.36
@export var merge_pop_time: float = 0.22
@export var merge_pop_scale: float = 2.3
@export var merge_dot_scale: float = 1.7
@export var merge_dot_radius: float = 7.0
## The dots glow: a bright core and a halo of circles that fade outwards.
@export var merge_dot_core_color: Color = Color("#FCE67A")
## Core radius as a fraction of the dot radius.
@export var merge_dot_core_scale: float = 0.55
## Halo radius as a multiple of the dot radius.
@export var merge_dot_glow_scale: float = 2.6
## Strongest halo layer's alpha.
@export var merge_dot_glow_alpha: float = 0.55
@export var merge_dot_glow_steps: int = 8
@export var merge_arrow_fade_time: float = 0.18
@export var merge_fly_time: float = 0.38
@export var merge_fly_end_scale: float = 0.9
@export var merge_flash_time: float = 0.26
@export var merge_flash_brightness: float = 2.2
@export var merge_arc_time: float = 0.26
@export var merge_hold_time: float = 0.12
@export var merge_blink_time: float = 0.52
@export var merge_blink_count: int = 2
@export var merge_blink_alpha: float = 0.25
@export var merge_settle_time: float = 0.38
@export var merge_settle_scale: float = 1.18

var _card: Dictionary = {}
var _picked := false
var _reduced_motion := false
var _tween: Tween
var _merge_tween: Tween
var _flash_tween: Tween
var _merging := false
var _ring_material: ShaderMaterial

@onready var _kind: Label = %Kind
@onready var _band: PanelContainer = %KindBand
@onready var _frame: Panel = %Frame
@onready var _icon: TextureRect = %Icon
@onready var _hint_spacer: Control = %HintSpacer
@onready var _hints: VBoxContainer = %Hints
@onready var _merge_icons: Control = %MergeIcons
@onready var _merge_column: VBoxContainer = %MergeColumn
@onready var _ingredient_a: TextureRect = %IngredientA
@onready var _ingredient_b: TextureRect = %IngredientB
@onready var _plus: Label = %Plus
@onready var _arrow: TextureRect = %Arrow
@onready var _result_slot: Control = %ResultSlot
@onready var _merge_result: TextureRect = %MergeResult
@onready var _merge_ring: ColorRect = %MergeRing
@onready var _fx_layer: Control = %FxLayer
@onready var _name: Label = %Name
@onready var _level: Label = %Level
@onready var _desc: Label = %Desc

func _ready() -> void:
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	EventBus.settings_changed.connect(_on_settings_changed)
	pressed.connect(_on_pressed)
	mouse_entered.connect(func() -> void:
		if not disabled and not _merging:
			_scale_to(hover_scale))
	mouse_exited.connect(func() -> void:
		if not _merging:
			_scale_to(_rest_scale()))
	button_down.connect(func() -> void:
		if not _merging:
			_scale_to(press_scale))
	button_up.connect(func() -> void:
		if not _merging:
			_scale_to(hover_scale if is_hovered() else _rest_scale()))
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5
	# Each card animates its own copy of the ring material.
	_ring_material = RING_MATERIAL.duplicate() as ShaderMaterial
	_merge_ring.material = _ring_material

func show_card(card: Dictionary) -> void:
	_card = card
	_set_picked(false)
	_scale_to(1.0, true)
	_reset_merge()
	var kind: StringName = card.get("kind", &"ACTIVE")
	var styles: Array = KIND_STYLES.get(kind, KIND_STYLES[&"ACTIVE"])
	_frame.theme_type_variation = styles[0]
	_band.theme_type_variation = styles[1]
	_kind.theme_type_variation = styles[2]
	var data := card.get("data") as SkillData
	_kind.text = tr(KIND_KEYS.get(kind, &""))
	# Active cards (and merges into an active slot) name the slot they land in: "Active · slot N".
	if card.has("slot_number") and (kind == &"ACTIVE" or card.get("slot_kind", &"") == &"ACTIVE"):
		_kind.text = UiFormat.tr_fmt(&"reward.kind.active_slot", {"slot": card["slot_number"]})
	var is_merge := kind == MERGE_KIND
	_icon.visible = not is_merge
	_merge_icons.visible = is_merge
	_icon.texture = data.icon if data != null else null
	_name.text = tr(data.name_key) if data != null else String(card.get("id", ""))
	if is_merge:
		_show_merge_icons(card.get("recipe") as MergeRecipe)
		_show_hints([])
		_level.text = UiFormat.tr_fmt(&"reward.level.merge", {"level": card.get("next_level", 1)})
	else:
		_show_hints(card.get("hints", []))
		if data != null and data.tower_upgrade:
			# The pick upgrades a random tower, so there is no level of the card itself to show.
			_level.text = tr(&"reward.level.random_tower")
		elif card.get("is_new", false):
			_level.text = tr(&"reward.level.new")
		else:
			_level.text = UiFormat.tr_fmt(&"reward.level.up",
				{"from": card.get("level", 0), "to": card.get("next_level", 1)})
	_desc.text = tr(data.description_key) if data != null else ""
	var max_level := data.get_max_level() if data != null else 0
	tooltip_text = UiFormat.tr_fmt(&"reward.card.tip", {"desc": _desc.text, "max": max_level})
	visible = true

func is_picked() -> bool:
	return _picked

func _notification(what: int) -> void:
	# A Button redraws when it is enabled or disabled; the frame and band follow.
	if what == NOTIFICATION_DRAW and is_node_ready():
		var dim := disabled and not _picked
		_frame.modulate = disabled_tint if dim else Color.WHITE
		_band.modulate = disabled_tint if dim else Color.WHITE
		if dim and not is_equal_approx(scale.x, 1.0):
			_scale_to(1.0, true)

## One round hint per recipe, top to bottom in recipe order. The spacer keeps the big icon centred.
func _show_hints(recipes: Array) -> void:
	for child in _hints.get_children():
		_hints.remove_child(child)
		child.queue_free()
	var tip := {"icon_size": tip_icon_size, "dot_radius": tip_dot_radius, "dot_gap": tip_dot_gap,
			"dot_color": tip_dot_color}
	for recipe: MergeRecipe in recipes:
		var hint := RewardMergeHint.new()
		hint.setup(recipe, tip)
		hint.material = HINT_MATERIAL
		hint.custom_minimum_size = hint_icon_size
		hint.mouse_filter = Control.MOUSE_FILTER_PASS
		# Godot only asks a control for its own tooltip when it has some tooltip text.
		hint.tooltip_text = tr(recipe.result.name_key)
		_hints.add_child(hint)
	var has_hints := _hints.get_child_count() > 0
	_hints.visible = has_hints
	_hint_spacer.visible = has_hints
	_hint_spacer.custom_minimum_size.x = hint_icon_size.x

func _show_merge_icons(recipe: MergeRecipe) -> void:
	if recipe == null or not recipe.validate().is_empty():
		return
	_ingredient_a.texture = recipe.ingredient_a.icon
	_ingredient_b.texture = recipe.ingredient_b.icon
	_merge_result.texture = recipe.result.icon
	_plus.text = tr(&"reward.merge.plus")
	# The area is no taller than the single icon: the ingredients and the plus sign fit in its height.
	var area_height := minf(merge_result_size.y, _icon.custom_minimum_size.y)
	_result_slot.custom_minimum_size = Vector2(merge_result_size.x, area_height)
	var fit := maxf((area_height - _plus.get_combined_minimum_size().y) * 0.5, 1.0)
	var ingredient := Vector2(minf(merge_ingredient_size.x, fit), minf(merge_ingredient_size.y, fit))
	_ingredient_a.custom_minimum_size = ingredient
	_ingredient_b.custom_minimum_size = ingredient
	_merge_icons.custom_minimum_size.y = area_height

func _on_pressed() -> void:
	if _merging:
		return
	_set_picked(true)
	_scale_to(picked_scale)
	choosing.emit(_card)
	if _card.get("kind", &"") != MERGE_KIND:
		chosen.emit(_card)
		return
	if _reduced_motion or not is_inside_tree():
		_apply_merge_end_state()
		chosen.emit(_card)
		return
	_play_merge()

## The last frame of the merge effect: the ingredients are gone, the ring is full and the result
## sits in the middle of the card, a little larger.
func _apply_merge_end_state() -> void:
	var shift := _result_shift()
	_merge_result.pivot_offset = _merge_result.size * 0.5
	_merge_column.modulate.a = 0.0
	_arrow.modulate.a = 0.0
	_ring_material.set_shader_parameter(&"progress", 1.0)
	_merge_result.position.x = shift
	_merge_result.scale = Vector2.ONE * merge_settle_scale

## How far the result must move, in its own units, to reach the card's middle. Read while the
## result is at rest.
func _result_shift() -> float:
	var result_scale := _merge_result.get_global_transform().get_scale().x
	return (_center_of(self).x - _center_of(_merge_result).x) / maxf(result_scale, 0.0001)

func _center_of(node: Control) -> Vector2:
	return node.get_global_transform() * (node.size * 0.5)

## Where a node's centre is, in FxLayer's own coordinates.
func _fx_point(node: Control) -> Vector2:
	return _fx_layer.get_global_transform().affine_inverse() * _center_of(node)

func _make_dot(at: Vector2) -> FxDot:
	var dot := FxDot.new()
	dot.color = _ring_material.get_shader_parameter(&"fill_color")
	dot.radius = merge_dot_radius
	dot.core_color = merge_dot_core_color
	dot.core_scale = merge_dot_core_scale
	dot.glow_scale = merge_dot_glow_scale
	dot.glow_alpha = merge_dot_glow_alpha
	dot.glow_steps = merge_dot_glow_steps
	dot.size = Vector2.ONE * merge_dot_radius * 2.0
	dot.pivot_offset = dot.size * 0.5
	dot.position = at - dot.size * 0.5
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The effect shows it when the ingredients have shrunk away.
	dot.visible = false
	_fx_layer.add_child(dot)
	return dot

## A tween on UI time: the game is paused here and the speed may be x3.
func _ui_tween() -> Tween:
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.set_ignore_time_scale(true)
	return t

## Same order and pace as the approved mockup: the ingredients shrink into dots, the dots meet at
## the plus, merge, fly into the result, the ring fills arc by arc, the result blinks and slides
## to the middle. `chosen` goes out once it has settled.
func _play_merge() -> void:
	_merging = true
	_ingredient_a.pivot_offset = _ingredient_a.size * 0.5
	_ingredient_b.pivot_offset = _ingredient_b.size * 0.5
	_merge_result.pivot_offset = _merge_result.size * 0.5
	var at_plus := _fx_point(_plus)
	var at_result := _fx_point(_merge_result)
	var shift := _result_shift()
	var dot_a := _make_dot(_fx_point(_ingredient_a))
	var dot_b := _make_dot(_fx_point(_ingredient_b))
	var t := _ui_tween()
	_merge_tween = t
	# 1. The two skills shrink away.
	t.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(_ingredient_a, ^"scale", Vector2.ONE * merge_shrink_scale, merge_shrink_time)
	t.parallel().tween_property(_ingredient_a, ^"modulate:a", 0.0, merge_shrink_time)
	t.parallel().tween_property(_ingredient_b, ^"scale", Vector2.ONE * merge_shrink_scale, merge_shrink_time)
	t.parallel().tween_property(_ingredient_b, ^"modulate:a", 0.0, merge_shrink_time)
	# 2. Two dots appear where they were and meet at the plus sign.
	t.tween_callback(func() -> void:
		dot_a.visible = true
		dot_b.visible = true)
	t.set_ease(Tween.EASE_IN_OUT)
	t.tween_property(dot_a, ^"position", at_plus - dot_a.size * 0.5, merge_gather_time)
	t.parallel().tween_property(dot_b, ^"position", at_plus - dot_b.size * 0.5, merge_gather_time)
	t.parallel().tween_property(_plus, ^"modulate:a", 0.0, merge_gather_time)
	# 3. One dot is left: it swells while the arrow fades.
	t.tween_callback(dot_b.hide)
	t.tween_property(dot_a, ^"scale", Vector2.ONE * merge_pop_scale, merge_pop_time * 0.5)
	t.parallel().tween_property(_arrow, ^"modulate:a", 0.0, merge_arrow_fade_time)
	t.tween_property(dot_a, ^"scale", Vector2.ONE * merge_dot_scale, merge_pop_time * 0.5)
	# 4. The dot flies into the result, which flashes.
	t.tween_property(dot_a, ^"position", at_result - dot_a.size * 0.5, merge_fly_time)
	t.parallel().tween_property(dot_a, ^"scale", Vector2.ONE * merge_fly_end_scale, merge_fly_time)
	t.tween_callback(func() -> void:
		dot_a.hide()
		_flash_result())
	# 5. The three ring arcs fill one after another.
	t.set_trans(Tween.TRANS_LINEAR)
	t.tween_property(_ring_material, ^"shader_parameter/progress", 1.0, merge_arc_time * 3.0)
	# 6. A short pause, then the result blinks.
	t.tween_interval(merge_hold_time)
	var blinks := maxi(merge_blink_count, 1)
	var half_blink := merge_blink_time / float(blinks) * 0.5
	for i in blinks:
		t.tween_property(_merge_result, ^"modulate:a", merge_blink_alpha, half_blink)
		t.tween_property(_merge_result, ^"modulate:a", 1.0, half_blink)
	# 7. The column fades and the result slides to the middle of the card, with a small overshoot.
	t.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_merge_column, ^"modulate:a", 0.0, merge_settle_time)
	t.parallel().tween_property(_merge_result, ^"position:x", shift, merge_settle_time)
	t.parallel().tween_property(_merge_result, ^"scale", Vector2.ONE * merge_settle_scale, merge_settle_time)
	t.tween_callback(func() -> void:
		_merging = false
		chosen.emit(_card))

## A short bright pulse on the result, running alongside the ring.
func _flash_result() -> void:
	var peak := Color(merge_flash_brightness, merge_flash_brightness, merge_flash_brightness, 1.0)
	_flash_tween = _ui_tween()
	_flash_tween.tween_property(_merge_result, ^"modulate", peak, merge_flash_time * 0.5)
	_flash_tween.tween_property(_merge_result, ^"modulate", Color.WHITE, merge_flash_time * 0.5)

## Lets the screen cut the merge effect short when it closes or hides this card.
func reset_merge() -> void:
	_reset_merge()

## Back to the first frame of the merge effect, also when the effect was cut short.
func _reset_merge() -> void:
	_merging = false
	# Every tween of the effect is killed, or a rebuilt offer would see a leftover frame of it.
	if _merge_tween != null:
		_merge_tween.kill()
	if _flash_tween != null:
		_flash_tween.kill()
	for dot in _fx_layer.get_children():
		_fx_layer.remove_child(dot)
		dot.queue_free()
	for node: CanvasItem in [_ingredient_a, _ingredient_b, _plus, _arrow, _merge_column, _merge_result]:
		node.modulate = Color.WHITE
	_ingredient_a.scale = Vector2.ONE
	_ingredient_b.scale = Vector2.ONE
	_merge_result.scale = Vector2.ONE
	_merge_result.position.x = 0.0
	if _ring_material != null:
		_ring_material.set_shader_parameter(&"progress", 0.0)

## The picked card keeps its glow while the screen greys the others out.
func _set_picked(value: bool) -> void:
	_picked = value
	for state in STATE_STYLES:
		if value:
			add_theme_stylebox_override(state, get_theme_stylebox(&"picked"))
		else:
			remove_theme_stylebox_override(state)
	queue_redraw()

func _rest_scale() -> float:
	return picked_scale if _picked else 1.0

func _scale_to(target: float, instant := false) -> void:
	if _tween != null:
		_tween.kill()
	# A grown card draws over its neighbours.
	z_index = 1 if target > 1.0 else 0
	if instant or _reduced_motion or not is_inside_tree():
		scale = Vector2.ONE * target
		return
	_tween = _ui_tween()
	_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, ^"scale", Vector2.ONE * target, anim_time)

func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduced_motion":
		_reduced_motion = value == true

## One dot of the merge effect: a body in the ring colour, a bright core and a soft halo, all
## drawn around the middle of its rect (the halo reaches past the rect).
class FxDot extends Control:
	var color := Color.WHITE
	var core_color := Color.WHITE
	var radius := 0.0
	var core_scale := 0.5
	var glow_scale := 1.0
	var glow_alpha := 0.0
	var glow_steps := 1

	func _draw() -> void:
		var middle := Vector2.ONE * radius
		var steps := maxi(glow_steps, 1)
		# Outer layers first, each fainter than the next, so the halo fades towards the edge.
		for i in steps:
			var t := float(i) / float(steps)
			var layer := color
			layer.a = glow_alpha * pow(float(i + 1) / float(steps), 2.0)
			draw_circle(middle, radius * lerpf(glow_scale, 1.0, t), layer)
		draw_circle(middle, radius, color)
		draw_circle(middle, radius * core_scale, core_color)
