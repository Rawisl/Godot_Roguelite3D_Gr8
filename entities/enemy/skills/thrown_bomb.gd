extends Node3D
## A bomb a Captain has thrown: it flies in an arc under its own red ring and blasts the commander where
## it lands, even if the thrower is dead by then. Depending on what it was given it then leaves fire,
## or scatters small bombs that blast in turn.

const FirePool := preload("res://entities/enemy/skills/fire_pool.gd")
const Fx := preload("res://art/vfx/enemy_move_fx.gd")
const SHELL := preload("res://art/materials/enemy_bomb_shell.tres")
const FUSE := preload("res://art/materials/enemy_bomb.tres")
const FLAME := preload("res://art/materials/enemy_flame.tres")
const SEED := preload("res://art/materials/enemy_bomb_seed.tres")
const BLAST := preload("res://art/materials/enemy_blast.tres")
## Share of a small bomb's flight before it touches down; it hops once more and lies still.
const FIRST_HOP := 0.45
const SECOND_HOP := 0.7
const WARNING := &"enemy_bomb"

## Size of the bomb and the height of its arc.
@export var body_radius := 0.25
@export var arc_height := 2.5

var radius := 0.0
var damage := 0
var damage_type := Enums.DamageType.PHYSICAL
## Above 0 the landing leaves a fire pool of the same radius.
var fire_seconds := 0.0
var fire_tick := 0.5
var fire_damage := 0
## Where the small bombs of a cluster land; empty for a plain bomb.
var cluster_points: Array[Vector3] = []
var cluster_radius := 0.0
var cluster_delay := 0.0
var cluster_ripple := 0.0
var cluster_damage := 0
## Small bombs of the cluster that can hurt the commander, where their circles overlap.
var cluster_max_hits := 0
## Shared by the small bombs of one cluster: "max", and by instance id how often each has been hurt. Empty for a bomb
## on its own.
var hit_budget: Dictionary = {}

## Thrown by a unit that fights for the commander: it hurts the wild units.
var for_ally := false
## Id of the unit behind it, which may be gone by the time it hits.
var unit_id: StringName = &""

var _source: Node = null
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flight := 0.0
var _age := 0.0
var _landed := false
var _ticking := false
var _body: Node3D
var _tail: CPUParticles3D


## Call before the bomb is added to the tree.
func setup(source: Node, from: Vector3, to: Vector3, flight: float, p_radius: float, p_damage: int) -> void:
	_source = source
	for_ally = BattleSide.is_ally(source)
	unit_id = DamageInfo.enemy_id_of(source)
	_from = from
	_to = to
	_flight = maxf(flight, 0.01)
	radius = p_radius
	damage = p_damage


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	global_position = _from
	_body = Node3D.new()
	add_child(_body)
	_add_ball(Vector3.ZERO, body_radius, SHELL)
	if fire_seconds > 0.0:
		# A fire bomb burns at the fuse and drags its flame behind it.
		_add_ball(Vector3.UP * body_radius, body_radius * 0.45, FUSE)
		_tail = Fx.stream(self, Vector3.ZERO, (_from - _to).normalized() + Vector3.UP * 0.4, body_radius * 1.1, FLAME)
	elif not cluster_points.is_empty():
		# A cluster bomb wears the seeds it will scatter, and has no flame.
		for i in cluster_points.size():
			var turn := TAU * i / cluster_points.size()
			_add_ball(Vector3(cos(turn), 0.35 if i % 2 == 0 else -0.35, sin(turn)).normalized() * body_radius,
					body_radius * 0.38, SEED)
	else:
		_add_ball(Vector3.UP * body_radius * 0.6, body_radius * 0.7, SEED)
	if not for_ally:
		EventBus.telegraph_started.emit(WARNING, _to, radius, _flight)


func _exit_tree() -> void:
	# Removed in the air (the field was cleared): no blast comes.
	if not _landed:
		EventBus.telegraph_cancelled.emit(WARNING, _to)


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	if _landed:
		return
	_age += delta
	var t := minf(_age / _flight, 1.0)
	if hit_budget.is_empty():
		global_position = _from.lerp(_to, t) + Vector3.UP * sin(PI * t) * arc_height
		_body.rotation += Vector3(7.0, 4.0, 0.0) * delta
	else:
		_hop(t)
	if t >= 1.0:
		_land()


