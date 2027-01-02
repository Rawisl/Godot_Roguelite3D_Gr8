class_name RewardCard
extends Button
## One reward card, drawn from the card dictionary that RewardOfferGenerator builds.
## It shows only the kind, the picture, the tier, the name, the kind of damage, the tags (SkillTagRow) and the price, so the
## three can be told apart in a fight; one that is described says what the skill does as well, under a smaller picture.
## That and the levels are in the tooltip. Every part has the same size and place on every card, and the description
## one font size and a fixed number of lines. The look comes from the theme: the card itself is the
## RewardCard variation, and the frame and the band on top, which names the kind as the lesson about the cards does,
## take the variation of the card's kind.
## The icon is the plain one with a ring of the card's tier under it (TierRing), and a rhombus on the ring's lower
## right names the tier (TierBadge), glowing more for a higher tier.
## The card grows on hover, dips on press and keeps a glow once picked. These run on real time; Reduced motion turns
## them into instant changes. A card the gold cannot pay shows a lock on its right and turns black and
## white, every part by its own brightness (art/materials/card_grayscale.tres).

## Sent the moment any card is pressed, before `chosen`.
signal choosing(card: Dictionary)
signal chosen(card: Dictionary)

## Frame variation, band variation and name per kind.
const KIND_STYLES := {
	&"ACTIVE": [&"RewardFrameActive", &"RewardKindActive", &"reward.kind.active"],
	&"PASSIVE": [&"RewardFramePassive", &"RewardKindPassive", &"reward.kind.passive"],
	&"STAT": [&"RewardFrameStat", &"RewardKindStat", &"reward.kind.stat"],
}
const BOLD: Font = preload("res://ui/theme/fonts/BeVietnamPro-Bold.ttf")
const STATE_STYLES: Array[StringName] = [&"normal", &"hover", &"pressed", &"disabled"]
## Rarity letters by RewardConfig.Tier.
const TIER_LETTERS: Array[String] = ["C", "B", "A", "S"]

@export var hover_scale: float = 1.2
## The point of the card that stays in place as it grows: low, so it rises instead of running off the screen's bottom.
@export var grow_from := Vector2(0.5, 0.85)
@export var press_scale: float = 1.12
@export var picked_scale: float = 1.12
## Seconds for each scale change, real time.
@export var anim_time: float = 0.12
## Frame strength while the card is greyed out.
@export var disabled_tint: Color = Color(1, 1, 1, 0.45)
## Price line under the card: its distance from the bottom edge and its height.
@export var price_margin: float = 10.0
@export var price_height: float = 38.0
## Lock on the right, under the band, while the gold cannot pay the card: its size and distance from the
## right and the top edge.
@export var lock_icon_size: Vector2 = Vector2(64, 64)
@export var lock_margin := Vector2(10, 62)
@export var lock_tint: Color = Color("5e5a56")
@export_group("Description")
## The card says what the skill does. For cards the player stops to read, as in the open drawer; the ones that rise in
## a fight go without.
@export var described := false
## Side of the picture of such a card, its tier rhombus as a share of it, and the gap between two parts.
@export var described_icon_side := 112.0
@export var described_badge_ratio := 0.5
@export var described_gap := 8
## Font size of the description and the lines kept for it, however long the text is.
@export var desc_font_size := 17
@export var desc_lines := 3
## The same on phones, where the drawer is small.
@export var phone_icon_side := 74.0
@export var phone_gap := 4
@export var phone_desc_font_size := 20
@export var phone_desc_lines := 4
## Side of the picture on phones of a card without the description: the larger tags take some of its room.
@export var phone_plain_icon_side := 160.0
@export_group("Tier badge")
## Width (and height) of the tier rhombus, the same for every tier, as a share of the icon's side, and where its
## middle sits from the icon's middle, as a share of half that side.
@export var badge_ratio := 0.4
@export var badge_at := Vector2(0.74, 0.66)
@export_group("Price pill")
@export var price_fill := Color(0.12, 0.08, 0.06, 0.92)
@export var price_edge := Color("c99450")
## Text colour while the gold covers the price, and while it does not.
@export var price_ok_color := Color("ffd76a")
@export var price_short_color := Color("ff8f80")
@export var price_icon_size := Vector2(32, 32)
@export var price_font_size := 28
## The pill flashes to this brightness once when the price becomes affordable.
@export var price_flash_modulate := Color(1.9, 1.7, 1.2)
@export var price_flash_time := 0.4

## False while the card waits out of view, as in the shut drawer: a locked card then copies no screen and the tier's
## streak rests. The copy is made wherever the card lies, and on a phone each one costs as much as a full screen picture.
var on_screen := true:
	set(value):
		on_screen = value
		if _grey_copy != null:
			_grey_copy.visible = _locked and on_screen
		if _badge != null:
			_badge.set_process(on_screen)

