extends Node3D
## Area skills against a boss far larger than its centre: Whirlwind, Sword Wave and Firebomb must
## hit the Skeletal Centipede from just outside its hurt box at the head, the tail and the side,
## the same way the commander's sword measures to the nearest point of that box.

const CentipedeScene := preload("res://entities/enemy/skeletal_centipede.tscn")
## How far outside the hurt box the caster stands, in metres.
const GAP := 1.0

var passes := 0
var fails := 0
var _boss: Node3D


func _ready() -> void:
	_boss = CentipedeScene.instantiate() as Node3D
	add_child(_boss)
	await get_tree().create_timer(0.3).timeout
	_boss.set_physics_process(false)
	_boss.set_process(false)
	_boss.set(&"spawn_grace", false)
	for spot in _spots():
		_test_whirlwind(spot)
		_test_sword_wave(spot)
		await _test_firebomb(spot)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


## Points GAP metres outside the middle of the hurt box's front, back and side faces, on the ground.
func _spots() -> Array:
	var shape := _boss.get_node("HurtBox").get_child(0) as CollisionShape3D
	var half := (shape.shape as BoxShape3D).size * 0.5
	var spots := []
	for entry in [["side", Vector3(half.x + GAP, 0, 0)], ["head", Vector3(0, 0, -half.z - GAP)], ["tail", Vector3(0, 0, half.z + GAP)]]:
		var point: Vector3 = shape.global_transform * entry[1]
		point.y = 0.0
		spots.append([entry[0], point])
	return spots


func _caster_at(point: Vector3) -> Node3D:
	var caster := Node3D.new()
	add_child(caster)
	caster.global_position = point
	return caster


func _test_whirlwind(spot: Array) -> void:
	var caster := _caster_at(spot[1])
	var hit := WhirlwindSkill.targets_in_radius(caster, 2.5).has(_boss)
	caster.free()
	_check(hit, "whirlwind_reaches_%s: a 2.5 m whirl %.1f m off the hurt box hits" % [spot[0], GAP])


func _test_sword_wave(spot: Array) -> void:
	var caster := _caster_at(spot[1])
	var aim := _boss.global_position - caster.global_position
	var hits := SwordWaveSkill.strike(caster, aim, 1.0, 3.0, 4.0, 0.0, Enums.DamageType.SLASH, 1.0)
	caster.free()
	_check(hits == 1, "sword_wave_reaches_%s: a 4 m wave aimed at the boss hits (%d)" % [spot[0], hits])


func _test_firebomb(spot: Array) -> void:
	var zone := FirebombZone.new()
	add_child(zone)
	zone.global_position = spot[1]
	zone.radius = 2.5
	zone.damage_per_tick = 1.0
	# Enough ticks that the zone does not run out and free itself during the check.
	zone.tick_count = 99
	var before := _boss_hp()
	zone._burn()
	await get_tree().process_frame
	var hurt: bool = _boss_hp() < before
	if is_instance_valid(zone):
		zone.free()
	_check(hurt, "firebomb_reaches_%s: a 2.5 m fire zone %.1f m off the hurt box burns it" % [spot[0], GAP])


## Health plus armour, so a hit counts in either phase.
func _boss_hp() -> float:
	var health := _boss.get(&"health") as Node
	var hp := float(health.get(&"hp")) if health != null else 0.0
	return hp + float(_boss.get(&"current_armor_hp"))
