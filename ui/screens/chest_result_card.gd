class_name ChestResultCard
extends PanelContainer
## One card a chest gave, for a group of the same card (ChestOpener.merge): the skill icon in the ring of
## its tier with the badge of the tier, its name, what it paid (unlocked, shards or prestige) and the bar
## of the card's shards, orange when it can be upgraded now. A card that came for the first time has a NEW
## tag on its corner. The frame and its glow take the colour of the tier (TierRing.color), so a rarer card
## shines more. It starts face down with the back in the colour of its tier; flip() turns it face up around
## its middle, reveal_now() does it at once.

signal flipped

const TEXT_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")

## Seconds the card takes to turn face up (half to go edge on, half to open).
@export var flip_time := 0.3
@export var border_width := 4
@export var corner_radius := 14
@export var panel_color := Color(0.115, 0.072, 0.045, 0.98)
## The back: its fill is the tier colour darkened by this much.
@export var back_darken := 0.7
## Glow around the frame of tier C, and what each higher tier adds to it.
@export var glow_size := 10.0
@export var glow_per_tier := 8.0
@export var glow_alpha := 0.6
## The line that says what the card paid.
@export var gain_color := Color("ffd23f")
## The bar when the card can be upgraded: its fill and the words on it (the theme's blue and white otherwise).
@export var ready_bar_color := Color(0.94, 0.64, 0.23, 1.0)
@export var ready_text_color := Color("1c1f26")

## True once the card shows its face.
var face_up := true
var tier := 0

var _flip_tween: Tween

@onready var _icon: TextureRect = %Icon
@onready var _badge: TierBadge = %Badge
@onready var _name: Label = %Name
@onready var _gain: Label = %Gain
@onready var _bar: ProgressBar = %Bar
@onready var _count: Label = %Count
@onready var _new_tag: Control = %NewTag
@onready var _face: Control = $Box
@onready var _back: PanelContainer = %Back
@onready var _back_mark: Label = %Mark


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5)


## result is one entry of ChestOpener.merge(), or a plain result of ChestOpener.open(); data is the
## SkillData of its card.
func show_result(result: Dictionary, data: SkillData) -> void:
	tier = int(result["tier"])
	var colour := TierRing.color(tier)
	TierRing.apply(_icon, data, tier)
	_badge.show_tier(tier, TEXT_FONT)
	_name.text = tr(data.name_key) if data != null else String(result["card"])
	_new_tag.visible = result["is_new"]
	var need := SkillCollection.CONFIG.shards_to_next(int(result["level"]))
	var have := int(result["shards_total"])
	var ready := need > 0 and have >= need
	var gains: Array[String] = []
	if int(result["shards"]) > 0:
		gains.append(UiFormat.tr_fmt(&"chest.shards", {"n": result["shards"]}))
	if int(result["prestige"]) > 0:
		gains.append(UiFormat.tr_fmt(&"chest.prestige", {"n": result["prestige"]}))
	if gains.is_empty():
		gains.append(tr(&"chest.unlocked" if result["is_new"] else &"chest.already_owned"))
	_gain.text = "\n".join(gains)
	_gain.add_theme_color_override(&"font_color", gain_color)
	_bar.visible = result.get("has_shards", true)
	_bar.max_value = maxi(need, 1)
	_bar.value = mini(have, need) if need > 0 else 1
	_count.text = "%d/%d" % [have, need] if need > 0 else tr(&"chest.tile_max")
	if ready:
		var fill := StyleBoxFlat.new()
		fill.bg_color = ready_bar_color
		fill.set_corner_radius_all(4)
		fill.corner_detail = 1
		_bar.add_theme_stylebox_override(&"fill", fill)
		_count.text = UiFormat.tr_fmt(&"chest.shard_ready", {"have": have, "need": need})
		_count.add_theme_color_override(&"font_color", ready_text_color)
		_count.add_theme_constant_override(&"outline_size", 0)
		_fit_count()
	else:
		_bar.remove_theme_stylebox_override(&"fill")
	var frame := StyleBoxFlat.new()
	frame.bg_color = panel_color
	frame.set_border_width_all(border_width)
	frame.border_color = colour
	frame.set_corner_radius_all(corner_radius)
	frame.corner_detail = 1
	frame.set_content_margin_all(12.0)
	frame.shadow_color = Color(colour, glow_alpha)
	frame.shadow_size = int(glow_size + glow_per_tier * tier)
	add_theme_stylebox_override(&"panel", frame)
	var back_frame := frame.duplicate() as StyleBoxFlat
	back_frame.bg_color = colour.darkened(back_darken)
	back_frame.shadow_size = 0
	# The back covers the frame too, which has the padding of the card inside it.
	back_frame.set_expand_margin_all(12.0)
	_back.add_theme_stylebox_override(&"panel", back_frame)
	_back_mark.add_theme_color_override(&"font_color", colour)


## Where the icon of the skill is on the screen.
func icon_rect() -> Rect2:
	return _icon.get_global_rect()


## Smaller letters for a long line (three-digit shards), so it stays inside the bar.
func _fit_count() -> void:
	var room := custom_minimum_size.x - 24.0 - 14.0
	var letters := _count.get_theme_font_size(&"font_size")
	while letters > 12 and TEXT_FONT.get_string_size(_count.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > room:
		letters -= 1
	_count.add_theme_font_size_override(&"font_size", letters)


## Puts the card face down, showing its back.
func face_down() -> void:
	_stop_flip()
	face_up = false
	_back.visible = true
	# The back fades in with the card: the face must not show through it.
	_face.modulate.a = 0.0
	_new_tag.modulate.a = 0.0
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
	_face.modulate.a = 1.0
	_new_tag.modulate.a = 1.0


func _stop_flip() -> void:
	if _flip_tween != null:
		_flip_tween.kill()
		_flip_tween = null
