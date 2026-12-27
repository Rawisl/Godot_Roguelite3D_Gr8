extends Node3D
## The blizzard an elite frost mage calls down: snow whirling over a round patch of ground that hurts and slows
## whoever stands in it. It stays where it was called, and dies down early if the mage falls.

const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const POOL := preload("res://levels/cave/enemies/fx/cave_pool.gdshader")
const GROUP := &"blizzard"
const FADE_SECONDS := 0.6
const TIME_EPSILON := 0.0001
const HEIGHT := 3.4
const GUSTS := 10
const GUST_ALPHA := 0.6

var radius := 0.0
var for_ally := false

var _source: Enemy
var _numbers: FrostMageData
var _damage := 0
var _left := 0.0
var _clock := 0.0
var _ground := ShaderMaterial.new()
var _gusts: Array[MeshInstance3D] = []
var _gust_material: StandardMaterial3D
var _snow: Array[CPUParticles3D] = []


## Call before it is added to the tree. damage is that of one tick.
func setup(source: Enemy, numbers: FrostMageData, p_radius: float, damage: int) -> void:
	_source = source
	_numbers = numbers
	radius = p_radius
	_damage = damage
	_left = numbers.storm_seconds
	# The first tick comes with the snow.
	_clock = numbers.storm_tick
	for_ally = BattleSide.is_ally(source)


func _ready() -> void:
	add_to_group(GROUP)
	add_to_group(&"enemy_skill_object")
	_add_ground()
	_add_gusts()
	# Flakes, and the mist they are blown about in.
	_add_snow(roundi(45.0 * radius), 0.32, Color.WHITE, 1.0)
	_add_snow(roundi(9.0 * radius), 1.9, Fx.PALE, 1.2)


## Streaks of wind racing round the middle at every height, the higher the wider.
func _add_gusts() -> void:
	_gust_material = Fx.glow_material(Color(Fx.PALE, GUST_ALPHA))
	for i in GUSTS:
		var share := float(i) / (GUSTS - 1)
		var from := i * 2.4
		var gust := MeshInstance3D.new()
		gust.mesh = Fx._band(from, from + randf_range(1.6, 2.6), 0.8, 1.0, true)
		gust.material_override = _gust_material
		gust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gust.position.y = lerpf(0.25, HEIGHT * 0.8, share)
		gust.scale = Vector3.ONE * radius * (0.55 + 0.45 * absf(sin(i * 1.7)))
		gust.rotation.x = randf_range(-0.08, 0.08)
		add_child(gust)
		_gusts.append(gust)


func _add_ground() -> void:
	_ground.shader = POOL
	_ground.set_shader_parameter(&"seed", randf() * 20.0)
	_ground.set_shader_parameter(&"spread", 0.1)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.5
	var sheet := MeshInstance3D.new()
	sheet.mesh = plane
	sheet.material_override = _ground
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.position.y = 0.05
	add_child(sheet)
	create_tween().tween_property(_ground, "shader_parameter/spread", 1.0, 0.3).from(0.1).set_ease(Tween.EASE_OUT)


func _add_snow(amount: int, size: float, color: Color, seconds: float) -> void:
	var snow := Fx._particles(amount, seconds, size, color)
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	snow.emission_ring_axis = Vector3.UP
	snow.emission_ring_radius = radius * 0.95
	snow.emission_ring_inner_radius = radius * 0.1
	snow.emission_ring_height = HEIGHT * 0.5
	snow.position.y = HEIGHT * 0.7
	snow.direction = Vector3.DOWN
	snow.spread = 25.0
	snow.initial_velocity_min = HEIGHT * 0.6
	snow.initial_velocity_max = HEIGHT * 0.9
	# Round the middle as they fall.
	snow.tangential_accel_min = 7.0
	snow.tangential_accel_max = 12.0
	snow.radial_accel_min = -4.0
	snow.radial_accel_max = -2.0
	snow.preprocess = seconds * 0.4
	add_child(snow)
	snow.emitting = true
	_snow.append(snow)


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	if is_queued_for_deletion():
		return
	if _left > FADE_SECONDS and (not is_instance_valid(_source) or _source.is_dead):
		_left = FADE_SECONDS
	_left -= delta
	if _left <= 0.0:
		queue_free()
		return
	for i in _gusts.size():
		_gusts[i].rotation.y -= delta * (5.0 + 0.6 * (i % 4))
	if _left <= FADE_SECONDS:
		var fade := _left / FADE_SECONDS
		_ground.set_shader_parameter(&"fade", fade)
		_gust_material.albedo_color.a = GUST_ALPHA * fade
		for snow in _snow:
			snow.emitting = false
		return
	_clock += delta
	var bites := _clock >= _numbers.storm_tick - TIME_EPSILON
	if bites:
		_clock -= _numbers.storm_tick
	for foe in BattleSide.foes(get_tree(), for_ally):
		var away := foe.global_position - global_position
		if absf(away.y) > 2.0 or Vector2(away.x, away.z).length() > radius:
			continue
		if foe.has_method(&"has_iframe") and foe.has_iframe():
			continue
		CaveEnemy.slow_commander(foe, _numbers.storm_slow, 0.3)
		if bites:
			var from: Node = _source if is_instance_valid(_source) else null
			CaveEnemy.hurt_commander(foe, _damage, _numbers.damage_type, from, 0.0, away, true)
