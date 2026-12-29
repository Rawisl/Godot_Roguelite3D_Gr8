extends DemonEnemy
## What a Corpse Pile raises. It climbs out of the ground, and its blow is both fists brought down round it.

const GROUND_SIGN := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const CRACKS := preload("res://art/materials/demon_pile_giant_crack.tres")
## Fists, from the joints of the arms.
const FIST_L := Vector3(-0.25, -1.2, 0.4)
const FIST_R := Vector3(0.45, -1.8, 0.45)
const SHOVE_DUST := 6

## Game seconds it takes to climb out, and how deep it starts. Only the model: the unit stands on the ground already.
@export var climb_time: float = 0.5
@export var climb_depth: float = 2.6

var _climb_left := 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or _climb_left <= 0.0:
		return
	_climb_left = maxf(0.0, _climb_left - delta * TimeManager.arena_scale_for(self))
	_show_climb()


func climb_out() -> void:
	_climb_left = climb_time
	_show_climb()


func _show_climb() -> void:
	var model := get_node_or_null(^"Model") as Node3D
	if model == null:
		return
	var left := _climb_left / maxf(climb_time, 0.01)
	model.position.y = -climb_depth * model_size() * left * left


func _show_windup(seconds: float) -> void:
	charge_on("ArmL", seconds, 1.2, FIST_L)
	charge_on("ArmR", seconds, 1.6, FIST_R)
	var cracks := GROUND_SIGN.new()
	get_parent().add_child(cracks)
	cracks.lay(_blow_area, CRACKS, look_of_fx(), seconds)
	cracks.hold_while(is_blowing)


## Dust from under the feet of the commander it throws back.
func _after_blow(_hits: Array[Node3D], bled: Node3D) -> void:
	if bled != null:
		DemonDust.puff_at(get_parent(), bled.global_position + Vector3.UP * 0.15, look_of_fx(), SHOVE_DUST)
