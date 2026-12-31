class_name ChestStage
extends Control
## The chest of the chest screen: the model of the chest type (ChestData.model: a planked body with a metal
## frame, and a lid that is its own node on the hinge) drawn into its own transparent viewport, with the
## light effects over it. It plays one move at a time and says finished when the move is over:
##   play_tier()   rests a moment, shakes left and right in short separate jolts that grow, stops to
##                 gather itself, then the lid bursts open (opened comes as it does) and settles.
##   close_chest() the lid comes down gently and then hard, bounces once, and the light goes out.
##   vanish()      shuts like close_chest() and then dissolves away.
##   pulse()       a flash of the open chest.
##   drop_in()     the chest falls from above, lands with a squash and settles (landed comes at the touch).
##   dismiss()     the chest shrinks away at once, to make room for another.
## attach() puts the chest into a room instead of its own viewport: it stands on an anchor in the world of
## the camera that is given, the stage covers the screen, and the light effects are drawn where that camera
## sees the mouth of the box.
## The light sits inside the box: it leaks through the seam of the lid while the chest shakes, grows with
## the angle of the lid, and when open sends rays and floating lights up. skip() ends a move at once.
## The chest is springy: every jolt of the shake starts with a squash and a lean the other way, snaps to its
## side, flies past it, stretches, lands with a squash and settles with a rebound, while the lid follows a
## beat late. The model's lid is turned by its x rotation (negative opens). Numbers are in the exports.

signal opened
signal finished
## The chest touched the floor at the end of drop_in().
signal landed
## A beat of the chest that can be felt (a jolt of the shake, the burst, the landing), with its strength.
signal beat(strength: float)

const DEFAULT_MODEL: PackedScene = preload("res://art/models/chests/chest_common.glb")
const NAME_FONT := preload("res://ui/theme/fonts/castle_serif_vi.tres")

@export var stage_size := Vector2(760, 520)
@export_group("World")
## Size of the chest in a room (1 is the size of the model), and the seconds the chest shrinks away in.
@export var world_scale := 1.0
## The turn of the chest about the vertical in a room, in degrees, so that its front faces the camera.
@export var world_yaw := -45.0
## The room is lit much brighter than the stage of its own, so the colours of the model are multiplied by
## this in a room.
@export var world_tint := Color(0.5, 0.5, 0.5, 1.0)
@export var dismiss_time := 0.25
@export_group("Drop")
## The fall out of the portal: the height in metres, the seconds, the turn it comes down with in degrees,
## and the squash on landing and the hop after it (metres).
@export var drop_height := 1.6
@export var drop_time := 0.5
@export var drop_spin := 40.0
@export var land_squash := 0.22
@export var land_hop := 0.14
@export_group("Timeline")
## Seconds the chest rests closed before it starts, the pause that gathers it before the burst, the
## burst, the lid coming down gently and then fast, and the dissolving at the very end.
@export var rest_time := 0.301
@export var anticipation_time := 0.584
@export var open_time := 0.198
@export var close_gentle_time := 0.637
@export var close_slam_time := 0.059
@export var vanish_time := 1.387
@export var vanish_scale := 0.692
@export_group("Shake")
## The strongest jolt: metres to the side, degrees of lean, degrees the lid jumps. The jolts before it
## are weaker: shake_amplitudes are shares of the strongest for the jolts before it, so the shake is one
## jolt more than the numbers in the list (two numbers: three jolts).
@export var shake_sway := 0.012
@export var shake_tilt := 4.104
@export var shake_lid_jump := 2.498
@export var shake_amplitudes := PackedFloat32Array([0.2, 0.5])
## One jolt, in seconds: the crouch (anticipation), the snap to the side, the flight past it and back, the
## settle, and the rest before the next one.
@export var jolt_crouch := 0.035
@export var jolt_snap := 0.24
@export var jolt_rebound := 0.252
@export var jolt_settle := 0.132
@export var jolt_rest := 0.022
## How far the crouch goes the other way and how far the snap flies past its side, as shares of the jolt.
@export var crouch_share := 0.171
@export var overshoot_share := 0.066
## Squash and stretch at the strongest jolt: how much the chest flattens in the crouch and on landing, and
## how much it stretches in the snap (0.1 is ten percent).
@export var squash_amount := 0.037
@export var stretch_amount := 0.207
## The hop of the snap and the dip of the landing, in metres at the strongest jolt.
@export var hop_height := 0.065
@export var land_dip := 0.081
## Seconds the lid and the metal on it come after the body, and how far the lid slides behind.
@export var lid_lag := 0.0
@export var lid_slide := 0.012
@export_group("Lid")
@export var open_angle := 68.38
## How far past the open angle the lid flies before it settles, and how far it lifts while the chest
## gathers itself.
@export var open_overshoot := 15.435
@export var lift_angle := 4.95
## How far the whole chest drops when the lid bursts open and when it shuts.
@export var burst_drop := 0.202
@export var burst_hop := 0.141
@export var slam_drop := 0.262
@export_group("Light")
## The light inside is the colour of the tier (TierRing.color); this gold is only what it starts from
## when tier_mix is under 1, and the light is that much the colour of the tier.
@export var warm_color := Color(0.896, 0.62, 0.11, 1.0)
@export_range(0.0, 3.0) var tier_mix := 2.377
@export var light_open_energy := 1.98
@export var light_flash_energy := 7.14
## The wide neon shafts of light that fan up out of the box: how many, their length and their width at the
## far end in pixels (a range for each), and how bright they are.
@export var shaft_count := 5
@export var shaft_length := Vector2(695.25, 835.425)
@export var shaft_width := Vector2(229.35, 458.85)
@export var shaft_alpha := 0.985
## The pool of light on the opening of the box, an ellipse: half width and half height in pixels, and its
## brightness.
@export var pool_size := Vector2(132.525, 37.26)
@export var pool_alpha := 1.37
## Thin rays among the shafts: how many, their length and width in pixels (a range for each), and how bright.
@export var ray_count := 12
@export var ray_length := Vector2(175.5, 429.3)
@export var ray_width := Vector2(0.0, 0.345)
@export var ray_alpha := 0.0
## Floating lights: how many, how fast they rise, and their size.
@export var floater_count := 0
@export var floater_speed := Vector2(78.75, 144.712)
@export var floater_size := Vector2(1.95, 4.95)
## The ring that goes out at the burst: seconds, and how far it reaches (pixels).
@export var ring_time := 0.544
@export var ring_radius := 326.4
@export var ring_width := 5.58
@export var spark_count := 96

