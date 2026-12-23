extends "res://levels/inferno/inferno_run.gd"
## A bench for the stone throwers and the siege wagons (open siege_preview.tscn and press F6): the
## inferno run with no wave coming by itself and a commander who cannot die. The number keys set up
## each case; the list is on screen.

const Catapult := preload("res://levels/inferno/siege_catapult.gd")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const BRUTE := preload("res://entities/enemy/brute.tscn")
## The wave the bench stands in, for the enemies' scaling.
const WAVE := 6
const HELP := """THỬ PHÁO VÀ XE CHỞ QUÂN
E    cầm / buông máy
4    thả một bầy quái để bắn
5    xe chở quân từ đầu rãnh
6    xe chở quân gần tới cổng
7    công binh quỷ tới máy gần nhất
8    máy gần nhất về tay quỷ
9    làm hỏng / sửa máy gần nhất
0    dọn sân, làm lại từ đầu
PageUp    bảng cheat"""

var _waves: WaveManager
var _director: Node
var _lane := 0


func _start_run() -> void:
	super()
	for i in 10:
		await get_tree().physics_frame
	_waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_director = find_child("SiegeDirector", true, false)
	# The director would roll wagons and sappers of its own.
	EventBus.wave_started.disconnect(_director._on_wave_started)
	_waves.practice_combat = true
	_waves._latest_started_wave = WAVE - 1
	_waves.current_wave = WAVE
	(get_tree().get_first_node_in_group(&"run_state") as RunState).waves_cleared = WAVE - 1
	_waves.start_guided_wave()
	_waves.practice_combat = false
	# Nothing spawns and no clock runs: the queue left waiting keeps the wave open.
	_waves.set_physics_process(false)
	ScreenManager.close_all_dialogs()
	_make_help()
	_reset()


func _physics_process(_delta: float) -> void:
	var hero := get_tree().get_first_node_in_group(&"commander")
	if hero != null and not hero.is_dead:
		hero.health.hp = hero.health.max_hp


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _director == null:
		return
	match key.physical_keycode:
		KEY_4:
			_crowd()
		KEY_5:
			_send_wagon(false)
		KEY_6:
			_send_wagon(true)
		KEY_7:
			_send_sappers()
		KEY_8:
			_give_to_demons()
		KEY_9:
			_toggle_broken()
		KEY_0:
			_reset()


## The thrower nearest the commander.
func _nearest() -> Catapult:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	var best: Catapult = _director._engines[0]
	for engine: Catapult in _director._engines:
		if hero.global_position.distance_to(engine.global_position) < hero.global_position.distance_to(best.global_position):
			best = engine
	return best


## Out of its spawn grace at once: nothing can hurt a unit that has it.
func _wake(unit: Enemy) -> void:
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.change_state(Enums.EnemyState.ADVANCE)


func _crowd() -> void:
	var engine := _nearest()
	var middle := engine.global_position + Vector3(15.0, 0.0, -signf(engine.global_position.z) * 5.0)
	var map := (engine as Node3D).get_world_3d().navigation_map
	for i in 12:
		var at := middle + Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0))
		_wake(_director._place(_waves, WAVE, BRUTE if i < 2 else GRUNT, NavigationServer3D.map_get_closest_point(map, at)))


func _send_wagon(near_gate: bool) -> void:
	var lanes: Array = _director._lanes()
	var lane: Path3D = lanes[_lane % lanes.size()]
	_lane += 1
	var riders: Array[PackedScene] = []
	for i in 6:
		riders.append(GRUNT)
	_director._add_wagon(_waves, WAVE, riders, lane, 0.5)
	if near_gate:
		var wagon: Enemy = _director._wagons.back().wagon
		wagon.travelled = lane.curve.get_baked_length() - 14.0
		wagon._place()


func _send_sappers() -> void:
	var engine := _nearest()
	if _director._target != null or engine.stage == Catapult.Stage.THEIRS:
		return
	var sappers: Array[PackedScene] = []
	var from: Array[Vector3] = []
	for i in 4:
		sappers.append(GRUNT)
		from.append(Vector3(10.0 + i % 2 * 1.5, 0.1, engine.global_position.z * 0.7 + floorf(i / 2.0) * 1.5))
	_director._send_sappers(_waves, WAVE, engine, sappers, from)
	for sapper: Enemy in _director._crew:
		_wake(sapper)


func _give_to_demons() -> void:
	var engine := _nearest()
	if engine.stage == Catapult.Stage.THEIRS:
		return
	engine.work(Catapult.REPAIR_SECONDS, 3)
	_director._hand_over(engine)


func _toggle_broken() -> void:
	var engine := _nearest()
	match engine.stage:
		Catapult.Stage.BROKEN:
			engine._mend()
		Catapult.Stage.THEIRS:
			engine.hull.take_damage(DamageInfo.new(999999, Enums.DamageType.PHYSICAL,
					get_tree().get_first_node_in_group(&"commander")))
		_:
			engine._break()


## An empty field, a whole Fortress, both throwers ready and the commander beside one.
func _reset() -> void:
	for entry: Dictionary in _director._wagons:
		_director._drop_circle(entry)
		if is_instance_valid(entry.wagon):
			entry.wagon.queue_free()
	_director._wagons.clear()
	_director._crew.clear()
	_director._target = null
	get_tree().call_group(&"enemy", &"queue_free")
	for engine: Catapult in _director._engines:
		engine._leave()
		engine.hull = null
		engine.progress = 0.0
		engine.wave = WAVE
		engine.hp_mult = _waves.get_wave_mults(WAVE).x
		engine._mend()
	_waves._wave_units.clear()
	_waves.enemies_alive = 0
	_waves.total_wave_enemies = _waves.spawn_queue.size()
	EventBus.enemy_count_changed.emit(0, _waves.spawn_queue.size(), _waves.total_wave_enemies)
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	fortress.health.hp = fortress.health.max_hp
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	hero.global_position = _director._engines[0].global_position + Vector3(3.0, 0.1, 0.0)


func _make_help() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 16)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.05, 0.05, 0.75)
	back.set_content_margin_all(12.0)
	back.set_corner_radius_all(6)
	panel.add_theme_stylebox_override(&"panel", back)
	var label := Label.new()
	label.text = HELP
	label.add_theme_font_size_override(&"font_size", 20)
	panel.add_child(label)
	layer.add_child(panel)
