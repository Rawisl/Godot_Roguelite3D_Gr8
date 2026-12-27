extends Node3D
## The red arrow of an elite spider rider. It flies straight along the strip that warned of it and takes a share of
## the commander's full HP, the same at every wave and through any armour. It goes past one that dashes through it.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const RED := Color(1.0, 0.12, 0.1)
const HOT := Color(1.0, 0.75, 0.6)
const LENGTH := 1.7
const TRAIL := 3.6
## A body is this deep along the way of the arrow.
const BODY := 0.4

var _source: Enemy
var _numbers: SpiderRiderData
var _way := Vector3.FORWARD
var _from := Vector3.ZERO
var _gone := 0.0
var _unit_damage := 0
var _for_ally := false
## Whoever the arrow has met, hit or not: it meets nobody twice.
var _met: Array[Node3D] = []


## Call before it is added to the tree. from is where the warned strip starts, height the bow's.
func setup(source: Enemy, numbers: SpiderRiderData, from: Vector3, way: Vector3, height: float, unit_damage: int) -> void:
	_source = source
	_numbers = numbers
	_from = from + Vector3.UP * height
	_way = way.normalized()
	_unit_damage = unit_damage
	_for_ally = BattleSide.is_ally(source)


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	_add_bar(Vector3(0.09, 0.09, LENGTH), 0.0, Fx.glow_material(HOT, false))
	_add_bar(Vector3(0.24, 0.24, LENGTH * 0.8), 0.0, Fx.glow_material(Color(RED, 0.75)))
	_add_bar(Vector3(0.14, 0.14, TRAIL), TRAIL * 0.6, Fx.glow_material(Color(RED, 0.45)))
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 0.2
	head.height = 0.55
	head.radial_segments = 4
	head.rings = 1
	var tip := _add_mesh(head, Fx.glow_material(RED, false))
	tip.rotation.x = -PI / 2.0
	tip.position.z = -LENGTH * 0.6
	global_transform = Transform3D(Basis.looking_at(_way, Vector3.UP), _from)


func _add_bar(size: Vector3, back: float, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add_mesh(box, material).position.z = back


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _physics_process(delta: float) -> void:
	var before := _gone
	_gone = minf(_gone + _numbers.deadly_speed * delta * TimeManager.arena_scale_for(self), _numbers.deadly_reach)
	global_position = _from + _way * _gone
	for foe in BattleSide.foes(get_tree(), _for_ally):
		if not _met.has(foe) and _meets(foe, before):
			_met.append(foe)
			_strike(foe)
	if _gone >= _numbers.deadly_reach:
		Fx.flash(get_parent(), global_position, RED, 1.4)
		queue_free()


func _meets(foe: Node3D, before: float) -> bool:
	var offset := foe.global_position - _from
	offset.y = 0.0
	var along := offset.dot(_way)
	return along >= before - BODY and along <= _gone + BODY \
			and (offset - _way * along).length() <= _numbers.deadly_width * 0.5


func _strike(foe: Node3D) -> void:
	if foe.has_method(&"is_untouchable") and foe.is_untouchable():
		return
	var is_commander := foe.is_in_group(&"commander")
	var amount := _unit_damage
	if is_commander:
		amount = maxi(1, roundi(foe.health.max_hp * _numbers.deadly_hp_share))
	var from: Node = _source if is_instance_valid(_source) else null
	var info := DamageInfo.new(amount, _numbers.damage_type, from, 0.0, _way).caused_by(_numbers.id)
	info.is_ranged = true
	if is_commander:
		info.hp_share = _numbers.deadly_hp_share
	var dodged: bool = foe.has_method(&"has_iframe") and foe.has_iframe()
	foe.take_damage(info)
	if dodged or info.parried:
		return
	var at := foe.global_position + Vector3.UP
	Fx.flash(get_parent(), at, RED, 3.4, 0.3)
	Fx.ring(get_parent(), foe.global_position, 1.8, RED, 0.35)
	if is_commander:
		EventBus.screen_shake_requested.emit(0.3, &"deadly_arrow")
