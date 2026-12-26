@tool
class_name LaserPillar
extends Node3D
## Look of a Hazard laser pillar, stacked from the parts of laser_pillar_parts.glb: the base, the
## core segment with the green orb, some body segments and the skull. Pillars only differ in how
## many body segments they have, so in height. HazardPillar drives it: set_charge() lights the orb,
## the eyes and the green line down the column, burst() flashes the orb as the beam leaves it.
## Visuals only.

const PARTS := preload("res://contents/assets/hazard/laser_pillar/laser_pillar_parts.glb")
const EMISSIVE := preload("res://contents/assets/hazard/laser_pillar/laser_pillar_emissive.png")
const BURST_SHADER := preload("res://art/shaders/laser_beam.gdshader")
const RUNE_SHADER := preload("res://art/shaders/laser_pillar_rune.gdshader")
const SMOKE_SHADER := preload("res://art/shaders/smoke_puff.gdshader")
const TOON_SHADER := preload("res://art/shaders/toon.gdshader")
## The white overlay enemies flash with when hit (HitReactionManager).
const HIT_FLASH := preload("res://art/materials/hit_flash.tres")
## Heights of the parts in the glb, in model metres.
const BASE_HEIGHT := 0.475
const CORE_HEIGHT := 0.24
const BODY_HEIGHT := 0.285
const TOP_HEIGHT := 0.71
## Orb centre above the foot, in model metres, and how far it stands out in front.
const ORB_HEIGHT := 0.555
const ORB_FORWARD := 0.2
## Model radius at the base, in model metres.
const MODEL_RADIUS := 0.43
const MAX_BODIES := 12

@export_range(0, MAX_BODIES) var body_count: int = 0:
	set(value):
		body_count = clampi(value, 0, MAX_BODIES)
		if is_inside_tree():
			_build()
@export var model_scale := 1.8:
	set(value):
		model_scale = maxf(value, 0.1)
		if is_inside_tree():
			_build()
## Extra width over model_scale, so the pillar reads as a sturdy tower from the top-down camera.
@export var width_scale := 1.4:
	set(value):
		width_scale = maxf(value, 0.1)
		if is_inside_tree():
			_build()
## Colours of the Hazard realm: a violet glow while idle that turns to the warning pink-red of
## the pillars as it charges, and a cool tint over the bone and iron.
@export var idle_color := Color("#9a7bff")
@export var charge_color := Color("#ff4d6d")
@export var body_tint := Color(0.78, 0.74, 0.92)
@export var inner_color := Color("#2a2340")
## Replaces the model's own texture when set (a map's colours).
@export var diffuse: Texture2D
@export var smoke_light := Color(0.85, 0.8, 0.95, 0.95)
@export var smoke_dark := Color(0.45, 0.4, 0.6, 0.0)
## Glow of the orb and eyes when idle, and at the peak of the charge.
@export var idle_glow := 1.2
@export var charged_glow := 9.0

var _stack: Node3D
var _core_material: ShaderMaterial
var _eye_material: ShaderMaterial
var _rune: MeshInstance3D
var _burst: MeshInstance3D
var _charge := 0.0
var _tint_material: ShaderMaterial
var _flash: Tween
var _pop: Tween
## True once shattered: only the base and the skull are left.
var _broken := false


func _ready() -> void:
	_build()


## Scale that puts the orb at orb_height, so a beam fired level from there leaves the orb.
static func scale_for_orb(orb_height: float) -> float:
	return orb_height / ORB_HEIGHT


## Height of a pillar with `bodies` body segments at `scale`.
static func height_for(bodies: int, scale: float) -> float:
	return (BASE_HEIGHT + CORE_HEIGHT + BODY_HEIGHT * bodies + TOP_HEIGHT) * scale


func get_height() -> float:
	return height_for(body_count, model_scale)


func get_radius() -> float:
	return MODEL_RADIUS * model_scale * width_scale


## Charge glow, 0 (idle) to 1 (about to fire): orb, eyes and line.
func set_charge(progress: float) -> void:
	_charge = clampf(progress, 0.0, 1.0)
	var curve := _charge * _charge
	var color := idle_color.lerp(charge_color, curve)
	for material in [_core_material, _eye_material]:
		if material != null:
			material.set_shader_parameter(&"glow", color)
	if _core_material != null:
		_core_material.set_shader_parameter(&"glow_energy", lerpf(idle_glow, charged_glow, curve))
	if _eye_material != null:
		_eye_material.set_shader_parameter(&"glow_energy", lerpf(idle_glow, charged_glow * 0.6, curve))
	if _rune != null:
		ShaderParams.set_param(_rune, &"glow", _charge)
		ShaderParams.set_param(_rune, &"color", color)
	if _burst != null:
		ShaderParams.set_param(_burst, &"glow_color", color)