var _card: Dictionary = {}
var _picked := false
var _reduced_motion := false
var _tween: Tween
var _price_box: PanelContainer
var _price: Label
var _price_icon: TextureRect
var _price_flash: Tween
var _affordable := true
var _lock: TextureRect
var _badge: TierBadge
var _tags: SkillTagRow
var _locked := false
var _grey: ColorRect
var _grey_copy: BackBufferCopy

@onready var _frame: Panel = %Frame
@onready var _band: PanelContainer = %KindBand
@onready var _kind: Label = %Kind
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %Name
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
	resized.connect(func() -> void: pivot_offset = size * grow_from)
	pivot_offset = size * grow_from
	_desc.visible = described
	if described:
		_make_room_for_desc()
	elif PhoneInput.enabled:
		_icon.custom_minimum_size = Vector2.ONE * phone_plain_icon_side
	_build_price()
	_build_lock()
	_build_badge()
	_build_tags()
	_build_grey()

## The black and white layer goes last, so it covers every part of the card; the copy just before it
## takes the screen as drawn up to this card (the whole viewport: a rect copy misses the HUD's scaling).
## Only locked cards copy.
func _build_grey() -> void:
	_grey_copy = BackBufferCopy.new()
	_grey_copy.name = "GreyCopy"
	_grey_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_grey_copy.visible = false
	add_child(_grey_copy)
	_grey = ColorRect.new()
	_grey.name = "Grey"
	_grey.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grey.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grey.material = (preload("res://art/materials/card_grayscale.tres") as ShaderMaterial).duplicate()
	_grey.visible = false
	add_child(_grey)
	resized.connect(_fit_grey)
	_fit_grey()

func _fit_grey() -> void:
	var mat := _grey.material as ShaderMaterial
	mat.set_shader_parameter(&"rect_size", size)
	var box := get_theme_stylebox(&"normal") as StyleBoxFlat
	if box != null:
		mat.set_shader_parameter(&"corner_radius", float(box.corner_radius_top_left))

## True while the card waits for gold: lock, black and white, and the face of a normal card.
func is_locked() -> bool:
	return _locked

func _set_locked(value: bool) -> void:
	_locked = value
	_lock.visible = value
	_grey.visible = value
	_grey_copy.visible = value and on_screen
	if value:
		add_theme_stylebox_override(&"disabled", get_theme_stylebox(&"normal"))
	elif not _picked:
		remove_theme_stylebox_override(&"disabled")
	queue_redraw()

## The price pill sits centred on the bottom edge: the amount and a gold coin on a dark rounded box.
func _build_price() -> void:
	_price_box = PanelContainer.new()
	_price_box.name = "Price"
	_price_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = price_fill
	box.border_color = price_edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(roundi(price_height * 0.5))
	box.content_margin_left = 14
	box.content_margin_right = 14
	_price_box.add_theme_stylebox_override(&"panel", box)
	var row := HBoxContainer.new()
	row.name = "Row"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_price_box.add_child(row)
	_price = Label.new()
	_price.name = "Amount"
	_price.theme_type_variation = &"RewardCardLevel"
	_price.add_theme_font_override(&"font", BOLD)
	_price.add_theme_font_size_override(&"font_size", price_font_size)
	_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_price.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_price)
	_price_icon = TextureRect.new()
	_price_icon.name = "Coin"
	_price_icon.texture = preload("res://art/icons/gold_icon.png")
	_price_icon.custom_minimum_size = price_icon_size
	_price_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_price_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_price_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_price_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_price_icon)
	_price_box.visible = false
	add_child(_price_box)
	_price_box.resized.connect(_place_price)
	resized.connect(_place_price)

## Centred on the bottom edge, as wide as its content.
func _place_price() -> void:
	var want := _price_box.get_combined_minimum_size()
	_price_box.size = Vector2(want.x, maxf(want.y, price_height))
	_price_box.position = Vector2((size.x - _price_box.size.x) * 0.5, size.y - price_margin - _price_box.size.y)
	_price_box.pivot_offset = _price_box.size * 0.5

## The tier rhombus lives on the icon, so it follows its size.
func _build_badge() -> void:
	_badge = TierBadge.new()
	_badge.name = "TierBadge"
	_badge.visible = false
	_icon.add_child(_badge)
	_icon.resized.connect(_place_badge)

## The description takes the same height on every card, so a short or a long one moves nothing.
func _make_room_for_desc() -> void:
	var font_size := phone_desc_font_size if PhoneInput.enabled else desc_font_size
	var lines := phone_desc_lines if PhoneInput.enabled else desc_lines
	_icon.custom_minimum_size = Vector2.ONE * (phone_icon_side if PhoneInput.enabled else described_icon_side)
	badge_ratio = described_badge_ratio
	(%Body as VBoxContainer).add_theme_constant_override(&"separation", phone_gap if PhoneInput.enabled else described_gap)
	_desc.add_theme_font_size_override(&"font_size", font_size)
	_desc.custom_minimum_size.y = ceilf(_desc.get_theme_font(&"font").get_height(font_size)) * lines

