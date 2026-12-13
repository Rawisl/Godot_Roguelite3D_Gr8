class_name WeaponSwapCell
extends Control
## Round cell to the right of the skill cells showing the held weapon and the swap key. The icon art is turned so the sword
## stands upright, and its gold rim falls outside the disc and is cut away. A new weapon fades in as the old one fades out, the change cooldown is the
## dark wedge, a refused change shakes the cell and an arc along the rim empties with the held weapon's
## durability (the base sword never wears). A weapon dropped
## by a boss shows as a card under the wave number that then flies into the cell as a spark;
## clicking the card skips the wait. Nothing here pauses the game.

const GROUP := &"weapon_swap_cell"
const ACTION := &"weapon_swap"

## Every weapon a run can own, base sword first.
@export var weapons: Array[WeaponData] = []
@export var back_color := Color(0.2471, 0.2039, 0.1725, 0.96)
@export var border_color := Color(0.9686, 0.8941, 0.749)
@export var border_width := 2.5
@export var track_color := Color(0.0510, 0.0588, 0.0745, 0.9)
@export var wear_color := Color(0.96, 0.74, 0.25)
@export var wear_width := 5.0
## Icon tint of a weapon with no durability left.
@export var broken_modulate := Color(0.4, 0.4, 0.4)
## Share of the icon texture inside the gold rim of the art; it is what fills the disc.
@export var icon_crop := 0.78
## Turns the diagonal sword art upright, inside the disc.
@export var icon_rotation_degrees := -45.0
## Space between the disc's edge and the icon, so the outline stays clear of it.
@export var icon_inset := 4.5
@export var slide_time := 0.25
@export var shake_offset := 6.0
@export var flip_time := 0.3
@export var card_hold := 1.6
## Size of the dropped weapon card against its design, and how far below the top of the screen it shows,
## just under the wave number.
@export var card_scale := 0.85
@export var card_top := 140.0
@export var fly_time := 0.45
@export var flash_modulate := Color(2.2, 2.0, 1.4)
@export var flash_time := 0.35
## Size of the cell while the swap key is down, and the real seconds it takes to sink and to spring
## back. A quick tap still sinks all the way.
@export var press_size := 0.8
@export var press_time := 0.06
@export var press_back_time := 0.18

var _equipped: StringName = RunState.BASE_WEAPON
## Weapon id -> Vector2i(durability, max durability).
var _durability := {}
var _cd_end := 0.0
var _cd_total := 0.0
var _chain_end := 0.0
var _chain_total := 0.0
var _slide: Tween
var _shake: Tween
var _flash: Tween
var _card_tween: Tween
var _card_flying := false
var _icon_x := 0.0
var _press: Tween
## Size of the disc against its place; the key cap and the divider stay.
var _disc_size := 1.0
## Share of the held weapon's durability left, or -1 when it never wears.
var _wear_share := -1.0

@onready var _content: Control = %Content
var _content_x := 0.0
@onready var _icon: TextureRect = %Icon
@onready var _old_icon: TextureRect = %OldIcon
@onready var _frame: Control = %FrameLayer
@onready var _sweep: CooldownSweep = %Sweep
@onready var _cooldown: Label = %CooldownLabel
@onready var _key: Label = %KeyLabel
@onready var _card_layer: CanvasLayer = %CardLayer
@onready var _card: Button = %Card
@onready var _card_back: Control = %CardBack
@onready var _card_face: Control = %CardFace
@onready var _card_icon: TextureRect = %CardIcon
@onready var _card_name: Label = %CardName
@onready var _card_effect: Label = %CardEffect
@onready var _spark: Control = %Spark

func _ready() -> void:
	_key.text = _key_text()
	_content.draw.connect(_draw_icon_mask)
	_frame.draw.connect(_draw_frame)
	_place_icons()
	for part: Control in [_content, _frame, _sweep, _cooldown]:
		part.offset_transform_enabled = true
		part.offset_transform_visual_only = true
		part.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	_card.focus_mode = Control.FOCUS_NONE
	_card.pressed.connect(_fly_card)
	visibility_changed.connect(_sync_card_layer)
	_reset()
	add_to_group(GROUP)
	add_to_group(ShaderWarmup.UI_GROUP)
	EventBus.run_started.connect(_reset)
	EventBus.weapon_equipped.connect(_on_equipped)
	EventBus.weapon_gained.connect(_on_gained)
	EventBus.weapon_durability_changed.connect(_on_durability_changed)
	EventBus.weapon_swap_key_changed.connect(_on_key_changed)
	EventBus.weapon_swap_denied.connect(_on_swap_denied.unbind(2))
	EventBus.skill_cooldown_changed.connect(_on_cooldown_changed)

func is_card_shown() -> bool:
	return _card.visible or _spark.visible

