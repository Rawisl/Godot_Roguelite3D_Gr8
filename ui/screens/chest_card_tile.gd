class_name ChestCardTile
extends PanelContainer
## One skill card in the list of the chest screen: only the icon in the ring of its tier and the bar of
## its shards, with the name as the tooltip. A card the account does not own is grey with an empty bar; a
## card that can be upgraded has an orange bar.

const NAME_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")

@export var tile_size := Vector2(150, 142)
@export var icon_size := 84.0
@export var border_width := 3
@export var corner_radius := 10
## A tile is a hole in the wood of the signpost: its inside and its edge, darker while the card is not owned.
## Only the ring of the icon has the colour of the tier.
@export var panel_color := Color("2c1b10")
@export var edge_color := Color("6e4a2b")
@export var locked_panel_color := Color("0d0805")
@export var locked_edge_color := Color("2f2015")
## A card the account does not own is black and white (the icon through the ring shader) and dimmed by this.
@export var locked_tint := Color(0.7, 0.7, 0.7, 1.0)
## The bar fill of a card that can be upgraded now.
@export var ready_bar_color := Color(0.94, 0.64, 0.23, 1.0)
@export var ready_text_color := Color("1c1f26")
## Letters of the shards on the bar.
@export var count_size := 19

var card_id: StringName

var _icon := TextureRect.new()
var _bar := ProgressBar.new()
var _count := Label.new()


func _init() -> void:
	custom_minimum_size = tile_size
	mouse_filter = Control.MOUSE_FILTER_PASS
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_icon.custom_minimum_size = Vector2(icon_size, icon_size)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_icon)
	_bar.show_percentage = false
	_bar.theme_type_variation = &"ChestBar"
	_bar.custom_minimum_size = Vector2(0, 24)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_bar)
	# The shards over the bar: have/need.
	_count.set_anchors_preset(Control.PRESET_FULL_RECT)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.add_theme_font_override(&"font", NAME_FONT)
	_count.add_theme_font_size_override(&"font_size", count_size)
	_count.add_theme_color_override(&"font_color", Color.WHITE)
	_count.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	_count.add_theme_constant_override(&"outline_size", 4)
	_count.add_to_group(CapsText.KEEP_CASE)
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(_count)


## Shows the card of the account in meta (the "meta" save section); data is the skill of the card.
func show_card(new_card_id: StringName, meta: Dictionary, data: SkillData) -> void:
	card_id = new_card_id
	var tier := SkillCard.tier_of(card_id)
	var owned := SkillCollection.is_owned(meta, card_id)
	TierRing.apply(_icon, data, tier)
	if _icon.material is ShaderMaterial:
		(_icon.material as ShaderMaterial).set_shader_parameter(&"grey", 0.0 if owned else 1.0)
	tooltip_text = tr(data.name_key) if data != null else String(card_id)
	modulate = Color.WHITE if owned else locked_tint
	var need := SkillCollection.CONFIG.shards_to_next(SkillCollection.get_level(meta, card_id)) if owned else 0
	if not owned:
		_bar.max_value = 1.0
		_bar.value = 0.0
		_count.text = "0/%d" % SkillCollection.CONFIG.shards_to_next(0)
	elif need <= 0:
		_count.text = tr(&"chest.tile_max")
		# The top level: nothing more to collect, the bar stays full.
		_bar.max_value = 1.0
		_bar.value = 1.0
	else:
		var have := SkillCollection.get_shards(meta, card_id)
		_bar.max_value = need
		_bar.value = mini(have, need)
		_count.text = "%d/%d" % [have, need]
	if owned and need > 0 and SkillCollection.get_shards(meta, card_id) >= need:
		var fill := StyleBoxFlat.new()
		fill.bg_color = ready_bar_color
		fill.set_corner_radius_all(4)
		fill.corner_detail = 1
		_bar.add_theme_stylebox_override(&"fill", fill)
		_count.add_theme_color_override(&"font_color", ready_text_color)
		_count.add_theme_constant_override(&"outline_size", 0)
	else:
		_bar.remove_theme_stylebox_override(&"fill")
		_count.add_theme_color_override(&"font_color", Color.WHITE)
		_count.add_theme_constant_override(&"outline_size", 4)
	var frame := StyleBoxFlat.new()
	frame.bg_color = panel_color if owned else locked_panel_color
	frame.set_border_width_all(border_width)
	frame.border_color = edge_color if owned else locked_edge_color
	frame.set_corner_radius_all(corner_radius)
	frame.corner_detail = 1
	frame.set_content_margin_all(8.0)
	add_theme_stylebox_override(&"panel", frame)
