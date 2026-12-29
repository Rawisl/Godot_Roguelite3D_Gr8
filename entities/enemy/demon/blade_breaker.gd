class_name BladeBreaker
extends DemonEnemy
## Armoured in jagged iron, low and heavy. Its blow is a chop down a long strip of ground, after which its arm stays
## stuck for a moment.

const GROUND_SIGN := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const SCRATCHES := preload("res://art/materials/demon_blade_breaker_scratch.tres")
## The hooked iron at the end of its arms, from their joints.
const IRON_L := Vector3(-0.35, -0.9, 0.45)
const IRON_R := Vector3(0.35, -0.9, 0.45)
const CHOP_HEIGHT := 0.3
const CHOP_TIME := 0.1
## Length and width in metres, height and number of the sparks off whoever it hits.
const SPARK_LENGTH := 1.6
const SPARK_WIDTH := 1.1
const SPARK_HEIGHT := 1.0
const SPARKS := 4


func _after_blow(_hits: Array[Node3D], bled: Node3D) -> void:
	if bled == null:
		return
	DemonSweep.cut(get_parent(), bled.global_position + Vector3.UP * SPARK_HEIGHT, _blow_area.way, SPARK_LENGTH, SPARK_WIDTH,
			look_of_fx(), CHOP_TIME, SPARKS)


func _show_windup(seconds: float) -> void:
	charge_on("ArmL", seconds, 1.0, IRON_L)
	charge_on("ArmR", seconds, 1.0, IRON_R)
	var scratches := GROUND_SIGN.new()
	get_parent().add_child(scratches)
	scratches.lay(_blow_area, SCRATCHES, look_of_fx(), seconds)
	scratches.hold_while(is_blowing)


func _show_burst() -> void:
	super()
	DemonSweep.cut(get_parent(), _blow_area.origin + Vector3.UP * CHOP_HEIGHT, _blow_area.way, _blow_area.reach,
			_blow_area.width, look_of_fx(), CHOP_TIME)
