extends "res://levels/inferno/inferno_run.gd"
## The Inferno's phase changes, to be watched one at a time on the real map (open cutscene_view.tscn and
## press F6). No waves come and nothing is saved. Every showing stands the
## boss facing a way of its own, and picks a camera angle of its own.
##   1-5  Vạc Lửa, Hỏa Sơn, Thiết Quyền, Xích Kiếm, Tàn Kỳ
##   6    Viêm Long takes to the air     7    Viêm Long is shot down
##   Esc  skips the scene, as in a run
## Under tools/, so no build takes it.

const DRAGON := preload("res://levels/inferno/bosses/dragon_boss.tscn")
const Mind := preload("res://levels/inferno/bosses/dragon_fight_moves.gd")
const WALKERS: Array[StringName] = [&"vac_lua", &"hoa_son", &"thiet_quyen", &"xich_kiem", &"tan_ky"]
## Where a boss is stood, and the commander before it.
const BOSS_AT := Vector3(5.0, 0.05, 0.0)
const HERO_AT := Vector3(-6.0, 0.1, 4.0)

## The fight taken up in the air, with no flight in and no landing: for the scene that shoots it down.
class Aloft extends Mind:
	func _arrive() -> void:
		phase = 2
		body.wear(1)
		_take_bones()
		body.begin_phase(2)
		body.spawn_grace = false
		body.is_in_spawn_zone = false
		_mend()
		body.position = _station()
		_boss_play("fly", "")
		_sky_loop()


var _boss: Enemy
var _hero: Node3D
var _busy := true


func _start_run() -> void:
	super()
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	waves.clock_held = true
	waves.wave_clock_enabled = false
	for i in 10:
		await get_tree().physics_frame
	waves.process_mode = Node.PROCESS_MODE_DISABLED
	_hero = get_tree().get_first_node_in_group(&"commander")
	for i in 3:
		await get_tree().process_frame
	ScreenManager.close_all_dialogs()
	var keys := Label.new()
	keys.text = "1-5: Vạc Lửa · Hỏa Sơn · Thiết Quyền · Xích Kiếm · Tàn Kỳ\n6: Viêm Long bay lên    7: Viêm Long bị bắn rơi\nEsc: bỏ qua"
	keys.position = Vector2(24.0, 160.0)
	keys.add_theme_font_size_override(&"font_size", 22)
	keys.add_theme_constant_override(&"outline_size", 8)
	keys.add_theme_color_override(&"font_outline_color", Color.BLACK)
	var layer := CanvasLayer.new()
	layer.layer = 5
	layer.add_child(keys)
	add_child(layer)
	_busy = false


func _physics_process(_delta: float) -> void:
	if _hero != null and not _hero.is_dead:
		_hero.health.hp = _hero.health.max_hp


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or _busy:
		return
	var number := key.keycode - KEY_1
	if number < 0 or number > WALKERS.size() + 1:
		return
	get_viewport().set_input_as_handled()
	_busy = true
	await _clear()
	_hero.global_position = HERO_AT
	if number < WALKERS.size():
		await _show_walker(WALKERS[number])
	else:
		await _show_dragon(number == WALKERS.size() + 1)
	# The next key waits for this scene to be over.
	var stage := get_tree().get_first_node_in_group(&"boss_break_stage")
	for i in 90:
		if stage.playing:
			break
		await get_tree().physics_frame
	while stage.playing:
		await get_tree().physics_frame
	_busy = false


func _clear() -> void:
	if is_instance_valid(_boss):
		_boss.queue_free()
	for node in get_tree().get_nodes_in_group(&"enemy"):
		node.queue_free()
	await _frames(10)


func _show_walker(id: StringName) -> void:
	_boss = InfernoGame.BOSSES[id].instantiate() as Enemy
	_boss.apply_wave_scale(1.0, 1.0, 1.0, 9)
	_boss.position = BOSS_AT
	add_child(_boss)
	_boss.spawn_grace = false
	_boss.is_in_spawn_zone = false
	# It only stands there.
	_boss.set(&"_gap", 1000.0)
	await _frames(30)
	_boss.snap_pose(randf() * TAU)
	_boss._start_armor_break_transition()


func _show_dragon(shot_down: bool) -> void:
	_boss = DRAGON.instantiate() as Enemy
	_boss.apply_wave_scale(1.0, 1.0, 1.0, 18)
	_boss.position = Vector3(2.0, 0.0, 0.0)
	if shot_down:
		_boss.mind = Aloft.new()
	add_child(_boss)
	if shot_down:
		# A turn of its ring, seen flying, and then the last stone.
		await _frames(90)
		_boss.mind.stones = _boss.mind.STONES - 1
		_boss.take_damage(DamageInfo.new(50, Enums.DamageType.PHYSICAL,
				get_tree().get_first_node_in_group(&"siege_catapult")))
		return
	for i in 900:
		if _boss.can_be_targeted():
			break
		await get_tree().physics_frame
	_boss.rotation.y = randf() * TAU
	_boss.take_damage(DamageInfo.new(1000000, Enums.DamageType.PHYSICAL, _hero))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
