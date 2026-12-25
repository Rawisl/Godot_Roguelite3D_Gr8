extends Node
## Run headless: godot --headless res://tests/test_sword_skills_runner.tscn
## The slashing skills with a sword that has an element: Whirlwind, Triple Dash, Sword Wave, Sky Blade, Blade Rain and
## Phantom Echo are cuts of that sword (SkillRing, SkillWave), in its colours, with its swing sounds and with its bits
## where they hit. With the plain sword, or with a skill that does not cut, nothing of a sword shows.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const SKILL_SFX := preload("res://audio/skill_sfx.gd")
const PALETTES := preload("res://art/vfx/sword_palettes.gd").DEFAULTS
const ELEMENTS: Array[StringName] = [&"burn", &"frost", &"chain_lightning", &"rampage", &"swift"]
const CUTS: Array[StringName] = [&"whirlwind", &"sword_wave", &"sky_blade"]
## Milliseconds the test waits for something to end before it calls that a failure.
const LONGEST := 5000

var _passed := 0
var _failed := 0
var _fx: SkillFxManager
var _hits: HitFxManager
var _commander: CharacterBody3D


func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 12, 10), Vector3.ZERO)
	_fx = SkillFxManager.new()
	add_child(_fx)
	_hits = HitFxManager.new()
	add_child(_hits)
	for sword in ELEMENTS:
		print("\n[%s]" % sword)
		await _hold(sword)
		await test_ring(sword)
		await test_waves(sword)
		await test_triple_dash(sword)
		await test_blade_rain(sword)
		await test_phantom(sword)
		await test_hits(sword)
		test_sounds(sword)
		await _put_away()
	print("\n[plain sword]")
	await test_plain_sword()
	print("\n[reduced flashing]")
	await test_reduced_flashing()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _hold(sword: StringName) -> void:
	_commander = COMMANDER.instantiate()
	add_child(_commander)
	_commander.set_physics_process(false)
	await get_tree().process_frame
	_commander._apply_weapon(sword)
	await get_tree().process_frame


func _put_away() -> void:
	_fx.clear()
	_commander.free()
	await get_tree().process_frame


func _until(done: Callable) -> bool:
	var until := Time.get_ticks_msec() + LONGEST
	while not done.call() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return done.call()


func _rings() -> Array[Node]:
	return _fx.find_children("*", "SkillRing", true, false)


func _waves() -> Array[Node]:
	return _fx.find_children("*", "SkillWave", true, false)


func _shader_of(mesh: MeshInstance3D) -> Shader:
	return (mesh.material_override as ShaderMaterial).shader


## The shader of the sword's own cuts.
func _own_cut() -> Shader:
	return (_commander.sword_effects() as SwordFx).cut_material().shader


## Whirlwind is one cut of the sword that goes right round, and goes away with its bits.
func test_ring(sword: StringName) -> void:
	EventBus.skill_cast.emit(&"whirlwind", 0, 1, Vector3.ZERO, 3.0)
	var turned := await _until(func() -> bool: return not _rings().is_empty())
	assert_true(turned, "%s: Whirlwind turns a cut of the sword" % sword)
	if not turned:
		return
	var ring := _rings()[0] as SkillRing
	var band := ring.cut().get_node(^"Band") as MeshInstance3D
	assert_true(_shader_of(band) == _own_cut(), "%s: the ring is drawn as the cuts of the sword are" % sword)
	assert_true(_fx.get_whirlwind_sweeps().is_empty(), "%s: the silver sweeps stay away" % sword)
	assert_true(is_equal_approx(ring.cut().floor_below, _fx.whirlwind_height), "%s: the ring knows how far below it the ground is" % sword)
	var all_round := await _until(func() -> bool: return not is_instance_valid(ring) or not ring.cut().is_cutting())
	assert_true(all_round and is_instance_valid(ring) and float(ShaderParams.get_param(band, &"cut_end")) > 0.99, "%s: it goes all the way round" % sword)
	assert_true(await _until(func() -> bool: return _fx.get_active_count(&"whirlwind") == 0), "%s: and then goes away" % sword)
	_fx.clear()
	await get_tree().process_frame


