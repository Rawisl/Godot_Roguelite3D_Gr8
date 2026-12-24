extends Node3D
## Bulwark's three styles on a patch of the main map's grass. F6 to run.
## A dummy stands in for the commander: the arrow keys move it, and the boss's hits really land.

const BOSS := preload("res://entities/enemy/bulwark.tscn")
const GRASS: Material = preload("res://art/materials/env_grass.tres")
const BreakCutscene := preload("res://levels/cave/enemies/boss_break_cutscene.gd")
const STYLE_NAMES: Array[String] = ["1. Phá Thành (wave 5)", "2. Thiết Bích (wave 15)", "3. Đồ Tể (wave 25)"]
const DUMMY_SPEED := 6.0
const HELP := """1 / 2 / 3: đổi biến thể        Mũi tên: di chuyển hình nhân
Q: chém thường    W: combo    E: giậm    R: giậm ba lần
T: chiêu riêng (Khiên: hất khiên, Đồ tể: lao tới)
Y: Khiên: húc khiên, Đồ tể: xoay rìu    U: Thiết Bích: ủi thành (F để phá thế), Đồ tể: ném rìu
I: Đồ tể: ném rìu (trỏ chuột vào rìu, bấm F khi nó tới, ba lần)
O: đòn sau vỡ giáp (bấm B trước). Đồ tể: đứng sau cây rìu cho nó húc vào. Thiết Bích: theo vùng đỏ trên sàn
Phá Thành: Y ném cọc, U chạy tới nện cọc, H đánh gãy cọc gần hình nhân nhất
F: đánh Bulwark (đánh 3 lần từ phía trước là nó phản khiên)
B: vỡ giáp    G: nổi điên    C: bật/tắt Bulwark xoay theo    N: xem cắt cảnh (Esc bỏ qua)
V: camera gần/xa    Space: làm lại"""


## The same hurt box as the commander, so the boss's hit queries find it.
class Dummy extends Node3D:
	var is_dodging := false
	var taken := 0
	## F swings for a moment, which is what knocks a flying axe back.
	var is_attacking := false
	var _swing_left := 0.0
	var aim := Vector3.ZERO

	func swing_direction() -> Vector3:
		return aim if is_attacking else Vector3.ZERO

	func swing() -> void:
		is_attacking = true
		_swing_left = 0.45

	func _process(delta: float) -> void:
		_swing_left -= delta
		is_attacking = _swing_left > 0.0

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


var _boss: Bulwark
var _dummy: Dummy
var _camera: Camera3D
var _label: Label
var _style := 0
var _follow := true
var _close := false
var _note := ""
var _transition_left := 0.0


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
	box.size = Vector3(60, 1, 60)
	floor_shape.shape = box
	floor_shape.position.y = -0.5
	floor_body.add_child(floor_shape)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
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
	var eye := Vector3(4.5, 4.5, 8.5) if _close else Vector3(9.0, 13.0, 14.0)
	_camera.look_at_from_position(eye, Vector3(0, 1.6 if _close else 0.6, 1.5), Vector3.UP)


func _spawn() -> void:
	if is_instance_valid(_boss):
		_boss.stop_attack_sequence()
		remove_child(_boss)
		_boss.queue_free()
	for effect in get_tree().get_nodes_in_group(&"telegraph"):
		effect.queue_free()
	_boss = BOSS.instantiate() as Bulwark
	_boss.forced_style = _style
	add_child(_boss)
	_boss.set_physics_process(false)
	_boss.spawn_grace = false
	_boss.is_in_spawn_zone = false
	_boss.anim_player.play(_boss._idle_clip())
	_dummy.position = Vector3(0, 0, 3.0)
	_dummy.taken = 0
	_transition_left = 0.0
	_note = ""


