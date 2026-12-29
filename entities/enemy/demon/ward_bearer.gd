class_name WardBearer
extends DemonEnemy
## Keeps every effect off the demons within DemonData.aura_radius, itself included: no slow, burn, stun,
## freeze, pull, push or taunt. They take damage as usual, and all of it works again once it is dead.
## Its blow is both fists brought down, which throws the commander back out of the ward.

const RENEW_INTERVAL := 0.25
## A little longer than the interval, so the ward never blinks between two renewals.
const HOLD := 0.4

const Mark := preload("res://entities/enemy/demon/demon_mark.gd")
const FIST := preload("res://art/materials/demon_ward_fist.tres")
const WALL := preload("res://art/materials/demon_ward_wall.tres")
const GROUND := 0.08
const FIST_L := Vector3(-0.16, -0.95, 0.35)
const FIST_R := Vector3(0.16, -0.95, 0.35)
## Where the fists meet the ground, to the side and ahead of it.
const LANDING := Vector2(0.55, 0.9)
const FIST_REACH := 0.75
const FIST_TIME := 0.25
const WALL_HEIGHT := 0.8
const WALL_TIME := 0.35

var _clock := 0.0
## False while its crest stands planted and has the ward.
var _wards := true

@onready var _ward_ring := %AuraRing as Mark


func _physics_process(delta: float) -> void:
	super(delta)
	if is_dead or spawn_grace or ward_off_left > 0.0:
		return
	_clock += delta * TimeManager.arena_scale_for(self)
	if not _wards or _clock < RENEW_INTERVAL:
		return
	_clock = 0.0
	ward_around()


func show_ward(on: bool) -> void:
	_wards = on
	_ward_ring.visible = on


func ward_around() -> void:
	for node in get_tree().get_nodes_in_group(side_group()):
		var unit := node as Enemy
		if unit != null and _flat_distance_to(unit) <= demon().aura_radius:
			unit.hold_effect_ward(HOLD)


#region The look of its blow
## Light gathers on both fists, and the ward brightens once.
func _show_windup(seconds: float) -> void:
	charge_on("ArmL", seconds, 0.95, FIST_L)
	charge_on("ArmR", seconds, 0.95, FIST_R)
	_ward_ring.flare(seconds)


## A flash under each fist, then a low wall of light that runs out to the edge of the blow.
func _after_blow(_hits: Array[Node3D], _bled: Node3D) -> void:
	var ahead := _facing()
	var aside := ahead.cross(Vector3.UP)
	var size := model_size()
	for side: float in [-1.0, 1.0]:
		var at := global_position + (ahead * LANDING.y + aside * LANDING.x * side) * size + Vector3.UP * GROUND
		Mark.lay(get_parent(), at, FIST_REACH * size, FIST, look_of_fx(), FIST_TIME)
	Mark.wall(get_parent(), global_position, demon().blow_size, WALL_HEIGHT, WALL, look_of_fx(), WALL_TIME)
#endregion