@export_group("Name")
## The name of the chest over it: the height of its middle above the floor (metres), how much further than the
## chest it is turned and how much it leans (degrees), its letters (pixels, metres a pixel) and its fade in.
@export var name_height := 1.42
@export var name_turn := 16.0
@export var name_lean := 6.0
@export var name_font_size := 96
@export var name_pixel_size := 0.0024
@export var name_outline_size := 20
@export var name_fade_time := 0.25

## 0 to 1: how much light leaks through the seam of the lid, set by the shake and the gathering.
var seam_glow := 0.0
## 0 to 1: the flash of the burst, which fades by itself.
var flash := 0.0

var _pivot := Node3D.new()
var _chest := Node3D.new()
var _world := false
var _view_camera: Camera3D
var _body: Node3D
var _lid: Node3D
var _model: Node3D
var _model_scene: PackedScene
var _wood_tint := Color.WHITE
var _metal_tint := Color.WHITE
## Tinted materials by [material of the model, colour]. Kept while the stage lives: one freed under a mesh that still
## draws it is an error of the renderer.
var _tinted: Dictionary[Array, StandardMaterial3D] = {}
var _lid_rest := Vector3.ZERO
var _seam := MeshInstance3D.new()
var _inside := MeshInstance3D.new()
var _light := OmniLight3D.new()
var _rays := Control.new()
var _ring := Control.new()
var _sparks := CPUParticles2D.new()
var _floaters := CPUParticles2D.new()
var _camera := Camera3D.new()
var _holder := SubViewportContainer.new()
var _seam_material := StandardMaterial3D.new()
var _inside_material := StandardMaterial3D.new()
var _tween: Tween
## How fast play_tier() goes: 1 is the timing of the exports.
var play_speed := 1.0
var _flash_tween: Tween
var _name := Label3D.new()
var _name_tween: Tween
var _tier := 0
var _final := false
var _running := false
var _mode := &""
var _opened_sent := false
var _colour := Color.WHITE
var _ring_colour := Color.WHITE
var _ring_progress := 0.0
var _ray_seeds: Array[Vector4] = []
var _shaft_seeds: Array[Vector4] = []
var _ray_strength := 0.0
var _rays_drawn := false
var _clock := 0.0
## 1 is the full size of the chest in a room; vanish() and dismiss() bring it to 0.
var shrink := 1.0:
	set(value):
		shrink = value
		if _world:
			_pivot.scale = Vector3.ONE * world_scale * value


func _init() -> void:
	custom_minimum_size = stage_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_view()
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rays.draw.connect(_draw_rays)
	_rays.material = _additive()
	add_child(_rays)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	_setup_particles()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in ray_count:
		# angle off the vertical (radians), length and width shares, and a flicker phase
		_ray_seeds.append(Vector4(rng.randf_range(-0.62, 0.62), rng.randf(), rng.randf(), rng.randf() * TAU))
	for i in shaft_count:
		var spread := -0.5 + 1.0 * float(i) / float(maxi(shaft_count - 1, 1))
		_shaft_seeds.append(Vector4(spread + rng.randf_range(-0.07, 0.07), rng.randf(), rng.randf(), rng.randf() * TAU))