func test_waves(sword: StringName) -> void:
	_fx.play_sword_wave(Vector3.ZERO, Vector3.LEFT, 3.0, 8.0, 18.0)
	await get_tree().process_frame
	var wave := _fx.get_effect_mesh(&"sword_wave") as SkillWave
	assert_true(wave != null and _shader_of(wave) == _own_cut(), "%s: Sword Wave is a flying cut of the sword" % sword)
	assert_true(_fx.get_effect_particles(&"sword_wave") == null, "%s: with the bits of the sword in place of the sparks" % sword)
	var from := wave.global_position.x
	await _until(func() -> bool: return not is_instance_valid(wave) or wave.global_position.x < from - 2.0)
	assert_true(is_instance_valid(wave) and wave.global_position.x < from - 2.0 and absf(wave.global_position.z) < 0.05, "%s: it flies the way it was sent" % sword)
	_fx.clear()
	await get_tree().process_frame
	EventBus.skill_cast.emit(&"sky_blade", 0, 1, Vector3.ZERO, 3.0)
	assert_true(await _until(func() -> bool: return not _waves().is_empty()), "%s: Sky Blade falls as cuts of the sword" % sword)
	_fx.clear()
	await get_tree().process_frame


func test_triple_dash(sword: StringName) -> void:
	EventBus.skill_cast.emit(&"triple_dash", 0, 1, Vector3.ZERO, 3.0)
	assert_true(await _until(func() -> bool: return not _rings().is_empty()), "%s: the sweeps of Triple Dash are cuts of the sword" % sword)
	_fx.clear()
	await get_tree().process_frame


## The ghosts take the width of the blade in hand and the deeper of its colours.
func test_blade_rain(sword: StringName) -> void:
	EventBus.skill_cast.emit(&"blade_rain", 0, 1, Vector3.ZERO, 6.0)
	var ghosts := func() -> Array[Node]: return _fx.find_children("GhostSword*", "MeshInstance3D", true, false)
	await _until(func() -> bool: return not ghosts.call().is_empty())
	var palette := PALETTES[sword] as SkillPalette
	var ghost: MeshInstance3D = null if ghosts.call().is_empty() else ghosts.call()[0]
	assert_true(ghost != null and (ShaderParams.get_param(ghost, &"edge_color") as Color).is_equal_approx(palette.band),
			"%s: the swords of Blade Rain have its colours" % sword)
	assert_true(ghost != null and is_equal_approx(float(ShaderParams.get_param(ghost, &"blade_half")), (_commander.sword_effects() as SwordFx).ghost_blade_half),
			"%s: and the width of its blade" % sword)
	_fx.clear()
	await get_tree().process_frame


func test_phantom(sword: StringName) -> void:
	var phantom := _fx.find_children("*", "PhantomEchoFx", true, false)[0] as PhantomEchoFx
	phantom.play(_commander, 3.0)
	var palette := PALETTES[sword] as SkillPalette
	var ring := phantom._auras[-1].mesh as MeshInstance3D
	assert_true((ShaderParams.get_param(ring, &"glow_color") as Color).is_equal_approx(palette.band)
			and (phantom._ghost_look.get_shader_parameter(&"glow_color") as Color).is_equal_approx(palette.band),
			"%s: Phantom Echo and its ring have its colours" % sword)
	phantom.clear()
	await get_tree().process_frame