## The orb bursts as the beam leaves it: a glowing ball that swells and fades.
func burst() -> void:
	if _burst == null or not is_inside_tree():
		return
	# Held in a local: shatter() may rebuild the pillar while this runs and drop _burst.
	var ball := _burst
	ball.scale = Vector3.ONE * 0.15
	ball.visible = true
	ShaderParams.set_param(ball, &"fade", 1.0)
	if _pop != null:
		_pop.kill()
	_pop = create_tween()
	_pop.tween_property(ball, ^"scale", Vector3.ONE * 0.9 * model_scale, 0.25) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	_pop.parallel().tween_method(func(v: float) -> void: ShaderParams.set_param(ball, &"fade", v), 1.0, 0.0, 0.3)
	_pop.tween_callback(func() -> void:
		if is_instance_valid(ball):
			ball.visible = false)


## Flashes white like an enemy hit: `blinks` short flashes over `seconds`. Off when the player
## turned on Reduce flashing.
func flash_hit(seconds: float = 0.3, blinks: int = 2) -> void:
	if _stack == null or not is_inside_tree():
		return
	# Looked up by path: this is a tool script, and an autoload name does not compile in the editor.
	var game_state := get_node_or_null(^"/root/GameState")
	if game_state != null and game_state.get_setting(&"reduce_flash", false) == true:
		return
	if _flash != null:
		_flash.kill()
	_flash = create_tween()
	var step := seconds / maxf(1.0, blinks * 2.0)
	for i in blinks:
		_flash.tween_callback(_set_flash.bind(true))
		_flash.tween_interval(step)
		_flash.tween_callback(_set_flash.bind(false))
		_flash.tween_interval(step)


func _set_flash(on: bool) -> void:
	if _stack == null:
		return
	for part in _stack.get_children():
		if part is MeshInstance3D and part != _rune:
			(part as MeshInstance3D).material_overlay = HIT_FLASH if on else null


## Bursts into smoke and, while the smoke hides it, turns into the broken pillar: the base with
## the skull sitting on it. Nothing glows any more.
func shatter() -> void:
	if _broken:
		return
	_charge = 0.0
	_spawn_smoke()
	if not is_inside_tree():
		_broken = true
		_build()
		return
	get_tree().create_timer(0.12, false).timeout.connect(func() -> void:
		_broken = true
		_build())


func is_broken() -> bool:
	return _broken


func _spawn_smoke() -> void:
	if not is_inside_tree():
		return
	var smoke := make_smoke()
	add_child(smoke)
	smoke.position.y = get_height() * 0.45
	smoke.emitting = true
	smoke.finished.connect(smoke.queue_free)


## The smoke burst of shatter(), not emitting yet. Also handed to the shader warm-up.
func make_smoke() -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.name = "ShatterSmoke"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.9 * model_scale
	smoke.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = SMOKE_SHADER
	smoke.material_override = material
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smoke.emitting = false
	smoke.amount = 40
	smoke.lifetime = 1.1
	smoke.one_shot = true
	smoke.explosiveness = 0.85
	smoke.local_coords = false
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var radius := get_radius()
	smoke.emission_box_extents = Vector3(radius * 0.8, get_height() * 0.4, radius * 0.8)
	smoke.direction = Vector3.UP
	smoke.spread = 70.0
	smoke.gravity = Vector3(0.0, 0.6, 0.0)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 2.6
	smoke.damping_min = 1.5
	smoke.damping_max = 2.5
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.4
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.6))
	grow.add_point(Vector2(1.0, 1.6))
	smoke.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, smoke_light)
	ramp.set_color(1, smoke_dark)
	ramp.add_point(0.15, Color(smoke_light.lerp(smoke_dark, 0.25), 0.9))
	smoke.color_ramp = ramp
	return smoke


## Builds the model now, out of the tree, for the shader warm-up to walk: the same meshes,
## materials and textures the pillars draw, plus the shatter smoke.
func build_for_warmup() -> void:
	_build()
	add_child(make_smoke())


## The materials this pillar draws with, for a caller that keeps them alive (see HazardRoom).
func get_materials() -> Array[Material]:
	var materials: Array[Material] = []
	for part in _stack.get_children() if _stack != null else []:
		if part is MeshInstance3D and (part as MeshInstance3D).material_override != null:
			var material := (part as MeshInstance3D).material_override
			if not materials.has(material):
				materials.append(material)
	return materials


