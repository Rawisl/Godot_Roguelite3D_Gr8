extends Node3D
## Ally lab. Run with F6. The commander with two allies at the highest level, on grunts that fight back and come again
## once they are all dead. WASD moves, the left button attacks, the wheel zooms, N brings the other pair. Keys 5 to 0 and the
## buttons cast the skills of the two heroes at once; the rest of the time they fight by themselves.
## The commander cannot die here and nothing is written to disk. "-- --shot <file>" saves a picture and quits.

const GRUNT := preload("res://entities/enemy/grunt.tscn")
const PAIRS := [[&"ally_mage", &"ally_archer"], [&"ally_healer", &"ally_tanker"]]
const KEYS: Array[Key] = [KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0]
const CROWD := 8
const CROWD_HP := 220
const RETURN_TIME := 2.0
const VIEW := Vector3(0, 13, 11)

var _party: Array[StringName] = []
var _pair := 0
var _crowd: Array[Enemy] = []
var _return_left := 0.0
var _zoom := 1.0

@onready var _commander: CharacterBody3D = %Commander
@onready var _squad: AllySquad = %AllySquad
@onready var _camera: Camera3D = %Camera
@onready var _buttons: HFlowContainer = %Buttons
@onready var _state: Label = %State


## Keeps the player's own save out of it: a hero that falls here costs no card.
class NoSave extends SaveRepository:
	func has_data() -> bool:
		return false

	func load_data() -> Dictionary:
		last_error = ERR_FILE_NOT_FOUND
		return {}

	func save_data(_envelope: Dictionary) -> Error:
		return OK


func _enter_tree() -> void:
	SaveManager.set_repository(NoSave.new())
	SaveManager.load_save()


func _ready() -> void:
	_commander.health.min_hp = 1
	_bring_pair()
	_spawn_crowd()
	var args := OS.get_cmdline_user_args()
	if args.has("--shot"):
		_hurt_commander()
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args[args.find("--shot") + 1])
		get_tree().quit()


## The next pair, with its buttons.
func _bring_pair() -> void:
	_party.assign(PAIRS[_pair])
	_pair = (_pair + 1) % PAIRS.size()
	for button in _buttons.get_children():
		button.queue_free()
	for slot in _party.size():
		for index in 3:
			var skill := AllyRoster.find(_party[slot]).skill_at(index)
			if skill != null:
				_add_button("%s (%s)" % [tr(skill.name_key), OS.get_keycode_string(KEYS[slot * 3 + index])], _cast.bind(slot, index))
	_add_button("Đổi cặp đồng minh (N)", _bring_pair)
	_add_button("Cáo còn 50% máu", _hurt_commander)
	if _party.has(&"ally_tanker"):
		_add_button("Hộ Vệ còn 15% máu", _hurt_tanker)
		_add_button("Hộ Vệ hết mạng", _lose_tanker)
	_add_button("Thả lại quái (B)", _spawn_crowd)
	_add_button("Hồi sinh đồng minh", _bring)
	_bring()


func _add_button(words: String, does: Callable) -> void:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(does)
	_buttons.add_child(button)


func _bring() -> void:
	for id in _party:
		SaveManager.get_section(SaveManager.META)["heroes"][String(id)] = 99
	_squad.bring(_party)
	for slot in _party.size():
		var ally := _squad.allies[slot]
		ally.set_level(ally.data.max_level())
		EventBus.ally_upgraded.emit(slot, ally.level, -1)


## Casts whatever is left of the cooldown.
func _cast(slot: int, index: int) -> void:
	var ally := _squad.allies[slot]
	if ally.data.skill_at(index) != null and ally.can_be_fought() and not ally.is_leaping():
		ally.cast(index)


func _hurt_commander() -> void:
	_commander.health.restore_state(_commander.health.max_hp * 0.5, _commander.health.max_hp, 0.0)


func _hurt_tanker() -> void:
	var health := _squad.allies[1].health
	health.restore_state(roundi(health.max_hp * 0.15), health.max_hp, 0.0)


## Takes the last life of the Tanker, for the Healer to bring it back.
func _lose_tanker() -> void:
	_squad.allies[1].lives = 1
	_squad.allies[1].take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL))


func _spawn_crowd() -> void:
	for unit in _crowd:
		if is_instance_valid(unit):
			unit.queue_free()
	_crowd.clear()
	_return_left = RETURN_TIME
	for i in CROWD:
		var unit := GRUNT.instantiate() as Enemy
		unit.position = _commander.global_position + Vector3(9.0 + 1.5 * (i % 2), 0.0, (i - CROWD * 0.5) * 1.3)
		add_child(unit)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		unit.health.max_hp = CROWD_HP
		unit.health.hp = CROWD_HP
		_crowd.append(unit)


func _process(delta: float) -> void:
	_camera.look_at_from_position(_commander.global_position + VIEW * _zoom, _commander.global_position)
	var standing := _crowd.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and not unit.is_dead).size()
	if standing == 0:
		_return_left -= delta
		if _return_left <= 0.0:
			_spawn_crowd()
	var lines := PackedStringArray(["Cáo %d/%d máu. Quái còn %d." % [_commander.health.hp, _commander.health.max_hp, standing]])
	for ally in _squad.allies:
		lines.append("%s %d/%d máu, hồi chiêu %.0f / %.0f / %.0f s" % [tr(ally.data.name_key), ally.health.hp, ally.health.max_hp,
				ally.cooldown_left(0), ally.cooldown_left(1), ally.cooldown_left(2)])
	_state.text = "\n".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom = clampf(_zoom + (0.1 if wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN else -0.1), 0.5, 1.8)
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
			var place := KEYS.find(key.keycode)
			_cast(place / 3, place % 3)
		KEY_N:
			_bring_pair()
		KEY_B:
			_spawn_crowd()
