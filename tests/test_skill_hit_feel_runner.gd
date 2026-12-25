extends Node
## Runner for the feel and the look of a skill's hits on enemies: the hits name their skill, every active skill is felt,
## a crowd struck at once is one beat, a rain of blows does not hold the game again and again, "Reduce flashing" is kept,
## and HitFxManager draws a skill's hit in the skill's own look. Prints PASS/FAIL then quits.

const GRUNT := "res://entities/enemy/grunt.tscn"
const CONFIG: SkillFeelConfig = preload("res://data/config/skill_feel.tres")

var passes := 0
var fails := 0
var shakes: Array[Dictionary] = []


## A caster that keeps the hits it is told of, as the commander passes them on.
class FakeCaster extends Node3D:
	var landed: Array[DamageInfo] = []

	func on_weapon_hit(_target: Node, info: DamageInfo) -> void:
		landed.append(info)


func _ready() -> void:
	EventBus.screen_shake_requested.connect(func(intensity: float, source: StringName) -> void:
		shakes.append({"intensity": intensity, "source": source}))
	test_every_skill_is_felt()
	await test_hits_name_their_skill()
	test_beats()
	test_heavy_hit()
	test_what_is_not_felt()
	test_reduced_flash()
	await test_looks()
	TimeManager.reset()
	print("SKILL HIT FEEL TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


## The skills whose effect plays their own feel, read from the code that draws them.
func test_every_skill_is_felt() -> void:
	print("\n[GROUP 1] Every active skill is felt")
	for data in SkillRunner.SKILLS:
		assert_true(CONFIG.hits.has(data.id) or _plays_own_feel(data.id), "%s is felt" % data.id)
		assert_true(not (CONFIG.hits.has(data.id) and _plays_own_feel(data.id)), "%s is not felt twice" % data.id)


func _plays_own_feel(id: StringName) -> bool:
	if id in [&"lightning_strike", &"firebomb", &"gravity_well"]:
		return true
	var path := "res://art/vfx/%s_fx.gd" % id
	return ResourceLoader.exists(path) and (load(path) as GDScript).source_code.contains("_feel.play_")


func test_hits_name_their_skill() -> void:
	print("\n[GROUP 2] The hits name their skill")
	var caster := FakeCaster.new()
	add_child(caster)
	var grunt := await _grunt(Vector3(0.0, 0.0, -1.5))
	for id: StringName in [&"whirlwind", &"ground_pound", &"lightning_strike"]:
		var data := _skill(id)
		caster.landed.clear()
		match id:
			&"whirlwind": WhirlwindSkill.cast(caster, data, 1)
			&"ground_pound": GroundPoundSkill.cast(caster, data, 1)
			&"lightning_strike": LightningStrikeSkill.cast(caster, data, 1, 1.0, grunt.global_position)
		assert_true(caster.landed.size() == 1 and caster.landed[0].skill_id == id and caster.landed[0].is_skill, "a hit of %s names it" % id)
	var probe := TimedSkill.new()
	TimedSkill.spawn(probe, caster, _skill(&"nine_tails"), 1, 1.0, Vector3.ZERO)
	caster.landed.clear()
	probe.hit(grunt, 10.0, Vector3.FORWARD)
	assert_true(caster.landed.size() == 1 and caster.landed[0].skill_id == &"nine_tails", "a hit of a timed skill names it")
	for node: Node in [probe, grunt, caster]:
		node.free()


func test_beats() -> void:
	print("\n[GROUP 3] Beats")
	var feel := _feel()
	var body := _body()
	var cue: SkillHitFeel = CONFIG.hits[&"sword_wave"]
	var full := CONFIG.shake_of(RewardConfig.Tier.C) * cue.shake_share
	for i in 5:
		feel._on_hit_landed(body, _info(&"sword_wave"))
	assert_true(shakes.size() == 1 and is_equal_approx(shakes[0].intensity, full), "a crowd struck at once shakes once")
	assert_true(TimeManager.is_hit_stopped(), "and holds the game")
	_let_go()
	feel._clock += feel.one_blow * 1.5
	feel._on_hit_landed(body, _info(&"sword_wave"))
	assert_true(shakes.size() == 2 and is_equal_approx(shakes[1].intensity, full * cue.between_share), "a hit between two beats only trembles")
	assert_true(not TimeManager.is_hit_stopped(), "and does not hold the game")
	feel._clock += cue.beat_gap
	feel._on_hit_landed(body, _info(&"sword_wave"))
	assert_true(shakes.size() == 3 and is_equal_approx(shakes[2].intensity, full) and TimeManager.is_hit_stopped(), "the next beat is whole again")

	# Nine Tails strikes for as long as its tails are out.
	_let_go()
	shakes.clear()
	var stops := 0
	for i in 40:
		feel._clock += 0.05
		feel._on_hit_landed(body, _info(&"nine_tails"))
		if TimeManager.is_hit_stopped():
			stops += 1
			_let_go()
	assert_true(stops == 1, "two seconds of Nine Tails hold the game once (%d)" % stops)
	assert_true(shakes.size() <= 5, "and shake it at most every beat (%d)" % shakes.size())
	feel.free()
	body.free()


func test_heavy_hit() -> void:
	print("\n[GROUP 4] Heavy hits")
	var feel := _feel()
	var body := _body()
	feel._on_hit_landed(body, _info(&"blade_rain"))
	_let_go()
	shakes.clear()
	for i in 3:
		var info := _info(&"blade_rain")
		info.heavy_number = true
		feel._on_hit_landed(body, info)
	assert_true(shakes.size() == 1 and shakes[0].source == &"skill_impact" and is_equal_approx(shakes[0].intensity, CONFIG.shake_of(RewardConfig.Tier.A)),
			"the great sword of Blade Rain is one impact at full strength, right after a small one")
	assert_true(TimeManager.is_hit_stopped(), "and holds the game")
	_let_go()
	feel.free()
	body.free()


func test_what_is_not_felt() -> void:
	print("\n[GROUP 5] What is not felt")
	var feel := _feel()
	var body := _body()
	var tick := _info(&"whirlwind")
	tick.is_dot = true
	var card := _info(&"whirlwind")
	card.is_passive = true
	var swing := DamageInfo.new(5, Enums.DamageType.PHYSICAL)
	for info: DamageInfo in [tick, card, swing, _info(&"ice_lotus"), _info(&"")]:
		feel._on_hit_landed(body, info)
	assert_true(shakes.is_empty() and not TimeManager.is_hit_stopped(), "a tick, a passive card, a plain swing and a skill with its own feel do nothing here")
	feel.free()
	body.free()


func test_reduced_flash() -> void:
	print("\n[GROUP 6] Reduce flashing")
	var feel := _feel()
	var body := _body()
	feel._reduce_flash = true
	feel._on_hit_landed(body, _info(&"whirlwind"))
	assert_true(not TimeManager.is_hit_stopped() and feel._effects.is_empty(), "no hit stop and no flash of light")
	assert_true(shakes.size() == 1 and is_equal_approx(shakes[0].intensity, CONFIG.shake_of(RewardConfig.Tier.C) * CONFIG.reduced_shake_scale), "a smaller shake")
	feel.free()
	body.free()


func test_looks() -> void:
	print("\n[GROUP 7] Looks")
	var manager := HitFxManager.new()
	add_child(manager)
	var caster := FakeCaster.new()
	caster.add_to_group(&"commander")
	add_child(caster)
	var body := _body()
	body.add_to_group(&"enemy")
	var looks := manager._skill_hits
	for data in SkillRunner.SKILLS:
		assert_true(looks.style_of(data.id) != null and (not looks.style_of(data.id).own_color or CONFIG.flash_colors.has(data.id)), "%s has a look and its colour" % data.id)

	manager._on_damaged(10, _info(&"whirlwind", caster), body)
	assert_true(looks.active_sprites() > 0 and _slashes(manager) == looks.style_of(&"whirlwind").cuts, "a blade skill cuts a cross in its own look")
	await _next_frame(manager)
	manager._on_damaged(10, _info(&"nine_tails", caster), body)
	assert_true(looks.active_sprites() > 0 and _slashes(manager).is_empty(), "a fire skill has no slash")
	await _next_frame(manager)
	var tick := _info(&"firebomb", caster)
	tick.is_dot = true
	manager._on_damaged(10, tick, body)
	var embers := looks.style_of(&"firebomb").embers
	assert_true(looks.active_sprites() == embers + 1 and _slashes(manager).is_empty(), "a tick of fire shows embers only")
	await _next_frame(manager)
	var swing := DamageInfo.new(5, Enums.DamageType.PHYSICAL, caster)
	manager._on_damaged(5, swing, body)
	assert_true(looks.active_sprites() == 0 and _slashes(manager) == [manager.slash], "a plain swing keeps its slash")

	await _next_frame(manager)
	var burning: SkillPalette = preload("res://art/materials/palettes/skill_palette_burn.tres")
	var cuts := looks.play(&"whirlwind", 1, Vector3.UP, Vector3.FORWARD, 0.0, false, burning)
	assert_true(cuts.size() == looks.style_of(&"whirlwind").cuts.size() and cuts[0].slash_color == burning.core, "with an element in hand a blade skill cuts in the colours of that sword")
	await _next_frame(manager)
	looks.play(&"arcane_lance", 1, Vector3.UP, Vector3.FORWARD, 0.0)
	var first := looks.active_sprites()
	looks.play(&"arcane_lance", 1, Vector3.UP, Vector3.FORWARD, 0.0)
	assert_true(looks.active_sprites() - first < first / 2, "the same enemy struck again at once gets few bits (%d, then %d)" % [first, looks.active_sprites() - first])
	await _next_frame(manager)
	for i in 60:
		looks.play(&"ice_lotus", 100 + i, Vector3.UP, Vector3.FORWARD, 0.0)
	var crowd := looks.active_sprites()
	for i in 60:
		looks.play(&"ice_lotus", 200 + i, Vector3.UP, Vector3.FORWARD, 0.0)
	assert_true(looks.active_sprites() == crowd and crowd < SkillSprites.POOL, "a crowd struck in one frame stays under the cap (%d sprites)" % crowd)
	for node: Node in [manager, caster, body]:
		node.free()


func _feel() -> SkillFeelFx:
	_let_go()
	shakes.clear()
	var feel := SkillFeelFx.new()
	add_child(feel)
	feel._reduce_flash = false
	return feel


## Ends a hit stop and the wait after it.
func _let_go() -> void:
	TimeManager.reset()
	TimeManager.real_time += TimeManager.HIT_STOP_GAP + 0.05


func _next_frame(manager: HitFxManager) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	manager._skill_hits.clear()
	for fx: SwordHit in manager._pools[HitFxManager.SWORD_HIT]:
		if fx._tween != null:
			fx._tween.kill()


func _slashes(manager: HitFxManager) -> Array[SwordHitStyle]:
	var styles: Array[SwordHitStyle] = []
	for fx: SwordHit in manager._pools[HitFxManager.SWORD_HIT]:
		if fx.is_playing():
			styles.append(fx._play_style)
	return styles


func _info(id: StringName, caster: Node = null) -> DamageInfo:
	return DamageInfo.skill_hit(100.0, 1.0, Enums.DamageType.PHYSICAL, caster, Vector3.FORWARD, false, id)


func _body() -> Node3D:
	var body := Node3D.new()
	add_child(body)
	return body


func _grunt(at: Vector3) -> Enemy:
	var grunt := (load(GRUNT) as PackedScene).instantiate() as Enemy
	add_child(grunt)
	grunt.global_position = at
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	grunt.set_physics_process(false)
	grunt.health.max_hp = 100000
	grunt.health.hp = 100000
	await get_tree().physics_frame
	await get_tree().physics_frame
	return grunt


func _skill(id: StringName) -> SkillData:
	for data in SkillRunner.SKILLS:
		if data.id == id:
			return data
	return null


func assert_true(condition: bool, message: String) -> void:
	if condition:
		passes += 1
		print("  [PASS] ", message)
	else:
		fails += 1
		print("  [FAIL] ", message)
