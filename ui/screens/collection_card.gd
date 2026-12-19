class_name CollectionCard
extends PanelContainer
## One skill card of the collection screen: the icon in the ring of its tier, the name, the meta level,
## the shard bar and the Upgrade button. A card the account does not own is greyed out. Rolling over
## the button tells what the next level adds.

signal upgrade_pressed(card_id: StringName)
signal pool_pressed(card_id: StringName)

@export var card_size := Vector2(200, 372)
@export var icon_size := 112.0
@export var border_width := 3
@export var corner_radius := 12
@export var panel_color := Color(0.1098, 0.1216, 0.149, 0.96)
@export var text_color := Color(0.98, 0.93, 0.8, 1.0)
@export var locked_tint := Color(0.42, 0.4, 0.38, 1.0)
## Border of a card that is in the pool, wider than the others.
@export var pool_border_width := 6
## Seconds and size of the pop after an upgrade.
@export var pop_time := 0.22
@export var pop_scale := 1.08

var card_id: StringName
var upgrade_button := Button.new()
var pool_button := Button.new()

var _icon := TextureRect.new()
var _name := Label.new()
var _tier := Label.new()
var _level := Label.new()
var _bar := ProgressBar.new()
var _bar_text := Label.new()


func _init() -> void:
	custom_minimum_size = card_size
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 4)
	add_child(box)
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(_icon)
	for label: Label in [_name, _tier, _level, _bar_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override(&"font_color", text_color)
		box.add_child(label)
	_name.add_theme_font_size_override(&"font_size", 22)
	# Two lines high, so a long name does not make its card taller than the others.
	_name.custom_minimum_size = Vector2(0, 58)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tier.add_theme_font_size_override(&"font_size", 26)
	_level.add_theme_font_size_override(&"font_size", 20)
	_bar_text.add_theme_font_size_override(&"font_size", 18)
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	box.add_child(_bar)
	upgrade_button.add_theme_font_size_override(&"font_size", 24)
	upgrade_button.pressed.connect(func() -> void: upgrade_pressed.emit(card_id))
	box.add_child(upgrade_button)
	pool_button.add_theme_font_size_override(&"font_size", 20)
	pool_button.pressed.connect(func() -> void: pool_pressed.emit(card_id))
	box.add_child(pool_button)


## Shows the card of the account in meta (the "meta" save section); data is the skill of the card.
func show_card(new_card_id: StringName, meta: Dictionary, data: SkillData) -> void:
	card_id = new_card_id
	var config := SkillCollection.CONFIG
	var tier := SkillCard.tier_of(card_id)
	var owned := SkillCollection.is_owned(meta, card_id)
	var level := SkillCollection.get_level(meta, card_id)
	var colour := TierRing.color(tier)
	TierRing.apply(_icon, data, tier)
	_name.text = tr(data.name_key) if data != null else String(card_id)
	_tier.text = String(RewardConfig.Tier.keys()[clampi(tier, 0, RewardConfig.Tier.size() - 1)])
	_tier.add_theme_color_override(&"font_color", colour)
	modulate = Color.WHITE if owned else locked_tint
	var frame := StyleBoxFlat.new()
	frame.bg_color = panel_color
	frame.set_border_width_all(border_width)
	var pooled := owned and SkillCollection.in_pool(meta, card_id)
	frame.set_border_width_all(pool_border_width if pooled else border_width)
	frame.border_color = colour if owned else colour.darkened(0.5)
	frame.set_corner_radius_all(corner_radius)
	frame.set_content_margin_all(10.0)
	add_theme_stylebox_override(&"panel", frame)
	_bar.visible = owned and level < config.max_level()
	_bar_text.visible = _bar.visible
	pool_button.visible = owned
	if owned:
		pool_button.text = tr(&"collection.pool_remove" if pooled else &"collection.pool_add")
		pool_button.disabled = not (SkillCollection.can_remove_from_pool(meta, card_id) if pooled \
				else SkillCollection.can_add_to_pool(meta, card_id))
	if not owned:
		_level.text = tr(&"collection.locked")
		upgrade_button.text = tr(&"collection.upgrade")
		upgrade_button.disabled = true
		upgrade_button.tooltip_text = ""
		CapsText.apply(self)
		return
	_level.text = UiFormat.tr_fmt(&"collection.level", {"level": level, "max": config.max_level()})
	if level >= config.max_level():
		upgrade_button.text = tr(&"collection.max")
		upgrade_button.disabled = true
		upgrade_button.tooltip_text = ""
	else:
		var need := config.shards_to_next(level)
		var shards := SkillCollection.get_shards(meta, card_id)
		_bar.max_value = need
		_bar.value = mini(shards, need)
		_bar_text.text = UiFormat.tr_fmt(&"chest.shard_bar", {"cur": shards, "need": need})
		upgrade_button.text = tr(&"collection.upgrade")
		upgrade_button.disabled = not SkillCollection.can_level_up(meta, card_id)
		upgrade_button.tooltip_text = UiFormat.tr_fmt(&"collection.next_gain", {
			"area": roundi(config.area_step * 100.0),
			"duration": roundi(config.duration_step * 100.0),
			"damage": roundi(config.damage_step_by_tier[clampi(tier, 0, config.damage_step_by_tier.size() - 1)] * 100.0),
		})
	CapsText.apply(self)


## A short pop after the card was upgraded.
func pop() -> void:
	pivot_offset = size * 0.5
	var tween := create_tween()
	tween.tween_property(self, ^"scale", Vector2.ONE * pop_scale, pop_time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, ^"scale", Vector2.ONE, pop_time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
