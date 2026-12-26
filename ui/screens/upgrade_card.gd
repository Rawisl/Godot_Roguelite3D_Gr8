class_name UpgradeCard
extends Button
## One skill card of the account on the upgrade screen: a tall piece of rough wood in a metal rim of its tier,
## with the icon and the badge of the tier, the name, the meta level and the bar of the shards it holds. With
## enough shards for its next level the bar is orange and a round arrow pings on its corner.

const TEXT_FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
## The one layout serves the phone too, this much larger.
const PHONE_SCALE := 1.28

@export var rim_width := 6.0
## Colour over the wood: resting, and under the mouse or with the keyboard on it.
@export var wood := Color(0.52, 0.47, 0.43)
@export var lit_wood := Color(0.86, 0.78, 0.7)
## The words on the bar, and on the bar of a card that can be upgraded, with its fill.
@export var count_color := Color.WHITE
@export var ready_bar_color := Color(0.94, 0.64, 0.23, 1.0)
@export var ready_text_color := Color("1c1f26")
## The card grows by this share under the mouse, and by this one for a moment after an upgrade.
@export var hover_scale := 1.04
@export var pop_scale := 1.12

var card_id: StringName

var _motion: Tween

@onready var _icon: TextureRect = %Icon
@onready var _badge: TierBadge = %Badge
@onready var _name: Label = %Name
@onready var _level: Label = %Level
@onready var _bar: ProgressBar = %Bar
@onready var _count: Label = %Count
@onready var _arrow: Control = %Arrow
@onready var _ping: UpgradePing = %Ping


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size * 0.5)
	mouse_entered.connect(AudioManager.play.bind(&"menu_select"))
	for changed: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
		changed.connect(_grow)
	if PhoneInput.enabled:
		_enlarge_for_phone()


## Shows the card of the account in meta (the "meta" save section); data is the skill of the card.
func show_card(new_card_id: StringName, meta: Dictionary, data: SkillData) -> void:
	card_id = new_card_id
	var config := SkillCollection.CONFIG
	var tier := SkillCard.tier_of(card_id)
	var level := SkillCollection.get_level(meta, card_id)
	var have := SkillCollection.get_shards(meta, card_id)
	var need := config.shards_to_next(level)
	var ready_now := SkillCollection.can_level_up(meta, card_id)
	TierRing.apply(_icon, data, tier)
	_badge.show_tier(tier, TEXT_FONT)
	_name.text = tr(data.name_key) if data != null else String(card_id)
	_level.text = UiFormat.tr_fmt(&"collection.level", {"level": level, "max": config.max_level()})
	_bar.max_value = maxi(need, 1)
	_bar.value = mini(have, need) if need > 0 else 1
	_count.text = UiFormat.tr_fmt(&"upgrade.shards", {"have": have, "need": need}) if need > 0 else tr(&"collection.max")
	accessibility_name = "%s, %s, %s" % [_name.text, _level.text, _count.text]
	_arrow.visible = ready_now
	_ping.set_active(ready_now)
	if ready_now:
		var fill := StyleBoxFlat.new()
		fill.bg_color = ready_bar_color
		fill.set_corner_radius_all(4)
		fill.corner_detail = 1
		_bar.add_theme_stylebox_override(&"fill", fill)
	else:
		_bar.remove_theme_stylebox_override(&"fill")
	_count.add_theme_color_override(&"font_color", ready_text_color if ready_now else count_color)
	_count.add_theme_constant_override(&"outline_size", 0 if ready_now else 6)
	var resting := _face(TierRing.color(tier), wood)
	var lit := _face(TierRing.color(tier), lit_wood)
	begin_bulk_theme_override()
	add_theme_stylebox_override(&"normal", resting)
	for state: StringName in [&"hover", &"pressed", &"hover_pressed", &"focus"]:
		add_theme_stylebox_override(state, lit)
	end_bulk_theme_override()


## The card jumps up a little: it was upgraded.
func pop() -> void:
	_restart_motion()
	_motion.tween_property(self, ^"scale", Vector2.ONE * pop_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion.tween_property(self, ^"scale", Vector2.ONE * _resting_scale(), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _grow() -> void:
	_restart_motion()
	_motion.tween_property(self, ^"scale", Vector2.ONE * _resting_scale(), 0.12)


## Under the mouse, or with the keyboard on it.
func _is_lit() -> bool:
	return is_hovered() or has_focus(true)


func _resting_scale() -> float:
	return hover_scale if _is_lit() else 1.0


func _restart_motion() -> void:
	if _motion != null:
		_motion.kill()
	# Over its neighbours while it is larger than them.
	z_index = 1 if _is_lit() else 0
	_motion = create_tween()


## Real font sizes, so the letters stay sharp on a small display.
func _enlarge_for_phone() -> void:
	custom_minimum_size *= PHONE_SCALE
	for part: Control in [_icon, _name, _bar]:
		part.custom_minimum_size *= PHONE_SCALE
	for words: Label in [_name, _level, _count]:
		words.add_theme_font_size_override(&"font_size", roundi(words.get_theme_font_size(&"font_size") * PHONE_SCALE))


func _face(rim: Color, over_wood: Color) -> ChestTile:
	var tile := ChestTile.new()
	tile.wood = over_wood
	tile.rim = rim
	tile.rim_width = rim_width
	tile.corner = 12.0
	# The same card keeps its piece of wood.
	tile.pick = absi(hash(card_id)) % 35
	return tile
