class_name SkillDetailPanel
extends Control
## The detail panel of one skill card, over the pool screen. Head: the icon, the name, the meta level
## and the shard bar with the Upgrade button. Body: the description with the numbers of the card at its
## tier (damage as a share of the base damage, areas in metres, times in seconds), each with the number
## the next meta level gives, beside a clip of the skill when there is one. Closes on Esc or a click
## outside. Made of the wood of the pool screen, the iron of its corners in the colour of the tier. The upgrade itself is done by the screen that owns the save.
## With asks on (the upgrade screen) the Upgrade button stands in the middle of the foot, under the question.

signal upgrade_pressed(card_id: StringName)
signal closed

const BODY_FONT := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
const HEAD_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
const CLIP := preload("res://ui/screens/encyclopedia_clip.gd")
const DRAG_SCROLL := preload("res://ui/screens/drag_scroll.gd")
## The one layout serves the phone too, this much larger.
const PHONE_SCALE := 1.35
const ROMAN: Array[String] = ["0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
## The rows shown, in this order: the keys of SkillData.values with a label (skill.stat.<key>).
const DAMAGE_KEYS: Array[StringName] = [&"big_damage", &"damage", &"wave_damage", &"ring_damage", &"slash_damage", &"whirl_damage",
		&"burst_damage", &"crack_damage", &"explode_damage", &"pool_damage",
		&"pulse_damage", &"burn_damage", &"dps", &"close_damage", &"shatter_damage",
		&"soul_damage", &"star_damage", &"launch_damage", &"burn", &"reflect"]
const AREA_KEYS: Array[StringName] = [&"radius", &"burst_radius", &"width", &"range", &"reach", &"cast_range", &"cone", &"jump_range", &"trigger_radius", &"star_radius"]
const EFFECT_KEYS: Array[StringName] = [&"stun", &"duration", &"burn_duration", &"pool_time", &"slow_time", &"taunt_time",
		&"slow", &"push", &"burst_push", &"hit_interval", &"hits", &"cost_pct", &"soul_start", &"fuse", &"freeze", &"red_mult", &"perfect_mult", &"attack_speed"]

@export var dim_color := Color(0.0, 0.0, 0.0, 0.7)
@export var panel_size := Vector2(1036, 700)
## The panel with the question at its foot, and the same on a phone, where it takes nearly the whole height.
@export var asking_size := Vector2(1160, 900)
@export var phone_size := Vector2(1640, 1020)
@export var beam := 24.0
@export var panel_margin := 46.0
## The rims of the head, the text and the clip.
@export var rim_color := Color("867e76")
## How much of the colour of the tier the iron of the corners takes.
@export_range(0.0, 1.0) var corner_tint := 0.55
@export var text_color := Color(0.98, 0.93, 0.8, 1.0)
@export var dim_text_color := Color(0.72, 0.68, 0.6, 1.0)
@export var value_color := Color(1.0, 0.83, 0.47, 1.0)
## The **marked** words of the texts: bold in this colour.
@export var highlight_color := Color(1.0, 0.78, 0.28, 1.0)
@export var gain_color := Color(0.48, 0.83, 0.54, 1.0)
@export var bar_color := Color(0.94, 0.64, 0.23, 1.0)
@export var icon_size := 84.0
@export var clip_size := Vector2(380, 380)
## On a phone the clip is as wide as its picture is at that height, and the text has the rest.
@export var phone_clip_size := Vector2(430, 430)

## Set before the panel enters the tree.
var asks := false
var card_id: StringName
var upgrade_button := Button.new()
## The other answer to the question; Close when the card cannot be upgraded.
var no_button := Button.new()
var bar := ProgressBar.new()

var _panel: PanelContainer
var _frame: ChestBoard
var _icon := TextureRect.new()
var _name := Label.new()
var _level := Label.new()
var _shards := Label.new()
var _text := VBoxContainer.new()
var _clip_holder := VBoxContainer.new()
var _question := Label.new()
var _cost := Label.new()
var _zoom := PHONE_SCALE if PhoneInput.enabled else 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = dim_color
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = phone_size if PhoneInput.enabled else asking_size if asks else panel_size
	_frame = ChestBoard.new()
	_frame.beam = beam
	_frame.bracket = beam * 2.6
	_frame.rivet_radius = 4.6
	_frame.set_content_margin_all(panel_margin)
	_panel.add_theme_stylebox_override(&"panel", _frame)
	centre.add_child(_panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 14)
	_panel.add_child(stack)
	stack.add_child(_build_head())
	var body := HBoxContainer.new()
	body.add_theme_constant_override(&"separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(body)
	# No scroll bar (the theme hides it): the text scrolls by the wheel and by a drag of the mouse or a finger.
	var scroll := ScrollContainer.new()
	scroll.set_script(DRAG_SCROLL)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_theme_stylebox_override(&"panel", _box_style())
	body.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	scroll.add_child(margin)
	_text.add_theme_constant_override(&"separation", 6)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(_text)
	_clip_holder.custom_minimum_size = phone_clip_size if PhoneInput.enabled else clip_size
	_clip_holder.size_flags_horizontal = Control.SIZE_SHRINK_END
	body.add_child(_clip_holder)
	if asks:
		stack.add_child(_build_foot())
	(no_button if asks else upgrade_button).grab_focus.call_deferred()


## Shows the card of the account in meta (the "meta" save section); data is the skill of the card.
func show_card(new_card_id: StringName, meta: Dictionary, data: SkillData) -> void:
	card_id = new_card_id
	var config := SkillCollection.CONFIG
	var tier := SkillCard.tier_of(card_id)
	var owned := SkillCollection.is_owned(meta, card_id)
	var level := SkillCollection.get_level(meta, card_id)
	var colour := TierRing.color(tier)
	_frame.metal_light = rim_color.lerp(colour, corner_tint).darkened(0.2)
	TierRing.apply(_icon, data, tier)
	_name.text = tr(data.name_key) if data != null else String(card_id)
	var maxed := level >= config.max_level()
	_level.text = tr(&"collection.locked") if not owned else UiFormat.tr_fmt(&"detail.level", {"roman": ROMAN[clampi(level, 0, ROMAN.size() - 1)]})
	bar.visible = owned and not maxed
	_shards.visible = owned
	upgrade_button.visible = owned
	if owned and maxed:
		_shards.text = tr(&"collection.max")
		upgrade_button.text = tr(&"collection.max")
		upgrade_button.disabled = true
	elif owned:
		var need := config.shards_to_next(level)
		var have := SkillCollection.get_shards(meta, card_id)
		bar.max_value = need
		bar.value = mini(have, need)
		_shards.text = "%d / %d" % [have, need]
		upgrade_button.text = tr(&"collection.upgrade")
		upgrade_button.disabled = not SkillCollection.can_level_up(meta, card_id)
	if asks:
		_fill_foot(meta, config.shards_to_next(level))
	_fill_text(data, tier, level, owned)
	_fill_clip(data, tier)
	CapsText.apply(_name)
	CapsText.apply(upgrade_button)
	CapsText.apply(no_button)


## Plays the pop of a card that was just upgraded.
func pop() -> void:
	_panel.pivot_offset = _panel.size * 0.5
	var tween := create_tween()
	tween.tween_property(_panel, ^"scale", Vector2.ONE * 1.02, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, ^"scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func close() -> void:
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


func _on_dim_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		close()


func _box_style(wooden := false) -> ChestTile:
	var style := ChestTile.new()
	style.wooden = wooden
	style.wood = Color(0.42, 0.39, 0.37)
	style.rim = rim_color
	style.set_content_margin_all(style.rim_width + 2.0)
	return style


## Icon, name, the small level line, the shard bar with its count above its right end, and the button.
func _build_head() -> Control:
	var head := PanelContainer.new()
	head.add_theme_stylebox_override(&"panel", _box_style(true))
	var margin := MarginContainer.new()
	for side in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 12)
	head.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	margin.add_child(row)
	_icon.custom_minimum_size = Vector2(icon_size, icon_size) * _zoom
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_icon)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override(&"separation", 2)
	row.add_child(mid)
	_name.add_theme_font_size_override(&"font_size", _px(32))
	_name.add_theme_color_override(&"font_color", text_color)
	mid.add_child(_name)
	_level.add_theme_font_override(&"font", BODY_FONT)
	_level.add_theme_font_size_override(&"font_size", _px(17))
	_level.add_theme_color_override(&"font_color", dim_text_color)
	_level.add_to_group(CapsText.KEEP_CASE)
	mid.add_child(_level)
	_shards.add_theme_font_override(&"font", HEAD_FONT)
	_shards.add_theme_font_size_override(&"font_size", _px(17))
	_shards.add_theme_color_override(&"font_color", bar_color)
	_shards.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mid.add_child(_shards)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 14) * _zoom
	bar.theme_type_variation = &"ChestBar"
	var fill := StyleBoxFlat.new()
	fill.bg_color = bar_color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override(&"fill", fill)
	mid.add_child(bar)
	upgrade_button.theme_type_variation = &"ChestOpenSilver"
	upgrade_button.add_theme_font_size_override(&"font_size", _px(24))
	upgrade_button.custom_minimum_size = Vector2(200, 60) * _zoom
	upgrade_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	upgrade_button.pressed.connect(func() -> void: upgrade_pressed.emit(card_id))
	if not asks:
		row.add_child(upgrade_button)
	return head


