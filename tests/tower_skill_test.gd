extends "res://tests/cheat_main.gd"
## Tower card test scene. Open tower_skill_test.tscn and press F6. The panel on the left:
## - places, swaps, levels and removes the tower of each wall slot, as often as wanted;
## - gives each tower card a level from 0 to its top one (every card of the reward pool made for a
##   tower type is listed, so a new one shows up by itself);
## - spawns normal units, elites or the boss with the numbers of the wave typed in the box;
## - resets: enemies, fire, shots and cards go, the towers stay.
## No wave starts by itself and the kills pay nothing. The commander, the Fortress and the towers take
## no damage; PageUp opens the cheat panel, which can switch that off. Nothing is saved.

const TOWER_NAMES := {&"arrow": "Cung", &"cannon": "Pháo"}
## Metres in front of the wall where units come out with "Ra gần trụ" on, and how far they spread.
const NEAR_DISTANCE := 16.0
const NEAR_SPREAD := 3.5

var wave := 1
var spawn_count := 5
var spawn_near := true

var _cards: Array[SkillData] = []
var _slot_labels: Dictionary[StringName, Label] = {}
var _card_labels: Dictionary[StringName, Label] = {}
var _wave_box := SpinBox.new()
var _count_box := SpinBox.new()
var _boss_button: Button
var _status := Label.new()


func _run_config() -> RunConfig:
	RunLoader.mode_id = GameModeData.CAMPAIGN
	var config := RunLoader.build_config(RunLoader.saved_meta_levels())
	config.mode = GameModeData.load_mode(RunLoader.mode_id)
	RunLoader.snapshot_skill_collection(config)
	return config


func _start_run() -> void:
	# Saving is blocked on purpose here, so its warning dialog would only cover the test.
	if EventBus.save_failed.is_connected(ScreenManager._on_save_failed):
		EventBus.save_failed.disconnect(ScreenManager._on_save_failed)
	super()
	# The reward drawer covers the field; the cards are given in the panel.
	($Hud.find_child("RewardPick", true, false) as CanvasItem).visible = false
	$CheatPanel.set_invincible(true)
	var waves := _waves()
	waves.clock_held = true
	waves.wave_clock_enabled = false
	waves._victory_handled = true
	waves.hidden_wave = WaveManager.HiddenWave.DONE
	# "Thường" stays normal past the last scripted wave, where any unit can roll elite.
	waves.scale_config = waves.scale_config.duplicate()
	waves.scale_config.endless_elite_chance_min = 0.0
	waves.scale_config.endless_elite_chance_max = 0.0
	for data in (get_tree().get_first_node_in_group(&"reward_service") as RewardService).get_catalog():
		if data != null and data.tower_type != &"" and not data.tower_upgrade:
			_cards.append(data)
	_build_panel()


#region Towers
## Puts a tower of type on the slot, in place of whatever is there, at the level the old one had.
func place_tower(slot_id: StringName, type: StringName) -> Tower:
	var service := _build_service()
	var slot := service.find_slot(slot_id)
	if slot == null or not service.tower_scenes.has(type):
		return null
	var level := slot.tower.level if slot.tower != null else 1
	slot.set_state(Enums.SlotState.EMPTY)
	var tower := service.tower_scenes[type].instantiate() as Tower
	tower.level = level
	slot.place_tower(tower)
	EventBus.tower_built.emit(slot_id, type)
	return tower


func remove_tower(slot_id: StringName) -> void:
	var slot := _build_service().find_slot(slot_id)
	if slot != null:
		slot.set_state(Enums.SlotState.EMPTY)


func set_tower_level(slot_id: StringName, step: int) -> void:
	var slot := _build_service().find_slot(slot_id)
	if slot == null or slot.tower == null:
		return
	slot.tower.apply_level(clampi(slot.tower.level + step, 1, _build_service().get_max_level(slot.tower.data)))


func slots() -> Array[Slot]:
	var result: Array[Slot] = []
	for node in get_tree().get_nodes_in_group(&"slot"):
		result.append(node as Slot)
	result.sort_custom(func(a: Slot, b: Slot) -> bool: return String(a.slot_id) < String(b.slot_id))
	return result
#endregion


#region Cards
func set_card_level(id: StringName, level: int) -> void:
	var data: SkillData = null
	for card in _cards:
		if card.id == id:
			data = card
	if data == null:
		return
	var state := _run_state().skill_state
	level = clampi(level, 0, data.get_max_level())
	if level == 0:
		state.levels.erase(id)
	else:
		state.levels[id] = level
	# The rings under the towers read the level again.
	EventBus.reward_picked.emit(id, &"STAT", level)


func card_level(id: StringName) -> int:
	return TowerCards.card_level(get_tree(), id)
