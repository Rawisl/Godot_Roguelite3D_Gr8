extends Node
## The inferno's page of the cheat panel, on the right of the screen. It opens and closes with the
## campaign's panel (PageUp, the key left of 1, or the button on the right edge) and frees the cursor
## while open, so it can be clicked in the chase view too. Playtest runs only (inferno_run.gd), and
## written in plain Vietnamese: no player ever sees it.

const InfernoGame := preload("res://levels/inferno/inferno_game.gd")
const Catapult := preload("res://levels/inferno/siege_catapult.gd")
## A key that needs no Fn on a laptop, unlike PageUp on most.
const KEY := KEY_QUOTELEFT
const COUNTS: Array[int] = [1, 3, 6, 12]
## Who rides a wagon sent from here, and how many.
const RIDERS: Array[StringName] = [&"fire_slime", &"cinder_spider", &"ash_wolf", &"magma_crab"]
const WAGON_LOAD := 6
## Fighters of the inferno, for a party of sappers sent from here.
const SAPPER := &"cinder_spider"
## Frames given to a cleared wave to reach its break before the next is called.
const BREAK_WAIT := 600

## The campaign's panel (tests/cheat_panel.gd), set before this enters the tree.
var panel: CanvasLayer

var _page := CanvasLayer.new()
var _unit := OptionButton.new()
var _count := OptionButton.new()
var _near := CheckButton.new()
var _boss := OptionButton.new()
var _status := Label.new()
var _ids: Array[StringName] = []
## Lanes take the wagons in turn.
var _lane := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_button()
	_make_page()
	_page.visible = panel.visible
	panel.visibility_changed.connect(_on_panel_shown)


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.physical_keycode != KEY:
		return
	panel.call(&"toggle_panel")
	get_viewport().set_input_as_handled()


func _on_panel_shown() -> void:
	_page.visible = panel.visible
	# The group the camera rig looks for before it takes the cursor.
	if panel.visible:
		_page.add_to_group(&"frees_cursor")
		_say("")
	else:
		_page.remove_from_group(&"frees_cursor")


func _make_button() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var button := _button("Cheat (PageUp / `)", func() -> void: panel.call(&"toggle_panel"))
	button.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	button.offset_top -= 330.0
	button.offset_bottom -= 330.0
	button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	layer.add_child(button)


func _make_page() -> void:
	_page.layer = 101
	add_child(_page)
	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	frame.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	frame.grow_vertical = Control.GROW_DIRECTION_BOTH
	frame.custom_minimum_size.x = 340.0
	_page.add_child(frame)
	var box := VBoxContainer.new()
	frame.add_child(box)

	_heading(box, "Inferno: quái")
	for id: StringName in InfernoGame.UNITS:
		var probe := InfernoGame.UNITS[id].instantiate() as Enemy
		_ids.append(id)
		_unit.add_item(tr(probe.data.display_name_key))
		probe.free()
	for count in COUNTS:
		_count.add_item("x%d" % count)
	_count.select(1)
	_near.text = "Gọi sát bên tôi"
	_near.button_pressed = true
	var row := HBoxContainer.new()
	_unit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for control: Control in [_unit, _count]:
		control.focus_mode = Control.FOCUS_NONE
		row.add_child(control)
	box.add_child(row)
	_near.focus_mode = Control.FOCUS_NONE
	box.add_child(_near)
	box.add_child(_button("Gọi ra", _summon))
	box.add_child(_button("Đánh đợt đầu tiên có con này", _fight_first))
	box.add_child(_button("Dọn sạch đợt này", _clear_wave))

	_heading(box, "Boss")
	for id: StringName in InfernoGame.BOSSES:
		_boss.add_item("%s (đợt %d)" % [tr("enemy." + id), _boss_wave(id)])
	_boss.focus_mode = Control.FOCUS_NONE
	box.add_child(_boss)
	box.add_child(_button("Đánh đợt có boss này", _fight_boss))

	_heading(box, "Máy bắn đá")
	box.add_child(_button("Sửa cả hai, đầy đá", _mend_engines))
	box.add_child(_button("Làm hỏng cả hai", _break_engines))
	box.add_child(_button("Dịch tới máy gần nhất", _go_to_engine))
	box.add_child(_button("Quỷ cử công binh tới máy gần nhất", _send_sappers))

	_heading(box, "Xe chở quân")
	box.add_child(_button("Cho một xe chạy", _send_wagon))

	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_color_override(&"font_color", Color(1.0, 0.7, 0.3))
	box.add_child(_status)