func is_shaking() -> bool:
	return _shake != null and _shake.is_running()

func _has_point(point: Vector2) -> bool:
	return SkillRound.is_in_circle(point, size)

func _draw() -> void:
	draw_set_transform(size * 0.5 * (1.0 - _disc_size), 0.0, Vector2.ONE * _disc_size)
	draw_colored_polygon(SkillRound.circle_points(size), back_color)

## The content only clips: what it draws is the shape its icons are cut to.
func _draw_icon_mask() -> void:
	_content.draw_colored_polygon(SkillRound.circle_points(_content.size), Color.WHITE)

## The outline of the disc; with a worn weapon an arc along it shows how much durability is left, clockwise
## from the top.
func _draw_frame() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5
	_frame.draw_arc(center, radius - border_width * 0.5, 0.0, TAU, 64, border_color, border_width, true)
	if _wear_share < 0.0:
		return
	var edge := radius - wear_width
	_frame.draw_arc(center, edge, 0.0, TAU, 64, track_color, wear_width, true)
	if _wear_share > 0.0:
		_frame.draw_arc(center, edge, -PI * 0.5, -PI * 0.5 + TAU * _wear_share, 64, wear_color, wear_width, true)

## Both icons sit over the middle of the disc, turned around their own centre. The art inside the rim is a
## square as wide as the disc, so the rim falls outside the clip.
func _place_icons() -> void:
	_content.position = Vector2(icon_inset, icon_inset)
	_content.size = size - _content.position * 2.0
	_content_x = _content.position.x
	var icon_area := _content.size / icon_crop
	var at := (_content.size - icon_area) * 0.5
	_icon_x = at.x
	for icon: TextureRect in [_icon, _old_icon]:
		icon.position = at
		icon.size = icon_area
		icon.pivot_offset = icon_area * 0.5
		icon.rotation_degrees = icon_rotation_degrees

## Game time, so the seconds hold on Pause like the skill cells.
func _process(_delta: float) -> void:
	var left := maxf(_cd_end - TimeManager.game_time, 0.0)
	var total := _cd_total
	if left <= 0.0 and _equipped == &"chain_lightning":
		left = maxf(_chain_end - TimeManager.game_time, 0.0)
		total = _chain_total
	_sweep.ratio = left / total if total > 0.0 else 0.0
	_sweep.visible = left > 0.0
	_cooldown.visible = left > 0.0
	_cooldown.text = SkillRound.format_seconds(left)

func _reset() -> void:
	_equipped = RunState.BASE_WEAPON
	_durability.clear()
	_cd_end = 0.0
	_cd_total = 0.0
	_chain_end = 0.0
	_chain_total = 0.0
	_end_card()
	_old_icon.hide()
	_icon.position.x = _icon_x
	_show()

func _show() -> void:
	var data := _find(_equipped)
	_icon.texture = data.icon if data != null else null
	tooltip_text = tr(data.name_key) if data != null else ""
	var wear: Vector2i = _durability.get(_equipped, Vector2i.ZERO)
	_wear_share = float(wear.x) / wear.y if wear.y > 0 else -1.0
	_frame.queue_redraw()
	_icon.modulate = broken_modulate if wear.y > 0 and wear.x <= 0 else Color.WHITE

func _on_equipped(weapon_id: StringName) -> void:
	var changed := weapon_id != _equipped
	var old := _icon.texture
	_equipped = weapon_id
	var rs := _run_state()
	if rs != null and not _durability.has(weapon_id):
		_durability[weapon_id] = Vector2i(rs.get_durability(weapon_id), rs.get_max_durability(weapon_id))
	_show()
	if changed:
		_slide_icons(old)

## The old weapon fades out in the first half of `slide_time`, then the new one fades in.
func _slide_icons(old: Texture2D) -> void:
	if _slide != null:
		_slide.kill()
	_old_icon.texture = old
	_old_icon.position.x = _icon_x
	_old_icon.modulate.a = 1.0
	_old_icon.show()
	_icon.position.x = _icon_x
	_icon.modulate.a = 0.0
	_slide = create_tween().set_ignore_time_scale()
	_slide.tween_property(_old_icon, "modulate:a", 0.0, slide_time * 0.5)
	_slide.tween_callback(_old_icon.hide)
	_slide.tween_property(_icon, "modulate:a", 1.0, slide_time * 0.5)

func _on_durability_changed(weapon_id: StringName, value: int, max_value: int) -> void:
	_durability[weapon_id] = Vector2i(value, max_value)
	if weapon_id == _equipped:
		_show()

func _on_cooldown_changed(skill_id: StringName, remaining: float, total: float) -> void:
	if skill_id == RunState.SWAP_COOLDOWN_ID:
		_cd_end = TimeManager.game_time + remaining
		_cd_total = maxf(total, remaining)
	elif skill_id == &"chain_lightning":
		_chain_end = TimeManager.game_time + remaining
		_chain_total = maxf(total, remaining)

