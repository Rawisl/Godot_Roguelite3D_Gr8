extends "res://tests/skill_lab.gd"
## Sword lab. Run with F6. The skill lab's pad, dummy and commander, with a panel for the swords instead
## of the skills: take any sword in hand, play one swing of the combo or the whole of it over and over,
## change the attack speed, slow the game down, look from the game's own camera, from behind or close up,
## draw the area a swing really hits, and see each effect as a phone or a low particle limit shows it.
## WASD moves, the mouse aims, the left button attacks, Space dodges, the wheel zooms.
## 1-6 swords, F the ground slam, G fills the rage of Ma Kiếm, R the combo without end, C the camera, Q and E turn the view from behind,
## H the panel. The enemies and the commander are healed as in the skill lab; the crowd dies for good.

## The game's camera: where it stands from the commander (levels/arena/arena_level.tscn).
const GAME_VIEW := Transform3D(Basis(Vector3(0.829, 0.0, 0.5592), Vector3(0.3443, 0.788, -0.5104),
		Vector3(-0.4407, 0.6157, 0.6533)), Vector3(-13.22, 18.47, 19.6))
enum View { GAME, BEHIND, CLOSE }
## Metres across the screen, top to bottom, of the game's camera and of the close one.
const VIEW_SIZE := {View.GAME: 14.0, View.CLOSE: 5.0}
const BEHIND_DISTANCE := 7.0
const BEHIND_PITCH := -32.0
const BEHIND_FOV := 60.0
const PIVOT_HEIGHT := 1.2
const ZOOM_STEP := 0.1
const ZOOM_RANGE := Vector2(0.4, 2.5)
const TURN_STEP := 45.0
const SLOW: Array[float] = [1.0, 0.5, 0.25, 0.1]
const LIMITS: Array[int] = [3000, 1500, 500]
const CROWD: Array[int] = [0, 4, 10, 20]
const CROWD_RADIUS := 1.1
const LAST_HIT := 7
const SPEED_SOURCE := &"sword_lab"
## The bosses Ma Kiếm can be made to call up, as the picker lists them.
const BOSSES: Array[String] = ["", "res://entities/enemy/bulwark.tscn", "res://entities/enemy/skeletal_centipede.tscn",
	"res://entities/enemy/necromancer/necromancer.tscn", "res://levels/cave/enemies/units/ice_golem.tscn"]
const SWORD_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]

var _view := View.GAME
var _zoom := 1.0
var _turn := 0.0
var _wanted_hit := 0
var _endless := false
var _attack_speed := 1.0
var _crowd: Array[Enemy] = []
var _hits := 0
var _damage := 0
var _last_damage := 0
var _was_phone := false
var _was_limit := 0
## Only there to remember the boss that Ma Kiếm calls up: it runs no wave.
var _waves: WaveManager
var _pull_back := CameraPullBack.new()

@onready var _swords: HFlowContainer = %Swords
@onready var _strikes: HFlowContainer = %Strikes
@onready var _speed_slider: HSlider = %AttackSpeed
@onready var _speed_label: Label = %AttackSpeedLabel
@onready var _slow_pick: OptionButton = %Slow
@onready var _view_pick: OptionButton = %View
@onready var _floor_pick: OptionButton = %Floor
@onready var _limit_pick: OptionButton = %Limit
@onready var _crowd_pick: OptionButton = %Crowd
@onready var _endless_check: CheckButton = %Endless
@onready var _fight_back: CheckButton = %FightBack
@onready var _boss_pick: OptionButton = %Boss
@onready var _numbers: Label = %Numbers


func _ready() -> void:
	_was_phone = PhoneInput.enabled
	_was_limit = ParticleBudget.limit
	super()
	EventBus.camera_pull_back_requested.connect(_pull_back.request)
	_set_view(View.GAME)
	_choose_sword(SWORDS.find(&"burn"))
	_floor_pick.select(FLOORS.find("dirt"))
	_set_floor(FLOORS.find("dirt"))


func _exit_tree() -> void:
	super()
	PhoneInput.enabled = _was_phone
	ParticleBudget.limit = _was_limit
	TimeManager.set_slow(1.0)


func _process(delta: float) -> void:
	_pull_back.undo()
	super(delta)
	_attack_when_free()
	_pull_back.apply(_camera, delta)


#region Swords and swings
func _choose_sword(index: int) -> void:
	_sword = clampi(index, 0, SWORDS.size() - 1)
	EventBus.weapon_equipped.emit(SWORDS[_sword])
	for i in _swords.get_child_count():
		(_swords.get_child(i) as Button).set_pressed_no_signal(i == _sword)
	_apply_attack_speed()
	_hits = 0
	_damage = 0
	_last_damage = 0


## Plays swing hit of the combo as soon as the commander is free.
func _swing(hit: int) -> void:
	_wanted_hit = hit


func _attack_when_free() -> void:
	if get_tree().paused or not is_instance_valid(_commander) or (_wanted_hit == 0 and not _endless):
		return
	if _commander.is_attacking or _commander.is_dodging or _commander.attack_lock_left() > 0.0:
		return
	if _wanted_hit > 0:
		_commander.current_combo_hit = _wanted_hit
		_wanted_hit = 0
	_commander._try_attack()


## The next swing of Ma Kiếm calls its dead up.
func _fill_rage() -> void:
	_commander._set_sword_rage(_commander.rage_max())


## Which boss counts as beaten just now.
func _set_boss(index: int) -> void:
	if _waves == null:
		_waves = WaveManager.new()
		_waves.set_process(false)
		_waves.set_physics_process(false)
		add_child(_waves)
		_waves._beaten_kinds.assign(_waves.enemy_scenes.keys())
	_waves.current_wave = 10
	_waves._beaten_bosses.clear()
	if index > 0:
		_waves._beaten_bosses[BOSSES[index]] = {"scene": load(BOSSES[index]), "look": 10}


func _apply_attack_speed() -> void:
	_speed_label.text = "Tốc độ đánh x%.2f" % _attack_speed
	# The sword's own speed is a share of the same stat, so both together must come to it over this one.
	var own: float = 1.0 / _commander._weapon_attack_speed()
	_commander.stat_block.set_mul(&"attack_interval", SPEED_SOURCE, own / _attack_speed - own)
#endregion


#region Camera
func _set_view(view: View) -> void:
	_view = view
	_view_pick.select(view)
	if view == View.BEHIND:
		_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		_camera.fov = BEHIND_FOV
		_camera.basis = Basis.from_euler(Vector3(deg_to_rad(BEHIND_PITCH), deg_to_rad(_turn), 0.0))
		_camera_offset = Vector3.UP * PIVOT_HEIGHT + _camera.basis.z * BEHIND_DISTANCE * _zoom
	else:
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = float(VIEW_SIZE[view]) * _zoom
		_camera.basis = GAME_VIEW.basis.orthonormalized()
		_camera_offset = GAME_VIEW.origin
	_camera.global_position = _commander.global_position + _camera_offset


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := -ZOOM_STEP if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else ZOOM_STEP
		_zoom = clampf(_zoom * (1.0 + step), ZOOM_RANGE.x, ZOOM_RANGE.y)
		_set_view(_view)
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode in SWORD_KEYS:
		_on_number_key(SWORD_KEYS.find(key.keycode))
		return
	match key.keycode:
		KEY_F:
			_swing(LAST_HIT)
		KEY_G:
			_fill_rage()
		KEY_R:
			_endless_check.button_pressed = not _endless_check.button_pressed
		KEY_C:
			_set_view(wrapi(_view + 1, 0, View.size()) as View)
		KEY_Q, KEY_E:
			_turn = wrapf(_turn + (TURN_STEP if key.keycode == KEY_Q else -TURN_STEP), 0.0, 360.0)
			_set_view(_view)


## The number keys take a sword in hand; a lab that needs them for the skills replaces this.
func _on_number_key(index: int) -> void:
	_choose_sword(index)
#endregion


#region Panel
## The panel's nodes are in the scene; here they get what they do. The skill lab builds its own rows and
## skill bar at these places, which this lab leaves out.
func _build_skill_rows() -> void:
	for i in SWORDS.size():
		var button := _swords.get_child(i) as Button
		button.text = "%d. %s" % [i + 1, tr(StringName("weapon.%s.name" % SWORDS[i]))]
		button.pressed.connect(_choose_sword.bind(i))
	for i in _strikes.get_child_count():
		(_strikes.get_child(i) as Button).pressed.connect(_swing.bind(i + 1))
	(%Again as Button).pressed.connect(func() -> void: _choose_sword(_sword))
	_endless_check.toggled.connect(func(on: bool) -> void: _endless = on)
	_speed_slider.value_changed.connect(func(value: float) -> void:
		_attack_speed = value
		_apply_attack_speed())
	_slow_pick.item_selected.connect(func(index: int) -> void: TimeManager.set_slow(SLOW[index]))
	_view_pick.item_selected.connect(func(index: int) -> void: _set_view(index as View))
	_floor_pick.item_selected.connect(_set_floor)
	_crowd_pick.item_selected.connect(func(_index: int) -> void: _spawn_crowd())
	_fight_back.toggled.connect(func(_on: bool) -> void: _spawn_crowd())
	_boss_pick.item_selected.connect(_set_boss)
	(%FullRage as Button).pressed.connect(_fill_rage)
	(%CrowdAgain as Button).pressed.connect(_spawn_crowd)


func _build_hit_rows() -> void:
	(%HitArea as CheckButton).toggled.connect(func(on: bool) -> void:
		_hit_on[&""] = on
		for tag: StringName in [&"burning_ground", &"frost_nova", &"thunder_dragon"]:
			_hit_on[tag] = on)
	(%Phone as CheckButton).toggled.connect(func(on: bool) -> void:
		PhoneInput.enabled = on
		_choose_sword(_sword))
	_limit_pick.item_selected.connect(func(index: int) -> void:
		ParticleBudget.limit = LIMITS[index]
		_choose_sword(_sword))


func _build_globals() -> void:
	var flash := %ReduceFlash as CheckButton
	flash.button_pressed = GameState.get_setting(&"reduce_flash", false) == true
	flash.toggled.connect(func(on: bool) -> void: EventBus.settings_changed.emit(&"settings", &"reduce_flash", on))


func _build_skill_bar() -> void:
	pass


func _build_timer() -> void:
	super()
	_timer_label.hide()


func _set_floor(index: int) -> void:
	if _dark_ground == null:
		_dark_ground = _ground.get_surface_override_material(0)
		_dark_pad = _pad.get_surface_override_material(0)
	_ground.set_surface_override_material(0, FLOOR_MATERIALS.get(FLOORS[index], _dark_ground))
	_pad.set_surface_override_material(0, FLOOR_MATERIALS.get(FLOORS[index], _dark_pad))


func _update_timer_label() -> void:
	_numbers.text = "Bù nhìn: %d nhát, nhát cuối %d, tổng %d" % [_hits, _last_damage, _damage]
#endregion


#region Enemies
func _on_dummy_damaged(amount: int, info: DamageInfo) -> void:
	super(amount, info)
	_hits += 1
	_last_damage = amount
	_damage += amount


## Puts a bunch of standing grunts with their real HP round the dummy, to see how the fire reads over a crowd.
func _spawn_crowd() -> void:
	for unit in _crowd:
		if is_instance_valid(unit):
			unit.queue_free()
	_crowd.clear()
	var count := CROWD[maxi(_crowd_pick.selected, 0)]
	for i in count:
		var unit := _crowd_scene().instantiate() as Enemy
		add_child(unit)
		var ring := 1 + i / 8
		unit.global_position = DUMMY_SPOT + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 8.0 + ring) * CROWD_RADIUS * (ring + 0.4)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		unit.chase_commander_only = _fight_back.button_pressed
		unit.speed_multiplier = 1.0 if _fight_back.button_pressed else 0.0
		unit.change_state(Enums.EnemyState.ADVANCE)
		_crowd.append(unit)


func _crowd_scene() -> PackedScene:
	return load(ENEMY_SCENE % &"grunt")


func _steer_dummy() -> void:
	super()
	if _fight_back.button_pressed:
		return
	for unit in _crowd:
		if is_instance_valid(unit) and not unit.is_dead:
			unit.current_target = null
			unit._retarget_timer = 0.0
#endregion