## The kind of damage and the tags sit right under the name.
func _build_tags() -> void:
	_tags = SkillTagRow.new()
	_tags.name = "Tags"
	_tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%Body.add_child(_tags)
	%Body.move_child(_tags, _name.get_index() + 1)

func _place_badge() -> void:
	var side := minf(_icon.size.x, _icon.size.y)
	_badge.size = Vector2.ONE * side * badge_ratio
	_badge.position = _icon.size * 0.5 + badge_at * side * 0.5 - _badge.size * 0.5

func _build_lock() -> void:
	_lock = TextureRect.new()
	_lock.name = "Lock"
	_lock.texture = preload("res://art/icons/lock_icon.png")
	_lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lock.self_modulate = lock_tint
	_lock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_lock.offset_left = -lock_margin.x - lock_icon_size.x
	_lock.offset_right = -lock_margin.x
	_lock.offset_top = lock_margin.y
	_lock.offset_bottom = lock_margin.y + lock_icon_size.y
	_lock.visible = false
	add_child(_lock)

## Shows what taking the card costs; 0 reads as free. A price the gold cannot cover reads in the
## short colour and the card cannot be pressed; the pill flashes once when the gold reaches the price.
func set_price(price: int, affordable: bool) -> void:
	if _price == null:
		return
	var was_shown := _price_box.visible
	_price_box.visible = true
	var free := price <= 0
	_price.text = tr(&"reward.price.free") if free else str(price)
	_price_icon.visible = not free
	_price.add_theme_color_override(&"font_color", price_ok_color if affordable else price_short_color)
	_set_locked(not affordable and not _picked)
	if affordable and not _affordable and was_shown and not free:
		_flash_price()
	_affordable = affordable
	_place_price()

func _flash_price() -> void:
	if _price_flash != null:
		_price_flash.kill()
	if _reduced_motion:
		_price_box.modulate = Color.WHITE
		return
	_price_box.modulate = price_flash_modulate
	_price_flash = _ui_tween()
	_price_flash.tween_property(_price_box, ^"modulate", Color.WHITE, price_flash_time)

func show_card(card: Dictionary) -> void:
	_card = card
	_set_picked(false)
	_scale_to(1.0, true)
	var styles: Array = KIND_STYLES.get(card.get("kind", &"ACTIVE"), KIND_STYLES[&"ACTIVE"])
	_frame.theme_type_variation = styles[0]
	_band.theme_type_variation = styles[1]
	_kind.text = tr(styles[2])
	var data := card.get("data") as SkillData
	var tier := clampi(int(card.get("tier", 0)), 0, TIER_LETTERS.size() - 1)
	TierRing.apply(_icon, data, tier)
	_badge.visible = card.has("tier")
	_badge.show_tier(tier, BOLD)
	_place_badge()
	_name.text = tr(data.name_key) if data != null else String(card.get("id", ""))
	_tags.show_skill(data, _is_high(data, tier))
	_desc.text = _what_it_does(card, data, tier)
	tooltip_text = _tip(card, data, _desc.text)
	visible = true

## Where the icon is on the screen.
func icon_rect() -> Rect2:
	return _icon.get_global_rect()

## True on the higher tier of a skill with a tier pair.
func _is_high(data: SkillData, tier: int) -> bool:
	return data != null and tier > SkillRunner.REWARD_CONFIG.tier_of(data.id)

func _what_it_does(card: Dictionary, data: SkillData, tier: int) -> String:
	if data == null:
		return ""
	return UiFormat.plain(SkillText.description(data, maxi(int(card.get("next_level", 1)), 1), _is_high(data, tier)))

## What the skill does and, for a card that comes again, what the pick does to its level and how far it goes.
func _tip(card: Dictionary, data: SkillData, tip: String) -> String:
	if data == null:
		return ""
	var countered := SkillText.counters(data, get_tree() if is_inside_tree() else null)
	if not countered.is_empty():
		tip += "\n" + countered
	# Only a stat card has levels: a skill has one.
	if data.get_max_level() > 1:
		tip = UiFormat.tr_fmt(&"reward.card.tip", {"max": data.get_max_level(), "desc": tip})
	if data.tower_upgrade:
		# The pick upgrades a random tower, so there is no level of the card itself to show.
		return tr(&"reward.level.random_tower") + "\n" + tip
	if not card.get("is_new", false):
		return UiFormat.tr_fmt(&"reward.level.up",
			{"from": card.get("level", 0), "to": card.get("next_level", 1)}) + "\n" + tip
	return tip

func is_picked() -> bool:
	return _picked

func _notification(what: int) -> void:
	# A Button redraws when it is enabled or disabled; the frame follows.
	if what == NOTIFICATION_DRAW and is_node_ready():
		# A locked card is black and white instead of faded.
		var dim := disabled and not _picked and not _locked
		_frame.modulate = disabled_tint if dim else Color.WHITE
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
