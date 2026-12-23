extends Node3D

## Bulwark's three styles: which one a wave gets, the shield's block and bash, the axe charge and
## what the armour break does to both. The boss's clocks are stepped by hand.

const BULWARK_SCENE: PackedScene = preload("res://entities/enemy/bulwark.tscn")
const PREVIEW_SCENE: PackedScene = preload("res://tools/bulwark_preview/preview.tscn")
const STEP: float = 1.0 / 60.0

var passes: int = 0
var fails: int = 0


class MockCommander extends Node3D:
	var is_dodging: bool = false
	var damage_taken: int = 0
	var hits: int = 0

	func _init() -> void:
		add_to_group(&"commander")
		var hurt := Area3D.new()
		hurt.name = &"HurtBox"
		hurt.collision_layer = HitboxQuery.COMMANDER_HURT_LAYER
		hurt.collision_mask = 0
		hurt.monitoring = false
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.4
		capsule.height = 1.8
		var col := CollisionShape3D.new()
		col.shape = capsule
		col.position = Vector3(0.0, 0.9, 0.0)
		hurt.add_child(col)
		add_child(hurt)

	func take_damage(info: DamageInfo) -> void:
		damage_taken += info.amount
		hits += 1


func _ready() -> void:
	await get_tree().physics_frame
	test_style_by_wave()
	test_looks()
	await test_shield_block()
	await test_shield_bash()
	await test_charge()
	await test_shield_rush()
	await test_strips_cover_hits()
	await test_absorb()
	await test_spin()
	await test_axe_throw()
	await test_axe_freed_mid_throw()
	await test_armor_break()
	await test_preview()
	test_gear_is_exported()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


## An export that leaves out a preloaded model cannot load the Bulwark at all.
func test_gear_is_exported() -> void:
	var presets := ConfigFile.new()
	assert_true(presets.load("res://export_presets.cfg") == OK, "The export presets load")
	var gear := FileAccess.get_file_as_string("res://entities/enemy/bulwark_gear.gd")
	var preload_path := RegEx.create_from_string('preload\\("res://([^"]+)"\\)')
	var missing: Array[String] = []
	for section in presets.get_sections():
		for pattern in String(presets.get_value(section, "exclude_filter", "")).split(",", false):
			for found in preload_path.search_all(gear):
				if found.get_string(1).match(pattern.strip_edges()):
					missing.append("%s: %s" % [presets.get_value(section, "name", section), found.get_string(1)])
	assert_true(missing.is_empty(), "Every export preset keeps what the gear preloads %s" % [missing])


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		push_error("  [FAIL] %s" % test_name)


func _make(style: int, wave: int = 0) -> Bulwark:
	var boss := BULWARK_SCENE.instantiate() as Bulwark
	boss.forced_style = style
	boss.spawn_wave = wave
	add_child(boss)
	boss.set_physics_process(false)
	boss.set_process(false)
	boss.global_position = Vector3.ZERO
	boss.rotation.y = 0.0
	boss.spawn_grace = false
	boss.is_in_spawn_zone = false
	return boss


func _commander(pos: Vector3) -> MockCommander:
	var cmd := MockCommander.new()
	cmd.position = pos
	add_child(cmd)
	return cmd


## Hit queries see a body only once the physics space has it.
func _settle() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame


func _run(boss: Bulwark, seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		boss._process(STEP)
		if boss.anim_player != null:
			boss.anim_player.advance(STEP)
		t += STEP


func _hit(boss: Bulwark, cmd: Node3D, amount: int = 100) -> int:
	return boss.take_damage(DamageInfo.new(amount, Enums.DamageType.PHYSICAL, cmd))


func _done(nodes: Array) -> void:
	for node: Node in nodes:
		remove_child(node)
		node.queue_free()


func test_style_by_wave() -> void:
	var expected := {5: Bulwark.Style.MACE, 15: Bulwark.Style.SHIELD, 25: Bulwark.Style.BUTCHER}
	for wave: int in expected:
		var boss := _make(-1, wave)
		assert_true(boss.style == expected[wave], "Wave %d brings style %d" % [wave, expected[wave]])
		_done([boss])
	var first := _make(-1, 45)
	var again := _make(-1, 45)
	assert_true(first.style == again.style, "An endless wave picks the same style for the room copy")
	_done([first, again])
	var practice := _make(-1, 0)
	assert_true(practice.style == Bulwark.Style.MACE, "Without a wave the boss keeps the mace")
	_done([practice])


func test_looks() -> void:
	var plain := _make(Bulwark.Style.MACE)
	var height := plain.get_model_height()
	_done([plain])
	for style in [Bulwark.Style.SHIELD, Bulwark.Style.BUTCHER]:
		var boss := _make(style)
		assert_true(boss._gear.held_visible(), "Style %d holds its weapon" % style)
		assert_true(is_equal_approx(boss.get_model_height(), height), "Style %d stomps where the mace one does" % style)
		assert_true(boss._gear._mace.visible == (style == Bulwark.Style.SHIELD), "Style %d and the mace" % style)
		var body := boss.find_children("*Body", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var tint: Color = (body.material_override as ShaderMaterial).get_shader_parameter(&"cloth_color")
		assert_true(tint.r > tint.g * 2.0, "Style %d is red" % style)
		boss.enter_enrage()
		assert_true((body.material_override as ShaderMaterial).get_shader_parameter(&"glow_energy") > 0.0,
				"Style %d glows when enraged" % style)
		_done([boss])
	assert_true(BulwarkGear.BASE_MATERIAL.get_shader_parameter(&"cloth_color") in [null, Color.WHITE],
			"The shared skeleton material is left alone")


func test_shield_block() -> void:
	var boss := _make(Bulwark.Style.SHIELD)
	var cmd := _commander(Vector3(0, 0, 3))
	await _settle()
	var front := _hit(boss, cmd)
	cmd.position = Vector3(0, 0, -3)
	var behind := _hit(boss, cmd)
	assert_true(behind == 100 and front == 30, "A hit from the front is cut to 30%% (%d / %d)" % [front, behind])
	cmd.position = Vector3(0, 0, 3)
	boss.play_normal_attack()
	assert_true(_hit(boss, cmd) == 100, "A swinging boss has its shield down")
	boss.stop_attack_sequence()
	var dot := DamageInfo.new(100, Enums.DamageType.PHYSICAL, cmd)
	dot.is_dot = true
	assert_true(not boss.blocks_hit(dot), "Damage over time is not blocked")
	var tower := Node3D.new()
	add_child(tower)
	assert_true(boss.take_damage(DamageInfo.new(100, Enums.DamageType.PHYSICAL, tower)) == 100,
			"Towers are not blocked")
	_done([boss, cmd, tower])


func test_shield_bash() -> void:
	var boss := _make(Bulwark.Style.SHIELD)
	var cmd := _commander(Vector3(0, 0, 2.5))
	await _settle()
	assert_true(boss._pick_special() == &"", "No bash before the shield is hit")
	for i in 3:
		_hit(boss, cmd, 20)
	assert_true(boss._pick_special() == Bulwark.MOVE_BASH, "Three blocked hits provoke the bash")
	boss.play_shield_bash()
	_run(boss, 0.5)
	assert_true(cmd.hits == 0, "The bash warns before it lands")
	_run(boss, 1.0)
	assert_true(cmd.hits == 1 and cmd.damage_taken == (boss.data as BossData).bash_damage, "The bash lands once")
	assert_true(boss._special == &"" and not boss.is_in_attack_sequence, "The bash ends")
	_done([boss, cmd])


func _body(layer: int, size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	add_child(body)
	return body


func test_charge() -> void:
	var ground := _body(1, Vector3(60, 1, 60), Vector3(0, -0.5, 0))
	var boss := _make(Bulwark.Style.BUTCHER)
	var cmd := _commander(Vector3(0, 0, 7))
	await _settle()
	assert_true(boss._pick_special() == &"", "A commander at 7 m that never touched it is left alone")
	boss.provoked_by_player = true
	assert_true(boss._pick_special() == Bulwark.MOVE_CHARGE, "One that hit it is charged")
	cmd.position = Vector3(0, 0, 2.5)
	assert_true(boss._pick_special() == &"", "One in slash reach is not")
	cmd.position = Vector3(0, 0, 7)
	await _settle()
	boss.play_charge()
	_run(boss, 0.8)
	assert_true(boss.global_position.length() < 0.01, "The charge winds up in place")
	_run(boss, 1.0)
	var data := boss.data as BossData
	assert_true(boss.global_position.z > 3.0, "Then it runs forward (%.1f m)" % boss.global_position.z)
	_run(boss, 2.0)
	assert_true(cmd.hits >= 1 and cmd.damage_taken >= data.charge_damage, "The charge hits (%d, %d hp)"
			% [cmd.hits, cmd.damage_taken])
	assert_true(cmd.hits == 3 and cmd.damage_taken == data.charge_damage + 2 * data.charge_slash_damage,
			"The dash and both slashes catch a commander that stands still (%d hits, %d hp)" % [cmd.hits, cmd.damage_taken])
	assert_true(boss._special == &"" and boss.charge_cooldown_left > 0.0, "It ends and goes on cooldown")
	_done([boss, cmd])
	var runner := _make(Bulwark.Style.BUTCHER)
	var wall := _body(1, Vector3(8, 4, 0.5), Vector3(0, 2, 4.0))
	cmd = _commander(Vector3(0, 0, 8.5))
	await _settle()
	runner.play_charge()
	_run(runner, 4.0)
	assert_true(runner.global_position.z < 3.5 and runner._special == &"",
			"A wall stops the dash and the move still ends (%.1f m)" % runner.global_position.z)
	_done([runner, cmd, wall, ground])


func test_shield_rush() -> void:
	var ground := _body(1, Vector3(60, 1, 60), Vector3(0, -0.5, 0))
	var boss := _make(Bulwark.Style.SHIELD)
	var data := boss.data as BossData
	var cmd := _commander(Vector3(0, 0, 6))
	await _settle()
	boss.provoked_by_player = true
	assert_true(boss._pick_special() == Bulwark.MOVE_RUSH, "The shield rushes a commander at 6 m")
	boss.play_shield_rush()
	_run(boss, 0.6)
	assert_true(boss.global_position.length() < 0.01 and cmd.hits == 0, "The rush warns first")
	_run(boss, 2.0)
	assert_true(boss.global_position.z > 4.0, "Then it dashes forward (%.1f m)" % boss.global_position.z)
	assert_true(cmd.hits == 1 and cmd.damage_taken == data.rush_damage, "and hits once")
	assert_true(boss._special == &"" and boss._pick_special() != Bulwark.MOVE_RUSH, "The rush ends and cools down")
	_done([boss, cmd, ground])


## The rush and the throw, each aimed at 6 m and then met by a commander near the end of its strip.
func test_strips_cover_hits() -> void:
	var ground := _body(1, Vector3(60, 1, 60), Vector3(0, -0.5, 0))
	for move: StringName in [Bulwark.MOVE_RUSH, Bulwark.MOVE_THROW]:
		var rush := move == Bulwark.MOVE_RUSH
		var reaches: Array[float] = []
		var record := func(_kind: StringName, _origin: Vector3, _forward: Vector3, reach: float,
				_arc: float, _width: float, _duration: float) -> void:
			reaches.append(reach)
		EventBus.melee_telegraph_started.connect(record)
		# The commander's capsule is 0.4 m round: past reach + 0.4 nothing may touch it.
		for past: float in [-0.2, 1.0]:
			var boss := _make(Bulwark.Style.SHIELD if rush else Bulwark.Style.BUTCHER)
			var cmd := _commander(Vector3(0, 0, 6))
			await _settle()
			reaches.clear()
			if rush:
				boss.play_shield_rush()
			else:
				boss.play_axe_throw()
			cmd.position.z = reaches[0] + past
			await _settle()
			_run(boss, 3.0)
			assert_true(cmd.hits == (1 if past < 0.0 else 0), "%s: %.1f m %s the end of the %.1f m strip, %d hit(s)"
					% [move, absf(past), "short of" if past < 0.0 else "past", reaches[0], cmd.hits])
			_done([boss, cmd])
		EventBus.melee_telegraph_started.disconnect(record)
	_done([ground])


func test_axe_freed_mid_throw() -> void:
	var boss := _make(Bulwark.Style.BUTCHER)
	var cmd := _commander(Vector3(0, 0, 8))
	await _settle()
	boss.play_axe_throw()
	_run(boss, (boss.data as BossData).axe_throw_windup + 0.1)
	var axe := boss._gear._flying_axe
	assert_true(is_instance_valid(axe) and axe.get_parent() == self, "The axe in the air is not the boss's child")
	_done([boss, cmd])
	assert_true(axe.is_queued_for_deletion(), "and goes with a boss that is freed mid-throw")


func test_absorb() -> void:
	var boss := _make(Bulwark.Style.SHIELD)
	var data := boss.data as BossData
	var cmd := _commander(Vector3(0, 0, -3))
	var tower := Node3D.new()
	add_child(tower)
	await _settle()
	boss.provoked_by_player = true
	assert_true(boss._pick_special() != Bulwark.MOVE_ABSORB, "Nothing to heal, no absorb")
	_hit(boss, cmd, 400)
	assert_true(boss._pick_special() == Bulwark.MOVE_ABSORB, "A hurt shield bearer absorbs")
	boss.play_absorb()
	_run(boss, data.absorb_windup + 0.1)
	var before := boss.health.hp
	boss.provoked_by_player = false
	boss.provoked_timer = 0.0
	assert_true(_hit(boss, cmd, 50) == 0 and boss.health.hp == before + 50, "50 damage of the commander heals 50")
	assert_true(boss.provoked_by_player and is_equal_approx(boss.provoked_timer, GameConfig.aggro_duration),
			"and the boss remembers who hits it")
	assert_true(boss.take_damage(DamageInfo.new(100, Enums.DamageType.PHYSICAL, tower)) == 0
			and boss.health.hp == before + 50, "A tower neither hurts nor heals it")
	_hit(boss, cmd, 5000)
	assert_true(boss.current_armor_hp == boss.max_armor_hp and boss.health.hp == boss.health.max_hp, "It never heals past full")
	_run(boss, data.absorb_duration - 0.4)
	assert_true(boss.is_absorbing() and boss.global_position.length() < 0.01, "It stands still to the end")
	_run(boss, 0.5)
	assert_true(not boss.is_absorbing() and _hit(boss, cmd, 50) == 50, "After 5 seconds hits hurt again")
	_done([boss, cmd, tower])


func test_spin() -> void:
	var ground := _body(1, Vector3(60, 1, 60), Vector3(0, -0.5, 0))
	var boss := _make(Bulwark.Style.BUTCHER)
	var data := boss.data as BossData
	var cmd := _commander(Vector3(0, 0, -2.5))
	await _settle()
	boss.provoked_by_player = true
	boss._melee_since_spin = data.spin_after_melee
	assert_true(boss._pick_special() == Bulwark.MOVE_SPIN, "After its front attacks the axe whirls")
	var model := boss.get_node(^"Model") as Node3D
	var yaw := model.rotation.y
	boss.play_spin()
	assert_true(_hit(boss, cmd, 10) == 10, "The wind-up can still be hit")
	_run(boss, data.spin_windup + 0.1)
	assert_true(boss.is_spinning() and _hit(boss, cmd) == 0 and boss.take_damage(100) == 0, "Nothing hurts it while it spins")
	assert_true(cmd.hits == 1, "The whirl hits behind it too")
	_run(boss, data.spin_duration)
	assert_true(cmd.hits >= 4 and cmd.damage_taken == cmd.hits * data.spin_damage, "and keeps hitting (%d)" % cmd.hits)
	assert_true(not boss.is_spinning() and _hit(boss, cmd, 10) == 10, "Then it can be hurt")
	assert_true(is_equal_approx(model.rotation.y, yaw), "The body faces forward again")
	_run(boss, 1.0)
	assert_true(boss._special == &"", "The whirl ends")
	_done([boss, cmd, ground])


func test_axe_throw() -> void:
	var boss := _make(Bulwark.Style.BUTCHER)
	var data := boss.data as BossData
	var cmd := _commander(Vector3(0, 0, 8))
	await _settle()
	boss.provoked_by_player = true
	boss.charge_cooldown_left = 5.0
	assert_true(boss._pick_special() == Bulwark.MOVE_THROW, "With the charge cooling down it throws the axe")
	boss.play_axe_throw()
	_run(boss, data.axe_throw_windup + 0.1)
	assert_true(not boss._gear.held_visible() and is_instance_valid(boss._gear._flying_axe), "The axe leaves the hand")
	_run(boss, 2.0)
	assert_true(cmd.hits == 1 and cmd.damage_taken == data.axe_throw_damage, "It hits the commander once (%d)" % cmd.hits)
	assert_true(boss._gear.held_visible() and boss._special == &"", "and comes back to the hand")
	boss.play_axe_throw()
	_run(boss, data.axe_throw_windup + 0.1)
	boss.stop_attack_sequence()
	assert_true(boss._gear.held_visible() and boss._gear._flying_axe == null, "A throw cut short gives the axe back")
	_done([boss, cmd])


func test_armor_break() -> void:
	var shield := _make(Bulwark.Style.SHIELD)
	var cmd := _commander(Vector3(0, 0, 3))
	await _settle()
	shield._start_armor_break_transition()
	assert_true(not shield.has_shield() and not shield._gear.held_visible(), "The armour break takes the shield")
	assert_true(_hit(shield, cmd) == 100, "No shield, no block")
	assert_true(shield.build_situation().combo_unlocked, "Without it the combo is always unlocked")
	var butcher := _make(Bulwark.Style.BUTCHER)
	butcher._start_armor_break_transition()
	butcher._on_transition_finished()
	assert_true(butcher.is_unarmed(), "The armour break takes the axe")
	cmd.position = Vector3(0, 0, 7)
	assert_true(butcher._pick_special() == &"", "No axe, no charge")
	var clips: Array[StringName] = []
	butcher.attack_step_started.connect(func(_id: int, _step: StringName, clip: StringName, _d: float) -> void:
		clips.append(clip))
	cmd.position = Vector3(0, 0, 2)
	await _settle()
	butcher.play_attack_combo_slam()
	_run(butcher, 6.0)
	assert_true(clips == [Bulwark.CLIP_PUNCH, Bulwark.CLIP_KICK, Bulwark.CLIP_SMASH],
			"Bare hands punch, kick and smash (%s)" % [clips])
	assert_true(cmd.hits >= 2, "and they hit")
	_done([shield, butcher, cmd])


## The preview runs, and every key works on every style.
func test_preview() -> void:
	var preview := PREVIEW_SCENE.instantiate()
	add_child(preview)
	for code: Key in [KEY_1, KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_F, KEY_2, KEY_F, KEY_F, KEY_F, KEY_T, KEY_Y, KEY_U, KEY_F, KEY_B,
			KEY_3, KEY_T, KEY_Y, KEY_U, KEY_G, KEY_B, KEY_W, KEY_C, KEY_V, KEY_SPACE]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = true
		preview._unhandled_key_input(event)
		for i in 4:
			await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	assert_true(is_instance_valid(preview._boss), "The preview survives every key")
	_done([preview])
