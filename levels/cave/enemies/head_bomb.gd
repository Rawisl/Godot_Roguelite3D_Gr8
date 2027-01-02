extends "res://levels/cave/enemies/choppable.gd"
## The head an elite two-headed giant loses. It drops beside the giant and freezes over, a red ring round it, and
## blows up a few seconds later unless the sword breaks it first.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const WARNING := &"giant_head"
const FALL_SECONDS := 0.55
const FALL_ARC := 1.4
const PULSE := 5.0

var _source: Enemy
var _numbers: IceGiantData
var _damage := 0
var _radius := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _head: Node3D
var _shell: MeshInstance3D
var _age := 0.0
var _lies := false


## Call before it is added to the tree. head is a copy of the giant's, seen in the world where it was.
func setup(source: Enemy, numbers: IceGiantData, from: Vector3, to: Vector3, head: Node3D, damage: int,
		size := 1.0) -> void:
	_source = source
	_numbers = numbers
	_from = from
	_to = to
	_head = head
	_damage = damage
	for_ally = BattleSide.is_ally(source)
	radius = 0.8
	_radius = numbers.head_radius * size
	cuts_left = numbers.head_cuts


func _ready() -> void:
	super()
	if _head == null:
		_head = _head_of_copy()
	add_child(_head)
	global_position = _from


## On a player's machine: the server cannot send the head, but the giant is there as well.
func _head_of_copy() -> Node3D:
	var look := _source.get_node_or_null(^"Model/Look") if is_instance_valid(_source) else null
	return look.call(&"copy_head", 0) if look != null else Node3D.new()


func _can_be_cut() -> bool:
	return _lies


func _physics_process(delta: float) -> void:
	if _done:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	if not _lies:
		var way := clampf(_age / FALL_SECONDS, 0.0, 1.0)
		global_position = _from.lerp(_to, way) + Vector3.UP * sin(PI * way) * FALL_ARC
		_head.rotation.x = way * PI * 0.9
		if way >= 1.0:
			_lie()
		return
	var left := _numbers.head_fuse - _age
	# It swells and sinks faster and faster.
	var beat := sin(_age * _age * PULSE)
	_shell.scale = Vector3.ONE * (1.05 + 0.1 * beat)
	if left <= 0.0:
		_blow_up()


func _lie() -> void:
	_lies = true
	_age = 0.0
	global_position = _to
	_shell = MeshInstance3D.new()
	_shell.mesh = preload("res://levels/cave/enemies/ice_rubble.gd").boulder()
	_shell.material_override = Fx.ice_material(0.5)
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shell.position.y = 0.6
	add_child(_shell)
	_head.position.y = 0.6
	Fx.cracks(get_parent(), _to, 1.4)
	Fx.cloud(get_parent(), _to + Vector3.UP * 0.2, 0.8, 10, 0.8, Fx.PALE)
	# The warning of the server's own reaches the players by itself.
	if not for_ally and not CoopMode.is_client():
		EventBus.telegraph_started.emit(WARNING, _to, _radius, _numbers.head_fuse)


func _on_cut() -> void:
	Fx.shards(get_parent(), global_position + Vector3.UP * 0.7, 8, 1.6, 0.25, 0.45)
	EventBus.sfx_requested.emit(&"guard_break", global_position, -1)


func _on_broken() -> void:
	if not CoopMode.is_client():
		EventBus.telegraph_cancelled.emit(WARNING, _to)
	Fx.shards(get_parent(), global_position + Vector3.UP * 0.7, 18, 2.4, 0.35, 0.6)
	Fx.cloud(get_parent(), global_position + Vector3.UP * 0.5, 0.9, 12, 1.0, Fx.PALE)
	EventBus.sfx_requested.emit(&"ward_break", global_position, -1)
	queue_free()


func _blow_up() -> void:
	_done = true
	var at := global_position
	var size := _radius
	Fx.flash(get_parent(), at + Vector3.UP, Fx.PALE, size * 1.6, 0.25)
	Fx.ring(get_parent(), at, size, Fx.PALE, 0.35)
	Fx.cracks(get_parent(), at, size)
	Fx.spikes(get_parent(), at, size * 0.75, 12, 1.4)
	Fx.shards(get_parent(), at + Vector3.UP * 0.6, 22, size, 0.5, 0.7)
	Fx.cloud(get_parent(), at + Vector3.UP * 0.3, size * 0.6, 20, 1.5, Fx.FROST)
	EventBus.sfx_requested.emit(&"guard_break", at, -1)
	EventBus.screen_shake_requested.emit(0.3, &"cave_enemy")
	for foe in BattleSide.foes(get_tree(), for_ally):
		var away := foe.global_position - at
		away.y = 0.0
		if away.length() <= size:
			SkillEnemy.hurt_commander(foe, _damage, _numbers.damage_type,
					_source if is_instance_valid(_source) else null, _numbers.head_knockback, away)
	queue_free()


func _exit_tree() -> void:
	# Taken off the field before it went off.
	if _lies and not _done and not CoopMode.is_client():
		EventBus.telegraph_cancelled.emit(WARNING, _to)
