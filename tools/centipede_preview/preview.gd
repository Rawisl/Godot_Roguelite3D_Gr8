extends Node3D
## The centipede's three colours and every move, on a patch of the main map's grass. F6 to run.
## A dummy stands in for the commander: the arrow keys move it, and the boss's hits really land.

const BOSS := preload("res://entities/enemy/skeletal_centipede.tscn")
const GRASS: Material = preload("res://art/materials/env_grass.tres")
const BreakCutscene := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
const VARIANT_NAMES: Array[String] = ["1. Bạch Cốt (wave 10)", "2. Độc Vĩ (wave 20)", "3. Dạ Đao (wave 30)"]
const DUMMY_SPEED := 8.0
const HELP := """1 / 2 / 3: đổi màu        Mũi tên: di chuyển hình nhân
Q: chém    W: combo    E: phun độc    R: lăn    T: lăn đuổi    Y: lao tới    U: đâm đuôi (Độc Vĩ), ngoạm (Bạch Cốt), săn đêm (Dạ Đao)    J: chém để vùng ra    H: đánh boss
B: vỡ giáp    G: nổi điên    K: hạ gục    N: xem cắt cảnh (Esc bỏ qua)
V: camera gần/xa    Space: làm lại"""


## The same hurt box as the commander, so the boss's hit queries find it.
class Dummy extends Node3D:
	var is_dodging := false
	var is_dead := false
	var taken := 0

	func _init() -> void:
		add_to_group(&"commander")
		var hurt := Area3D.new()
		hurt.name = &"HurtBox"
		hurt.collision_layer = HitboxQuery.COMMANDER_HURT_LAYER
		hurt.collision_mask = 0
		hurt.monitoring = false
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		var shape := CollisionShape3D.new()
		shape.shape = capsule
		shape.position = Vector3(0, 0.9, 0)
		hurt.add_child(shape)
		add_child(hurt)
		var body := MeshInstance3D.new()
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.4
		mesh.height = 1.8
		body.mesh = mesh
		body.position = Vector3(0, 0.9, 0)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.25, 0.45, 0.95)
		body.material_override = material
		add_child(body)

	func take_damage(info: DamageInfo) -> void:
		taken += info.amount

	func apply_slow_status() -> void:
		pass

	func grab(_by: Node) -> bool:
		return true

	func release_grab(_fling := Vector3.ZERO) -> void:
		pass


var _boss: SkeletalCentipede
var _dummy: Dummy
var _camera: Camera3D
var _label: Label
var _variant := 0
var _close := false
var _transition_left := 0.0
var _note := ""


func _ready() -> void:
	_build_world()
	add_child(TelegraphFxManager.new())
	_dummy = Dummy.new()
	add_child(_dummy)
	var stage := BreakCutscene.new()
	stage.add_to_group(StagedBoss.BREAK_STAGE)
	# What is left of the break plays out, then the boss stands again.
	stage.finished.connect(func() -> void: _transition_left = 0.6)
	add_child(stage)
	_spawn()


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.55, 0.68, 0.82)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.75, 0.78, 0.85)
	environment.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	floor_shape.shape = box
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	floor_mesh.mesh = plane
	floor_mesh.material_override = GRASS
	floor_body.add_child(floor_mesh)
	add_child(floor_body)
	_camera = Camera3D.new()
	_camera.fov = 45.0
	add_child(_camera)
	_place_camera()
	var layer := CanvasLayer.new()
	_label = Label.new()
	_label.position = Vector2(16, 12)
	_label.add_theme_font_size_override(&"font_size", 17)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 5)
	layer.add_child(_label)
	add_child(layer)


func _place_camera() -> void:
	var eye := Vector3(9.0, 9.0, 16.0) if _close else Vector3(17.0, 23.0, 26.0)
	_camera.look_at_from_position(eye, Vector3(0, 1.2, 3.0), Vector3.UP)


