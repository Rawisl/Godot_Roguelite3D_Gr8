class_name ChestResultCard
extends PanelContainer
## One card a chest gave, for a group of the same card (ChestOpener.merge): the skill icon in the ring of
## its tier, its name, how many times it came, and what it paid (a NEW tag, shards with the bar of the
## card, or prestige for a card at the top level). The corner badge reads x<shards> for a card that paid
## shards and x<times> otherwise. The line under the bar says whether the card can be upgraded now
## (green) or how many shards it still lacks (red), and the bar is orange when it can. The frame and its glow take the colour of the tier
## (TierRing.color), so a rarer card shines more. It starts face down with the back in the colour of its
## tier; flip() turns it face up around its middle, reveal_now() does it at once.

signal flipped

const TEXT_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")

@export var card_size := Vector2(200, 350)
@export var icon_size := 116.0
## Seconds the card takes to turn face up (half to go edge on, half to open).
@export var flip_time := 0.34
@export var border_width := 4
@export var corner_radius := 14
@export var panel_color := Color(0.1098, 0.1216, 0.149, 0.96)
## The back: its fill is the tier colour darkened by this much.
@export var back_darken := 0.7
## Glow around the frame of tier C, and what each higher tier adds to it.
@export var glow_size := 10.0
@export var glow_per_tier := 8.0
@export var glow_alpha := 0.6
@export var new_color := Color("ffd23f")
## The line under the shard bar when the card can be upgraded, and when it lacks shards; the bar fill
## when it can (it keeps the theme's blue otherwise).
@export var ready_color := Color(0.48, 0.83, 0.54, 1.0)
@export var short_color := Color(0.9, 0.36, 0.31, 1.0)
@export var ready_bar_color := Color(0.94, 0.64, 0.23, 1.0)
@export var info_color := Color(0.98, 0.93, 0.8, 1)

## True once the card shows its face.
var face_up := true

var _icon := TextureRect.new()
var _name := Label.new()
var _tier := Label.new()
var _info := Label.new()
var _bar_text := Label.new()
var _bar := ProgressBar.new()
var _bar_slot := Control.new()
var _bar_count := Label.new()
var _count := Label.new()
var _back := PanelContainer.new()
var _back_mark := Label.new()
var _flip_tween: Tween


func _init() -> void:
	custom_minimum_size = card_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(_icon)
	for label: Label in [_name, _tier, _info, _bar_text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	_name.add_theme_font_override(&"font", TEXT_FONT)
	_name.add_theme_color_override(&"font_color", info_color)
	_name.add_theme_font_size_override(&"font_size", 20)
	_name.add_to_group(CapsText.KEEP_CASE)
	# Two lines high, so a long name does not make its card taller than the others.
	_name.custom_minimum_size = Vector2(0, 56)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tier.add_theme_font_override(&"font", TEXT_FONT)
	_tier.add_theme_font_size_override(&"font_size", 28)
	_info.add_theme_font_override(&"font", TEXT_FONT)
	_info.add_theme_font_size_override(&"font_size", 20)
	_info.add_to_group(CapsText.KEEP_CASE)
	_bar_text.add_theme_font_override(&"font", TEXT_FONT)
	_bar_text.add_theme_font_size_override(&"font_size", 16)
	_bar_text.add_to_group(CapsText.KEEP_CASE)
	# Every line has a place of its own with a fixed height, so the cards line up whatever they show.
	_info.custom_minimum_size = Vector2(0, 28)
	_bar_text.custom_minimum_size = Vector2(0, 24)
	_bar_text.autowrap_mode = TextServer.AUTOWRAP_OFF
	_bar.show_percentage = false
	_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar_slot.custom_minimum_size = Vector2(0, 30)
	_bar_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar_slot.add_child(_bar)
	# The shards over the bar: have/need.
	_bar_count.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bar_count.add_theme_font_override(&"font", TEXT_FONT)
	_bar_count.add_theme_font_size_override(&"font_size", 18)
	_bar_count.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_bar_count.add_theme_constant_override(&"outline_size", 5)
	_bar_count.add_to_group(CapsText.KEEP_CASE)
	_bar_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_bar_count)
	box.add_child(_bar_slot)
	# Over the whole card: how many times it came, and the back.
	var corner := Control.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(corner)
	_count.add_theme_font_override(&"font", TEXT_FONT)
	_count.add_theme_font_size_override(&"font_size", 24)
	_count.add_theme_color_override(&"font_color", new_color)
	_count.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_count.add_theme_constant_override(&"outline_size", 5)
	_count.add_to_group(CapsText.KEEP_CASE)
	_count.anchor_left = 1.0
	_count.anchor_right = 1.0
	_count.offset_left = -70.0
	_count.offset_right = -2.0
	_count.offset_top = -6.0
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.add_child(_count)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back_mark.text = "?"
	_back_mark.add_theme_font_override(&"font", TEXT_FONT)
	_back_mark.add_theme_font_size_override(&"font_size", 90)
	_back_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_back_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_back_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.add_child(_back_mark)
	add_child(_back)
	_back.visible = false
	resized.connect(func() -> void: pivot_offset = size * 0.5)


