extends Node3D
## Area skills against bosses far larger than their centre: Whirlwind, Sword Wave and Firebomb must
## hit the Skeletal Centipede and the Bulwark from just outside the body you see, at the front, the
## back and the side, the same way the commander's sword measures to the nearest point of the boss.

const BOSS_SCENES := ["res://entities/enemy/skeletal_centipede.tscn", "res://entities/enemy/bulwark.tscn"]
## How far outside the visible body the caster stands, in metres.
const GAP := 1.0
## Further than a 2.5 m whirl reaches from the body you see.
const FAR_GAP := 3.5

var passes := 0
var fails := 0
var _boss: Node3D


func _ready() -> void:
	for path in BOSS_SCENES:
		_boss = (load(path) as PackedScene).instantiate() as Node3D
		add_child(_boss)
		await get_tree().create_timer(0.3).timeout
		_boss.set_physics_process(false)
		_boss.set_process(false)
		_boss.set(&"spawn_grace", false)
		var tag: String = (path as String).get_file().get_basename()
		for spot in _spots(tag, GAP):
			_test_whirlwind(spot)
			_test_sword_wave(spot)
			await _test_firebomb(spot)
		for spot in _spots(tag, FAR_GAP):
			_test_whirlwind_misses(spot)
		_boss.free()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		printerr("[FAIL] %s" % label)


## Points GAP metres outside the visible body's front, back and side, level with the boss's centre.
func _spots(tag: String, gap: float) -> Array:
	var body := AABB()
	var first := true
	for node in _boss.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var box := mesh.global_transform * mesh.get_aabb()
		body = box if first else body.merge(box)
		first = false
	var centre := _boss.global_position
	return [
		["%s_front" % tag, Vector3(body.position.x - gap, 0.0, centre.z)],
		["%s_back" % tag, Vector3(body.end.x + gap, 0.0, centre.z)],
		["%s_side" % tag, Vector3(centre.x, 0.0, body.end.z + gap)],
	]


func _caster_at(point: Vector3) -> Node3D:
	var caster := Node3D.new()
	add_child(caster)
	caster.global_position = point
	return caster


func _test_whirlwind(spot: Array) -> void:
	var caster := _caster_at(spot[1])
	var hit := WhirlwindSkill.targets_in_radius(caster, 2.5).has(_boss)
	caster.free()
	_check(hit, "whirlwind_reaches_%s: a 2.5 m whirl %.1f m off the body hits" % [spot[0], GAP])


func _test_whirlwind_misses(spot: Array) -> void:
	var caster := _caster_at(spot[1])
	var hit := WhirlwindSkill.targets_in_radius(caster, 2.5).has(_boss)
	caster.free()
	_check(not hit, "whirlwind_misses_far_%s: a 2.5 m whirl %.1f m off the body misses" % [spot[0], FAR_GAP])


func _test_sword_wave(spot: Array) -> void:
	var caster := _caster_at(spot[1])
	var aim := _boss.global_position - caster.global_position
	var hits := SwordWaveSkill.strike(caster, aim, 1.0, 3.0, 4.0, 0.0, Enums.DamageType.PHYSICAL, 1.0)
	caster.free()
	_check(hits == 1, "sword_wave_reaches_%s: a 4 m wave aimed at the boss hits (%d)" % [spot[0], hits])


func _test_firebomb(spot: Array) -> void:
	var zone := FirebombZone.new()
	add_child(zone)
	zone.global_position = spot[1]
	zone.radius = 2.5
	# Large enough that one tick still lands whole on the Bulwark, which resists the zone's Magic.
	zone.damage_per_tick = 50.0
	# Enough ticks that the zone does not run out and free itself during the check.
	zone.tick_count = 99
	var before := _boss_hp()
	zone._burn()
	await get_tree().process_frame
	var hurt: bool = _boss_hp() < before
	if is_instance_valid(zone):
		zone.free()
	_check(hurt, "firebomb_reaches_%s: a 2.5 m fire zone %.1f m off the body burns it" % [spot[0], GAP])


## Health plus armour, so a hit counts in either phase.
func _boss_hp() -> float:
	var health := _boss.get(&"health") as Node
	var hp := float(health.get(&"hp")) if health != null else 0.0
	return hp + float(_boss.get(&"current_armor_hp"))
