extends Node3D
## Test for the quality rows of the Graphics tab: presets set shadows and the particle limit, a
## row changed by hand turns the preset to Custom, the level's sun, the particle budget and the
## see-through follow the setting, and a bad value from settings.cfg is ignored.
## Not shipped. Run with F6 or headless, prints OK/FAIL per case then quits.

const TAB_SCENE := preload("res://ui/screens/tab_graphics.tscn")

var _pass := 0
var _fail := 0


func _ready() -> void:
	# This machine's own settings are read as the game starts; they come first.
	for i in 3:
		await get_tree().process_frame
	for key in QualitySettings.KEYS:
		GameState._settings.erase(key)
	await _run()
	for key in QualitySettings.KEYS:
		GameState._settings.erase(key)
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _run() -> void:
	# Rules.
	_check("presets match their rows", QualitySettings.preset_for(0, 500, 50) == &"LOW"
		and QualitySettings.preset_for(1, 1500, 75) == &"MEDIUM" and QualitySettings.preset_for(2, 3000, 100) == &"HIGH")
	_check("any other mix is Custom", QualitySettings.preset_for(2, 500, 100) == &"CUSTOM")
	var default_preset := QualitySettings.default_preset()
	_check("with nothing saved the preset follows the GPU (%s)" % default_preset,
		QualitySettings.current(&"graphics_preset") == default_preset
		and QualitySettings.current(&"particle_limit") == QualitySettings.PRESETS[default_preset][&"particle_limit"])
	_check("a browser's own card is told from a built-in one",
		QualitySettings.is_strong_card("ANGLE (NVIDIA, NVIDIA GeForce RTX 3050 6GB Laptop GPU (0x000025EC) Direct3D11 vs_5_0 ps_5_0, D3D11)")
		and QualitySettings.is_strong_card("ANGLE (AMD, AMD Radeon RX 6600 (0x000073FF) Direct3D11 vs_5_0 ps_5_0, D3D11)")
		and not QualitySettings.is_strong_card("ANGLE (Intel, Intel(R) UHD Graphics (0x00004688) Direct3D11 vs_5_0 ps_5_0, D3D11)")
		and not QualitySettings.is_strong_card("ANGLE (AMD, AMD Radeon(TM) Graphics (0x00001638) Direct3D11 vs_5_0 ps_5_0, D3D11)")
		and not QualitySettings.is_strong_card(""))
	_check("see-through defaults to off", QualitySettings.current(&"see_through") == QualitySettings.SEE_THROUGH_OFF)

	# A small level: a sun with shadows, a lamp without, the hit effects and the occlusion.
	var level := Node3D.new()
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	level.add_child(sun)
	var other_sun := DirectionalLight3D.new()
	other_sun.shadow_enabled = false
	level.add_child(other_sun)
	var hit_fx := HitFxManager.new()
	level.add_child(hit_fx)
	var occlusion := OcclusionManager.new()
	level.add_child(occlusion)
	level.add_child(QualityApplier.new())
	add_child(level)
	await get_tree().process_frame

	_check("nothing fades until the player asks for it", not occlusion.enabled)

	# The tab: picking a preset sets the rows.
	var tab: Control = TAB_SCENE.instantiate()
	add_child(tab)
	_check("combat effects offers three levels", tab._combat_effects.item_count == 3)
	tab._combat_effects.item_selected.emit(0)
	_check("combat effects selection reaches settings", GameState.get_setting(&"combat_effects") == QualitySettings.LOW)
	var reopened: Control = TAB_SCENE.instantiate()
	add_child(reopened)
	_check("reopening shows the selected combat level", reopened._combat_effects.selected == 0)
	reopened.free()
	tab._preset.select(0)
	tab._preset.item_selected.emit(0)
	_check("Low: shadows off, 500 particles", GameState.get_setting(&"shadow_quality") == 0 and GameState.get_setting(&"particle_limit") == 500
		and GameState.get_setting(&"graphics_preset") == &"LOW")
	_check("Low: the sun stops casting shadows", not sun.shadow_enabled)
	_check("Low: the hit effects budget is 500", hit_fx.particle_budget == 500)
	tab._preset.item_selected.emit(2)
	_check("graphics presets preserve combat effects", tab._combat_effects.selected == 0)
	_check("High: shadows high, 3000 particles", GameState.get_setting(&"shadow_quality") == 2 and hit_fx.particle_budget == 3000)
	_check("High: the sun casts shadows again", sun.shadow_enabled)
	_check("a light made without shadows never gets them", not other_sun.shadow_enabled)

	# One row by hand: Custom; back to a preset's values: that preset.
	tab._particles.item_selected.emit(0)
	_check("a row changed by hand turns the preset to Custom", GameState.get_setting(&"graphics_preset") == &"CUSTOM"
		and tab._preset.selected == QualitySettings.PRESET_IDS.find(&"CUSTOM"))
	_check("the hand-picked row applies", hit_fx.particle_budget == 500 and sun.shadow_enabled)
	tab._shadow.item_selected.emit(0)
	tab._render_scale.item_selected.emit(0)
	_check("rows that match a preset show that preset", GameState.get_setting(&"graphics_preset") == &"LOW")
	tab._preset.item_selected.emit(3)
	_check("picking Custom keeps the rows", GameState.get_setting(&"particle_limit") == 500 and GameState.get_setting(&"graphics_preset") == &"LOW")

	# The 3D resolution.
	var window := get_tree().root
	_check("Low draws the 3D at half size", is_equal_approx(window.scaling_3d_scale, 0.5) and tab._render_scale.selected == 0)
	tab._render_scale.item_selected.emit(2)
	_check("a scale picked by hand applies and makes it Custom", is_equal_approx(window.scaling_3d_scale, 1.0)
		and GameState.get_setting(&"graphics_preset") == &"CUSTOM")
	GameState._settings.erase(&"render_scale")
	EventBus.settings_changed.emit(&"settings", &"graphics_preset", &"MEDIUM")
	_check("settings from before the row take the scale of their preset", QualitySettings.current(&"render_scale") == 75
		and is_equal_approx(window.scaling_3d_scale, 0.75))
	EventBus.settings_changed.emit(&"settings", &"render_scale", 30)
	_check("an unknown scale is ignored", is_equal_approx(window.scaling_3d_scale, 0.75))
	_check("a phone keeps its 3D pixels when the canvas has fewer", is_equal_approx(3.0 * 0.5, 2.0 * QualitySettings.phone_scale(3.0, 2.0))
		and is_equal_approx(QualitySettings.phone_scale(2.0, 2.0), 0.5) and is_equal_approx(QualitySettings.phone_scale(4.5, 2.0), 1.0))
	_check("the row has its text", tr(&"settings.gfx.render_scale") != "settings.gfx.render_scale")
	tab._preset.item_selected.emit(0)

	# See-through.
	_check("the tab shows it off", tab._see_through.selected == 1)
	tab._see_through.item_selected.emit(0)
	_check("see-through on starts the fading", occlusion.enabled)
	tab._see_through.item_selected.emit(1)
	_check("see-through off stops the fading", not occlusion.enabled)
	_check("a preset does not touch see-through", (func() -> bool:
		tab._preset.item_selected.emit(1)
		return not occlusion.enabled).call())
	tab._see_through.item_selected.emit(0)
	_check("see-through back on", occlusion.enabled)

	# A bad value from settings.cfg is ignored.
	EventBus.settings_changed.emit(&"settings", &"particle_limit", 999)
	_check("an unknown particle limit is ignored", hit_fx.particle_budget == 1500 and QualitySettings.current(&"particle_limit") == 1500)
	EventBus.settings_changed.emit(&"settings", &"shadow_quality", "high")
	_check("a wrong type for shadows is ignored", QualitySettings.current(&"shadow_quality") == 1 and sun.shadow_enabled)

	# A level made later reads the stored values.
	EventBus.settings_changed.emit(&"settings", &"shadow_quality", 0)
	var later := Node3D.new()
	var later_sun := DirectionalLight3D.new()
	later_sun.shadow_enabled = true
	later.add_child(later_sun)
	later.add_child(QualityApplier.new())
	add_child(later)
	await get_tree().process_frame
	_check("a level loaded after the change starts with it", not later_sun.shadow_enabled)
	_check("the Keep panel stays below the new rows", tab._keep_panel.get_index() == tab._keep_panel.get_parent().get_child_count() - 1)
	tab.free()


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("OK   ", label)
	else:
		_fail += 1
		print("FAIL ", label)
