class_name DragonStake
extends DemonProp
## One stake of the Chained Dragon's cage. Driven out of the ground, it stands; the first blow leaves it cracked, crooked
## and hot, the next breaks it.

const RISE := 0.14
const DEEP := 1.7
const CROOKED := 0.2
const HEAT_TIME := 1.6

var dragon: ChainedDragon

var _struck := 0.0
var _hot := 0.0
var _lean := Vector3.ZERO
var _meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	super()
	for mesh: MeshInstance3D in get_node(^"Model").find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mesh)
	_hot = 1.0


func _tick_prop(delta: float) -> void:
	_struck = maxf(0.0, _struck - delta * 2.6)
	_hot = maxf(0.0, _hot - delta / HEAT_TIME)
	var model := get_node(^"Model") as Node3D
	var up := minf(age / RISE, 1.0)
	model.position.y = -DEEP * (1.0 - up) * (1.0 - up)
	model.rotation = _lean + Vector3(sin(age * 58.0), 0.0, cos(age * 47.0)) * 0.13 * _struck
	for mesh in _meshes:
		ShaderParams.set_param(mesh, &"heat", _hot)


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	var hp := health.hp
	var dealt := super(damage_input, p_damage_type)
	if health.hp < hp and not is_dead:
		_crack()
	return dealt


## Struck: it jolts, glows and stands crooked.
func _lean_to(lean: Vector3) -> void:
	CoopMode.act_out(self, &"_lean_to", [lean])
	_struck = 1.0
	_hot = 1.0
	_lean = lean


## On a co-op player's machine, which runs no physics of it (CoopPuppet): it rises and settles there too.
func roll_along(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	age += delta
	_tick_prop(delta)


func _crack() -> void:
	_lean_to(Vector3(randf_range(-CROOKED, CROOKED), 0.0, CROOKED * (1.0 if randf() < 0.5 else -1.0)))
	if not is_instance_valid(dragon):
		return
	dragon.sound(&"stake_hit")
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, global_position + Vector3.UP, Vector3.UP, 9, dragon.look_of_fx(), 8.0, 75.0, 0.2)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, global_position + Vector3.UP, Vector3.UP, 5, dragon.look_of_fx(), 5.0, 70.0, 0.2)