func _ready() -> void:
	_camera.look_at_from_position(Vector3(0.0, 1.2, 2.8), Vector3(0.0, 0.58, 0.0))
	resized.connect(_place)
	_place()
	reset()


func _process(delta: float) -> void:
	_clock += delta
	if _world:
		_place()
	var openness := clampf(-_lid.rotation_degrees.x / open_angle, 0.0, 1.0)
	var lifted := clampf(-_lid.rotation_degrees.x / 12.0, 0.0, 1.0)
	var flicker := 0.75 + 0.25 * sin(_clock * 31.0) * sin(_clock * 13.0 + 1.0)
	# The light inside: through the seam while the lid is just lifted, from the whole box once it is open.
	_seam_material.albedo_color = Color(_colour, 1.0) * (seam_glow * lifted * (1.0 - openness) * flicker * 2.0)
	_seam.visible = seam_glow > 0.01 and openness < 0.95
	_inside.visible = openness > 0.02
	_inside_material.emission_energy_multiplier = (0.3 + 0.9 * openness) + flash * 0.8
	_light.light_energy = light_open_energy * openness + light_flash_energy * flash + seam_glow * lifted * 1.5
	var strength := openness * 0.75 + flash
	if strength > 0.01 or _rays_drawn:
		_rays_drawn = strength > 0.01
		_ray_strength = strength
		_rays.queue_redraw()
	_floaters.emitting = floater_count > 0 and openness > 0.6 and _mode != &"close" and _mode != &"vanish"


## Puts the model of this type of chest on the stage, closed and still.
func setup(chest: ChestData) -> void:
	_use_model(chest.model if chest.model != null else DEFAULT_MODEL, chest.wood_tint, chest.metal_tint)
	reset()


## Closed, still, with no light.
func reset() -> void:
	_stop()
	_running = false
	_mode = &""
	_chest.position = Vector3.ZERO
	_chest.rotation_degrees = Vector3.ZERO
	_chest.scale = Vector3.ONE
	_lid.rotation_degrees = Vector3.ZERO
	_lid.position = _lid_rest
	seam_glow = 0.0
	flash = 0.0
	_holder.modulate.a = 1.0
	_holder.scale = Vector2.ONE
	shrink = 1.0
	_ring_progress = 0.0
	_ring.queue_redraw()


## One rest, the shake, the gathering and the burst of the lid, in the light of a tier. opened comes as the
## lid bursts, finished when it has settled. final is the highest tier that came: it bursts with more sparks.
func play_tier(tier: int, final: bool) -> void:
	_stop()
	_tier = tier
	_final = final
	_running = true
	_mode = &"play"
	_opened_sent = false
	_colour = _light_colour(tier)
	_light.light_color = _colour
	_floaters.color = _colour.lightened(0.3)
	_inside_material.albedo_color = _colour
	_inside_material.emission = _colour
	_tween = create_tween()
	_tween.set_speed_scale(play_speed)
	_tween.tween_interval(rest_time)
	# The shake: short separate jolts, left then right, each one stronger than the one before.
	var side := -1.0
	for share in shake_amplitudes:
		_jolt(side, share)
		side = -side
	# The last one is the strongest, still gentle: with the two before it the shake is three jolts.
	_jolt(side, 1.0)
	# Gathering: still, centred, the chest squashes down like a spring and the lid lifts a little with the
	# light leaking through.
	_tween.tween_property(_lid, ^"rotation_degrees:x", -lift_angle, anticipation_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"position:y", -0.02, anticipation_time)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3(1.0 + squash_amount * 0.6, 1.0 - squash_amount, 1.0 + squash_amount * 0.6), anticipation_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(self, ^"seam_glow", 1.0, anticipation_time)
	# The burst.
	_tween.tween_callback(_burst)
	_tween.tween_property(_lid, ^"rotation_degrees:x", -(open_angle + open_overshoot), open_time).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"position:y", burst_hop, open_time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3(1.0 - stretch_amount * 0.6, 1.0 + stretch_amount * 1.2, 1.0 - stretch_amount * 0.6), open_time * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_chest, ^"position:y", -burst_drop, open_time * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3(1.0 + squash_amount, 1.0 - squash_amount * 0.9, 1.0 + squash_amount), open_time * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_chest, ^"position:y", 0.0, open_time * 2.0).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3.ONE, open_time * 2.0).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_lid, ^"rotation_degrees:x", -(open_angle - 3.0), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_lid, ^"rotation_degrees:x", -open_angle, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.parallel().tween_property(self, ^"seam_glow", 0.0, 0.14)
	_tween.tween_callback(_end)


## Shuts the lid: gently at first, then hard, a bounce, and the light goes out with the lid.
func close_chest() -> void:
	_stop()
	_running = true
	_mode = &"close"
	_close_tween()
	_tween.tween_callback(_end)


