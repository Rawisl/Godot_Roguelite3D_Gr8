class_name RewardCard
extends Button
## One reward card, drawn from the card dictionary that RewardOfferGenerator builds.
## The look comes from the theme: the card itself is the RewardCard variation, and the frame and
## the kind band take the variation of the card's kind, so the kind shows by colour and by its
## label, and the price pill under the card says what it costs.
## The icon is the plain one with a ring of the card's tier under it (TierRing). Right of the icon a
## rhombus names the tier (TierBadge), glowing more for a higher tier; a NEW tag slanted along the ring sits
## just outside it at the top left.
## The card grows a little on hover, dips on press and keeps a glow once picked. These run on real
## time; Reduced motion turns them into instant changes. A card the gold cannot pay shows a lock in
## its top right corner and turns black and white, every part by its own brightness
## (art/materials/card_grayscale.tres). Once the drawer has opened, NEW pops once on a card the
## gold can pay.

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
	&"ACTIVE": [&"RewardFrameActive", &"RewardKindActive", &"RewardKindLabelLight"],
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
@export var price_height: float = 38.0
## Lock in the top right corner while the gold cannot pay the card: its size and distance from the
## edges.
@export var lock_icon_size: Vector2 = Vector2(64, 64)
@export var lock_margin: float = 10.0
@export var lock_tint: Color = Color("5e5a56")
@export_group("Icon tags")
## Width (and height) of the tier rhombus right of the icon, the same for every tier, as a share of
## the icon's side, and the gap between it and the icon.
@export var badge_ratio := 0.5833
@export var badge_gap := 6.0
## NEW tag just outside the ring at the icon's top left, slanted along the ring: size as a share of
## the icon's side, angle, colour and outline.
@export var new_font_ratio := 0.15
@export var new_angle_deg := -45.0
@export var new_color := Color("ffd23f")
@export var tag_outline_color := Color.BLACK
@export var tag_outline_size := 6
## Room kept between the NEW tag and the ring's outer edge, in pixels.
@export var tag_ring_gap := 3.0
## NEW pops each time the drawer opens: how many beats, the size each beat swells to and the
## seconds one beat takes (a quick swell, then it settles).
@export var new_pop_count := 1
@export var new_pop_scale := 2.0
@export var new_pop_time := 1.0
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
## Font size of the description on phones (the scene's size is for PC).
@export var phone_desc_size := 26
@export_group("Compact")
## The small card risen beside the drawer's tab: kind, icon, name and price only, the rest in the tooltip.
## Set before the card enters the tree. Its icon, font sizes and margins (sides, bottom).
@export var compact := false
@export var compact_icon := 52.0
@export var compact_name_size := 18
@export var compact_kind_size := 14
@export var compact_price_size := 19
@export var compact_margins := Vector2(8, 36)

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
var _new_tag: Label
var _new_pop: Tween
var _locked := false
var _grey: ColorRect
var _grey_copy: BackBufferCopy

@onready var _kind: Label = %Kind
@onready var _band: PanelContainer = %KindBand
@onready var _frame: Panel = %Frame
@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %Name
@onready var _level: Label = %Level
@onready var _desc: Label = %Desc

func _ready() -> void:
	if PhoneInput.enabled:
		# The drawer is small on a phone screen: the description reads larger there.
		_desc.add_theme_font_size_override(&"font_size", phone_desc_size)
	if compact:
		_make_compact()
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
	_build_tags()
	_build_grey()

func _make_compact() -> void:
	_desc.hide()
	_icon.custom_minimum_size = Vector2.ONE * compact_icon
	_name.add_theme_font_size_override(&"font_size", compact_name_size)
	_name.max_lines_visible = 2
	_name.add_theme_constant_override(&"line_spacing", -4)
	_kind.add_theme_font_size_override(&"font_size", compact_kind_size)
	price_font_size = compact_price_size
	price_icon_size = Vector2.ONE * (compact_price_size + 4)
	price_height = compact_price_size + 8.0
	price_margin = compact_margins.x
	lock_icon_size *= 0.5
	var margin := $Margin as MarginContainer
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top"]:
		margin.add_theme_constant_override(side, int(compact_margins.x))
	margin.add_theme_constant_override(&"margin_bottom", int(compact_margins.y))
	($Margin/Body as VBoxContainer).add_theme_constant_override(&"separation", 3)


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
	_grey_copy.visible = value
	if value:
		add_theme_stylebox_override(&"disabled", get_theme_stylebox(&"normal"))
	elif not _picked:
		remove_theme_stylebox_override(&"disabled")
	queue_redraw()

## NEW swells and settles new_pop_count times: called each time the drawer opens. A card the gold
## cannot pay stays still.
func pop_new() -> void:
	if not _new_tag.visible or _locked:
		return
	if _new_pop != null:
		_new_pop.kill()
	if _reduced_motion:
		_new_tag.scale = Vector2.ONE
		return
	# The first beat starts swollen, so the tag is big the moment the drawer opens.
	_new_tag.scale = Vector2.ONE * new_pop_scale
	_new_pop = _ui_tween()
	for i in maxi(new_pop_count, 1):
		if i > 0:
			_new_pop.tween_property(_new_tag, ^"scale", Vector2.ONE * new_pop_scale, new_pop_time * 0.3) 				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_new_pop.tween_property(_new_tag, ^"scale", Vector2.ONE, new_pop_time * 0.7) 			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
	_price.theme_type_variation = _level.theme_type_variation
	_price.add_theme_font_override(&"font", _kind.get_theme_font(&"font"))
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

