extends "res://levels/cave/enemies/flying_hazard.gd"
## The red arrow of an elite spider rider. It flies straight along the strip that warned of it and takes a share of
## the commander's full HP, the same at every wave and through any armour. It goes past one that dashes through it.

const RED := Color(1.0, 0.12, 0.1)
const HOT := Color(1.0, 0.75, 0.6)
const LENGTH := 1.7
const TRAIL := 3.6

var _numbers: SpiderRiderData
var _body: Node3D


## Call before it is added to the tree. from is where the warned strip starts, height the bow's.
func setup(source: Enemy, numbers: SpiderRiderData, from: Vector3, way: Vector3, height: float, unit_damage: int,
		size := 1.0) -> void:
	_numbers = numbers
	_launch(source, from + Vector3.UP * height, [way], numbers.deadly_speed, numbers.deadly_reach,
			numbers.deadly_width * size, unit_damage, numbers.damage_type)


func _build() -> void:
	_body = Node3D.new()
	_body.basis = Basis.looking_at(_ways[0], Vector3.UP)
	add_child(_body)
	_add_bar(Vector3(0.09, 0.09, LENGTH), 0.0, Fx.glow_material(HOT, false))
	_add_bar(Vector3(0.24, 0.24, LENGTH * 0.8), 0.0, Fx.glow_material(Color(RED, 0.75)))
	_add_bar(Vector3(0.14, 0.14, TRAIL), TRAIL * 0.6, Fx.glow_material(Color(RED, 0.45)))
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 0.2
	head.height = 0.55
	head.radial_segments = 4
	head.rings = 1
	var tip := _add_mesh(_body, head, Fx.glow_material(RED, false))
	tip.rotation.x = -PI / 2.0
	tip.position.z = -LENGTH * 0.6


func _add_bar(size: Vector3, back: float, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	_add_mesh(_body, box, material).position.z = back


func _travel(_before: float) -> void:
	_body.position = _ways[0] * _gone


func _arrive() -> void:
	Fx.flash(get_parent(), _from + _ways[0] * _gone, RED, 1.4)


func _strike(foe: Node3D) -> void:
	if foe.has_method(&"is_untouchable") and foe.is_untouchable():
		return
	var is_commander := foe.is_in_group(&"commander")
	var amount := _damage
	if is_commander:
		amount = maxi(1, roundi(foe.health.max_hp * _numbers.deadly_hp_share))
	var info := DamageInfo.new(amount, _type, _living_source(), 0.0, _ways[0]).caused_by(_numbers.id)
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