#endregion


#region Enemies
## Spawns count units of the wave, drawn from the types that wave sends.
func spawn_units(count: int, elite: bool) -> Array[Enemy]:
	var waves := _waves()
	var units := waves.generate_wave_composition(wave, randi())
	var result: Array[Enemy] = []
	for i in count:
		var scene := (units.pick_random() as Dictionary).get("scene") as PackedScene
		var enemy := scene.instantiate() as Enemy
		enemy.reward_scale = Vector4.ZERO
		waves._place_spawned_unit(enemy, _near_spot() if spawn_near else waves.random_spawn_zone_point(wave), wave, elite)
		if spawn_near:
			enemy.spawn_grace = false
			enemy.is_in_spawn_zone = false
			enemy.change_state(Enums.EnemyState.ADVANCE)
		result.append(enemy)
	return result


## The boss wave whose boss comes out: wave itself, or the next one that has a boss.
func boss_wave() -> int:
	var number := maxi(1, wave)
	while not _waves().is_boss_wave(number):
		number += 1
	return number


## Spawns that boss with no intro and no escorts; one at a time, as in a run.
func spawn_boss() -> void:
	if boss_alive():
		return
	var waves := _waves()
	var number := boss_wave()
	waves._boss_defeated_this_wave = false
	waves.hazard_practice_spawn = _near_spot() if spawn_near else Vector3.INF
	# The id first, so the boss bar names this boss.
	EventBus.boss_intro_started.emit(waves.get_boss_id(number), number)
	waves._spawn_boss(number)
	waves.hazard_practice_spawn = Vector3.INF


func boss_alive() -> bool:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy != null and enemy.is_boss() and not enemy.is_dead and not enemy.is_queued_for_deletion():
			return true
	return false


## Walkable point in front of the wall, on the side the enemies come from.
func _near_spot() -> Vector3:
	var middle := Vector3.ZERO
	var all := slots()
	for slot in all:
		middle += slot.global_position / float(all.size())
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Node3D
	var out := fortress.global_basis.x.normalized()
	var spot := middle + out * NEAR_DISTANCE \
			+ Vector3(randf_range(-NEAR_SPREAD, NEAR_SPREAD), 0.0, randf_range(-NEAR_SPREAD, NEAR_SPREAD))
	spot.y = 0.0
	var map := fortress.get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) != 0:
		spot = NavigationServer3D.map_get_closest_point(map, spot)
	return spot


## Takes every enemy off the field with what it left there, without a kill.
func clear_enemies() -> void:
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.queue_free()
	for node in get_tree().get_nodes_in_group(LaserHole.GROUP) + get_tree().get_nodes_in_group(GravityShot.GROUP) \
			+ get_tree().get_nodes_in_group(SmokeShot.GROUP):
		node.queue_free()
	for node in get_tree().get_nodes_in_group(&"projectile_pool"):
		(node as ProjectilePool).release_all()
	var waves := _waves()
	waves._wave_units.clear()
	waves._boss_instance = null
	waves.enemies_alive = 0
	EventBus.enemy_count_changed.emit(0, 0, 0)
#endregion


## Back to a clean field: no enemies, no cards, towers standing at full HP.
func reset_test() -> void:
	clear_enemies()
	for card in _cards:
		set_card_level(card.id, 0)
	for slot in slots():
		if slot.state == Enums.SlotState.RUINED:
			slot.set_state(Enums.SlotState.EMPTY)
		elif slot.tower != null:
			slot.tower.restore_full_hp()