## The tier letter and the NEW tag live on the icon, so they follow its size.
func _build_tags() -> void:
	var bold := _kind.get_theme_font(&"font")
	_badge = TierBadge.new()
	_badge.name = "TierBadge"
	_badge.visible = false
	_icon.add_child(_badge)
	_new_tag = _make_tag("NewTag", bold)
	_new_tag.text = tr(&"reward.badge.new")
	_new_tag.add_theme_color_override(&"font_color", new_color)
	_icon.resized.connect(_place_tags)

func _make_tag(tag_name: String, font: Font) -> Label:
	var tag := Label.new()
	tag.name = tag_name
	tag.add_theme_font_override(&"font", font)
	tag.add_theme_color_override(&"font_outline_color", tag_outline_color)
	tag.add_theme_constant_override(&"outline_size", tag_outline_size)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.visible = false
	_icon.add_child(tag)
	return tag

func _place_tags() -> void:
	var side := minf(_icon.size.x, _icon.size.y)
	if side <= 0.0:
		return
	# The rhombus: centred on the icon's height, its left corner badge_gap right of the icon.
	_badge.size = Vector2.ONE * side * badge_ratio
	_badge.position = Vector2(_icon.size.x + badge_gap, (_icon.size.y - _badge.size.y) * 0.5)
	_place_outside(_new_tag, roundi(side * new_font_ratio), Vector2(-1, -1), deg_to_rad(new_angle_deg))

## Size of a tag's drawn letters: capitals and their outline, not the label's line spacing.
func tag_ink(tag: Label) -> Vector2:
	var font := tag.get_theme_font(&"font")
	var font_size := tag.get_theme_font_size(&"font_size")
	return Vector2(font.get_string_size(tag.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x,
			font.get_ascent(font_size) * 0.75) + Vector2.ONE * tag_outline_size

## Puts a tag on the ring's outside towards dir, turned by angle, with the nearest point of its letters
## tag_ring_gap away from the ring's outer edge (the frame's rounded corner on a square icon).
func _place_outside(tag: Label, font_size: int, dir: Vector2, angle: float) -> void:
	tag.add_theme_font_size_override(&"font_size", font_size)
	tag.size = tag.get_combined_minimum_size()
	tag.pivot_offset = tag.size * 0.5
	tag.rotation = angle
	var half_ink := tag_ink(tag) * 0.5
	var limit := minf(_icon.size.x, _icon.size.y) * 0.5 * TierRing.corner_reach(_icon.texture) + tag_ring_gap
	# The nearest point of the turned box to the icon's centre sits half its height in from its centre.
	var at := dir.normalized() * (limit + half_ink.y)
	for i in 8:
		var local := (-at).rotated(-angle)
		var nearest := local.clamp(-half_ink, half_ink)
		var gap := (local - nearest).length()
		if gap >= limit - 0.5:
			break
		at += dir.normalized() * (limit - gap)
	tag.position = _icon.size * 0.5 + at - tag.size * 0.5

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
	var kind: StringName = card.get("kind", &"ACTIVE")
	var styles: Array = KIND_STYLES.get(kind, KIND_STYLES[&"ACTIVE"])
	_frame.theme_type_variation = styles[0]
	_band.theme_type_variation = styles[1]
	_kind.theme_type_variation = styles[2]
	var data := card.get("data") as SkillData
	# The band names only the kind: the tier is on the rhombus.
	_kind.text = tr(KIND_KEYS.get(kind, &""))
	var tier := clampi(int(card.get("tier", 0)), 0, TIER_LETTERS.size() - 1)
	TierRing.apply(_icon, data, tier)
	_badge.visible = card.has("tier")
	_badge.show_tier(tier, _kind.get_theme_font(&"font"))
	_name.text = tr(data.name_key) if data != null else String(card.get("id", ""))
	var is_new: bool = card.get("is_new", false) and not (data != null and data.tower_upgrade)
	_new_tag.visible = is_new
	# A new card says so on its icon, so the level line is left out.
	_level.visible = not is_new and not compact
	if data != null and data.tower_upgrade:
		# The pick upgrades a random tower, so there is no level of the card itself to show.
		_level.text = tr(&"reward.level.random_tower")
	elif card.get("rank_up", false):
		# The held skill moves to the card's tier and starts again at level 1.
		_level.text = UiFormat.tr_fmt(&"reward.level.rank_up",
			{"rank": RewardConfig.Tier.keys()[clampi(tier, 0, RewardConfig.Tier.size() - 1)]})
	elif not is_new:
		_level.text = UiFormat.tr_fmt(&"reward.level.up",
			{"from": card.get("level", 0), "to": card.get("next_level", 1)})
	_place_tags()
	_desc.text = UiFormat.plain(tr(data.description_key)) if data != null else ""
	var max_level := data.get_max_level() if data != null else 0
	tooltip_text = UiFormat.tr_fmt(&"reward.card.tip", {"desc": _desc.text, "max": max_level})
	visible = true

func is_picked() -> bool:
	return _picked

func _notification(what: int) -> void:
	# A Button redraws when it is enabled or disabled; the frame and band follow.
	if what == NOTIFICATION_DRAW and is_node_ready():
		# A locked card is black and white instead of faded.
		var dim := disabled and not _picked and not _locked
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