## Shuts the lid, then the chest shrinks and fades away in a puff of light. finished comes at the end.
func vanish() -> void:
	_stop()
	_running = true
	_mode = &"vanish"
	_holder.pivot_offset = _holder.size * 0.5
	_close_tween()
	_tween.tween_callback(_dissolve)
	if _world:
		_tween.tween_property(self, ^"shrink", 0.0, vanish_time * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_tween.tween_callback(_pivot.hide)
	else:
		_tween.tween_property(_holder, ^"modulate:a", 0.0, vanish_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_tween.parallel().tween_property(_holder, ^"scale", Vector2.ONE * vanish_scale, vanish_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_end)


## The chest falls from above (the portal of the room), grows to its size on the way, lands with a squash,
## hops once and settles. landed comes at the touch, finished when it is still.
func drop_in() -> void:
	_stop()
	_running = true
	_mode = &"drop"
	_pivot.show()
	shrink = 1.0
	_holder.modulate.a = 1.0
	_holder.scale = Vector2.ONE
	_lid.rotation_degrees = Vector3.ZERO
	_lid.position = _lid_rest
	seam_glow = 0.0
	flash = 0.0
	_chest.position = Vector3(0.0, drop_height, 0.0)
	_chest.rotation_degrees = Vector3(0.0, drop_spin, 0.0)
	_chest.scale = Vector3.ONE * 0.25
	_tween = create_tween()
	_tween.tween_property(_chest, ^"position:y", 0.0, drop_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3.ONE, drop_time * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"rotation_degrees:y", 0.0, drop_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_land)
	_tween.tween_property(_chest, ^"scale", Vector3(1.0 + land_squash, 1.0 - land_squash, 1.0 + land_squash), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"position:y", -land_squash * 0.15, 0.05)
	_tween.tween_property(_chest, ^"position:y", land_hop, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3(1.0 - land_squash * 0.3, 1.0 + land_squash * 0.5, 1.0 - land_squash * 0.3), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_chest, ^"position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_end)


## The chest shrinks away at once, in a room; in its own viewport it fades. finished comes when it is gone.
func dismiss() -> void:
	_stop()
	_running = true
	_mode = &"dismiss"
	_tween = create_tween()
	if _world:
		_tween.tween_property(self, ^"shrink", 0.0, dismiss_time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_tween.tween_callback(_pivot.hide)
	else:
		_tween.tween_property(_holder, ^"modulate:a", 0.0, dismiss_time)
	_tween.tween_callback(_end)


## Puts the chest into a room: it stands on the anchor in the world of the camera, which it is drawn by.
## The stage covers the screen from now on. The chest is hidden until drop_in().
func attach(anchor: Node3D, camera: Camera3D) -> void:
	_world = true
	_view_camera = camera
	_pivot.get_parent().remove_child(_pivot)
	anchor.add_child(_pivot)
	_pivot.position = Vector3.ZERO
	_pivot.rotation_degrees = Vector3(0.0, world_yaw, 0.0)
	_pivot.scale = Vector3.ONE * world_scale
	_pivot.hide()
	_tint_model()
	_holder.hide()
	(_holder.get_child(0) as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	custom_minimum_size = Vector2.ZERO
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if is_inside_tree():
		_place()


## A short flash of the open chest in the colour of the tier, with a small ring: the light that sends
## the next cards of a tier out. Nothing else about the chest changes.
func pulse(tier: int) -> void:
	if _running:
		return
	_colour = _light_colour(tier)
	_light.light_color = _colour
	_floaters.color = _colour.lightened(0.3)
	_flash_up(0.8)
	_start_ring(_colour)


## Ends the move at once, in the state it would have ended in.
func skip() -> void:
	if not _running:
		return
	_stop()
	_chest.rotation_degrees = Vector3.ZERO
	_chest.position = Vector3.ZERO
	_chest.scale = Vector3.ONE
	_lid.position = _lid_rest
	seam_glow = 0.0
	if _mode == &"vanish" or _mode == &"dismiss":
		_lid.rotation_degrees.x = 0.0
		_holder.modulate.a = 0.0
		if _world:
			shrink = 0.0
			_pivot.hide()
		_end()
		return
	if _mode == &"drop":
		_lid.rotation_degrees.x = 0.0
		landed.emit()
		_end()
		return
	if _mode == &"close":
		_lid.rotation_degrees.x = 0.0
		_end()
		return
	_lid.rotation_degrees.x = -open_angle
	_send_opened()
	_end()


## Shows the chest on the stage / hides it (it is in its pose of the moment either way).
func show_chest() -> void:
	_pivot.show()


## Hides the chest and puts it back to rest, so no light is left over it.
func hide_chest() -> void:
	reset()
	_pivot.hide()


## Writes the name of the chest over it, turned the way the chest stands; it fades in.
func show_name(text: String, color: Color, outline: Color) -> void:
	hide_name()
	_name.text = text
	_name.font = NAME_FONT
	_name.font_size = name_font_size
	_name.pixel_size = name_pixel_size
	_name.outline_size = name_outline_size
	_name.position = Vector3(0.0, name_height, 0.0)
	_name.rotation_degrees = Vector3(0.0, name_turn, name_lean)
	_name.modulate = Color(color, 0.0)
	_name.outline_modulate = Color(outline, 0.0)
	_name.show()
	_name_tween = create_tween().set_parallel()
	_name_tween.tween_property(_name, ^"modulate:a", color.a, name_fade_time)
	_name_tween.tween_property(_name, ^"outline_modulate:a", outline.a, name_fade_time)


## The chest with all it can show at once, the light of the seam and of the open box and its name, and nothing moves:
## for ChestWarmup, which draws it once.
func show_samples() -> void:
	set_process(false)
	show_chest()
	_seam_material.albedo_color = Color(warm_color, 1.0)
	_seam.show()
	_inside.show()
	_light.light_energy = light_open_energy
	show_name("0", Color.WHITE, Color.BLACK)


func hide_name() -> void:
	if _name_tween != null:
		_name_tween.kill()
	_name.hide()


func is_name_shown() -> bool:
	return _name.visible


## Where the mouth of the box is on the screen (pixels).
func mouth_global() -> Vector2:
	return global_position + _mouth()


## True while a move is being played.
func is_running() -> bool:
	return _running


## One springy jolt to one side (-1 left, +1 right) at a share of the strongest. The chest crouches (squashes
## down) and leans the other way, snaps to its side stretching and hopping, flies a little past it,
## lands with a squash and settles with an elastic rebound. The lid follows each move a beat late and
## slides a little behind. `speed` shortens the times, `power` exaggerates the lean and the squash.
func _jolt(side: float, share: float, speed := 1.0, power := 1.0) -> void:
	var amount := share * power
	var crouch := jolt_crouch * speed
	var snap := jolt_snap * speed
	var rebound := jolt_rebound * speed
	var settle := jolt_settle * speed
	var sway := shake_sway * amount
	var lean := shake_tilt * amount
	var squash := squash_amount * amount
	var stretch := stretch_amount * amount
	# 1. Crouch: squash down and lean away from the side it is about to go to.
	_step(_chest, ^"position:x", -side * sway * crouch_share, crouch, Tween.TRANS_SINE, Tween.EASE_OUT)
	_with(_chest, ^"rotation_degrees:z", side * lean * crouch_share, crouch, Tween.TRANS_SINE, Tween.EASE_OUT)
	_with(_chest, ^"position:y", -land_dip * amount, crouch, Tween.TRANS_SINE, Tween.EASE_OUT)
	_with(_chest, ^"scale", Vector3(1.0 + squash * 0.7, 1.0 - squash, 1.0 + squash * 0.7), crouch, Tween.TRANS_SINE, Tween.EASE_OUT)
	_with(_lid, ^"rotation_degrees:x", 0.8 * share, crouch, Tween.TRANS_SINE, Tween.EASE_OUT)
	_tween.tween_callback(beat.emit.bind(share * 0.7))
	# 2. Snap: fast to the side, leaning into it, stretched tall, hopping; the lid jumps a beat later.
	_step(_chest, ^"position:x", side * sway, snap, Tween.TRANS_EXPO, Tween.EASE_OUT)
	_with(_chest, ^"rotation_degrees:z", -side * lean, snap, Tween.TRANS_EXPO, Tween.EASE_OUT)
	_with(_chest, ^"position:y", hop_height * amount, snap, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_with(_chest, ^"scale", Vector3(1.0 - stretch * 0.6, 1.0 + stretch, 1.0 - stretch * 0.6), snap, Tween.TRANS_QUAD, Tween.EASE_OUT)
	_with(_lid, ^"rotation_degrees:x", -shake_lid_jump * share, snap, Tween.TRANS_EXPO, Tween.EASE_OUT, lid_lag)
	_with(_lid, ^"position:x", _lid_rest.x - side * lid_slide * amount, snap, Tween.TRANS_EXPO, Tween.EASE_OUT, lid_lag)
	_with(self, ^"seam_glow", share, snap, Tween.TRANS_LINEAR, Tween.EASE_OUT)
	# 3. Rebound: fly past the middle the other way, come down with a squash.
	_step(_chest, ^"position:x", -side * sway * overshoot_share, rebound, Tween.TRANS_BACK, Tween.EASE_OUT)
	_with(_chest, ^"rotation_degrees:z", side * lean * overshoot_share, rebound, Tween.TRANS_BACK, Tween.EASE_OUT)
	_with(_chest, ^"position:y", -land_dip * amount, rebound, Tween.TRANS_QUAD, Tween.EASE_IN)
	_with(_chest, ^"scale", Vector3(1.0 + squash * 0.8, 1.0 - squash * 0.9, 1.0 + squash * 0.8), rebound, Tween.TRANS_QUAD, Tween.EASE_IN)
	_with(_lid, ^"rotation_degrees:x", 1.2 * share, rebound, Tween.TRANS_BACK, Tween.EASE_OUT, lid_lag)
	_with(_lid, ^"position:x", _lid_rest.x + side * lid_slide * amount * 0.5, rebound, Tween.TRANS_BACK, Tween.EASE_OUT, lid_lag)
	_with(self, ^"seam_glow", 0.15, rebound, Tween.TRANS_LINEAR, Tween.EASE_OUT)
	# 4. Settle: everything springs back to rest, the lid last.
	_step(_chest, ^"position:x", 0.0, settle, Tween.TRANS_ELASTIC, Tween.EASE_OUT)
	_with(_chest, ^"rotation_degrees:z", 0.0, settle, Tween.TRANS_ELASTIC, Tween.EASE_OUT)
	_with(_chest, ^"position:y", 0.0, settle, Tween.TRANS_ELASTIC, Tween.EASE_OUT)
	_with(_chest, ^"scale", Vector3.ONE, settle, Tween.TRANS_ELASTIC, Tween.EASE_OUT)
	_with(_lid, ^"rotation_degrees:x", 0.0, settle, Tween.TRANS_ELASTIC, Tween.EASE_OUT, lid_lag)
	_with(_lid, ^"position:x", _lid_rest.x, settle, Tween.TRANS_ELASTIC, Tween.EASE_OUT, lid_lag)
	_tween.tween_interval(jolt_rest * speed)


## A property move that begins a new step of the shake: it runs after the step before.
func _step(target: Object, property: NodePath, value: Variant, time: float, trans: Tween.TransitionType, ease_kind: Tween.EaseType, delay := 0.0) -> void:
	_tween.tween_property(target, property, value, time).set_trans(trans).set_ease(ease_kind).set_delay(delay)


## A property move that runs at the same time as the step it follows, which may start a little later.
func _with(target: Object, property: NodePath, value: Variant, time: float, trans: Tween.TransitionType, ease_kind: Tween.EaseType, delay := 0.0) -> void:
	_tween.parallel().tween_property(target, property, value, time).set_trans(trans).set_ease(ease_kind).set_delay(delay)


## The lid comes down gently, then fast, lands hard, bounces once and settles; the chest drops with the
## blow and trembles a little.
func _close_tween() -> void:
	_tween = create_tween()
	_tween.tween_property(_lid, ^"rotation_degrees:x", -16.0, close_gentle_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_lid, ^"rotation_degrees:x", 0.0, close_slam_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(_chest, ^"position:y", -slam_drop, 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3(1.0 + squash_amount, 1.0 - squash_amount, 1.0 + squash_amount), 0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_lid, ^"rotation_degrees:x", -4.0, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"rotation_degrees:z", 1.5, 0.04)
	_tween.tween_property(_chest, ^"position:y", 0.0, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_chest, ^"scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_tween.parallel().tween_property(_lid, ^"rotation_degrees:x", 0.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.parallel().tween_property(_chest, ^"rotation_degrees:z", -0.8, 0.06)
	_tween.tween_property(_chest, ^"rotation_degrees:z", 0.0, 0.06)


func _end() -> void:
	_running = false
	finished.emit()


func _land() -> void:
	beat.emit(0.8)
	landed.emit()
	_sparks.amount = 18
	_sparks.color = Color(1.0, 0.95, 0.8)
	_sparks.restart()
	_sparks.emitting = true


func _send_opened() -> void:
	if not _opened_sent:
		_opened_sent = true
		opened.emit()


func _stop() -> void:
	if _tween != null:
		_tween.kill()
		_tween = null


## The burst of the lid: a flash of light, a ring, sparks.
func _burst() -> void:
	beat.emit(1.6)
	_flash_up(1.0)
	_start_ring(_colour)
	_sparks.amount = spark_count if _final else spark_count / 2
	_sparks.color = _colour.lightened(0.3)
	_sparks.restart()
	_sparks.emitting = true
	_send_opened()


func _flash_up(strength: float) -> void:
	if _flash_tween != null:
		_flash_tween.kill()
	flash = strength
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, ^"flash", 0.0, ring_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _start_ring(colour: Color) -> void:
	_ring_colour = colour
	var ring := create_tween()
	ring.tween_method(_set_ring, 0.0, 1.0, ring_time * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## The puff of light the chest dissolves in.
func _dissolve() -> void:
	_sparks.amount = spark_count / 2
	_sparks.color = _colour.lightened(0.4)
	_sparks.restart()
	_sparks.emitting = true


func _set_ring(progress: float) -> void:
	_ring_progress = progress
	_ring.queue_redraw()


func _draw_ring() -> void:
	if _ring_progress <= 0.0 or _ring_progress >= 1.0:
		return
	var colour := Color(_ring_colour, 1.0 - _ring_progress)
	_ring.draw_arc(_mouth(), ring_radius * _ring_progress, 0.0, TAU, 72, colour, ring_width * (1.0 - _ring_progress * 0.6), true)


## The light over the box, all added on top of what is under it: a pool of light on the opening, wide neon
## shafts fanning up (a soft wide layer, a brighter middle and a thin white core each, swaying and
## flickering on their own), and thin rays between them.
func _draw_rays() -> void:
	if _ray_strength <= 0.01:
		return
	var strength := minf(_ray_strength, 1.2)
	var origin := _mouth()
	_draw_pool(origin, strength)
	var core := _colour.lerp(Color.WHITE, 0.55)
	for shaft in _shaft_seeds:
		var sway := sin(_clock * (0.6 + shaft.y * 0.8) + shaft.w) * 0.05
		var flicker := 0.7 + 0.3 * sin(_clock * (1.5 + shaft.z * 2.5) + shaft.w * 2.0)
		var length := lerpf(shaft_length.x, shaft_length.y, shaft.y) * (0.55 + 0.45 * minf(strength, 1.0))
		var width := lerpf(shaft_width.x, shaft_width.y, shaft.z)
		var direction := Vector2.UP.rotated(shaft.x + sway)
		var across := direction.orthogonal()
		var alpha := shaft_alpha * strength * flicker
		# three layers, each narrower and brighter than the one under it
		for layer in [[1.0, 0.35, _colour], [0.55, 0.7, _colour.lerp(core, 0.4)], [0.16, 1.0, core]]:
			var half_far: float = width * 0.5 * layer[0]
			var half_near: float = maxf(half_far * 0.18, 6.0)
			var colour: Color = layer[2]
			var near_colour := Color(colour, alpha * layer[1])
			var far_colour := Color(colour, 0.0)
			_rays.draw_polygon(PackedVector2Array([origin - across * half_near, origin + across * half_near,
					origin + direction * length + across * half_far, origin + direction * length - across * half_far]),
					PackedColorArray([near_colour, near_colour, far_colour, far_colour]))
	for ray in _ray_seeds:
		var flicker := 0.65 + 0.35 * sin(_clock * (2.0 + ray.y * 3.0) + ray.w)
		var length := lerpf(ray_length.x, ray_length.y, ray.y) * (0.6 + 0.4 * minf(strength, 1.0))
		var half := lerpf(ray_width.x, ray_width.y, ray.z) * 0.5
		var direction := Vector2.UP.rotated(ray.x)
		var side := direction.orthogonal() * half
		var base := Color(core, ray_alpha * strength * flicker)
		var tip := Color(core, 0.0)
		_rays.draw_polygon(PackedVector2Array([origin - side, origin + side, origin + direction * length]),
				PackedColorArray([base, base, tip]))


## The pool of light on the opening: a flat ellipse, bright in the middle and gone at its edge.
func _draw_pool(origin: Vector2, strength: float) -> void:
	var centre := Color(_colour.lerp(Color.WHITE, 0.4), pool_alpha * minf(strength, 1.0))
	var edge := Color(_colour, 0.0)
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	var steps := 28
	for k in steps:
		var a0 := TAU * float(k) / float(steps)
		var a1 := TAU * float(k + 1) / float(steps)
		points.append(origin)
		points.append(origin + Vector2(cos(a0) * pool_size.x, sin(a0) * pool_size.y))
		points.append(origin + Vector2(cos(a1) * pool_size.x, sin(a1) * pool_size.y))
		colours.append(centre)
		colours.append(edge)
		colours.append(edge)
	for k in steps:
		_rays.draw_polygon(points.slice(k * 3, k * 3 + 3), colours.slice(k * 3, k * 3 + 3))


## Where the mouth of the box is on the stage (pixels), from where the camera sees it.
func _mouth() -> Vector2:
	if _world:
		return _view_camera.unproject_position(_pivot.to_global(Vector3(0.0, 0.5, 0.0))) - global_position
	return _camera.unproject_position(Vector3(0.0, 0.5, 0.0))


func _place() -> void:
	_sparks.position = _mouth()
	_floaters.position = _mouth()
	_ring.queue_redraw()


func _light_colour(tier: int) -> Color:
	return warm_color.lerp(TierRing.color(tier), tier_mix)


## Swaps the model for another one; the same one stays.
func _use_model(scene: PackedScene, wood: Color, metal: Color) -> void:
	var same_tint := wood == _wood_tint and metal == _metal_tint
	_wood_tint = wood
	_metal_tint = metal
	if scene == _model_scene and _model != null:
		if not same_tint:
			_tint_model()
		return
	if _model != null:
		_chest.remove_child(_model)
		_model.queue_free()
	_model_scene = scene
	_model = scene.instantiate() as Node3D
	_chest.add_child(_model)
	_chest.move_child(_model, 0)
	_body = _model.find_child("Body", true, false) as Node3D
	_lid = _model.find_child("Lid", true, false) as Node3D
	_lid_rest = _lid.position
	_tint_model()


## Gives every surface of the model its own material with the colour times the tint of the chest for that part, and
## in a room times world_tint too.
func _tint_model() -> void:
	if _model == null:
		return
	var light := world_tint if _world else Color.WHITE
	for node in _model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		for surface in mesh_node.mesh.get_surface_count():
			var base := mesh_node.mesh.surface_get_material(surface) as StandardMaterial3D
			if base == null:
				continue
			var colour := base.albedo_color * light * _part_tint(base.resource_name)
			var key := [base, colour]
			if not _tinted.has(key):
				var tinted := base.duplicate() as StandardMaterial3D
				tinted.albedo_color = colour
				_tinted[key] = tinted
			mesh_node.set_surface_override_material(surface, _tinted[key])


## The tint of a part, by the name its material has in the model.
func _part_tint(material_name: String) -> Color:
	if material_name.contains("Wood"):
		return _wood_tint
	return _metal_tint if material_name == "Metal" else Color.WHITE


static func _additive() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


func _setup_particles() -> void:
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.amount = spark_count
	_sparks.lifetime = 0.95
	_sparks.explosiveness = 1.0
	_sparks.direction = Vector2(0.0, -1.0)
	_sparks.spread = 75.0
	_sparks.initial_velocity_min = 220.0
	_sparks.initial_velocity_max = 430.0
	_sparks.gravity = Vector2(0.0, 520.0)
	_sparks.scale_amount_min = 3.0
	_sparks.scale_amount_max = 7.0
	_sparks.material = _additive()
	add_child(_sparks)
	# The floating lights: small gold points that rise slowly out of the box, some drifting to a side,
	# each in its own size, fading away.
	_floaters.emitting = false
	_floaters.amount = maxi(floater_count, 1)
	_floaters.lifetime = 2.4
	_floaters.randomness = 1.0
	_floaters.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_floaters.emission_rect_extents = Vector2(110.0, 8.0)
	_floaters.direction = Vector2(0.0, -1.0)
	_floaters.spread = 28.0
	_floaters.initial_velocity_min = floater_speed.x
	_floaters.initial_velocity_max = floater_speed.y
	_floaters.gravity = Vector2(0.0, -6.0)
	_floaters.scale_amount_min = floater_size.x
	_floaters.scale_amount_max = floater_size.y
	_floaters.color = Color(1.0, 0.86, 0.45, 1.0)
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	_floaters.color_ramp = fade
	_floaters.material = _additive()
	add_child(_floaters)


## The viewport with the chest, a camera and a light; transparent, so only the chest shows.
func _build_view() -> void:
	var holder := _holder
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(holder)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(viewport)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.68, 0.72)
	environment.ambient_light_energy = 0.5
	var world := WorldEnvironment.new()
	world.environment = environment
	viewport.add_child(world)
	_camera.fov = 32.0
	viewport.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	sun.light_energy = 0.9
	viewport.add_child(sun)
	# The light of the box itself: small and near the opening, so it lights the lid and the rim.
	_light.position = Vector3(0.0, 0.55, 0.0)
	_light.omni_range = 1.7
	_light.light_energy = 0.0
	viewport.add_child(_pivot)
	_pivot.add_child(_light)
	_pivot.add_child(_chest)
	_name.no_depth_test = true
	_name.hide()
	_pivot.add_child(_name)
	_use_model(DEFAULT_MODEL, Color.WHITE, Color.WHITE)
	_build_light_parts()


## What shows of the light on the model: a thin strip along the seam of the lid, and the glowing floor
## of the opened box.
func _build_light_parts() -> void:
	_seam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_seam_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var strip := BoxMesh.new()
	strip.size = Vector3(1.0, 0.012, 0.03)
	_seam.mesh = strip
	_seam.material_override = _seam_material
	_seam.position = Vector3(0.0, 0.5, 0.41)
	_seam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chest.add_child(_seam)
	var floor_mesh := QuadMesh.new()
	floor_mesh.size = Vector2(0.84, 0.58)
	_inside.mesh = floor_mesh
	_inside.rotation_degrees.x = -90.0
	_inside.position = Vector3(0.0, 0.452, 0.0)
	_inside_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_inside_material.emission_enabled = true
	_inside_material.emission_energy_multiplier = 0.0
	_inside_material.albedo_color = warm_color
	_inside_material.emission = warm_color
	_inside.material_override = _inside_material
	_inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inside.visible = false
	_chest.add_child(_inside)
