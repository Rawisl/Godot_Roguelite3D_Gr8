extends Node3D
## Base of what a cave monster sends along a warned strip: an arrow or a fan of them, a wave of soul fire, a bolt of
## frost, a split in the floor. It goes straight from where it was loosed, meets each foe once however many of its
## strips find it, and is gone at the end of its reach.

const CaveEnemy := preload("res://levels/cave/enemies/cave_enemy.gd")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
## A body is this deep along the way of what flies.
const BODY := 0.4

var _source: Enemy
var _for_ally := false
var _from := Vector3.ZERO
var _ways: Array[Vector3] = []
var _speed := 0.0
var _reach := 0.0
var _half_width := 0.0
var _damage := 0
var _type := Enums.DamageType.PHYSICAL
var _knockback := 0.0
## True for what is used up on the first it meets.
var _spent_on_hit := false
var _gone := 0.0
## How far out the last mark of the flight was left (_next_mark).
var _marked := 0.0
var _met: Array[Node3D] = []


## Sets the flight up; a subclass calls it from its setup, before it is added to the tree.
func _launch(source: Enemy, from: Vector3, ways: Array[Vector3], speed: float, reach: float, width: float,
		damage: int, type: Enums.DamageType) -> void:
	_source = source
	_for_ally = BattleSide.is_ally(source)
	_from = from
	for way in ways:
		_ways.append(Vector3(way.x, 0.0, way.z).normalized())
	_speed = speed
	_reach = reach
	_half_width = width * 0.5
	_damage = damage
	_type = type


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	global_position = _from
	_build()


func _physics_process(delta: float) -> void:
	var before := _gone
	_gone = minf(_gone + _speed * delta * TimeManager.arena_scale_for(self), _reach)
	_travel(before)
	for foe in BattleSide.foes(get_tree(), _for_ally):
		if _met.has(foe) or not _meets(foe, before):
			continue
		_met.append(foe)
		_strike(foe)
		if _spent_on_hit:
			queue_free()
			return
	if _gone >= _reach:
		_arrive()
		queue_free()


func _meets(foe: Node3D, before: float) -> bool:
	var offset := foe.global_position - _from
	offset.y = 0.0
	for way in _ways:
		var along := offset.dot(way)
		if along >= before - BODY and along <= _gone + BODY and (offset - way * along).length() <= _half_width:
			return true
	return false


## Whoever loosed it, or null once it is gone from the field.
func _living_source() -> Node:
	return _source if is_instance_valid(_source) else null


## True once for every gap metres the flight has passed, with _marked at that distance. For what is left on the way.
func _next_mark(gap: float) -> bool:
	if _marked + gap > _gone:
		return false
	_marked += gap
	return true


## Its meshes. Override.
func _build() -> void:
	pass


## A step of the flight, from before metres out to _gone. Override.
func _travel(_before: float) -> void:
	pass


## The end of its reach. Override.
func _arrive() -> void:
	pass


## One plain hit, shoved away from where it was loosed. Override for another kind of hurt.
func _strike(foe: Node3D) -> void:
	if CaveEnemy.hurt_commander(foe, _damage, _type, _living_source(), _knockback, foe.global_position - _from,
			false, true):
		_landed(foe)


## What a hit that landed does besides its damage. Override.
func _landed(_foe: Node3D) -> void:
	pass


## A mesh of its own, lit by nothing and casting no shadow.
func _add_mesh(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node
