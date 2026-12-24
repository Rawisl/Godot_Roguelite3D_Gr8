class_name CoopHeroProxy
extends CharacterBody3D
## Stands for one player on the server: what units see, chase and swing at. It follows what the
## player's client reports. It never decides a hit: a swing is passed on for the client to judge.

signal swing_landed(unit: Enemy, reach: float, arc_deg: float)

const HURT_LAYER := HitboxQuery.COMMANDER_HURT_LAYER
const BODY_LAYER := 2
const CARRY_MAX := 0.1

var slot := 0
var player_name := ""
var health := HealthComponent.new()
var clip := 0
var phase := 0.0
var yaw := 0.0
var flags := CoopProtocol.HERO_AWAY
## Seconds since the last report.
var silent := 0.0
var is_dead: bool:
	get: return flags & CoopProtocol.HERO_DEAD != 0
var is_dodging: bool:
	get: return flags & CoopProtocol.HERO_DODGING != 0
var is_stunned := false


func _init() -> void:
	collision_layer = BODY_LAYER
	collision_mask = 0
	health.name = "Health"
	add_child(health)
	add_child(_capsule())
	var hurt := Area3D.new()
	hurt.name = "HurtBox"
	hurt.collision_layer = HURT_LAYER
	hurt.collision_mask = 0
	hurt.monitoring = false
	hurt.add_child(_capsule())
	add_child(hurt)


func _ready() -> void:
	add_to_group(&"commander")


static func _capsule() -> CollisionShape3D:
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.9
	return shape


func report(pose: Dictionary) -> void:
	silent = 0.0
	global_position = pose["pos"]
	velocity = pose["velocity"]
	yaw = pose["yaw"]
	clip = pose["clip"]
	phase = pose["phase"]
	flags = pose["flags"]
	health.max_hp = pose["max_hp"]
	health.hp = pose["hp"]


## The place is carried on by the time since the report: reports and snapshots do not beat together,
## and without it the other player sees this one speed up and slow down.
func pose() -> Dictionary:
	return {"slot": slot, "pos": global_position + velocity * minf(silent, CARRY_MAX), "velocity": velocity, "yaw": yaw, "clip": clip, "phase": phase,
		"hp": health.hp, "max_hp": health.max_hp, "flags": flags | (CoopProtocol.HERO_AWAY if is_away() else 0)}


func is_away() -> bool:
	return flags & CoopProtocol.HERO_AWAY != 0 or silent > CoopServer.SILENT_AFTER


#region What units ask a commander
func judge_swing(unit: Enemy, reach: float, arc_deg: float) -> void:
	swing_landed.emit(unit, reach, arc_deg)


## Shots are flown again on the client, which takes the damage there.
func take_damage(_info: Variant) -> void:
	pass


## Units leave alone a commander that is in the quarter.
func is_in_town() -> bool:
	return is_away()


func is_in_hazard_room() -> bool:
	return false


func is_untouchable() -> bool:
	return is_away() or flags & CoopProtocol.HERO_UNTOUCHABLE != 0


func is_aura_source() -> bool:
	return not is_dead and not is_away()
#endregion