## result is one entry of ChestOpener.merge(), or a plain result of ChestOpener.open(); data is the
## SkillData of its card.
func show_result(result: Dictionary, data: SkillData) -> void:
	var tier: int = result["tier"]
	var colour := TierRing.color(tier)
	TierRing.apply(_icon, data, tier)
	_name.text = tr(data.name_key) if data != null else String(result["card"])
	_tier.text = String(RewardConfig.Tier.keys()[clampi(tier, 0, RewardConfig.Tier.size() - 1)])
	_tier.add_theme_color_override(&"font_color", colour)
	var count := int(result.get("count", 1))
	var paid := int(result["shards"])
	_count.text = "x%d" % paid if paid > 0 else "x%d" % count if count > 1 else ""
	_bar.visible = false
	_bar_text.text = ""
	var lines: Array[String] = []
	if result["is_new"]:
		lines.append(tr(&"chest.new"))
	if int(result["prestige"]) > 0:
		lines.append(UiFormat.tr_fmt(&"chest.prestige", {"n": result["prestige"]}))
	if paid > 0:
		var need := SkillCollection.CONFIG.shards_to_next(int(result["level"]))
		if need > 0:
			var have := int(result["shards_total"])
			var enough := have >= need
			_bar.max_value = need
			_bar.value = mini(have, need)
			_bar.visible = true
			if enough:
				var fill := StyleBoxFlat.new()
				fill.bg_color = ready_bar_color
				fill.set_corner_radius_all(5)
				_bar.add_theme_stylebox_override(&"fill", fill)
			else:
				_bar.remove_theme_stylebox_override(&"fill")
			_bar_text.text = tr(&"chest.shard_ready" if enough else &"chest.shard_missing")
			_bar_count.text = "%d/%d" % [have, need]
			_bar_text.add_theme_color_override(&"font_color", ready_color if enough else short_color)
	_info.text = "\n".join(lines)
	_info.add_theme_color_override(&"font_color", new_color if result["is_new"] else info_color)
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
	var back_frame := frame.duplicate() as StyleBoxFlat
	back_frame.bg_color = colour.darkened(back_darken)
	_back.add_theme_stylebox_override(&"panel", back_frame)
	_back_mark.add_theme_color_override(&"font_color", colour)
	CapsText.apply(self)


## Puts the card face down, showing its back.
func face_down() -> void:
	_stop_flip()
	face_up = false
	_back.visible = true
	scale = Vector2.ONE


## Turns the card face up after delay seconds: edge on, then open again. flipped comes at the end.
func flip(delay := 0.0) -> void:
	_stop_flip()
	pivot_offset = size * 0.5
	_flip_tween = create_tween()
	_flip_tween.tween_interval(delay)
	_flip_tween.tween_property(self, ^"scale:x", 0.0, flip_time * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_flip_tween.tween_callback(_show_face)
	_flip_tween.tween_property(self, ^"scale:x", 1.0, flip_time * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_flip_tween.tween_callback(flipped.emit)


## Face up at once, whatever the flip was doing.
func reveal_now() -> void:
	var was_up := face_up and scale.x >= 1.0
	_stop_flip()
	scale = Vector2.ONE
	_show_face()
	if not was_up:
		flipped.emit()


func _show_face() -> void:
	face_up = true
	_back.visible = false


func _stop_flip() -> void:
	if _flip_tween != null:
		_flip_tween.kill()
		_flip_tween = null