## The question, what the upgrade costs and the Upgrade button in the middle, and No on the left.
func _build_foot() -> Control:
	var foot := HBoxContainer.new()
	no_button.theme_type_variation = &"ChestPlainSilver"
	no_button.add_theme_font_size_override(&"font_size", _px(24))
	no_button.custom_minimum_size = Vector2(190, 60) * _zoom
	no_button.size_flags_vertical = Control.SIZE_SHRINK_END
	no_button.pressed.connect(close)
	foot.add_child(no_button)
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override(&"separation", 0)
	foot.add_child(middle)
	for line: Label in [_question, _cost]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_to_group(CapsText.KEEP_CASE)
		middle.add_child(line)
	_question.add_theme_font_override(&"font", HEAD_FONT)
	_question.add_theme_font_size_override(&"font_size", _px(24))
	_question.add_theme_color_override(&"font_color", text_color)
	_cost.add_theme_font_override(&"font", BODY_FONT)
	_cost.add_theme_font_size_override(&"font_size", _px(19))
	_cost.add_theme_color_override(&"font_color", bar_color)
	var gap := Control.new()
	gap.custom_minimum_size.y = _px(8)
	middle.add_child(gap)
	upgrade_button.custom_minimum_size.x = _px(260)
	upgrade_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	middle.add_child(upgrade_button)
	# As wide as No, so the middle is the middle of the panel.
	var balance := Control.new()
	balance.custom_minimum_size.x = no_button.custom_minimum_size.x
	foot.add_child(balance)
	for answer: Button in [no_button, upgrade_button]:
		answer.add_to_group(CapsText.KEEP_CASE)
		# Hovering moves keyboard focus too, so only one button is ever highlighted.
		answer.mouse_entered.connect(answer.grab_focus)
	return foot