#region Panel
func _build_panel() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TowerSkillTest"
	layer.layer = 99
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = 12.0
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)

	_add_label(box, "TRỤ")
	for slot in slots():
		var row := _add_row(box)
		var id := slot.slot_id
		_slot_labels[id] = _add_label(row, "", 120.0)
		for type: StringName in TOWER_NAMES:
			_add_button(row, TOWER_NAMES[type], place_tower.bind(id, type))
		_add_button(row, "-", set_tower_level.bind(id, -1))
		_add_button(row, "+", set_tower_level.bind(id, 1))
		_add_button(row, "Gỡ", remove_tower.bind(id))

	_add_label(box, "SKILL TRỤ")
	for card in _cards:
		var row := _add_row(box)
		var icon := TextureRect.new()
		icon.texture = card.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.custom_minimum_size = Vector2(30.0, 30.0)
		row.add_child(icon)
		_card_labels[card.id] = _add_label(row, "", 190.0)
		_add_button(row, "-", func() -> void: set_card_level(card.id, card_level(card.id) - 1))
		_add_button(row, "+", func() -> void: set_card_level(card.id, card_level(card.id) + 1))

	_add_label(box, "QUÁI")
	var numbers := _add_row(box)
	_add_label(numbers, "Wave")
	_set_up_number(numbers, _wave_box, 1, 999, wave, func(value: float) -> void: wave = int(value))
	_add_label(numbers, "Số con")
	_set_up_number(numbers, _count_box, 1, 50, spawn_count, func(value: float) -> void: spawn_count = int(value))
	var kinds := _add_row(box)
	_add_button(kinds, "Thường", func() -> void: spawn_units(spawn_count, false))
	_add_button(kinds, "Tinh anh", func() -> void: spawn_units(spawn_count, true))
	_boss_button = _add_button(kinds, "Boss", spawn_boss)
	var near := CheckBox.new()
	near.text = "Ra gần trụ"
	near.button_pressed = spawn_near
	near.add_theme_font_size_override(&"font_size", 15)
	near.focus_mode = Control.FOCUS_NONE
	near.toggled.connect(func(on: bool) -> void: spawn_near = on)
	box.add_child(near)

	var resets := _add_row(box)
	_add_button(resets, "Xóa quái", clear_enemies)
	_add_button(resets, "RESET (quái + skill)", reset_test)
	box.add_child(_status)
	_status.add_theme_font_size_override(&"font_size", 13)
	var timer := Timer.new()
	timer.wait_time = 0.1
	timer.autostart = true
	timer.timeout.connect(_refresh)
	layer.add_child(timer)
	_refresh()


func _refresh() -> void:
	for slot in slots():
		var tower := slot.tower
		var text := "trống"
		if tower != null:
			text = "%s cấp %d" % [TOWER_NAMES.get(tower.data.id, tower.data.id), tower.level]
		elif slot.state == Enums.SlotState.RUINED:
			text = "đổ nát"
		_slot_labels[slot.slot_id].text = "%s: %s" % [slot.slot_id, text]
	for card in _cards:
		_card_labels[card.id].text = "%s (%s): %d/%d" % [tr(card.name_key), TOWER_NAMES.get(card.tower_type, ""),
				card_level(card.id), card.get_max_level()]
	_boss_button.text = "Boss (wave %d)" % boss_wave()
	_boss_button.disabled = boss_alive()
	var toughest: Enemy = null
	var alive := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead or enemy.is_queued_for_deletion():
			continue
		alive += 1
		if toughest == null or enemy.health.hp > toughest.health.hp:
			toughest = enemy
	_status.text = "Trên sân: %d" % alive
	if toughest != null:
		_status.text += " | trâu nhất: %s %d máu" % [toughest.data.id, toughest.health.hp]


func _add_row(box: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	box.add_child(row)
	return row


func _add_label(parent: Control, text: String, width := 0.0) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override(&"font_size", 15)
	parent.add_child(label)
	return label


func _add_button(parent: Control, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override(&"font_size", 15)
	button.custom_minimum_size.x = 30.0
	# Space is the dodge, and GameState drops focus during a run.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button


## A number box that can be typed in: GameState takes the focus off any control during a run, so it is
## not listening while the mouse is on the box or the box is being typed in.
func _set_up_number(parent: Control, box: SpinBox, low: int, high: int, value: int, changed: Callable) -> void:
	box.min_value = low
	box.max_value = high
	box.value = value
	box.update_on_text_changed = true
	box.value_changed.connect(changed)
	parent.add_child(box)
	var edit := box.get_line_edit()
	edit.select_all_on_focus = true
	edit.mouse_entered.connect(_allow_focus.bind(true))
	edit.mouse_exited.connect(func() -> void:
		if not edit.has_focus():
			_allow_focus(false))
	edit.focus_exited.connect(_allow_focus.bind(false))
	edit.text_submitted.connect(func(_text: String) -> void: edit.release_focus())


func _allow_focus(on: bool) -> void:
	var focus_changed := get_viewport().gui_focus_changed
	var listening := focus_changed.is_connected(GameState._on_gui_focus_changed)
	if on and listening:
		focus_changed.disconnect(GameState._on_gui_focus_changed)
	elif not on and not listening:
		focus_changed.connect(GameState._on_gui_focus_changed)


## A click outside the number boxes ends the typing, so the keys go back to the commander.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	for box: SpinBox in [_wave_box, _count_box]:
		if box.is_inside_tree() and box.get_line_edit().has_focus() and not box.get_global_rect().has_point(click.position):
			box.get_line_edit().release_focus()


func _exit_tree() -> void:
	if is_inside_tree():
		_allow_focus(false)
	if not EventBus.save_failed.is_connected(ScreenManager._on_save_failed):
		EventBus.save_failed.connect(ScreenManager._on_save_failed)
	super()
#endregion


func _waves() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager


func _build_service() -> BuildService:
	return get_tree().get_first_node_in_group(&"build_service") as BuildService
