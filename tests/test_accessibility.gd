extends Node3D
## Accessibility checks: nothing in the shipped effects and HUD blinks faster than 3 times a second,
## Reduce flashing removes the white core of the cannon blast, and every enemy trait has an icon
## that is drawn next to its name. Not shipped. Run with F6 or headless, prints OK/FAIL then quits.

const MAX_RATE := 3.0
const BLAST := preload("res://art/vfx/cannon_blast.tscn")
const FORTRESS_BAR := preload("res://ui/hud/parts/fortress_bar.gd")

var _pass := 0
var _fail := 0


func _ready() -> void:
	_test_rates()
	await _test_cannon_flash()
	_test_trait_icons()
	await _test_fortress_hit_blink()
	_test_commander_health()
	_test_enemy_health()
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _test_commander_health() -> void:
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	var status := preload("res://ui/hud/parts/commander_status.tscn").instantiate()
	add_child(status)
	var bar: HpBar = status.get_node("%Bar")
	EventBus.commander_hp_changed.emit(100, 100)
	EventBus.commander_hp_changed.emit(50, 100)
	_check("damage leaves a trail", bar._fill == 50 and bar.trail_value == 100)
	bar._process(0.31 * Engine.time_scale)
	bar._process(0.04 * Engine.time_scale)
	_check("damage trail follows", bar.trail_value > 50 and bar.trail_value < 100)
	EventBus.commander_hp_changed.emit(90, 100)
	bar._process(0.1 * Engine.time_scale)
	_check("healing animates with immediate HP", bar.value == 90 and bar._fill > 50 and bar._fill < 90)
	EventBus.commander_hp_changed.emit(60, 100)
	_check("damage interrupts healing", bar._fill == 60)
	EventBus.commander_hp_changed.emit(100, 100)
	bar._process(0.5 * Engine.time_scale)
	_check("healing settles", bar._fill == 100 and not bar.is_processing())
	EventBus.commander_hp_changed.emit(99, 100)
	bar._process(0.2 * Engine.time_scale)
	_check("one HP hit keeps a trail", bar.trail_value == 100)
	bar._process(0.11 * Engine.time_scale)
	bar._process(0.5 * Engine.time_scale)
	_check("small hit settles", bar.trail_value == 99 and not bar.is_processing())
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	EventBus.commander_hp_changed.emit(70, 100)
	EventBus.commander_hp_changed.emit(90, 100)
	_check("reduced motion snaps health", bar._fill == 90 and not bar.is_processing())
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	status.free()

func _test_enemy_health() -> void:
	var boss := preload("res://ui/hud/parts/boss_bar.tscn").instantiate()
	add_child(boss)
	boss._on_boss_hp_changed(100, 200, &"ARMORED")
	_check("boss initial fill stays still", not boss.is_processing())
	boss._on_boss_hp_changed(80, 200, &"ARMORED")
	_check("armor hit kicks the boss bar", boss._overlay.visible and boss._bars.position.y < 0)
	_check("armor meets the trail with a straight edge", boss._armor.get_theme_stylebox("fill").corner_radius_top_right == 0)
	boss._on_boss_hp_changed(0, 200, &"EXPOSED")
	boss._on_boss_hp_changed(0, 150, &"EXPOSED")
	_check("core hit restarts the kick", boss._bars.position.y < 0 and boss._core.value == 150)
	_check("core meets the trail with a straight edge", boss._core.get_theme_stylebox("fill").corner_radius_bottom_right == 0)
	boss._on_boss_hp_changed(0, 180, &"EXPOSED")
	_check("core healing stays steady", boss._feedback.healing and boss._bars.position.is_zero_approx())
	var layer := preload("res://ui/hud/parts/enemy_bar_layer.tscn").instantiate() as EnemyBarLayer
	add_child(layer)
	var grunt := preload("res://entities/enemy/grunt.tscn").instantiate() as Enemy
	add_child(grunt)
	layer._on_enemy_spawned(grunt)
	var camera := Camera3D.new()
	add_child(camera)
	camera.current = true
	camera.position = Vector3(0, 2, 10)
	layer._process(0.0)
	grunt.health.take_damage(DamageInfo.new(2))
	layer._process(0.0)
	var anchor := camera.unproject_position(grunt.global_position + layer.HEAD_OFFSET)
	_check("new enemy bar kicks on its first frame", layer._bars.count() == 1 and layer._bars._drawn_centers[0].y < anchor.y)
	_check("its trail is drawn over it", layer._playing.keys() == [layer._bars._drawn_centers[0] - layer.BAR_SIZE * 0.5])
	var fx = layer._feedback.get(grunt)
	var now := TimeManager.pausable_real_time
	_check("first enemy hit leaves a trail and kicks", fx != null and fx.edge(now) > fx.after and fx.offset(now, 2.0).y < 0)
	_check("enemy kick settles", fx != null and fx.offset(now + 0.2, 2.0).is_zero_approx())
	grunt.health.heal(1)
	_check("enemy heal has no kick", fx != null and fx.healing and fx.offset(now, 2.0).is_zero_approx())
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	grunt.health.take_damage(DamageInfo.new(1))
	boss._on_boss_hp_changed(0, 140, &"EXPOSED")
	_check("reduced motion stops both bars", layer._feedback.is_empty() and not boss.is_processing())
	_check("boss fill rounds again after feedback", boss._core.get_theme_stylebox("fill").corner_radius_top_right > 0)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	grunt.free()
	camera.free()
	layer.free()
	boss.free()

## Blinks and pulses per second of every repeating effect, from its shipped values.
func _test_rates() -> void:
	var bar = FORTRESS_BAR.new()
	_check("Fortress low HP border: %.2f blinks a second" % (1.0 / bar.blink_period), 1.0 / bar.blink_period <= MAX_RATE)
	bar.free()
	var boss := BossFxManager.new()
	_check("boss core pulse: %.1f and %.1f a second" % [boss.pulse_rate, boss.enraged_pulse_rate],
		boss.pulse_rate <= MAX_RATE and boss.enraged_pulse_rate <= MAX_RATE)
	boss.free()
	for path in ["res://art/materials/aura_ring.tres", "res://art/materials/heal_ring.tres", "res://art/materials/slot_ring.tres"]:
		var speed := float((load(path) as ShaderMaterial).get_shader_parameter(&"pulse_speed"))
		_check("%s pulse: %.2f a second" % [path.get_file(), speed / TAU], speed / TAU <= MAX_RATE)
	var beam := float((load("res://art/materials/heal_beam.tres") as ShaderMaterial).get_shader_parameter(&"band_speed"))
	_check("heal beam bands: %.1f a second" % beam, beam <= MAX_RATE)
	var fire_value: Variant = (load("res://art/materials/skill_fire_zone.tres") as ShaderMaterial).get_shader_parameter(&"flicker_hz")
	if fire_value == null:
		# Not set on the material: the shader's own default.
		var code := (load("res://art/shaders/skill_fire_zone.gdshader") as Shader).code
		var found := RegEx.create_from_string("uniform float flicker_hz = ([0-9.]+)").search(code)
		fire_value = found.get_string(1).to_float() if found != null else INF
	var hz := float(fire_value)
	_check("fire zone flicker: %.1f a second" % hz, hz <= MAX_RATE)


## A hit on the Fortress blinks the border of its bar once, at most 1 / blink_period a second, and
## holds it solid with Reduce flashing.
func _test_fortress_hit_blink() -> void:
	var bar: Control = load("res://ui/hud/parts/fortress_bar.tscn").instantiate()
	add_child(bar)
	await get_tree().process_frame
	var hp_bar: HpBar = bar.get_node("%Bar")
	var border: Control = hp_bar.get_node("LowBorder")
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	EventBus.fortress_hp_changed.emit(100, 100, 0)
	_check("Fortress bar: no blink without a hit", not hp_bar.is_hit_blinking() and not border.visible)
	EventBus.fortress_hp_changed.emit(90, 100, -10)
	_check("Fortress bar: a hit shows the red border and blinks it", hp_bar.is_hit_blinking() and border.visible)
	var first_tween := hp_bar._hit_blink
	EventBus.fortress_hp_changed.emit(80, 100, -10)
	_check("Fortress bar: a hit during a blink does not restart it", hp_bar._hit_blink == first_tween)
	await get_tree().create_timer(bar.blink_period + 0.2).timeout
	_check("Fortress bar: the border is gone after the blink", not hp_bar.is_hit_blinking() and not border.visible)
	EventBus.fortress_hp_changed.emit(85, 100, 5)
	_check("Fortress bar: a repair does not blink", not hp_bar.is_hit_blinking())
	EventBus.fortress_hp_changed.emit(20, 100, -65)
	_check("Fortress bar: under the low threshold it keeps pulsing, no extra blink", hp_bar.is_pulsing() and not hp_bar.is_hit_blinking() and border.visible)
	EventBus.fortress_hp_changed.emit(100, 100, 80)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	EventBus.fortress_hp_changed.emit(90, 100, -10)
	_check("Fortress bar: Reduce flashing holds the border solid", hp_bar.is_hit_blinking() and border.visible and is_equal_approx(border.modulate.a, 1.0))
	bar.queue_free()


func _test_cannon_flash() -> void:
	var blast: CannonBlast = BLAST.instantiate()
	add_child(blast)
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", false)
	blast.play(Vector3.ZERO, Vector3.DOWN, 2.0)
	_check("normal: the cannon core starts white", blast._core_mat.albedo_color.is_equal_approx(blast.core_color_hot))
	await get_tree().create_timer(0.6).timeout
	EventBus.settings_changed.emit(&"settings", &"reduce_flash", true)
	blast.play(Vector3.ZERO, Vector3.DOWN, 2.0)
	_check("Reduce flashing: the cannon core starts at the fire colour",
		blast._core_mat.albedo_color.is_equal_approx(blast.core_color_fire))
	blast.queue_free()


func _test_trait_icons() -> void:
	var all_icons := true
	for id in EnemyTraits.ALL:
		var icon: Texture2D = TraitGlyph.ICONS.get(id)
		all_icons = all_icons and icon != null and icon.get_width() >= 26
	_check("every trait has an icon at least 26 px", all_icons)
	var distinct := {}
	for id in EnemyTraits.ALL:
		distinct[TraitGlyph.ICONS[id]] = true
	_check("each trait has its own icon", distinct.size() == EnemyTraits.ALL.size())
	var badge: TraitBadge = load("res://ui/hud/parts/trait_badge.tscn").instantiate() if ResourceLoader.exists("res://ui/hud/parts/trait_badge.tscn") else null
	if badge != null:
		add_child(badge)
		badge.show_trait(EnemyTraits.STEALTH)
		_check("a badge shows the trait name next to the icon", badge._name.text != "" and badge._glyph.trait_id == EnemyTraits.STEALTH)
		badge.free()


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("OK   ", label)
	else:
		_fail += 1
		print("FAIL ", label)