## A slashing skill that hits throws the bits of the sword; one that does not cut leaves the sword alone.
func test_hits(sword: StringName) -> void:
	var enemy := GRUNT.instantiate() as Enemy
	add_child(enemy)
	enemy.global_position = Vector3(0, 0, -2)
	enemy.set_physics_process(false)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.health.max_hp = 100000
	enemy.health.hp = 100000
	await get_tree().process_frame
	var fx := _commander.sword_effects() as SwordFx
	if fx._sprays.is_empty():
		# The fire sword throws nothing where it hits, with a swing or with a skill.
		enemy.take_damage(DamageInfo.skill_hit(100.0, 1.0, Enums.DamageType.PHYSICAL, _commander, Vector3.FORWARD))
		_leaves_no_element(sword, enemy)
		return
	var first := fx._sprays[0] as SwordSpray
	enemy.take_damage(DamageInfo.skill_hit(100.0, 1.0, Enums.DamageType.MAGIC, _commander, Vector3.FORWARD))
	assert_true(fx._sprays[0] == first, "%s: a spell that hits throws no bits of the sword" % sword)
	enemy.take_damage(DamageInfo.skill_hit(100.0, 1.0, Enums.DamageType.PHYSICAL, _commander, Vector3.FORWARD))
	assert_true(fx._sprays[-1] == first, "%s: a slashing skill that hits does" % sword)
	_leaves_no_element(sword, enemy)


## Only the look and the sound are the sword's.
func _leaves_no_element(sword: StringName, enemy: Enemy) -> void:
	assert_true(enemy._slows.is_empty() and enemy.frozen_timer <= 0.0 and enemy.burn_timer <= 0.0, "%s: but the enemy is not slowed, frozen or set on fire" % sword)
	enemy.free()


func test_sounds(sword: StringName) -> void:
	var sfx := SKILL_SFX.new()
	add_child(sfx)
	var fx := _commander.sword_effects() as SwordFx
	for skill in CUTS:
		for player: AudioStreamPlayer in sfx._players:
			player.stop()
			player.stream = null
		var list: Variant = sfx.cues[skill]
		if list is StringName:
			list = sfx.call(list, false)
		var cue: Dictionary = (list as Array).filter(func(one: Dictionary) -> bool: return one.get("blade", false))[0]
		sfx._play_cue(cue, skill, 0.0)
		var swings := sfx._players.filter(func(player: AudioStreamPlayer) -> bool: return player.stream != null and player.stream in _swing_streams(fx))
		assert_true(swings.size() == 1, "%s: %s sounds like a swing of the sword" % [sword, skill])
	sfx.free()


## Every sound the sword may pick for a swing.
func _swing_streams(fx: SwordFx) -> Array:
	var streams := []
	for i in 40:
		var one := fx.swing_sound()
		if not one in streams:
			streams.append(one)
	return streams


func test_plain_sword() -> void:
	await _hold(&"sword_base")
	assert_true(_commander.sword_effects() == null and _fx.held_sword() == null and _fx.sword_palette() == null, "It lends the skills nothing")
	assert_true(_fx.slash_palette() == _fx.palette, "The skills keep their silver")
	EventBus.skill_cast.emit(&"whirlwind", 0, 1, Vector3.ZERO, 3.0)
	EventBus.skill_cast.emit(&"triple_dash", 0, 1, Vector3.ZERO, 3.0)
	_fx.play_sword_wave(Vector3.ZERO, Vector3.LEFT, 3.0, 8.0, 18.0)
	for i in 12:
		await get_tree().process_frame
	assert_true(_rings().is_empty() and _waves().is_empty() and _fx.get_effect_mesh(&"whirlwind") != null and _fx.get_effect_mesh(&"sword_wave") != null, "Whirlwind, Triple Dash and Sword Wave look as before")
	var phantom := _fx.find_children("*", "PhantomEchoFx", true, false)[0] as PhantomEchoFx
	phantom.play(_commander, 1.0)
	assert_true(phantom._glow.is_equal_approx(phantom.ghost_material.get_shader_parameter(&"glow_color")), "Phantom Echo has its own blue again")
	phantom.clear()
	await _put_away()


## The cuts of a sword do not show then, so neither do those of the skills; their colours stay.
func test_reduced_flashing() -> void:
	await _hold(&"burn")
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	await get_tree().process_frame
	EventBus.skill_cast.emit(&"whirlwind", 0, 1, Vector3.ZERO, 3.0)
	for i in 6:
		await get_tree().process_frame
	assert_true(_rings().is_empty() and _fx.get_effect_mesh(&"whirlwind") != null, "Whirlwind shows its calm sweeps")
	assert_true(_fx.slash_palette() == (PALETTES[&"burn"] as SkillPalette), "In the colours of the sword")
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	await _put_away()
