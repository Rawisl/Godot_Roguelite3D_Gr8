extends DemonBossTest
## Boss lab of the dark point map. Run it with F6. The real commander and one boss stand on the map with no waves round
## them. The panel picks the boss and the move it makes, once or over and over (boss_lab_moves.gd); left alone the boss
## stands and waits, or fights by itself with "free" on. Some moves need demons near the boss: one button drops three,
## another kills the boss where it stands. Enter plays the picked move again, PageUp hides the panel. Nothing is saved.

const BossMoves := preload("res://tests/boss_lab_moves.gd")
const BOSS_SPOT := Vector2(30.0, 60.0)
const HERO_SPOT := Vector2(30.0, 79.0)
const DEMONS: Array[StringName] = [&"mana_leech", &"blade_breaker", &"mana_leech"]
const SLOW := 0.3
const ARMOURED_WAVE := 30
const PANEL_WIDTH := 330.0

var picker := BossMoves.new()
var boss: DemonBoss
var _boss_option := OptionButton.new()
var _immortal := CheckButton.new()
var _hp := Label.new()
var _layer := CanvasLayer.new()


func run() -> void:
	SaveManager.can_write = false
	GameState.current = GameState.AppState.RUN
	DarknessRule.find(get_tree()).light_map()
	await put_commander(at(HERO_SPOT.x, HERO_SPOT.y))
	_build_panel()
	_boss_option.select(DarkPointGame.BOSSES.keys().find(&"abyss_duelist"))
	call_boss()
	# It runs until the window is closed.
	await tree_exiting


## A new boss of the picked kind in place of the one that stands there.
func call_boss() -> void:
	clean()
	for thing in left("DemonPool") + left("DemonProp"):
		thing.queue_free()
	put_commander(at(HERO_SPOT.x, HERO_SPOT.y))
	boss = spawn_boss(_boss_option.get_selected_metadata(), at(BOSS_SPOT.x, BOSS_SPOT.y), not picker.is_free)
	# The bosses of the first waves come without armour; here it is to be seen breaking.
	boss.apply_wave_scale(1.0, 1.0, 1.0, ARMOURED_WAVE)


func drop_demons() -> void:
	if not is_instance_valid(boss):
		return
	for i in DEMONS.size():
		var unit := (DarkPointGame.DEMONS[DEMONS[i]] as PackedScene).instantiate() as Enemy
		unit.position = boss.floor_spot(boss.global_position + Vector3.BACK.rotated(Vector3.UP, TAU * i / DEMONS.size()) * 4.0)
		level.add_child(unit)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
	Enemy.invalidate_node_cache()


## Kills it where it stands, to watch how it dies.
func fell_boss() -> void:
	if not is_instance_valid(boss) or boss.is_dead:
		return
	picker.let_go()
	boss.kill_as_commander()


func _exit_tree() -> void:
	TimeManager.set_slow(1.0)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(boss):
		_hp.text = ""
		return
	_hp.text = "%d%%" % roundi(boss.get_hp_fraction() * 100.0)
	if _immortal.button_pressed:
		commander.health.hp = commander.health.max_hp
		barrier.health.hp = barrier.health.max_hp


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_ENTER:
			picker.play_chosen()
		KEY_PAGEUP:
			_layer.visible = not _layer.visible


func _build_panel() -> void:
	_layer.layer = 100
	add_child(_layer)
	var plate := PanelContainer.new()
	plate.position = Vector2(12.0, 12.0)
	plate.custom_minimum_size.x = PANEL_WIDTH
	_layer.add_child(plate)
	var box := VBoxContainer.new()
	plate.add_child(box)
	var row := HBoxContainer.new()
	box.add_child(row)
	_boss_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for data in DarkPointGame.boss_list():
		_boss_option.add_item(tr(data.display_name_key))
		_boss_option.set_item_metadata(_boss_option.item_count - 1, data.id)
	_boss_option.item_selected.connect(call_boss.unbind(1))
	row.add_child(_boss_option)
	row.add_child(_button(&"debug.boss_lab.call", call_boss))
	row.add_child(_hp)
	box.add_child(picker)
	box.add_child(_check(CheckButton.new(), &"debug.boss_lab.free", false, func(on: bool) -> void: picker.is_free = on))
	box.add_child(_check(_immortal, &"debug.boss_lab.immortal", true, Callable()))
	box.add_child(_check(CheckButton.new(), &"debug.boss_lab.slow", false, func(on: bool) -> void: TimeManager.set_slow(SLOW if on else 1.0)))
	box.add_child(_button(&"debug.boss_lab.demons", drop_demons))
	box.add_child(_button(&"debug.boss_lab.kill", fell_boss))
	var hint := Label.new()
	hint.text = tr(&"debug.boss_lab.hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	_boss_option.focus_mode = Control.FOCUS_NONE


func _button(key: StringName, act: Callable) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(act)
	return button


func _check(check: CheckButton, key: StringName, on: bool, act: Callable) -> CheckButton:
	check.text = tr(key)
	check.focus_mode = Control.FOCUS_NONE
	check.button_pressed = on
	if act.is_valid():
		check.toggled.connect(act)
	return check