## The panel never takes focus: during a run a focused control loses its press.
func _button(text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	return button


func _heading(box: VBoxContainer, text: String) -> void:
	box.add_child(HSeparator.new())
	var label := Label.new()
	label.text = text
	box.add_child(label)


func _say(text: String) -> void:
	_status.text = text


func _waves() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager


func _director() -> Node:
	return get_parent().find_child("SiegeDirector", true, false)


func _hero() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D


func _fighting() -> bool:
	var waves := _waves()
	return waves != null and (waves.wave_state == Enums.WaveState.COMBAT
			or waves.wave_state == Enums.WaveState.BOSS_COMBAT)


## True while a wave is on; else says what to do about it.
func _need_fight() -> bool:
	if _fighting():
		return true
	_say("Chỉ làm được khi đợt đang đánh.")
	return false


func _summon() -> void:
	if not _need_fight():
		return
	var scene: PackedScene = InfernoGame.UNITS[_ids[_unit.selected]]
	var count := COUNTS[_count.selected]
	for i in count:
		panel.call(&"summon", scene, TAU * i / count if _near.button_pressed else NAN)
	_say("Đã gọi %d %s." % [count, _unit.get_item_text(_unit.selected)])


## The first wave of the script that sends the chosen monster, fought at once.
func _fight_first() -> void:
	var waves := _waves()
	if waves == null or waves.wave_script == null:
		return
	var id := _ids[_unit.selected]
	var wave := 0
	for number in range(1, GameConfig.victory_wave + 1):
		if waves.wave_script.get_wave(number).any(
				func(entry: Dictionary) -> bool: return entry.get("enemy_type", &"") == id):
			wave = number
			break
	if wave == 0:
		_say("Không đợt nào có con này.")
		return
	await _fight(wave)


## The first wave the boss may come on in a run.
static func _boss_wave(id: StringName) -> int:
	var mode := GameModeData.load_mode(GameModeData.INFERNO)
	return GameConfig.victory_wave if id == mode.final_boss else mode.boss_pool_from[mode.boss_pool.find(id)]


## Sends the boss chosen on that wave; the run's other bosses stay as they were drawn.
func _fight_boss() -> void:
	var waves := _waves()
	if waves == null:
		return
	var id: StringName = InfernoGame.BOSSES.keys()[_boss.selected]
	var wave := _boss_wave(id)
	var bosses := waves.get_boss_schedule().duplicate()
	bosses[wave] = id
	waves.fixed_bosses = bosses
	await _fight(wave)


func _fight(wave: int) -> void:
	var waves := _waves()
	if _fighting():
		_clear_wave()
	for i in BREAK_WAIT:
		if waves.wave_state == Enums.WaveState.PREP:
			break
		await get_tree().process_frame
	if panel.call(&"fight_wave", wave):
		_say("Đang đánh đợt %d." % wave)
	else:
		_say("Đợt cũ chưa xong (chọn thẻ, hoặc bấm Dọn sạch lần nữa) rồi bấm lại.")


## Ends the wave: nothing more comes out, and everything standing dies as it would by a blow.
func _clear_wave() -> void:
	if not _need_fight():
		return
	var waves := _waves()
	waves.spawn_queue.clear()
	waves._spawn_waves.clear()
	waves._spawn_group_starts.clear()
	waves._spawn_delays.clear()
	var director := _director()
	for entry: Dictionary in director._wagons:
		director._drop_circle(entry)
		if is_instance_valid(entry.wagon):
			# Out of sight still: put on the field to die there, with nobody aboard.
			director._park(entry.wagon, false)
			entry.wagon.share.clear()
	_strike_all()
	# What a death lets loose goes too.
	get_tree().create_timer(0.6, false).timeout.connect(_strike_all)
	_say("Đã dọn đợt.")


func _strike_all() -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy != null and not enemy.is_dead:
			enemy.spawn_grace = false
			enemy.take_damage(DamageInfo.new(999999999, Enums.DamageType.PHYSICAL, _hero()))


func _engines() -> Array:
	return _director()._engines


func _nearest_engine() -> Catapult:
	var hero := _hero()
	var best: Catapult = _engines()[0]
	for engine: Catapult in _engines():
		if hero.global_position.distance_to(engine.global_position) < hero.global_position.distance_to(best.global_position):
			best = engine
	return best


func _mend_engines() -> void:
	var waves := _waves()
	for engine: Catapult in _engines():
		if engine.stage == Catapult.Stage.THEIRS:
			_wreck(engine)
		engine.wave = waves.current_wave
		engine.hp_mult = waves.get_wave_mults(waves.current_wave).x
		engine.progress = 0.0
		engine._mend()
	_say("Hai máy đã sẵn sàng. Lại gần bấm E.")


func _break_engines() -> void:
	for engine: Catapult in _engines():
		if engine.stage == Catapult.Stage.THEIRS:
			_wreck(engine)
		elif engine.stage != Catapult.Stage.BROKEN:
			engine.wave = _waves().current_wave
			engine._break()
	_say("Hai máy đã hỏng.")


## The demons' one is broken through its hull.
func _wreck(engine: Catapult) -> void:
	if is_instance_valid(engine.hull):
		engine.hull.take_damage(DamageInfo.new(999999999, Enums.DamageType.PHYSICAL, _hero()))
	engine._break()


func _go_to_engine() -> void:
	var engine := _nearest_engine()
	_hero().global_position = engine.global_position + Vector3(3.0, 0.1, 0.0)
	_say("Đã tới cạnh máy.")


func _send_sappers() -> void:
	if not _need_fight():
		return
	var director := _director()
	var engine := _nearest_engine()
	if director._target != null or engine.stage == Catapult.Stage.THEIRS:
		_say("Đang có công binh, hoặc quỷ đã chiếm máy này.")
		return
	var waves := _waves()
	var sappers: Array[PackedScene] = []
	var from: Array[Vector3] = []
	for i in director.SAPPERS:
		sappers.append(InfernoGame.UNITS[SAPPER])
		from.append(waves.random_spawn_zone_point(waves.current_wave))
	director._send_sappers(waves, waves.current_wave, engine, sappers, from)
	_say("Công binh đang tới.")


func _send_wagon() -> void:
	if not _need_fight():
		return
	var director := _director()
	var lanes: Array = director._lanes()
	var riders: Array[PackedScene] = []
	for i in WAGON_LOAD:
		riders.append(InfernoGame.UNITS[RIDERS[i % RIDERS.size()]])
	var waves := _waves()
	director._add_wagon(waves, waves.current_wave, riders, lanes[_lane % lanes.size()], 0.5)
	_lane += 1
	_say("Xe chở %d quái đang xuất phát." % WAGON_LOAD)