func _process(delta: float) -> void:
	var move := Vector3(Input.get_axis(&"ui_left", &"ui_right"), 0, Input.get_axis(&"ui_up", &"ui_down"))
	_dummy.position += move.limit_length() * DUMMY_SPEED * delta
	if _transition_left > 0.0:
		_transition_left -= delta
		if _transition_left <= 0.0:
			_boss._on_transition_finished()
			_boss.anim_player.speed_scale = 1.0
			_boss.anim_player.play(_boss._idle_clip(), 0.2)
	elif _follow and not _boss.is_swinging():
		var look := _dummy.position - _boss.position
		if Vector2(look.x, look.z).length() > 0.3:
			_boss.rotation.y = rotate_toward(_boss.rotation.y, atan2(look.x, look.z),
					_boss.get_turn_rate_rad() * delta)
	if _boss._bash_pending and _boss._pick_special() == Bulwark.MOVE_BASH and not _boss.is_swinging():
		_boss.play_shield_bash()
	_label.text = "%s%s\n%s\n\nHình nhân đã mất: %d máu\n%s" % [STYLE_NAMES[_style],
			"  (đã vỡ giáp)" if _boss.phase_broken else "", HELP, _dummy.taken, _note]


## The boss's break as a run films it, on a fresh boss with the dummy out of the way: at the armour
## break, or for the one that comes without armour, as its Enrage shows it.
func _play_cutscene() -> void:
	_spawn()
	_dummy.position = Vector3(-7.0, 0.0, 0.0)
	if _style == Bulwark.Style.MACE:
		_boss.begin_break()
	else:
		_boss._start_armor_break_transition()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_1, KEY_2, KEY_3:
			_style = key.physical_keycode - KEY_1
			_spawn()
		KEY_SPACE:
			_spawn()
		KEY_C:
			_follow = not _follow
		KEY_V:
			_close = not _close
			_place_camera()
		KEY_N:
			_play_cutscene()
		KEY_G:
			_boss.enter_enrage()
		KEY_B:
			if not _boss.phase_broken:
				_boss._start_armor_break_transition()
				_transition_left = (_boss.data as BossData).transition_duration
		KEY_F:
			_aim_dummy()
			_dummy.swing()
			var dealt := _boss.take_damage(DamageInfo.new(40, Enums.DamageType.PHYSICAL, _dummy))
			_note = "Đòn 40 sát thương vào được %d" % dealt
		_:
			if _transition_left <= 0.0:
				_attack(key.physical_keycode)


## The dummy swings toward the mouse.
func _aim_dummy() -> void:
	var camera := get_viewport().get_camera_3d()
	var mouse := get_viewport().get_mouse_position()
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	if hit != null:
		_dummy.aim = ((hit as Vector3) - _dummy.global_position).slide(Vector3.UP).normalized()


func _attack(key: Key) -> void:
	match key:
		KEY_Q:
			_boss.play_normal_attack()
		KEY_W:
			_boss.play_attack_combo_slam()
		KEY_E:
			_boss.play_attack_1()
		KEY_R:
			_boss.play_triple_stomp()
		KEY_Y:
			if _boss.has_shield():
				_boss.play_shield_rush()
			elif _boss.has_axe():
				_boss.play_spin()
			else:
				_boss.play_stake_throw()
		KEY_I:
			if _boss.has_axe():
				_boss.play_axe_rally()
		KEY_O:
			if _boss.is_unarmed():
				_boss.play_axe_gore()
			elif _boss.lost_gate():
				_boss.play_gate_tremor()
			else:
				_note = "Chỉ Thiết Bích và Đồ tể, sau khi vỡ giáp (B)"
		KEY_U:
			if _boss.has_shield():
				_boss.play_gate_march()
			elif _boss.has_axe():
				_boss.play_axe_throw()
			else:
				_boss.play_stake_hammer()
		KEY_H:
			var near: SiegeStake = null
			for stake: SiegeStake in _boss._stakes.standing:
				if is_instance_valid(stake) and not stake.is_dead and (near == null or
						stake.position.distance_to(_dummy.position) < near.position.distance_to(_dummy.position)):
					near = stake
			if near != null:
				near.take_damage(DamageInfo.new(9999, Enums.DamageType.PHYSICAL, _dummy))
		KEY_T:
			if _boss.has_shield():
				_boss.play_shield_bash()
			elif _boss.has_axe():
				_boss.play_charge()
			else:
				_note = "Biến thể này (lúc này) không có chiêu riêng"
