class_name ChestResultCard
extends PanelContainer
## One card a chest gave: the skill icon in the ring of its tier, its name, and what it paid (a NEW
## tag, shards with the bar of the card, or prestige for a card at the top level). The frame and
## its glow take the colour of the tier (TierRing.color), so a rarer card shines more. flip_in()
## turns it face up.

@export var card_size := Vector2(190, 290)
@export var icon_size := 124.0
## Seconds the card takes to turn face up.
@export var flip_time := 0.28
@export var border_width := 4
@export var corner_radius := 14
@export var panel_color := Color(0.1098, 0.1216, 0.149, 0.96)
## Glow around the frame of tier C, and what each higher tier adds to it.
@export var glow_size := 10.0
@export var glow_per_tier := 8.0
@export var glow_alpha := 0.6
@export var new_color := Color("ffd23f")
@export var info_color := Color(0.98, 0.93, 0.8, 1)

var _icon := TextureRect.new()
var _name := Label.new()
var _tier := Label.new()
var _info := Label.new()
var _bar_text := Label.new()
var _bar := ProgressBar.new()


func _init() -> void:
	custom_minimum_size = card_size
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 6)
	add_child(box)
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(_icon)
	for label: Label in [_name, _tier, _info, _bar_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	_name.add_theme_color_override(&"font_color", info_color)
	_name.add_theme_font_size_override(&"font_size", 22)
	# Two lines high, so a long name does not make its card taller than the others.
	_name.custom_minimum_size = Vector2(0, 58)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tier.add_theme_font_size_override(&"font_size", 30)
	_info.add_theme_font_size_override(&"font_size", 24)
	_bar_text.add_theme_font_size_override(&"font_size", 18)
	_bar_text.add_theme_color_override(&"font_color", info_color)
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 10)
	box.add_child(_bar)


## result is one entry of ChestOpener.open(); data is the SkillData of its card.
func show_result(result: Dictionary, data: SkillData) -> void:
	var tier: int = result["tier"]
	var colour := TierRing.color(tier)
	TierRing.apply(_icon, data, tier)
	_name.text = tr(data.name_key) if data != null else String(result["card"])
	_tier.text = String(RewardConfig.Tier.keys()[clampi(tier, 0, RewardConfig.Tier.size() - 1)])
	_tier.add_theme_color_override(&"font_color", colour)
	_bar.visible = false
	_bar_text.visible = false
	if result["is_new"]:
		_info.text = tr(&"chest.new")
		_info.add_theme_color_override(&"font_color", new_color)
	elif int(result["prestige"]) > 0:
		_info.text = UiFormat.tr_fmt(&"chest.prestige", {"n": result["prestige"]})
		_info.add_theme_color_override(&"font_color", info_color)
	else:
		_info.text = UiFormat.tr_fmt(&"chest.shards", {"n": result["shards"]})
		_info.add_theme_color_override(&"font_color", info_color)
		var need := SkillCollection.CONFIG.shards_to_next(int(result["level"]))
		if need > 0:
			_bar.max_value = need
			_bar.value = mini(int(result["shards_total"]), need)
			_bar.visible = true
			_bar_text.text = UiFormat.tr_fmt(&"chest.shard_bar", {"cur": result["shards_total"], "need": need})
			_bar_text.visible = true
	var frame := StyleBoxFlat.new()
	frame.bg_color = panel_color
	frame.set_border_width_all(border_width)
	frame.border_color = colour
	frame.set_corner_radius_all(corner_radius)
	frame.content_margin_left = 10.0
	frame.content_margin_right = 10.0
	frame.content_margin_top = 12.0
	frame.content_margin_bottom = 12.0
	frame.shadow_color = Color(colour, glow_alpha)
	frame.shadow_size = int(glow_size + glow_per_tier * tier)
	add_theme_stylebox_override(&"panel", frame)
	CapsText.apply(self)


## Turns the card face up after delay seconds: it starts edge on and opens to its full width.
func flip_in(delay: float) -> void:
	scale = Vector2(0.0, 1.0)
	modulate.a = 0.0
	await get_tree().process_frame
	pivot_offset = size * 0.5
	var turn := create_tween().set_parallel()
	turn.tween_property(self, ^"scale:x", 1.0, flip_time).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	turn.tween_property(self, ^"modulate:a", 1.0, flip_time * 0.5).set_delay(delay)
