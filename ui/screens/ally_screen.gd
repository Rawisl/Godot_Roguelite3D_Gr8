class_name AllyScreen
extends Control
## The ally heroes of the account, in the tavern of the main menu. The heroes it has stand before the door; a press on
## one has it step ahead into the party of the next run, or back. A press on the door rolls a hero for prestige: everybody
## else is out of sight, the door opens and the hero it brings walks in, without a word about it. A press hurries that
## along. Opened from the main menu, which hands over the room.

signal closed

const STAGE := preload("res://levels/menu_room/ally_stage.tscn")
const RULES: AllyRules = preload("res://data/config/ally_rules.tres")
## How far a click reaches into the room.
const REACH := 60.0
const DOOR := &"door"

@export var price_color := Color("ffd35c")
@export var short_color := Color("ff6a57")
## Seconds of the blink between the line of heroes and the door, and that the hero who came stands there by itself.
@export var blink_time := 0.18
@export var guest_stays := 1.6

## The tavern (menu_room.gd); null in a test, which has the stage alone.
var room: Node3D
var stage: AllyStage

## What the mouse or the keyboard is on: a hero, DOOR, or nothing.
var _on: StringName = &""
var _rolling := false
## Set by a press while a hero comes in.
var _hurry := false

@onready var _recruiter: HeroRecruiter = %Recruiter
@onready var _balance: Label = %Balance
@onready var _back: Button = %Back
@onready var _tag: Control = %Tag
@onready var _tag_name: Label = %TagName
@onready var _tag_lives: Label = %TagLives
@onready var _dark: ColorRect = %Dark


func _ready() -> void:
	stage = STAGE.instantiate() as AllyStage
	(room if room != null else self).add_child(stage)
	_back.pressed.connect(close)
	SaveManager.save_loaded.connect(refresh.bind(true))
	_tag.hide()
	refresh(true)


func _exit_tree() -> void:
	if is_instance_valid(stage):
		stage.queue_free()


func close() -> void:
	if not _rolling:
		closed.emit()


func is_rolling() -> bool:
	return _rolling


func refresh(at_once := false) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	var owned: Array[StringName] = []
	for hero in AllyRoster.all():
		if HeroCollection.is_owned(meta, hero.id):
			owned.append(hero.id)
	stage.show_heroes(owned, HeroCollection.party(meta), at_once)
	_balance.text = UiFormat.tr_fmt(&"shop.balance", {"value": int(SaveManager.get_section(SaveManager.PROFILE)["prestige_balance"])})
	stage.set_price(str(RULES.roll_price), price_color if _recruiter.can_roll() else short_color)


## The hero steps ahead into the party, or back out of it; it shakes its head when the party is full.
func pick(id: StringName) -> void:
	var meta := SaveManager.get_section(SaveManager.META)
	if _rolling or not HeroCollection.is_owned(meta, id):
		return
	if not HeroCollection.set_in_party(meta, id, not HeroCollection.party(meta).has(id)):
		stage.figure(id).refuse()
		return
	SaveManager.save()
	AudioManager.play(&"menu_select")
	refresh()


## Rolls a hero, which is saved before the door opens. Without the prestige the door only rattles.
func roll() -> void:
	if _rolling:
		return
	var hero := _recruiter.roll()
	if hero == null:
		AudioManager.play(&"plank_impact")
		if room != null:
			room.rattle_door()
		return
	_rolling = true
	_hurry = false
	_point_at(&"")
	await _blink(func() -> void:
		stage.clear_for_guest()
		_balance.hide()
		_back.hide()
		if room != null:
			room.shut_door()
			room.cut_to_view(stage.guest_camera))
	AudioManager.play(&"plank_impact")
	if room != null:
		await room.open_for_guest()
	stage.bring_guest(hero)
	while stage.guest().is_moving() and not _hurry:
		await get_tree().process_frame
	stage.hurry_guest()
	_hurry = false
	AudioManager.play(&"level_up")
	stage.guest().flourish()
	var left := guest_stays
	while left > 0.0 and not _hurry:
		await get_tree().process_frame
		left -= get_process_delta_time()
	await _blink(func() -> void:
		stage.end_guest()
		_balance.show()
		_back.show()
		refresh(true)
		if room != null:
			room.shut_door()
			room.cut_to_view(stage.lineup_camera))
	_rolling = false


func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
		return
	var leaves := event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause")
	var click := event as InputEventMouseButton
	var pressed := click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT
	if _rolling:
		if leaves or pressed or event.is_action_pressed(&"ui_accept"):
			_hurry = true
			get_viewport().set_input_as_handled()
		return
	if leaves:
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventMouseMotion:
		_point_at(_under((event as InputEventMouseMotion).position))
	elif pressed:
		_point_at(_under(click.position))
		_press()
	elif event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		_step(1 if event.is_action_pressed(&"ui_right") else -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		_press()
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	var figure := stage.figure(_on)
	_tag.visible = figure != null and not _rolling
	if not _tag.visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		var at := camera.unproject_position(figure.head())
		_tag.position = (at - Vector2(_tag.size.x * 0.5, _tag.size.y)).round()


func _press() -> void:
	if _on == DOOR:
		roll()
	elif _on != &"":
		pick(_on)


## What lies under a place on the screen.
func _under(at: Vector2) -> StringName:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return &""
	var from := camera.project_ray_origin(at)
	var to := from + camera.project_ray_normal(at) * REACH
	var hero := stage.hero_on(from, to)
	return hero if hero != &"" else DOOR if stage.door_on(from, to) else &""


func _point_at(what: StringName) -> void:
	if what == _on:
		return
	if room != null and (what == DOOR or _on == DOOR):
		room.set_door_ajar(what == DOOR)
	_on = what
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if what != &"" else Control.CURSOR_ARROW
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if what != &"" else Input.CURSOR_ARROW)
	var hero := AllyRoster.find(what)
	if hero != null:
		_tag_name.text = tr(hero.name_key)
		_tag_lives.text = str(HeroCollection.lives(SaveManager.get_section(SaveManager.META), what))
		_tag.reset_size()
	if what != &"":
		AudioManager.play(&"menu_select")


## The keyboard goes along the heroes from left to right, with the door in the middle.
func _step(way: int) -> void:
	var stops := stage.ids()
	var middle := stops.filter(func(id: StringName) -> bool: return stage.figure(id).position.x < 0.0).size()
	stops.insert(middle, DOOR)
	var at := stops.find(_on)
	_point_at(stops[posmod(at + way, stops.size())] if at >= 0 else DOOR)


## The screen goes dark for a moment, in which change happens.
func _blink(change: Callable) -> void:
	var out := create_tween()
	out.tween_property(_dark, ^"color:a", 1.0, blink_time)
	out.tween_callback(change)
	out.tween_property(_dark, ^"color:a", 0.0, blink_time)
	await out.finished
