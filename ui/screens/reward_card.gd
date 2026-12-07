class_name RewardCard
extends Button
## One reward card, drawn from the card dictionary that RewardOfferGenerator builds.
## The look comes from the theme: the card itself is the RewardCard variation, and the frame and
## the kind band take the variation of the card's kind, so the kind shows by colour and by its
## label. The band also names the rarity tier, and the price line under the card says what it costs.
## The card grows a little on hover, dips on press and keeps a glow once picked. These run on real
## time; Reduced motion turns them into instant changes. A card the gold cannot pay shows a lock in
## its top right corner.

## Sent the moment any card is pressed, before `chosen`.
signal choosing(card: Dictionary)
signal chosen(card: Dictionary)

const KIND_KEYS := {
	&"ACTIVE": &"reward.kind.active",
	&"PASSIVE": &"reward.kind.passive",
	&"STAT": &"reward.kind.stat",
}
## Frame, band and band label variations per kind. The darker bands take the light label.
const KIND_STYLES := {
	&"ACTIVE": [&"RewardFrameActive", &"RewardKindActive", &"RewardKindLabel"],
	&"PASSIVE": [&"RewardFramePassive", &"RewardKindPassive", &"RewardKindLabelLight"],
	&"STAT": [&"RewardFrameStat", &"RewardKindStat", &"RewardKindLabelLight"],
}
const STATE_STYLES: Array[StringName] = [&"normal", &"hover", &"pressed", &"disabled"]
## Rarity letters by RewardConfig.Tier.
const TIER_LETTERS: Array[String] = ["C", "B", "A", "S"]

@export var hover_scale: float = 1.04
@export var press_scale: float = 0.98
@export var picked_scale: float = 1.06
## Seconds for each scale change, real time.
@export var anim_time: float = 0.12
## Frame and band strength while the card is greyed out.
@export var disabled_tint: Color = Color(1, 1, 1, 0.45)
## Price line under the card: its distance from the bottom edge and its height.
@export var price_margin: float = 10.0
@export var price_height: float = 30.0
## Lock in the top right corner while the gold cannot pay the card: its size and distance from the
## edges.
@export var lock_icon_size: Vector2 = Vector2(64, 64)
@export var lock_margin: float = 10.0
@export var lock_tint: Color = Color("5e5a56")

var _card: Dictionary = {}
var _picked := false
var _reduced_motion := false
var _tween: Tween
var _price: Label
var _lock: TextureRect

@onready var _kind: Label = %Kind
@onready var _band: PanelContainer = %KindBand
@onready var _frame: Panel = %Frame
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %Name
@onready var _level: Label = %Level
@onready var _desc: Label = %Desc

func _ready() -> void:
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	EventBus.settings_changed.connect(_on_settings_changed)
	pressed.connect(_on_pressed)
	mouse_entered.connect(func() -> void:
		if not disabled:
			_scale_to(hover_scale))
	mouse_exited.connect(func() -> void: _scale_to(_rest_scale()))
	button_down.connect(func() -> void: _scale_to(press_scale))
	button_up.connect(func() -> void: _scale_to(hover_scale if is_hovered() else _rest_scale()))
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	pivot_offset = size * 0.5
	_build_price()
	_build_lock()

## The price line sits on the bottom edge and takes the look of the level line.
func _build_price() -> void:
	_price = Label.new()
	_price.name = "Price"
	_price.theme_type_variation = _level.theme_type_variation
	_price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_price.offset_top = -price_margin - price_height
	_price.offset_bottom = -price_margin
	_price.visible = false
	add_child(_price)

func _build_lock() -> void:
	_lock = TextureRect.new()
	_lock.name = "Lock"
	_lock.texture = preload("res://art/icons/lock_icon.png")
	_lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock.self_modulate = lock_tint
	_lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lock.offset_left = -lock_margin - lock_icon_size.x
	_lock.offset_right = -lock_margin
	_lock.offset_top = lock_margin
	_lock.offset_bottom = lock_margin + lock_icon_size.y
	_lock.visible = false
	add_child(_lock)

## Shows what taking the card costs; 0 reads as free. A price the gold cannot cover is greyed out
## and the card cannot be pressed.
func set_price(price: int, affordable: bool) -> void:
	if _price == null:
		return
	_price.visible = true
	_price.text = tr(&"reward.price.free") if price <= 0 else UiFormat.tr_fmt(&"reward.price", {"value": price})
	_price.modulate = Color.WHITE if affordable else disabled_tint
	_lock.visible = not affordable and not _picked

func show_card(card: Dictionary) -> void:
	_card = card
	_set_picked(false)
	_scale_to(1.0, true)
	var kind: StringName = card.get("kind", &"ACTIVE")
	var styles: Array = KIND_STYLES.get(kind, KIND_STYLES[&"ACTIVE"])
	_frame.theme_type_variation = styles[0]
	_band.theme_type_variation = styles[1]
	_kind.theme_type_variation = styles[2]
	var data := card.get("data") as SkillData
	_kind.text = tr(KIND_KEYS.get(kind, &""))
	# Active cards name the slot they land in: "Active · slot N".
	if card.has("slot_number") and kind == &"ACTIVE":
		_kind.text = UiFormat.tr_fmt(&"reward.kind.active_slot", {"slot": card["slot_number"]})
	if card.has("tier"):
		var tier := clampi(int(card["tier"]), 0, TIER_LETTERS.size() - 1)
		_kind.text = UiFormat.tr_fmt(&"reward.kind.tier", {"kind": _kind.text, "tier": TIER_LETTERS[tier]})
	_icon.texture = data.icon if data != null else null
	_name.text = tr(data.name_key) if data != null else String(card.get("id", ""))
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

func _on_pressed() -> void:
	_set_picked(true)
	_scale_to(picked_scale)
	choosing.emit(_card)
	chosen.emit(_card)

## A tween on UI time: the game may be paused and the speed may be x3.
func _ui_tween() -> Tween:
	var t := create_tween()
	t.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	t.set_ignore_time_scale(true)
	return t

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
