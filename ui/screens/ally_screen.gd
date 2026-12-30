class_name AllyScreen
extends Control
## The ally heroes of the account: the prestige it has, the button that rolls a hero for it, and a card for every hero
## there is. A press on an owned card takes the hero into the next run or leaves it at home. Opened from the main menu,
## over the whole screen like the other wooden screens.

signal closed

const CARD_SCENE := preload("res://ui/screens/ally_card.tscn")
const RULES: AllyRules = preload("res://data/config/ally_rules.tres")
const MAX_COLUMNS := 5

@export var note_color := Color("fff3d6")
@export var gain_color := Color("ffd35c")
@export var refuse_color := Color("ff9b8b")

var _cards: Dictionary[StringName, AllyCard] = {}

@onready var _recruiter: HeroRecruiter = %Recruiter
@onready var _balance: Label = %Balance
@onready var _roll: StallButton = %Roll
@onready var _party: Label = %Party
@onready var _note: Label = %Note
@onready var _scroll: ScrollContainer = %Scroll
@onready var _grid: GridContainer = %Cards
@onready var _back: Button = %Back


func _ready() -> void:
	WorldCover.add(self)
	_scroll.get_v_scroll_bar().theme_type_variation = &"ChestScrollBar"
	for hero in AllyRoster.all():
		var view := CARD_SCENE.instantiate() as AllyCard
		_grid.add_child(view)
		view.pressed.connect(_on_card_pressed.bind(hero.id))
		view.focus_entered.connect(_follow.bind(view))
		_cards[hero.id] = view
	_roll.pressed.connect(roll)
	_back.pressed.connect(close)
	SaveManager.save_loaded.connect(refresh)
	refresh()
	_say(UiFormat.tr_fmt(&"allies.roll_hint", {"lives": RULES.roll_lives}), note_color)
	_fit_columns()
	resized.connect(_fit_columns)
	_back.grab_focus.call_deferred(true)


func close() -> void:
	closed.emit()
	queue_free()


## The card of a hero, null for one that is not in the game.
func card(id: StringName) -> AllyCard:
	return _cards.get(id)


func refresh() -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var party := HeroCollection.party(meta)
	for hero in AllyRoster.all():
		if _cards.has(hero.id):
			_cards[hero.id].show_hero(hero, HeroCollection.lives(meta, hero.id), party.has(hero.id))
	var balance := int(SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"])
	_balance.text = UiFormat.tr_fmt(&"shop.balance", {"value": balance})
	_party.text = UiFormat.tr_fmt(&"allies.party", {"count": party.size(), "most": RULES.max_per_run})
	_roll.show_offer(UiFormat.tr_fmt(&"allies.roll", {"price": RULES.roll_price}), null, -1, _recruiter.can_roll())
	_roll.tooltip_text = "" if _recruiter.can_roll() else tr(&"allies.no_prestige")


func roll() -> void:
	var hero := _recruiter.roll()
	refresh()
	if hero == null:
		# A save that failed has its own notice.
		if not _recruiter.can_roll():
			_say(tr(&"allies.no_prestige"), refuse_color)
		return
	var view := card(hero.id)
	_say(UiFormat.tr_fmt(&"allies.gain", {"name": tr(hero.name_key), "lives": RULES.roll_lives}), gain_color)
	_scroll.ensure_control_visible(view)
	view.pop()
	AudioManager.play(&"level_up")


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		close()


func _on_card_pressed(id: StringName) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	if not HeroCollection.is_owned(meta, id):
		_say(tr(&"allies.none"), refuse_color)
		return
	if not HeroCollection.set_in_party(meta, id, not HeroCollection.party(meta).has(id)):
		_say(UiFormat.tr_fmt(&"allies.party_full", {"most": RULES.max_per_run}), refuse_color)
		return
	SaveManager.save()
	_say(tr(&"allies.party_hint"), note_color)
	refresh()


func _say(text: String, color: Color) -> void:
	_note.text = text
	_note.add_theme_color_override(&"font_color", color)


## As many cards a row as the screen has room for, by the width of the screen: the page does not scroll sideways.
func _fit_columns() -> void:
	if _grid.get_child_count() == 0:
		return
	var gap := _grid.get_theme_constant(&"h_separation")
	var room := size.x - _scroll.get_v_scroll_bar().get_combined_minimum_size().x
	for holder: MarginContainer in [%Margin, %Pad]:
		room -= holder.get_theme_constant(&"margin_left") + holder.get_theme_constant(&"margin_right")
	var card_width := (_grid.get_child(0) as Control).get_combined_minimum_size().x
	_grid.columns = clampi(floori((room + gap) / (card_width + gap)), 1, MAX_COLUMNS)


## The page follows the keyboard. A press focuses a card too, but the page must not move under the finger.
func _follow(view: AllyCard) -> void:
	if view.has_focus(true):
		_scroll.ensure_control_visible(view)
