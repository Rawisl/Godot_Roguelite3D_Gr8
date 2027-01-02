class_name GravityShot
extends Node3D
## The gravity shell of the Phao Trong Truong card. It flies in an arc like a cannon shell; where it lands
## it opens a small field for the card's field_time that drags the enemies in it to its
## middle and deals the shell's damage to each of them in GRAVITY_HITS even parts. It never explodes.
## Units in the air are out of reach; bosses and units nothing can push take the damage but stay put.

const GROUP := &"gravity_shot"
const BALL_MATERIAL := preload("res://art/materials/tower_gravity_ball.tres")
const FIELD_MATERIAL := preload("res://art/materials/tower_gravity_field.tres")
## The pull moves enemies in steps of this many game seconds.
const PULL_STEP := 0.05
## Enemies stop this far from the middle.
const PULL_STOP := 0.5
const ARC_HEIGHT := 5.0
const BALL_RADIUS := 0.45
const FLOAT_HEIGHT := 1.1
const LIFT := 0.07

var landed := false

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flight := 0.1
var _damage := 0.0
var _mult := 1.0
var _radius := 2.5
var _pull_speed := 3.0
## Untyped: the tower can be destroyed while its shell is out.
var _source: Variant = null
var _age := 0.0
## Field time of the next pull step.
var _next_pull := 0.0
## Game seconds the field stays open.
var _field_time := 1.5
var _hits_done := 0
var _ball: MeshInstance3D
var _field: MeshInstance3D


## damage is what one enemy takes over the whole field, before the tower's multiplier mult.
func setup(from: Vector3, to: Vector3, speed: float, damage: float, mult: float, radius: float, pull_speed: float,
		tower: Node) -> void:
	_from = from
	_to = to
	_flight = maxf(0.1, Vector2(to.x - from.x, to.z - from.z).length() / maxf(1.0, speed))
	_damage = damage
	_mult = mult
	_radius = radius
	_pull_speed = pull_speed
	_source = tower


func _ready() -> void:
	add_to_group(GROUP)
	_field_time = TowerCards.gravity_value(&"field_time", 1)
	EventBus.run_ended.connect(queue_free.unbind(2))
	global_position = _from
	var sphere := SphereMesh.new()
	sphere.radius = BALL_RADIUS
	sphere.height = BALL_RADIUS * 2.0
	_ball = _add_mesh(sphere, BALL_MATERIAL)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * _radius * 2.0
	_field = _add_mesh(plane, FIELD_MATERIAL)
	_field.position.y = LIFT
	_field.visible = false
	ShaderParams.set_param(_field, &"radius", _radius)


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material.duplicate()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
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
	var share := clampf(_age / _field_time, 0.0, 1.0)
	_draw(share)
	# A co-op client only draws the field: the server's own pulls and hurts.
	if CoopMode.is_client():
		if share >= 1.0:
			queue_free()
		return
	var inside := _enemies_inside()
	# Every step that came due, as one slide: a second slide in the same tick would replace the first.
	var steps := 0
	while _next_pull <= _age and _next_pull < _field_time:
		_next_pull += PULL_STEP
		steps += 1
	if steps > 0:
		TimedSkill.pull_towards(inside, global_position, _pull_speed * PULL_STEP * steps, PULL_STEP * steps, PULL_STOP)
	# One part at the end of each equal slice of the field's time.
	var due := mini(floori(share * TowerCards.GRAVITY_HITS + 0.001), TowerCards.GRAVITY_HITS)
	while _hits_done < due:
		_hits_done += 1
		_hurt(inside)
	if share >= 1.0:
		queue_free()


func _land() -> void:
	landed = true
	global_position = _to
	_field.visible = true
	_ball.position.y = FLOAT_HEIGHT
	# The server's sound reaches a co-op client by itself.
	if not CoopMode.is_client():
		EventBus.sfx_requested.emit(&"tower_gravity_field", _to, -1)


func _draw(share: float) -> void:
	# Opens fast, closes fast.
	var open := smoothstep(0.0, 0.12, share) * (1.0 - smoothstep(0.88, 1.0, share))
	_ball.scale = Vector3.ONE * lerpf(1.0, 1.5, open) * maxf(1.0 - smoothstep(0.9, 1.0, share), 0.01)
	ShaderParams.set_param(_field, &"game_time", _age)
	ShaderParams.set_param(_field, &"fade", open)


func _enemies_inside() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not e.can_be_targeted() or (e.data != null and e.data.is_flying):
			continue
		if e.flat_hit_distance_sq(global_position) <= _radius * _radius:
			out.append(e)
	return out


func _hurt(targets: Array[Node3D]) -> void:
	var tower: Node = _source if is_instance_valid(_source) else null
	for node in targets:
		var e := node as Enemy
		if not is_instance_valid(e) or e.is_dead:
			continue
		var info := DamageInfo.outgoing(_damage / TowerCards.GRAVITY_HITS, _mult, Enums.DamageType.PHYSICAL, tower)
		info.typeless = true
		info.is_area = true
		var amount := e.take_damage(info)
		EventBus.projectile_hit.emit(e, amount, &"", info.resist)
