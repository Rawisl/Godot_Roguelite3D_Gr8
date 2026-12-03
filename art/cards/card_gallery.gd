extends Control
## Every wave card side by side at the size the game will use (200 × 280), face up, to check them
## all at once: each enemy, the bosses, the curse cards and the back. Left and right arrows slide
## the row by one card. Names and traits come from the enemy data and strings.csv; the counts are
## examples. Nothing here runs in the game.

const PORTRAITS := "res://art/cards/portraits/%s.png"
const CURSE_ICONS := "res://art/icons/curse_%s_icon.png"
## Enemies in the order of the cards, then the bosses.
const ENEMIES: Array[StringName] = [&"grunt", &"archer", &"sniper", &"rider", &"assassin",
		&"suicide_squad", &"captain", &"knight", &"undead", &"brute"]
const BOSSES: Array[StringName] = [&"bulwark", &"skeletal_centipede"]
## Curse cards, by modifier id: the icon and the wave_card.curse.<id> keys in strings.csv.
const CURSES: Array[StringName] = [&"swift", &"armored"]
## Gap between two cards, in pixels.
@export var gap := 24.0
## Seconds of one slide.
@export var slide_time := 0.2

var _row: HBoxContainer
var _cards: Array[FlipCard] = []
var _index := 0
var _counter: Label
var _tween: Tween


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color(0.11, 0.1, 0.12)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_row = HBoxContainer.new()
	add_child(_row)
	for id in ENEMIES:
		_add_card(FlipCard.Kind.ENEMY, EnemyTraits.display_name(id), 8, _traits(id),
				load(PORTRAITS % id))
	for id in BOSSES:
		# Boss data reuses the enemy name key of its stand-in; the name key of the boss is fixed.
		_add_card(FlipCard.Kind.BOSS, tr("enemy.%s" % id), 1, tr("wave_card.boss_drop"),
				load(PORTRAITS % id))
	for curse in CURSES:
		_add_card(FlipCard.Kind.CURSE, tr("wave_card.curse.%s.name" % curse), 0,
				tr("wave_card.curse.%s.desc" % curse), load(CURSE_ICONS % curse), 22)
	_add_card(FlipCard.Kind.ENEMY, "", 0, "", null).angle = 180.0
	var help := Label.new()
	help.text = "← → để xem các thẻ"
	help.position = Vector2(16, 12)
	add_child(help)
	_counter = Label.new()
	_counter.position = Vector2(16, 40)
	add_child(_counter)
	await get_tree().process_frame
	# The card's own margin leaves room for its shadow; pull the cards together to the chosen gap.
	_row.add_theme_constant_override(&"separation", int(gap - _cards[0].margin.x * 2.0))
	_slide(0, true)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed:
		return
	var key := (event as InputEventKey).keycode
	if key == KEY_RIGHT:
		_slide(_index + 1, false)
	elif key == KEY_LEFT:
		_slide(_index - 1, false)


func _add_card(kind: FlipCard.Kind, title: String, count: int, traits: String,
		portrait: Texture2D, wave := 0) -> FlipCard:
	var card := FlipCard.new()
	card.wave = wave
	card.kind = kind
	card.title = title
	card.count = count
	card.traits = traits
	card.portrait = portrait
	_row.add_child(card)
	card.angle = 0.0
	_cards.append(card)
	return card


func _traits(id: StringName) -> String:
	var names := PackedStringArray()
	for trait_id in EnemyTraits.of(id):
		names.append(EnemyTraits.label(trait_id))
	return ", ".join(names)


## Puts card `index` at the left of the screen, after a margin, and slides the row there.
func _slide(index: int, instant: bool) -> void:
	_index = clampi(index, 0, _cards.size() - 1)
	var first := _cards[_index]
	var target := Vector2(80.0 - first.position.x, (size.y - first.size.y) * 0.5)
	if _tween:
		_tween.kill()
	if instant:
		_row.position = target
	else:
		_tween = create_tween()
		_tween.tween_property(_row, "position", target, slide_time) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_counter.text = "Thẻ %d / %d" % [_index + 1, _cards.size()]
