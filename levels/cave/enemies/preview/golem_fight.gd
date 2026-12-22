extends "res://levels/cave/enemies/preview/cave_enemy_preview.gd"
## The ice golem alone on the cave map against the real commander. Run this scene with F6. It
## fights by itself, or the buttons (1 to 4) call one move at a time; T switches between the fox
## fighting on its own and you playing it, Enter starts again.

const MOVES: Array = [
	["1. Đập hai tay", &"golem_slam"], ["2. Quét tay", &"golem_sweep"], ["3. Ném tảng băng", &"golem_throw"],
	["4. Gai băng ba vòng", &"golem_erupt"],
]
const SLOW := 0.3
## The wait before a move of its own that "only called moves" keeps up.
const NEVER := 999.0

var _golem: BossEnemy
var _cracked := false
var _called_only := false


func _ready() -> void:
	for i in ROSTER.size():
		if ROSTER[i].units[0][0] == "ice_golem":
			index = i
			break
	super()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	panel.add_child(_list)
	for row: Array in MOVES:
		_add_button(row[0], call_move.bind(row[1]))
	_add_button("Chỉ đánh khi bấm (M)", _toggle_called_only)
	_add_button("Vỡ giáp / pha 1 (B)", _toggle_cracked)
	_add_button("Quay chậm (S)", _toggle_slow)
	_add_button("Diễn lại (Enter)", func() -> void: show_entry(index))
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	layer.add_child(bottom)
	bottom.add_child(_label)
	_label.add_theme_font_size_override(&"font_size", 18)


## A fresh golem in the phase picked. The entry asked for does not matter: there is only one.
func show_entry(_entry: int) -> void:
	_clear()
	_lineup = false
	_home = HOME
	_place_commander(_home)
	_golem = spawn("ice_golem", _home + Vector3(9, 0, 0)) as BossEnemy
	if _cracked:
		_golem.spawn_grace = false
		_golem.take_damage(DamageInfo.new(_golem.current_armor_hp * 4))


func call_move(id: StringName) -> void:
	if not is_instance_valid(_golem) or _golem.is_dead or _golem.current_phase == Enums.BossPhase.TRANSITION:
		return
	_golem.spawn_grace = false
	_golem.stop_attack_sequence()
	_golem.call(&"start_move", id, _commander)


func _toggle_called_only() -> void:
	_called_only = not _called_only
	if is_instance_valid(_golem) and not _called_only:
		_golem.set(&"_gap", 0.0)


func _toggle_cracked() -> void:
	_cracked = not _cracked
	show_entry(index)


func _toggle_slow() -> void:
	Engine.time_scale = 1.0 if Engine.time_scale < 1.0 else SLOW


func _physics_process(delta: float) -> void:
	if _called_only and is_instance_valid(_golem):
		_golem.set(&"_gap", NEVER)
	super(delta)


func _update_text() -> void:
	var health: HealthComponent = _commander.health
	var golem_text := "đã gục, sắp ra con mới"
	if is_instance_valid(_golem) and not _golem.is_dead:
		golem_text = "giáp %d, lõi %d" % [_golem.current_armor_hp, _golem.current_core_hp]
	_label.text = "Golem băng: %s   |   Cáo: %d/%d máu\n%s   |   %s   |   1-4 gọi chiêu   T tự diễn / tự chơi   M %s" % [
			golem_text, health.hp, health.max_hp, "Pha 2" if _cracked else "Pha 1",
			"đang TỰ DIỄN" if auto else "BẠN ĐANG CHƠI (WASD, chuột, Space)",
			"chỉ đánh khi bấm" if _called_only else "golem tự đánh"]


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4:
			call_move(MOVES[key.keycode - KEY_1][1])
		KEY_M:
			_toggle_called_only()
		KEY_B:
			_toggle_cracked()
		KEY_S:
			_toggle_slow()
		KEY_T:
			auto = not auto
		KEY_ENTER, KEY_KP_ENTER:
			show_entry(index)
		_:
			return
	get_viewport().set_input_as_handled()