## A card short of shards or at the top level is only for reading: the foot says why, and Upgrade is off.
func _fill_foot(meta: Dictionary, need: int) -> void:
	var have := SkillCollection.get_shards(meta, card_id)
	if need <= 0:
		_question.text = tr(&"upgrade.max")
	elif upgrade_button.disabled:
		_question.text = UiFormat.tr_fmt(&"upgrade.short", {"n": need - have})
		_cost.text = tr(&"upgrade.short.how")
	else:
		_question.text = tr(&"upgrade.ask")
		_cost.text = UiFormat.tr_fmt(&"upgrade.cost", {"need": need, "left": have - need})
	no_button.text = tr(&"dialog.close" if upgrade_button.disabled else &"upgrade.no")


func _px(size: float) -> int:
	return roundi(size * _zoom)


func _fill_text(data: SkillData, tier: int, level: int, owned: bool) -> void:
	for child in _text.get_children():
		child.queue_free()
	if data == null:
		return
	var low := SkillRunner.REWARD_CONFIG.tier_of(data.id)
	var high := not data.single_tier and tier > low
	_add_rich(SkillText.description(data, 1, high), dim_text_color, 20)
	_add_tags(data, tier)
	# The card of the higher tier reads its own wording, which already holds what the higher tier changes.
	var lore := _lore(data, high)
	if not lore.is_empty():
		_add_rich(lore, text_color, 18)
	var config := SkillCollection.CONFIG
	var now := config.boost(data, level)
	var next := config.boost(data, mini(level + 1, config.max_level()))
	_add_group(&"detail.group.damage", DAMAGE_KEYS, data, now, next, tier, level, high, owned)
	_add_group(&"detail.group.area", AREA_KEYS, data, now, next, tier, level, high, owned)
	_add_group(&"detail.group.effect", EFFECT_KEYS, data, now, next, tier, level, high, owned)


## The explanation of the card: the higher tier's own wording when the skill has one.
func _lore(data: SkillData, high: bool) -> String:
	for key in ([&"notes_high", &"notes"] if high else [&"notes"]):
		var full := "bestiary.skill.%s.%s" % [data.id, key]
		if tr(full) != full:
			return SkillText.fill(tr(full), data, 1, high)
	return ""


## The label of a row: the skill's own wording for the tier when it has one, else the shared one.
func _row_label(data: SkillData, key: StringName, high: bool) -> String:
	var own := "skill.stat.%s.%s" % [data.id, key]
	for candidate in ([own + ".high", own] if high else [own]):
		if tr(candidate) != candidate:
			return tr(candidate)
	return tr("skill.stat.%s" % key)


