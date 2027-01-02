class_name SmokeShot
extends Node3D
## The smoke shell of the Dan Khoi card. It flies in an arc like a cannon shell; where it lands a cloud
## stands for the card's cloud_time, and every enemy in it deals less damage (Enemy.apply_weaken)
## and heals less (Enemy.apply_heal_cut).
## It hurts nobody.

const GROUP := &"smoke_shot"
const BALL_MATERIAL := preload("res://art/materials/tower_smoke_ball.tres")
const FIELD_MATERIAL := preload("res://art/materials/tower_smoke_field.tres")
const PUFF_MATERIAL := preload("res://art/materials/tower_smoke_puff.tres")
## Seconds between two looks for enemies in the cloud.
const CHECK_INTERVAL := 0.25
## Renewed on every look, so the enemy hits as hard as before this soon after it leaves.
const WEAKEN_TIME := 0.5
const ARC_HEIGHT := 5.0
const BALL_RADIUS := 0.4
const LIFT := 0.07
const PUFFS := 16
## A cloud with less than this left does not keep the next shell away.
const COVER_LEFT := 1.0

var landed := false

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flight := 0.1
var _radius := 3.0
var _pct := 0.25
var _boss_share := 0.5
var _cloud_time := 4.0
var _heal_cut := 0.25
var _age := 0.0
var _check_t := 0.0
var _ball: MeshInstance3D
var _field: MeshInstance3D
var _puffs: MultiMeshInstance3D


func setup(from: Vector3, to: Vector3, speed: float, level: int) -> void:
	_from = from
	_to = to
	_flight = maxf(0.1, Vector2(to.x - from.x, to.z - from.z).length() / maxf(1.0, speed))
	_radius = TowerCards.smoke_value(&"radius", level)
	_pct = TowerCards.smoke_value(&"weaken_pct", level)
	_boss_share = TowerCards.smoke_value(&"boss_share", level)
	_cloud_time = TowerCards.smoke_value(&"cloud_time", level)
	_heal_cut = TowerCards.smoke_value(&"heal_cut", level)


## True when a cloud, standing or on its way, already covers pos.
static func covers(tree: SceneTree, pos: Vector3) -> bool:
	for node in tree.get_nodes_in_group(GROUP):
		var shot := node as SmokeShot
		if shot == null or shot.is_queued_for_deletion() or (shot.landed and shot._cloud_time - shot._age < COVER_LEFT):
			continue
		if Vector2(shot._to.x - pos.x, shot._to.z - pos.z).length() <= shot._radius:
			return true
	return false


func _ready() -> void:
	add_to_group(GROUP)
	EventBus.run_ended.connect(queue_free.unbind(2))
	global_position = _from
	var sphere := SphereMesh.new()
	sphere.radius = BALL_RADIUS
	sphere.height = BALL_RADIUS * 2.0
	_ball = MeshInstance3D.new()
	_ball.mesh = sphere
	_ball.material_override = BALL_MATERIAL
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ball)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * _radius * 2.0
	_field = MeshInstance3D.new()
	_field.mesh = plane
	_field.material_override = FIELD_MATERIAL.duplicate()
	_field.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_field.position.y = LIFT
	_field.visible = false
	add_child(_field)
	ShaderParams.set_param(_field, &"radius", _radius)
	_puffs = _make_puffs()
	_puffs.visible = false
	add_child(_puffs)


## Soft puffs spread evenly over the disc, low enough to see the enemies' heads over them.
func _make_puffs() -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * _radius * 0.95
	multi.mesh = quad
	multi.instance_count = PUFFS
	for i in PUFFS:
		var out := Vector2.from_angle(i * 2.4) * _radius * 0.75 * sqrt((i + 0.5) / PUFFS)
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(out.x, 0.6 + 0.35 * float(i % 3), out.y)))
		multi.set_instance_custom_data(i, Color(float(i) * 7.3, 0.0, 0.0, 0.0))
	multi.custom_aabb = AABB(Vector3(-_radius * 1.5, -1.0, -_radius * 1.5), Vector3(_radius * 3.0, 4.0, _radius * 3.0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = PUFF_MATERIAL.duplicate()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


func _physics_process(delta: float) -> void:
	# Arena time: slow while the boss fight runs in the Hazard room.
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	_age += delta
	if not landed:
		if _age < _flight:
			var k := _age / _flight
			global_position = _from.lerp(_to, k) + Vector3.UP * 4.0 * ARC_HEIGHT * k * (1.0 - k)
			return
		_age -= _flight
		_land()
	if _age >= _cloud_time:
		queue_free()
		return
	var fade := smoothstep(0.0, 0.3, _age) * smoothstep(0.0, 0.8, _cloud_time - _age)
	for part: GeometryInstance3D in [_field, _puffs]:
		var material := part.material_override as ShaderMaterial
		material.set_shader_parameter(&"game_time", _age)
		material.set_shader_parameter(&"fade", fade)
	# A co-op client only draws the cloud: the server's own weakens.
	if CoopMode.is_client():
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t += CHECK_INTERVAL
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e != null and e.can_be_targeted() and e.flat_hit_distance_sq(global_position) <= _radius * _radius:
			e.apply_weaken(_pct * (_boss_share if e.is_boss() else 1.0), WEAKEN_TIME)
			e.apply_heal_cut(_heal_cut, WEAKEN_TIME, TowerCards.SMOKE)


func _land() -> void:
	landed = true
	global_position = _to
	_ball.visible = false
	_field.visible = true
	_puffs.visible = true
	# The server's sound reaches a co-op client by itself.
	if not CoopMode.is_client():
		EventBus.sfx_requested.emit(&"tower_smoke_cloud", _to, -1)
