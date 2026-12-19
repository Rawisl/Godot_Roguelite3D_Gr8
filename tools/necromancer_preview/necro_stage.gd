extends Node3D
## A patch of the arena for the Necromancer alone: the run's light, sky and camera angle, a flat
## floor, the boss, a stand-in commander and Fortress, and the boss warnings. Used by the preview
## scene (preview.tscn) and by tests/perf_necromancer.gd. No class_name: tools stay out of exports.

const NECRO_SCENE: PackedScene = preload("res://entities/enemy/necromancer/necromancer.tscn")
const COMMANDER_MODEL: PackedScene = preload("res://contents/assets/characters/enemy and boss/knight_model.tscn")
const LEVEL_SCENE := "res://levels/arena/arena_level.tscn"
const ARENA_SCENE := "res://levels/arena_blockout/arena_blockout.tscn"

const BOSS_SPOT := Vector3.ZERO
const COMMANDER_SPOT := Vector3(0, 0, 9)
const FORTRESS_SPOT := Vector3(-30, 0, 0)


## The commander the boss hunts: it can be moved and pulled, and never runs out of health.
class Dummy extends CharacterBody3D:
	var health: HealthComponent
	var move_speed := 6.0
	## Read by the sound and HUD watchers of the real commander.
	var is_dodging := false
	var is_dead := false
	var steer := Vector3.ZERO
	var model: Node3D
	var _pull_to := Vector3.ZERO
	var _pull_speed := 0.0
	var _pull_left := 0.0
	var _pull_stop := 0.0
	var _anim: AnimationPlayer

	func _init(scene: PackedScene) -> void:
		add_to_group(&"commander")
		collision_layer = 2
		collision_mask = 1
		health = HealthComponent.new()
		health.max_hp = 100000
		add_child(health)
		var shape := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.8
		shape.shape = cap
		shape.position.y = 0.9
		add_child(shape)
		model = scene.instantiate() as Node3D
		add_child(model)

	func _ready() -> void:
		_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer

	func take_damage(info: Variant) -> void:
		health.take_damage(info)
		health.hp = health.max_hp

	func apply_pull(toward: Vector3, speed: float, duration: float) -> void:
		_pull_to = toward
		_pull_speed = speed
		_pull_left = duration
		_pull_stop = 0.0

	func apply_strong_pull(toward: Vector3, speed: float, duration: float, stop_distance: float = 0.0) -> void:
		apply_pull(toward, speed, duration)
		_pull_stop = stop_distance

	func apply_slow_status() -> bool:
		return true

	func get_move_speed() -> float:
		return move_speed

	func get_stat(_stat: StringName, fallback: float) -> float:
		return fallback if _stat != &"move_speed" else move_speed

	func is_untouchable() -> bool:
		return false

	func is_in_town() -> bool:
		return false

	func _physics_process(delta: float) -> void:
		var move := steer * move_speed
		if _pull_left > 0.0:
			_pull_left -= delta
			var to := _pull_to - global_position
			to.y = 0.0
			if to.length() > _pull_stop + 0.1:
				move += to.normalized() * _pull_speed
		velocity = move
		move_and_slide()
		global_position.y = 0.0
		var walking := steer.length_squared() > 0.01
		if walking:
			model.rotation.y = atan2(steer.x, steer.z)
		if _anim != null:
			var clip := "move/Running_A" if walking else "general/Idle_A"
			if _anim.has_animation(clip) and _anim.current_animation != clip:
				_anim.play(clip, 0.15)


## Stands in for the Fortress, as the big laser needs: health and take_damage.
class Keep extends Node3D:
	var health: HealthComponent

	func _init() -> void:
		add_to_group(&"fortress")
		health = HealthComponent.new()
		health.max_hp = 1000
		add_child(health)
		var box := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(3.0, 5.0, 12.0)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.75, 0.62, 0.46)
		mesh.material = material
		box.mesh = mesh
		box.position.y = 2.5
		add_child(box)

	func take_damage(info: Variant) -> int:
		var dealt := health.take_damage(info)
		health.hp = health.max_hp
		return dealt


var boss: Necromancer
var commander: Dummy
var camera: Camera3D
var telegraphs: TelegraphFxManager


func _ready() -> void:
	_build_light()
	_build_floor()
	commander = Dummy.new(COMMANDER_MODEL)
	add_child(commander)
	commander.global_position = COMMANDER_SPOT
	var fortress := Keep.new()
	add_child(fortress)
	fortress.global_position = FORTRESS_SPOT
	var spawn := Marker3D.new()
	spawn.add_to_group(&"boss_spawn_point")
	add_child(spawn)
	spawn.global_position = BOSS_SPOT
	telegraphs = TelegraphFxManager.new()
	add_child(telegraphs)
	# The telegraphs only live in the boss fight's state.
	EventBus.state_changed.emit(TelegraphFxManager.BOSS_STATE, &"PREP")


## The arena's sky and sun and the run camera's angle, read from their scenes without building them.
func _build_light() -> void:
	var level := load(LEVEL_SCENE) as PackedScene
	var arena := load(ARENA_SCENE) as PackedScene
	var environment := WorldEnvironment.new()
	environment.environment = WarmupStage.node_properties(arena, &"Environment").get(&"environment") as Environment
	add_child(environment)
	var sun := DirectionalLight3D.new()
	WarmupStage._apply(sun, WarmupStage.node_properties(level, &"DirectionalLight3D"))
	WarmupStage._match_arena_sun(sun, WarmupStage.node_properties(arena, &"Sun"))
	add_child(sun)
	QualitySettings.apply_shadows(self)
	camera = Camera3D.new()
	WarmupStage._apply(camera, WarmupStage.node_properties(level, &"Camera3D"))
	add_child(camera)
	camera.make_current()


func _build_floor() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(160, 1, 160)
	shape.shape = box
	shape.position.y = -0.5
	body.add_child(shape)
	add_child(body)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160, 160)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.46, 0.57, 0.33)
	material.roughness = 1.0
	plane.material = material
	floor_mesh.mesh = plane
	add_child(floor_mesh)


## A fresh boss at the middle, idle until a move is asked of it.
func spawn_boss() -> Necromancer:
	clear_boss()
	boss = NECRO_SCENE.instantiate() as Necromancer
	boss.position = BOSS_SPOT
	add_child(boss)
	boss.brain_enabled = false
	boss.ai_moves = false
	boss.set_physics_process(true)
	# A boss fresh off the spawn takes no damage yet, and some moves here are set off by damage.
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	reset_commander()
	boss.rotation.y = 0.0
	return boss


func clear_boss() -> void:
	if is_instance_valid(boss):
		boss.cancel_all_moves()
		remove_child(boss)
		boss.queue_free()
	boss = null
	telegraphs.clear()


func reset_commander() -> void:
	commander.global_position = COMMANDER_SPOT
	commander._pull_left = 0.0


## Starts a move now, whatever its cooldown, after dropping the one in progress.
func cast(action: StringName) -> void:
	if not is_instance_valid(boss) or boss.is_dead:
		return
	boss.cancel_all_moves()
	boss.cooldowns[action] = 0.0
	boss.start_action(action)