## The tags under the description: how the skill is cast, the kind of damage and the cooldown.
func _add_tags(data: SkillData, tier: int) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 8)
	var tags: Array[String] = [tr(&"reward.slots.active"), tr("damage." + Enums.damage_type_key(data.damage_type).to_lower()),
			UiFormat.tr_fmt(&"detail.cooldown", {"s": UiFormat.num(SkillRunner.REWARD_CONFIG.tier_cooldown(tier))})]
	for tag in tags:
		var chip := PanelContainer.new()
		var style := ChestTile.new()
		style.wood = Color(0.42, 0.39, 0.37)
		style.rim = rim_color
		style.rim_width = 2.0
		style.corner = 5.0
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 2
		style.content_margin_bottom = 2
		chip.add_theme_stylebox_override(&"panel", style)
		var label := Label.new()
		label.text = tag
		label.add_theme_font_override(&"font", HEAD_FONT)
		label.add_theme_font_size_override(&"font_size", _px(15))
		label.add_theme_color_override(&"font_color", dim_text_color)
		label.add_to_group(CapsText.KEEP_CASE)
		chip.add_child(label)
		flow.add_child(chip)
	_text.add_child(flow)


## A paragraph in which the **marked** parts stand out: bold and in the highlight colour.
func _add_rich(text: String, colour: Color, size: int) -> void:
	if text.is_empty():
		return
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.add_theme_font_override(&"normal_font", BODY_FONT)
	rich.add_theme_font_override(&"bold_font", HEAD_FONT)
	rich.add_theme_font_size_override(&"normal_font_size", _px(size))
	rich.add_theme_font_size_override(&"bold_font_size", _px(size))
	rich.add_theme_color_override(&"default_color", colour)
	rich.text = UiFormat.marked(text, highlight_color)
	rich.add_to_group(CapsText.KEEP_CASE)
	_text.add_child(rich)


## One block of rows (damage, area or effect): "label: value -> value at the next level" for each key the
## skill has, the value in the tier of the card with the meta level of the card.
func _add_group(title_key: StringName, keys: Array[StringName], data: SkillData, now: SkillData, next: SkillData,
		tier: int, level: int, high: bool, owned: bool) -> void:
	var rows: Array[String] = []
	var config := SkillCollection.CONFIG
	for key in keys:
		if not data.values.has(key) or (key in data.high_only_values and not high):
			continue
		var current := _shown_value(key, now, tier, level, high)
		var upcoming := _shown_value(key, next, tier, mini(level + 1, config.max_level()), high)
		var row := "%s: [color=#%s]%s[/color]" % [_row_label(data, key, high), value_color.to_html(false), _with_unit(key, current)]
		if owned and level < config.max_level() and not is_equal_approx(current, upcoming):
			row += " [color=#%s]› %s[/color]" % [gain_color.to_html(false), _with_unit(key, upcoming)]
		rows.append(row)
	if rows.is_empty():
		return
	var title := Label.new()
	title.text = tr(title_key)
	title.add_theme_font_override(&"font", HEAD_FONT)
	title.add_theme_font_size_override(&"font_size", _px(19))
	title.add_theme_color_override(&"font_color", TierRing.color(tier))
	title.add_to_group(CapsText.KEEP_CASE)
	_text.add_child(title)
	for row in rows:
		var rich := RichTextLabel.new()
		rich.bbcode_enabled = true
		rich.fit_content = true
		rich.scroll_active = false
		rich.add_theme_font_override(&"normal_font", BODY_FONT)
		rich.add_theme_font_size_override(&"normal_font_size", _px(18))
		rich.add_theme_color_override(&"default_color", text_color)
		rich.text = row
		rich.add_to_group(CapsText.KEEP_CASE)
		_text.add_child(rich)


## The value of a key at skill level 1 on the tier of the card; damage keys also carry the damage
## share of the meta level, which the caster applies on top of the skill's own number.
func _shown_value(key: StringName, boosted: SkillData, tier: int, level: int, high: bool) -> float:
	var value := SkillText.tier_value(boosted, key, 1, high)
	if key in DAMAGE_KEYS:
		value *= SkillCollection.CONFIG.damage_mult(tier, level)
	return value


func _with_unit(key: StringName, value: float) -> String:
	return SkillText.value_text(key, value)


## The clip of the skill at the tier of the card when one was recorded, else its icon big.
func _fill_clip(data: SkillData, tier: int) -> void:
	for child in _clip_holder.get_children():
		child.queue_free()
	if data == null:
		return
	var low := SkillRunner.REWARD_CONFIG.tier_of(data.id)
	var clip := "%s_%s" % [data.id, "high" if not data.single_tier and tier > low else "low"]
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override(&"panel", _box_style())
	frame.custom_minimum_size = _clip_holder.custom_minimum_size
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_clip_holder.add_child(frame)
	if CLIP.has_clip(clip):
		var player: TextureRect = CLIP.new()
		frame.add_child(player)
		player.call(&"play", clip)
		return
	var picture := TextureRect.new()
	picture.texture = data.icon
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(picture)
