class_name QualitySettings
extends RefCounted
## Quality rows of the Graphics tab. A preset is only a set of values for the rows below it:
## picking one sets them, changing one row by hand turns the preset to CUSTOM.
##   graphics_preset: LOW, MEDIUM, HIGH or CUSTOM. Without a saved value it follows the GPU
##     (a dedicated card HIGH, a built-in one MEDIUM, a software renderer LOW, unknown MEDIUM).
##   shadow_quality: SHADOW_OFF, SHADOW_LOW or SHADOW_HIGH
##   render_scale: percent of the window's size the 3D is drawn at; the UI stays sharp. A phone browser stays at
##     PHONE_SCALE whatever the row says
##   particle_limit: 500, 1500 or 3000 particles for the hit and skill effects
##   see_through: SEE_THROUGH_OFF, the default, leaves whatever hides the commander, SEE_THROUGH_DITHER fades it
## The parts that use a row read current() when they start and follow settings_changed after,
## so a value loaded from settings.cfg and a change in the tab work the same way.

const LOW := &"LOW"
const MEDIUM := &"MEDIUM"
const HIGH := &"HIGH"
const CUSTOM := &"CUSTOM"
const PRESET_IDS: Array[StringName] = [LOW, MEDIUM, HIGH, CUSTOM]

const SHADOW_OFF := 0
const SHADOW_LOW := 1
const SHADOW_HIGH := 2
const SHADOW_LEVELS: Array[int] = [SHADOW_OFF, SHADOW_LOW, SHADOW_HIGH]
## Directional shadow map size per level; off keeps the low size, the lights stop casting.
const SHADOW_ATLAS := {SHADOW_OFF: 2048, SHADOW_LOW: 2048, SHADOW_HIGH: 4096}

const RENDER_SCALES: Array[int] = [50, 75, 100]
## A phone draws at up to three device pixels a point: the 3D at half size keeps its buffers to a quarter.
## Of the phone's own pixels: where the page draws fewer (gr8MaxPixelRatio, tools/web/patch_web_build.py), the share of
## those goes up and the 3D stays as sharp.
const PHONE_SCALE := 50

const PARTICLE_LIMITS: Array[int] = [500, 1500, 3000]
const COMBAT_LEVELS: Array[StringName] = [LOW, MEDIUM, HIGH]

const SEE_THROUGH_DITHER := 0
const SEE_THROUGH_OFF := 1
const SEE_THROUGH_STYLES: Array[int] = [SEE_THROUGH_DITHER, SEE_THROUGH_OFF]

## Values each preset puts on the rows it covers. See-through is a taste, not a cost: no preset sets it.
const PRESETS := {
	LOW: {&"shadow_quality": SHADOW_OFF, &"particle_limit": 500, &"render_scale": 50},
	MEDIUM: {&"shadow_quality": SHADOW_LOW, &"particle_limit": 1500, &"render_scale": 75},
	HIGH: {&"shadow_quality": SHADOW_HIGH, &"particle_limit": 3000, &"render_scale": 100},
}
## Read from the browser once.
static var _web_card_name: Variant = null

const KEYS: Array[StringName] = [&"graphics_preset", &"shadow_quality", &"render_scale", &"particle_limit", &"see_through", &"combat_effects"]


## Current value of a row: the one set last and valid, or the default of the GPU preset.
static func current(key: StringName) -> Variant:
	var value: Variant = GameState.get_setting(key)
	if value != null and is_valid(key, value):
		return value
	return default_value(key)


static func default_value(key: StringName) -> Variant:
	var preset := default_preset()
	match key:
		&"graphics_preset", &"combat_effects":
			return preset
		&"see_through":
			return SEE_THROUGH_OFF
		&"render_scale":
			# A settings.cfg older than this row: the preset picked there says it.
			var picked: Variant = GameState.get_setting(&"graphics_preset")
			if is_valid(&"graphics_preset", picked) and PRESETS.has(StringName(picked)):
				preset = StringName(picked)
			# Every browser counts as Medium (default_preset), but only a built-in card gains by drawing fewer pixels.
			if preset == MEDIUM and OS.has_feature("web") and is_strong_card(_web_card()):
				return PRESETS[HIGH][key]
	return PRESETS[preset].get(key)


## The preset for this machine when the player has not picked one.
static func default_preset() -> StringName:
	# A phone in the browser has no adapter to ask, and little fill rate and memory.
	if OS.has_feature("web") and PhoneInput.enabled:
		return LOW
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return HIGH
		RenderingDevice.DEVICE_TYPE_CPU:
			return LOW
	return MEDIUM


## The graphics card as the browser names it, empty when it does not say. The engine only sees "WebKit WebGL".
static func _web_card() -> String:
	if _web_card_name == null:
		_web_card_name = str(JavaScriptBridge.eval("""(() => {
			const gl = document.createElement('canvas').getContext('webgl2');
			const info = gl && gl.getExtension('WEBGL_debug_renderer_info');
			const name = info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : '';
			const lose = gl && gl.getExtension('WEBGL_lose_context');
			if (lose) lose.loseContext();
			return name || '';
		})()""", true))
	return _web_card_name


## True for the name of a card with memory of its own, or an Apple chip. A built-in or unknown one is not.
static func is_strong_card(card: String) -> bool:
	var words := card.to_lower()
	return ["nvidia", "geforce", "radeon rx", "radeon pro", "intel(r) arc", "apple m"].any(func(word: String) -> bool:
		return words.contains(word))


## The preset whose values match these rows, or CUSTOM.
static func preset_for(shadow: int, particles: int, scale: int) -> StringName:
	for id: StringName in PRESETS:
		if PRESETS[id][&"shadow_quality"] == shadow and PRESETS[id][&"particle_limit"] == particles \
				and PRESETS[id][&"render_scale"] == scale:
			return id
	return CUSTOM


static func is_valid(key: StringName, value: Variant) -> bool:
	match key:
		&"combat_effects":
			return (value is StringName or value is String) and COMBAT_LEVELS.has(StringName(value))
		&"graphics_preset":
			return (value is StringName or value is String) and PRESET_IDS.has(StringName(value))
		&"shadow_quality":
			return value is int and SHADOW_LEVELS.has(value)
		&"render_scale":
			return value is int and RENDER_SCALES.has(value)
		&"particle_limit":
			return value is int and PARTICLE_LIMITS.has(value)
		&"see_through":
			return value is int and SEE_THROUGH_STYLES.has(value)
	return false


## Engine-wide part of a row. Called by GameState for every settings_changed.
static func apply(key: StringName, value: Variant) -> void:
	if not KEYS.has(key):
		return
	# settings.cfg is a text file a player can edit: an unknown value is left alone.
	if not is_valid(key, value):
		push_warning("QualitySettings: %s = %s is not a valid value, ignored" % [key, value])
		return
	if key == &"shadow_quality":
		RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS[value], true)
	# The preset too: it stands in for a scale that was never set.
	if key == &"render_scale" or key == &"graphics_preset":
		apply_render_scale()


## Draws the 3D of the window at the current render scale.
static func apply_render_scale() -> void:
	var scale := int(current(&"render_scale")) / 100.0
	if RunPreload.is_phone_web():
		var ratios := pixel_ratios()
		scale = phone_scale(ratios.x, ratios.y)
	(Engine.get_main_loop() as SceneTree).root.scaling_3d_scale = scale


## Share of the canvas a phone draws the 3D at, for a screen of `ratio` pixels to a point and a canvas of `drawn`.
static func phone_scale(ratio: float, drawn: float) -> float:
	return minf(PHONE_SCALE / 100.0 * ratio / maxf(drawn, 0.01), 1.0)


## Pixels to a point of the page in a browser: those of the screen (x) and those the canvas has (y).
static func pixel_ratios() -> Vector2:
	if not OS.has_feature("web"):
		return Vector2.ONE
	var raw := str(JavaScriptBridge.eval("(window.devicePixelRatio || 1) + ',' + (window.gr8MaxPixelRatio || 0)", true))
	var ratio := maxf(raw.get_slice(",", 0).to_float(), 0.1)
	var most := raw.get_slice(",", 1).to_float()
	return Vector2(ratio, minf(ratio, most) if most > 0.0 else ratio)


## Shadow casting of the sun lights under root for the current shadow row. A light the scene
## made without shadows never gets them.
static func apply_shadows(root: Node) -> void:
	var on := int(current(&"shadow_quality")) != SHADOW_OFF
	for node in root.find_children("*", "DirectionalLight3D", true, false):
		var light := node as Light3D
		if not light.has_meta(&"scene_shadow"):
			light.set_meta(&"scene_shadow", light.shadow_enabled)
		light.shadow_enabled = on and bool(light.get_meta(&"scene_shadow"))