func _spawn() -> void:
	if is_instance_valid(_boss):
		_boss.stop_attack_sequence()
		remove_child(_boss)
		_boss.queue_free()
	for child in get_children():
		if child is PoisonPool or child.is_in_group(&"telegraph"):
			child.queue_free()
	_boss = BOSS.instantiate() as SkeletalCentipede
	_boss.spawn_wave = (_variant + 1) * 10
	add_child(_boss)
	_boss.set_physics_process(false)
	_boss.spawn_grace = false
	_boss.is_in_spawn_zone = false
	_boss.anim_player.play(SkeletalCentipede.CLIP_IDLE)
	_dummy.position = Vector3(0, 0, 6.5)
	_dummy.taken = 0
	_transition_left = 0.0


func _physics_process(delta: float) -> void:
	var move := Vector3(Input.get_axis(&"ui_left", &"ui_right"), 0, Input.get_axis(&"ui_up", &"ui_down"))
	_dummy.position += move.limit_length() * DUMMY_SPEED * delta
	if not is_instance_valid(_boss):
		return
	if _transition_left > 0.0:
		_transition_left -= delta
		if _transition_left <= 0.0:
			_boss._on_transition_finished()
			_boss.anim_player.speed_scale = 1.0
			_boss.anim_player.play(SkeletalCentipede.CLIP_IDLE, 0.2)
	elif _boss._move != &"" and not _boss.is_dead:
		_boss._update_state(delta)
		if _boss._move == &"":
			_boss.anim_player.speed_scale = 1.0
			_boss.anim_player.play(SkeletalCentipede.CLIP_IDLE, 0.25)


func _process(_delta: float) -> void:
	_label.text = "%s%s\n%s\n\nHình nhân đã mất: %d máu\n%s" % [VARIANT_NAMES[_variant],
			"  (đã vỡ giáp)" if is_instance_valid(_boss) and _boss.phase_broken else "", HELP, _dummy.taken, _note]


## The boss's break as a run films it, on a fresh boss with the dummy out of the way: at the armour
## break, or for the one that comes without armour, as its Enrage shows it.
func _play_cutscene() -> void:
	_spawn()
	_dummy.position = Vector3(-7.0, 0.0, 0.0)
	if _boss.has_grab():
		_boss.begin_break()
	else:
		_boss._start_armor_break_transition()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1, KEY_2, KEY_3:
			_variant = key.physical_keycode - KEY_1
			_spawn()
		KEY_SPACE:
			_spawn()
		KEY_V:
			_close = not _close
			_place_camera()
		_:
			if is_instance_valid(_boss) and not _boss.is_dead and _transition_left <= 0.0:
				_act(key.physical_keycode)


func _act(key: Key) -> void:
	match key:
		KEY_Q:
			_start(CentipedeBrain.SLASH)
		KEY_W:
			_start(CentipedeBrain.COMBO)
		KEY_E:
			_start(CentipedeBrain.SPIT)
		KEY_R:
			_start(CentipedeBrain.ROLL)
		KEY_T:
			_start(CentipedeBrain.CHARGE_ROLL)
		KEY_Y:
			_start(CentipedeBrain.DASH_FRONT)
		KEY_U:
			if _boss.has_sting():
				_start(CentipedeBrain.STING)
			elif _boss.has_grab():
				_start(CentipedeBrain.GRAB)
			elif _boss.has_hunt():
				_start(CentipedeBrain.HUNT)
		KEY_J:
			_boss.struggle()
		KEY_H:
			_note = "Đòn 40 sát thương vào được %d" % _boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, _dummy))
		KEY_N:
			_play_cutscene()
		KEY_G:
			_boss.enter_enrage()
		KEY_B:
			if not _boss.phase_broken:
				_boss._start_armor_break_transition()
				_transition_left = (_boss.data as BossData).transition_duration
		KEY_K:
			_boss.stop_attack_sequence()
			_boss.is_dead = true
			_boss._play_death_anim()


func _start(move: StringName) -> void:
	_boss.stop_attack_sequence()
	var look := _dummy.position - _boss.position
	if Vector2(look.x, look.z).length() > 0.5:
		_boss.rotation.y = atan2(look.x, look.z)
	_boss.current_target = _dummy
	_boss.current_state = Enums.EnemyState.ATTACK
	_boss._start_move(move)