func _on_key_changed(down: bool) -> void:
	if _press != null:
		_press.kill()
	_press = create_tween().set_ignore_time_scale()
	if down or _disc_size > press_size:
		_press.tween_method(_set_disc_size, _disc_size, press_size, press_time)
	if not down:
		_press.tween_method(_set_disc_size, press_size, 1.0, press_back_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _set_disc_size(value: float) -> void:
	_disc_size = value
	for part: Control in [_content, _frame, _sweep, _cooldown]:
		part.offset_transform_scale = Vector2.ONE * value
	queue_redraw()

func _on_swap_denied() -> void:
	if _shake != null:
		_shake.kill()
	_content.position.x = _content_x
	_shake = create_tween().set_ignore_time_scale()
	for offset in [1.0, -1.0, 0.6, 0.0]:
		_shake.tween_property(_content, "position:x", _content_x + offset * shake_offset, 0.05)

func _on_gained(weapon_id: StringName) -> void:
	var data := _find(weapon_id)
	if data == null:
		return
	EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.weapon_gained", {"name": tr(data.name_key)})
	_show_card(data)

## Face down, flips open, holds, then flies. The tween belongs to the card layer, which stands
## still while the game is paused.
func _show_card(data: WeaponData) -> void:
	_end_card()
	_card_icon.texture = data.icon
	_card_name.text = tr(data.name_key)
	_card_effect.text = tr(StringName("weapon.effect." + str(data.effect_id)))
	# The card scales around its middle, so the position makes up for the part it loses at the top.
	_card.position = Vector2((_card.get_viewport_rect().size.x - _card.size.x) * 0.5,
		card_top - _card.size.y * 0.5 * (1.0 - card_scale))
	_card.pivot_offset = _card.size * 0.5
	_card.scale = Vector2.ONE * card_scale
	_card_back.show()
	_card_face.hide()
	_card.show()
	_sync_card_layer()
	_card_tween = _card_layer.create_tween().set_ignore_time_scale()
	_card_tween.tween_property(_card, "scale:x", 0.0, flip_time * 0.5)
	_card_tween.tween_callback(_card_back.hide)
	_card_tween.tween_callback(_card_face.show)
	_card_tween.tween_property(_card, "scale:x", card_scale, flip_time * 0.5)
	_card_tween.tween_interval(card_hold)
	_card_tween.tween_callback(_fly_card)

## The card turns into a spark that lands on the cell.
func _fly_card() -> void:
	if _card_flying or not _card.visible:
		return
	_card_flying = true
	if _card_tween != null:
		_card_tween.kill()
	var half := _spark.size * 0.5
	_spark.position = _card.position + _card.size * 0.5 - half
	_card.hide()
	_spark.show()
	_card_tween = _card_layer.create_tween().set_ignore_time_scale().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_card_tween.tween_property(_spark, "position", get_global_rect().get_center() - half, fly_time)
	_card_tween.tween_callback(_land_spark)

func _land_spark() -> void:
	_end_card()
	if _flash != null:
		_flash.kill()
	_content.modulate = flash_modulate
	_frame.modulate = flash_modulate
	_flash = create_tween().set_ignore_time_scale().set_parallel()
	for part: CanvasItem in [_content, _frame]:
		_flash.tween_property(part, "modulate", Color.WHITE, flash_time)

## ShaderWarmup shows a dropped weapon's card, both sides at once and still, under the run's white
## screen, so the first boss drop does not draw its art and text cold. end_warm_up() hides it again.
func warm_up() -> void:
	var data: WeaponData = null
	for weapon in weapons:
		if weapon != null and weapon.id != RunState.BASE_WEAPON:
			data = weapon
			break
	if data == null:
		return
	_card_icon.texture = data.icon
	_card_name.text = tr(data.name_key)
	_card_effect.text = tr(StringName("weapon.effect." + str(data.effect_id)))
	_card_back.show()
	_card_face.show()
	_card.show()
	_card_layer.visible = true

func end_warm_up() -> void:
	_end_card()
	_sync_card_layer()

func _end_card() -> void:
	if _card_tween != null:
		_card_tween.kill()
		_card_tween = null
	_card_flying = false
	_card.hide()
	_spark.hide()

## The card sits on its own layer above the HUD, which does not follow this node's visibility.
func _sync_card_layer() -> void:
	_card_layer.visible = is_visible_in_tree()

func _key_text() -> String:
	if not InputMap.has_action(ACTION):
		return ""
	for event in InputMap.action_get_events(ACTION):
		var key := event as InputEventKey
		if key != null:
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code)
	return ""

func _find(id: StringName) -> WeaponData:
	for data in weapons:
		if data != null and data.id == id:
			return data
	return null

func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState
