extends "res://tests/cheat_main.gd"
## Sword drop lab. Run with F6: the campaign's real map and HUD, with a panel that plays the two ways a sword comes to
## the commander as often as wanted. B calls a boss with little HP next to the commander: cut it down and it leaves
## the chosen sword. T lets the sword fall from the sky, as in a break after a wave without a boss. Then walk up to
## the sword to pull it out. 1-5 choose the sword, N slows everything down, H hides the panel. Each try starts over:
## the swords pulled out before are taken away. Nothing is saved (cheat_main.gd).

const SWORDS: Array[StringName] = [&"burn", &"frost", &"chain_lightning", &"rampage", &"swift"]
const BOSSES: Array[String] = ["res://entities/enemy/bulwark.tscn", "res://entities/enemy/skeletal_centipede.tscn"]
const SWORD_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5]
## The wave of the campaign whose boss leaves the sword, and one without a boss.
const BOSS_WAVE := 13
const SKY_WAVE := 12
const BOSS_HP_LEFT := 0.03
const SLOW := 0.35

var _sword := 0
var _slow := false

@onready var _panel := %LabPanel as PanelContainer
@onready var _swords := %LabSwords as HFlowContainer
@onready var _boss_pick := %LabBossPick as OptionButton
@onready var _cheats := $CheatPanel


func _ready() -> void:
	super()
	for i in _swords.get_child_count():
		(_swords.get_child(i) as Button).pressed.connect(choose_sword.bind(i))
	(%LabBoss as Button).pressed.connect(call_boss)
	(%LabSky as Button).pressed.connect(drop_from_sky)
	(%LabSlow as Button).toggled.connect(slow_down)
	for button in _panel.find_children("*", "BaseButton", true, false):
		(button as Control).focus_mode = Control.FOCUS_NONE
	choose_sword(0)


func _exit_tree() -> void:
	TimeManager.set_slow(1.0)
	super()


func _run_config() -> RunConfig:
	var config := super()
	config.mode = GameModeData.load_mode(GameModeData.CAMPAIGN)
	config.beginner = false
	config.tutorial = false
	config.late_lessons = false
	return config


func _start_run() -> void:
	super()
	_cheats.visible = false
	_cheats.set_invincible(true)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var number := SWORD_KEYS.find(key.physical_keycode)
	if number >= 0:
		choose_sword(number)
	else:
		match key.physical_keycode:
			KEY_B:
				call_boss()
			KEY_T:
				drop_from_sky()
			KEY_N:
				(%LabSlow as Button).button_pressed = not _slow
			KEY_H:
				_panel.visible = not _panel.visible
			_:
				return
	get_viewport().set_input_as_handled()


func choose_sword(index: int) -> void:
	_sword = index
	for i in _swords.get_child_count():
		(_swords.get_child(i) as Button).set_pressed_no_signal(i == index)


func slow_down(on: bool) -> void:
	_slow = on
	TimeManager.set_slow(SLOW if on else 1.0)


## A boss with little HP left next to the commander, on the wave whose boss leaves a sword.
func call_boss() -> Enemy:
	var waves := _waves()
	waves.fixed_bosses = {BOSS_WAVE: &"gatebreaker", GameConfig.victory_wave: &"night_blade"}
	if not _start_over(BOSS_WAVE):
		return null
	waves.start_guided_wave()
	waves._clear_spawn_queue()
	waves._boss_pending_wave = 0
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	var ahead: Vector3 = hero.call(&"model_facing")
	var boss := _cheats.summon(load(BOSSES[_boss_pick.selected]), atan2(ahead.z, ahead.x)) as Enemy
	waves._boss_instance = boss
	boss.health.take_damage(DamageInfo.true_damage(int(boss.health.max_hp * (1.0 - BOSS_HP_LEFT))))
	return boss


func drop_from_sky() -> void:
	if _start_over(SKY_WAVE):
		_run_state()._drop_sword(SKY_WAVE, true)


## The break before the wave, with no sword but the plain one, and a seed that gives the chosen one next.
func _start_over(wave: int) -> bool:
	var waves := _waves()
	var run := _run_state()
	var drops := get_tree().get_first_node_in_group(&"sword_drops") as SwordDropManager
	if drops.is_drawing():
		return false
	drops._on_run_ended()
	waves._clear_spawn_queue()
	waves._boss_pending_wave = 0
	for unit in get_tree().get_nodes_in_group(&"enemy"):
		unit.queue_free()
	waves._wave_units.clear()
	waves.wave_state = Enums.WaveState.PREP
	if not _cheats.jump_to_wave(wave):
		return false
	run.boss_weapon_by_wave.clear()
	run.dropped_weapons.clear()
	run.clear_weapon_swap_cooldown()
	run._set_equipped(RunState.BASE_WEAPON)
	run.owned_weapons = [RunState.BASE_WEAPON]
	while WeaponDrop.pick(run.run_seed, wave, run.owned_weapons, GameConfig.boss_drop_weapons) != SWORDS[_sword]:
		run.run_seed += 1
	return true


func _waves() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
