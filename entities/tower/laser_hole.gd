class_name LaserHole
extends Node3D
## The hole a cannon's laser (Phao Laser card) burns into the ground. For the card's hole_duration it slows every enemy standing in it, cuts its healing and sets it on fire, then frees itself. The hole deals no damage of
## its own: all of it is the burn, which a new touch of the same cannon
## refreshes; the fires of several cannons add up as Enemy.apply_laser_fire says. Units in the air pass.

const GROUP := &"laser_hole"
const MATERIAL := preload("res://art/materials/tower_laser_hole.tres")
## Seconds between two looks for enemies in the hole.
const CHECK_INTERVAL := 0.25
const LIFT := 0.06
## The slow is renewed on every look, so it ends this soon after the enemy leaves.
const SLOW_TIME := 0.5
## The hole looks fully hot until its last seconds.
const FADE_TIME := 1.5

var radius := 1.5
var burn_total := 0.0
var dealt_mult := 1.0
## Untyped: the tower can be destroyed while the hole still burns.
var source: Variant = null

## The cannon that burnt the hole, kept after it falls so its fire never counts twice.
var _cannon_id := 0
var _age := 0.0
var _duration := 3.0
var _check_t := 0.0
var _mesh: MeshInstance3D


## total is the burn laid on each enemy, before the tower's damage multiplier.
func setup(p_radius: float, total: float, mult: float, tower: Tower) -> void:
	radius = p_radius
	burn_total = total
	dealt_mult = mult
	source = tower
	_cannon_id = tower.get_instance_id() if tower != null else 0


## Sets e on fire for a tower. A stronger fire already on it (the commander's sword, a skill) is kept.
## cannon_id names the cannon when tower is gone.
static func ignite(e: Enemy, total: float, mult: float, tower: Node, cannon_id := 0) -> bool:
	if tower != null:
		cannon_id = tower.get_instance_id()
	var duration := TowerCards.laser_now(e.get_tree(), &"fire_duration")
	return e.apply_laser_fire(total * mult / duration, duration, cannon_id, tower)


func _ready() -> void:
	add_to_group(GROUP)
	_duration = TowerCards.laser_now(get_tree(), &"hole_duration")
	EventBus.run_ended.connect(queue_free.unbind(2))
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	_mesh = MeshInstance3D.new()
	_mesh.mesh = plane
	_mesh.material_override = MATERIAL.duplicate()
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.position.y = LIFT
	add_child(_mesh)
	ShaderParams.set_param(_mesh, &"radius", radius)


func _physics_process(delta: float) -> void:
	# Arena time: slow while the boss fight runs in the Hazard room.
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		queue_free()
		return
	ShaderParams.set_param(_mesh, &"game_time", _age)
	ShaderParams.set_param(_mesh, &"fade", clampf((_duration - _age) / FADE_TIME, 0.0, 1.0))
	# A co-op client only draws the hole: the server's own burns and slows.
	if CoopMode.is_client():
		return
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t += CHECK_INTERVAL
	var tower: Node = source if is_instance_valid(source) else null
	var slow := TowerCards.laser_now(get_tree(), &"hole_slow")
	var heal_cut := TowerCards.laser_now(get_tree(), &"heal_cut")
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var e := node as Enemy
		if e == null or not e.can_be_targeted() or (e.data != null and e.data.is_flying):
			continue
		if e.flat_hit_distance_sq(global_position) <= radius * radius:
			ignite(e, burn_total, dealt_mult, tower, _cannon_id)
			e.apply_slow(slow, SLOW_TIME, -1, TowerCards.SLOW_SOURCE_LASER_HOLE)
			e.apply_heal_cut(heal_cut, SLOW_TIME, TowerCards.LASER)