func _add_ball(at: Vector3, ball_radius: float, material: Material) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = ball_radius
	sphere.height = ball_radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	var mesh := MeshInstance3D.new()
	mesh.mesh = sphere
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = at
	_body.add_child(mesh)


## A small bomb is thrown to its place, hops once and lies there, swelling faster and faster.
func _hop(t: float) -> void:
	var away := minf(t / FIRST_HOP, 1.0)
	var height := sin(PI * away) * arc_height
	if t > FIRST_HOP:
		height = sin(PI * clampf((t - FIRST_HOP) / (SECOND_HOP - FIRST_HOP), 0.0, 1.0)) * arc_height * 0.25
	global_position = _from.lerp(_to, away) + Vector3.UP * (height + body_radius)
	if t > SECOND_HOP:
		if not _ticking:
			_ticking = true
			EventBus.sfx_requested.emit(&"seed_ticks", _to, -1)
		var pulse := (t - SECOND_HOP) / (1.0 - SECOND_HOP)
		_body.scale = Vector3.ONE * (1.0 + 0.35 * absf(sin(pulse * pulse * PI * 3.0)))


func _land() -> void:
	_landed = true
	_blast()
	Fx.ring(get_parent(), _to, radius, BLAST, 0.12)
	# A fire bomb shatters and spills, a cluster goes off with a burst, its small bombs with a pop.
	if fire_seconds > 0.0:
		Fx.dust(get_parent(), _to + Vector3.UP * 0.3, Vector3.ZERO, 7, body_radius * 0.8, 6.0, SHELL)
		Fx.dust(get_parent(), _to + Vector3.UP * 0.2, Vector3.ZERO, 12, body_radius * 2.0, 7.0, FLAME)
		EventBus.sfx_requested.emit(&"fire_burst", _to, -1)
	elif not hit_budget.is_empty():
		Fx.star(get_parent(), _to + Vector3.UP * 0.6, radius * 1.3, SEED)
		EventBus.sfx_requested.emit(&"seed_pop", _to, -1)
	else:
		if not cluster_points.is_empty():
			EventBus.sfx_requested.emit(&"cluster_split", _to, -1)
		EventBus.enemy_exploded.emit(_to + Vector3.UP * body_radius, radius, _to)
	if fire_seconds > 0.0:
		var pool := FirePool.new()
		pool.setup(_source if is_instance_valid(_source) else null, radius, fire_seconds, fire_tick, fire_damage)
		pool.for_ally = for_ally
		pool.unit_id = unit_id
		get_parent().add_child(pool)
		pool.global_position = _to
	_scatter()
	queue_free()


func _blast() -> void:
	var from: Node = _source if is_instance_valid(_source) else null
	for foe in BattleSide.foes(get_tree(), for_ally):
		var away := foe.global_position - _to
		away.y = 0.0
		# A cluster can only hurt each of them so many times.
		var id := foe.get_instance_id()
		if away.length() > radius or (not hit_budget.is_empty() and int(hit_budget.get(id, 0)) >= int(hit_budget["max"])):
			continue
		if SkillEnemy.hurt_commander(foe, damage, damage_type, from, 0.0, away, false, true, unit_id) and not hit_budget.is_empty():
			hit_budget[id] = int(hit_budget.get(id, 0)) + 1


func _scatter() -> void:
	var budget := {"max": cluster_max_hits}
	var script := get_script() as GDScript
	for i in cluster_points.size():
		var point := cluster_points[i]
		# A petal of light throws each seed out.
		Fx.cut(get_parent(), _to + Vector3.UP * 0.3, point + Vector3.UP * 0.3, body_radius * 2.4, BLAST, 0.12, 0.05)
		var small: Node3D = script.new()
		small.setup(_source if is_instance_valid(_source) else null, _to, point,
				cluster_delay + cluster_ripple * i / cluster_points.size(), cluster_radius,
				cluster_damage)
		small.for_ally = for_ally
		small.unit_id = unit_id
		small.damage_type = damage_type
		small.hit_budget = budget
		small.body_radius = body_radius * 0.6
		small.arc_height = arc_height * 0.5
		get_parent().add_child(small)
