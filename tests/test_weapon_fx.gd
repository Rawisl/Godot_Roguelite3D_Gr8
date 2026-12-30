extends Node3D
## Weapon effects: icy mist and a blue tint on slowed units, flames on burning units, a bolt per Chain Lightning jump,
## the blade each weapon model's effects hang on, and the Reduce flashing setting. Headless: checks and quits.

const WEAPONS := ["frost", "chain_lightning", "burn", "rampage", "swift"]

var _pass := 0
var _fail := 0


class FakeCommander extends Node3D:
	var health: HealthComponent


func _ready() -> void:
	var limit_before := ParticleBudget.limit
	var flash_before: Variant = GameState.get_setting(&"reduce_flash", false)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	var fx := WeaponFxManager.new()
	add_child(fx)
	var hit_fx := HitFxManager.new()
	add_child(hit_fx)

	var a := _grunt(Vector3(0, 0, 0))
	var b := _grunt(Vector3(1.5, 0, 0))
	var c := _grunt(Vector3(3.0, 0, 0))
	await get_tree().process_frame

	# Frost: icy mist and a blue tint while slowed, both gone after.
	# An effect mesh on the unit (like the centipede's blade glow) must keep its own look.
	var effect := Node3D.new()
	effect.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var effect_mesh := MeshInstance3D.new()
	effect_mesh.mesh = QuadMesh.new()
	effect.add_child(effect_mesh)
	a.add_child(effect)
	a.apply_slow(0.2, 0.3, -1, &"vortex")
	await _frames(2)
	_check("the slow of a skill shows no ice", not fx.has_frost(a) and not fx.has_tint(a))
	a.apply_slow(0.2, 0.3, -1, &"frost_sword")
	await _frames(3)
	_check("a slowed unit gives off icy mist", fx.has_frost(a))
	_check("a slowed unit is tinted blue", fx.has_tint(a))
	_check("the tint leaves effect meshes on the unit alone", effect_mesh.material_overlay == null)
	_check("a unit that is not slowed has no mist and no tint", not fx.has_frost(b) and not fx.has_tint(b))
	_check("the mist counts toward the particle budget", fx.active_particles() == fx.frost_amount)
	a._slows.clear()
	await _frames(2)
	_check("the mist and the tint stop when the slow ends", not fx.has_frost(a) and not fx.has_tint(a))

	# A laser's burning hole: red, without mist, also over a frost slow; blue again when only frost is left.
	a.apply_slow(0.2, 5.0, -1, &"frost_sword")
	await _frames(2)
	a.apply_slow(0.4, 5.0, -1, TowerCards.SLOW_SOURCE_LASER_HOLE)
	await _frames(2)
	var body: MeshInstance3D = fx._tinted[a][0]
	_check("a unit slowed by a burning hole is tinted red, without mist", body.material_overlay == fx._heat_material and not fx.has_frost(a))
	a._slows.erase(TowerCards.SLOW_SOURCE_LASER_HOLE)
	await _frames(2)
	_check("with only the frost left it is blue again", body.material_overlay == fx._tint_material and fx.has_frost(a))
	a._slows.clear()
	await _frames(2)
	_check("both slows gone: no tint", body.material_overlay == null)

	# Burn: flames while burning, counted in the budget.
	b.apply_burn(50.0, 5.0, Enums.DamageType.PHYSICAL)
	await _frames(2)
	_check("a burning unit shows flames", fx.has_fire(b))
	_check("the flames count toward the particle budget", fx.active_particles() == fx.fire_amount and fx.is_in_group(ParticleBudget.GROUP))
	var fire := fx.get_node(^"BurnSound") as AudioStreamPlayer
	_check("and is heard burning, over and over", fire.playing and (fire.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD)
	fx._update_burn_sound(1, 1.0)
	var alone := fire.volume_db
	fx._update_burn_sound(40, 1.0)
	_check("a crowd burns louder, but only so much", is_equal_approx(alone, fx.burn_volume_db) and is_equal_approx(fire.volume_db, fx.burn_volume_db + fx.burn_db_at_most))
	b.burn_timer = 0.0
	await _frames(2)
	_check("the flames stop when the burn ends", not fx.has_fire(b))
	fx._update_burn_sound(0, fx.burn_sound_out)
	_check("and the sound dies down with them", not fire.playing)
	b.apply_laser_fire(10.0, 5.0, 1)
	await _frames(2)
	_check("the fire of a laser cannon shows its flames without the sound", b.burn_timer > 0.0 and fx.has_fire(b) and not fire.playing)
	b._laser_fires.clear()
	b.burn_timer = 0.0
	await _frames(2)
	ParticleBudget.limit = 0
	c.apply_burn(50.0, 5.0, Enums.DamageType.PHYSICAL)
	await _frames(2)
	_check("full budget: a new burn gets no flames", not fx.has_fire(c))
	ParticleBudget.limit = limit_before
	c.burn_timer = 0.0

	# Chain Lightning: one bolt per jump, all in one frame.
	var commander := FakeCommander.new()
	commander.add_to_group(&"commander")
	commander.position = Vector3(-2, 0, 0)
	add_child(commander)
	await get_tree().physics_frame
	for target in [a, b, c]:
		var bolt := DamageInfo.outgoing(2.0, 1.0, Enums.DamageType.PHYSICAL, commander)
		bolt.is_weapon_effect = true
		bolt.is_chain = true
		target.take_damage(bolt)
	_check("the chain bursts at the first unit first, with a bigger star", fx.bolt_count() == 0 and fx.star_count() == 1 and fx.pending_jump_count() == 2 and fx._chains.stars[0].size > fx.star_size)
	await get_tree().process_frame
	_check("the next jump waits for its step", fx.bolt_count() == 0)
	await _until(func() -> bool: return fx.pending_jump_count() == 0)
	_check("then the chain spreads to the other units: two bolts", fx.bolt_count() == 2 and fx.pending_jump_count() == 0)
	_check("every unit the chain hits shows a star of lightning", fx.star_count() == 3)
	_check("chain bolts play no sword slash", hit_fx._pools[HitFxManager.SWORD_HIT].all(func(n: Node) -> bool: return not n.is_playing()))
	var first: ChainLightningLook.Bolt = fx._chains.bolts[0]
	var second: ChainLightningLook.Bolt = fx._chains.bolts[1]
	_check("the first bolt runs from the first unit hit, not the commander, to the second", _joins(first, a, b, fx.bolt_height) and not fx._chains.calm)
	_check("the next bolt starts at the previous target", _joins(second, b, c, fx.bolt_height))
	await _seconds(maxf(fx.bolt_time, fx.star_time) + 0.1)
	_check("the bolts and stars fade out", fx.bolt_count() == 0 and fx.star_count() == 0)
	# Two chains in one frame, as a shock wave opens them.
	await get_tree().physics_frame
	for target in [a, b, c, b]:
		var bolt := DamageInfo.outgoing(2.0, 1.0, Enums.DamageType.PHYSICAL, commander)
		bolt.is_weapon_effect = true
		bolt.is_chain = true
		bolt.opens_chain = target == a or target == c
		target.take_damage(bolt)
	_check("two chains in one frame burst each at its own first unit", fx.star_count() == 2 and fx.pending_jump_count() == 2)
	await _until(func() -> bool: return fx.pending_jump_count() == 0)
	_check("and no bolt joins them", fx.bolt_count() == 2 and _joins(fx._chains.bolts[0], a, b, fx.bolt_height) and _joins(fx._chains.bolts[1], c, b, fx.bolt_height))
	_check("however many there are, bolts are one mesh and stars another", fx._chains.find_children("*", "GeometryInstance3D", true, false).size() == 2 \
			and fx._chains._bolt_many.multimesh.visible_instance_count == 2)
	await _seconds(maxf(fx.bolt_time, fx.star_time) + 0.1)
	_check("between two chains nothing is drawn", not fx._chains._bolt_many.visible and not fx._chains._star_many.visible)
	var tick := DamageInfo.outgoing(2.0, 1.0, Enums.DamageType.PHYSICAL, commander, 0.0, Vector3.ZERO, true)
	tick.is_weapon_effect = true
	a.take_damage(tick)
	_check("a burn tick draws no bolt and no star", fx.bolt_count() == 0 and fx.star_count() == 0)
	var bitten := DamageInfo.outgoing(2.0, 1.0, Enums.DamageType.PHYSICAL, commander)
	bitten.is_weapon_effect = true
	bitten.is_area = true
	a.take_damage(bitten)
	_check("nor does the lightning sword's dragon", fx.bolt_count() == 0 and fx.star_count() == 0)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	var dim := DamageInfo.outgoing(2.0, 1.0, Enums.DamageType.PHYSICAL, commander)
	dim.is_weapon_effect = true
	dim.is_chain = true
	var dim_next := DamageInfo.outgoing(2.0, 1.0, Enums.DamageType.PHYSICAL, commander)
	dim_next.is_weapon_effect = true
	dim_next.is_chain = true
	await get_tree().physics_frame
	a.take_damage(dim)
	b.take_damage(dim_next)
	await _until(func() -> bool: return fx.pending_jump_count() == 0)
	_check("Reduce flashing: the bolt is one steady line, without stars", fx.bolt_count() == 1 and fx._chains.calm and fx.star_count() == 0)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)

	# Every weapon model has a mesh and says where its blade is, for the sword's own effects (SwordFx).
	var all_ok := true
	for id in WEAPONS:
		var data := load("res://data/weapons/%s.tres" % id) as WeaponData
		var model := data.model.instantiate() as Node3D
		add_child(model)
		var blade := model.get_node_or_null(^"SwordBlade") as SwordBlade
		var ok := blade != null and blade.tip().distance_to(blade.middle()) > 0.1 \
				and not model.find_children("*", "MeshInstance3D", true, false).is_empty()
		if not ok:
			print("  no blade on ", id)
		all_ok = all_ok and ok
		model.free()
	_check("every weapon model has a mesh and a blade", all_ok)

	# The Centipede's roll danger box is an effect: the hit flash leaves it alone. A boss takes no Frost at all.
	var centipede := preload("res://entities/enemy/skeletal_centipede.tscn").instantiate() as Enemy
	add_child(centipede)
	centipede.set_physics_process(false)
	centipede.spawn_grace = false
	await _frames(2)
	var zone: MeshInstance3D = centipede.call(&"_make_roll_zone")
	centipede.set(&"_roll_zone", zone)
	_check("the roll danger box is not a body mesh of the Centipede", not HitReactionManager.body_meshes(centipede).has(zone))
	centipede.apply_slow(0.2, 0.3, -1, &"frost_sword")
	await _frames(3)
	_check("no icy mist rises off a boss", not fx.has_frost(centipede))
	_check("and no ice lies over its body", HitReactionManager.body_meshes(centipede).all(
			func(mesh: GeometryInstance3D) -> bool: return mesh.material_overlay != fx._tint_material))
	centipede.free()

	EventBus.settings_changed.emit(&"settings", &"reduce_flash", flash_before == true)
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _grunt(pos: Vector3) -> Enemy:
	var enemy := preload("res://entities/enemy/grunt.tscn").instantiate() as Enemy
	enemy.position = pos
	add_child(enemy)
	enemy.set_physics_process(false)
	enemy.spawn_grace = false
	enemy.health.max_hp = 500
	enemy.health.hp = 500
	return enemy


## True if the bolt runs from one unit's body to another's.
func _joins(bolt: ChainLightningLook.Bolt, from: Node3D, to: Node3D, height: float) -> bool:
	return bolt.from.distance_to(from.global_position + Vector3.UP * height) < 0.01 and bolt.to.distance_to(to.global_position + Vector3.UP * height) < 0.01


## Waits for something to come true, two seconds at most.
func _until(test: Callable) -> void:
	for i in 120:
		if test.call():
			return
		await get_tree().process_frame


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _seconds(time: float) -> void:
	await get_tree().create_timer(time).timeout
	await get_tree().process_frame


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("OK   ", label)
	else:
		_fail += 1
		print("FAIL ", label)