func _build() -> void:
	for child in [_stack, _burst]:
		if child != null and is_instance_valid(child):
			child.queue_free()
	_tint_material = null
	if _flash != null:
		_flash.kill()
	if _pop != null:
		_pop.kill()
	_stack = Node3D.new()
	_stack.name = "Stack"
	_stack.scale = Vector3(model_scale * width_scale, model_scale, model_scale * width_scale)
	add_child(_stack)
	var parts := PARTS.instantiate()
	var y := 0.0
	_add_part(parts, "PillarBase", y)
	y += BASE_HEIGHT
	if _broken:
		# The skull dropped onto the base, a little tilted.
		var skull := _add_part(parts, "PillarTop", y - 0.05)
		skull.rotation = Vector3(deg_to_rad(8.0), deg_to_rad(15.0), deg_to_rad(-6.0))
		parts.free()
		_core_material = null
		_eye_material = null
		_rune = null
		_burst = null
		return
	var core := _add_part(parts, "PillarCore", y)
	y += CORE_HEIGHT
	for i in body_count:
		_add_part(parts, "PillarBody", y)
		y += BODY_HEIGHT
	var top := _add_part(parts, "PillarTop", y)
	parts.free()
	_add_inner_column(BASE_HEIGHT * 0.6, y + TOP_HEIGHT * 0.45)
	_core_material = _glow_material(core)
	_eye_material = _glow_material(top)
	var orb := Vector3(0.0, ORB_HEIGHT * model_scale, ORB_FORWARD * model_scale * width_scale)
	_burst = MeshInstance3D.new()
	_burst.name = "CoreBurst"
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 16
	sphere.rings = 8
	_burst.mesh = sphere
	var burst_material := ShaderMaterial.new()
	burst_material.shader = BURST_SHADER
	_burst.material_override = burst_material
	_burst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_burst.position = orb
	_burst.visible = false
	add_child(_burst)
	set_charge(_charge)


func _add_part(parts: Node, part_name: String, y: float) -> MeshInstance3D:
	var source := parts.find_child(part_name, true, false) as MeshInstance3D
	var mesh := MeshInstance3D.new()
	mesh.name = part_name
	mesh.mesh = source.mesh
	mesh.material_override = _tinted(source.mesh.surface_get_material(0))
	mesh.position.y = y
	_stack.add_child(mesh)
	return mesh


## The generated model is hollow between its iron bands, so a dark stone column with a green
## band down its front fills the middle.
func _add_inner_column(bottom: float, top: float) -> void:
	var column := MeshInstance3D.new()
	column.name = "InnerColumn"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.17
	cylinder.bottom_radius = 0.19
	cylinder.height = top - bottom
	cylinder.radial_segments = 10
	cylinder.rings = 1
	column.mesh = cylinder
	var stone := ShaderMaterial.new()
	stone.shader = TOON_SHADER
	stone.set_shader_parameter(&"albedo_color", inner_color)
	column.material_override = stone
	column.position.y = (top + bottom) * 0.5
	_stack.add_child(column)
	_rune = MeshInstance3D.new()
	_rune.name = "RuneLine"
	# A tube just outside the column; the shader lights only its front.
	var tube := CylinderMesh.new()
	tube.top_radius = 0.178
	tube.bottom_radius = 0.198
	tube.height = top - bottom
	tube.radial_segments = 24
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_rune.mesh = tube
	var rune_material := ShaderMaterial.new()
	rune_material.shader = RUNE_SHADER
	_rune.material_override = rune_material
	_rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rune.position = Vector3(0.0, (top + bottom) * 0.5, 0.0)
	_stack.add_child(_rune)


## Own copy of the part's material with the emissive map, so its glow can be driven alone. The map
## multiplies the glow, so only its glowing parts light up.
func _glow_material(part: MeshInstance3D) -> ShaderMaterial:
	var material := part.material_override.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"glow", idle_color)
	material.set_shader_parameter(&"glow_texture", EMISSIVE)
	part.material_override = material
	return material


## A toon material with the part's texture and body_tint over its colour, shared by every part of
## this pillar. Toon like the rest of the realm: a lit PBR material of its own compiled for seconds
## on the web build's first load.
func _tinted(source: Material) -> ShaderMaterial:
	if _tint_material == null:
		_tint_material = ShaderMaterial.new()
		_tint_material.shader = TOON_SHADER
		var standard := source as StandardMaterial3D
		if standard != null:
			_tint_material.set_shader_parameter(&"albedo_texture",
					diffuse if diffuse != null else standard.albedo_texture)
		_tint_material.set_shader_parameter(&"albedo_color", body_tint)
	return _tint_material
