extends Node3D
## Slash marks of the Fox Commander combo: one flat crescent plane in front of the fox per combo hit, tilted
## along the way that hit cuts (SLASH_PLANES: pitch down, roll, size, place, sweep direction). They do not
## follow the sword. The Blender ribbons are only read for the clip frames the blade passed (frame_from,
## frame_to), which time the crescent's sweep, and are then replaced by the plane.
## The melee clips key each mark's visible and trail_time (on its own material copy), so this script only
## gives each mark its life, frames and opacity.
## "Reduce flashing" (setting reduce_flash) hides the bright white trails through the shader's
## opacity instead of visible, which the clips would set back on the next hit.
## After a slash a light trail stays on its ribbon (the shader's linger) instead of vanishing with the
## swing. The next melee clip hides the ribbon of the hit before it at once; the script catches that and
## fades the trail out over linger_fade_time instead. A trail nobody follows up (the combo ended) fades
## by itself linger_hold seconds after its swing stopped.
## Skills reuse the melee clips, so the commander hides the trails the same way while a skill runs
## (set_skill_hidden); the trails belong to the plain sword combo only.
## The trails stay out of the hit flash: its overlay would draw the whole ribbon in flat white,
## ignoring the shader's fade, so a hit during a slash showed a pale disc round the commander.

## How each mark stands in front of the fox (a fox faces +Z): pitch is how far its front edge tips down
## (negative), roll tilts it side to side, half is half its width in metres, at is where the middle of its
## front edge is, flip the way the crescent sweeps open (1 left to right, -1 right to left).
const SLASH_PLANES := {
	&"VFX_SlashTrail_M1_Chop": {"pitch": -45.0, "roll": 0.0, "half": 1.1, "at": Vector3(0.0, 1.5, 0.35), "flip": 1.0},
	&"VFX_SlashTrail_M2_Slice": {"pitch": -45.0, "roll": 35.0, "half": 1.25, "at": Vector3(0.0, 1.45, 0.35), "flip": -1.0},
	&"VFX_SlashTrail_M3_Finisher": {"pitch": -20.0, "roll": -30.0, "half": 1.5, "at": Vector3(0.0, 1.2, 0.3), "flip": 1.0},
	&"VFX_SlashTrail_M3_Spin": {"pitch": 0.0, "roll": 0.0, "half": 1.7, "at": Vector3(0.0, 0.9, 0.0), "flip": 1.0},
}
## The plane reaches this far past the crescent in wave space (as the Sword Wave's does): sideways from
## the middle, in front of the edge and behind it, each times half_width over the arc's half width.
const PLANE_SIDE := 1.35
const PLANE_FRONT := 0.45
const PLANE_TAIL := 2.6

## The marks take the colours of the equipped sword, as Whirlwind and Sword Wave do (the same palettes,
## tuned in art/materials/palettes/); the base sword's are used for a sword with none.
const BASE_WEAPON := &"sword_base"
@export var palettes: Dictionary = {
	&"sword_base": preload("res://art/materials/palettes/skill_palette_sword_base.tres"),
	&"frost": preload("res://art/materials/palettes/skill_palette_frost.tres"),
	&"chain_lightning": preload("res://art/materials/palettes/skill_palette_chain_lightning.tres"),
	&"burn": preload("res://art/materials/palettes/skill_palette_burn.tres"),
	&"rampage": preload("res://art/materials/palettes/skill_palette_rampage.tres"),
	&"swift": preload("res://art/materials/palettes/skill_palette_swift.tres"),
}

## Seconds a light trail takes to fade out when the next hit comes, and the longest it stays with
## no next hit after its swing.
@export var linger_fade_time := 0.18
@export var linger_hold := 1.0

var _reduce_flash := false
var _skill_hidden := false
var _weapon_id: StringName = BASE_WEAPON
## Per ribbon: {"time": last trail_time, "idle": seconds the swing has stood still, "fade": 0..1 of the
## fade done or -1 while the trail stays, "shown": the clip has it visible}.
var _ribbons: Dictionary = {}


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	# The first write copies the shared material for each ribbon, so the clips can key trail_time
	# per ribbon. Each ribbon states its own life in its "trail_life" metadata.
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		if mesh is MeshInstance3D and SLASH_PLANES.has(StringName(mesh.name)):
			_stand_plane(mesh as MeshInstance3D, SLASH_PLANES[StringName(mesh.name)])
		if mesh.has_meta(&"trail_life"):
			ShaderParams.set_param(mesh as GeometryInstance3D, &"life", float(mesh.get_meta(&"trail_life")))
			ShaderParams.set_param(mesh as GeometryInstance3D, &"linger", 0.0)
			_ribbons[mesh] = {"time": -1000.0, "idle": 0.0, "fade": -1.0, "shown": false, "linger": 0.0}
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	if run_state != null and run_state.get(&"equipped_weapon") is StringName:
		_weapon_id = run_state.get(&"equipped_weapon")
	_apply_palette()
	_apply()
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)


## Swaps the ribbon for its crescent plane, set the way SLASH_PLANES says, timed by the frames the ribbon
## was swept over.
func _stand_plane(ribbon: MeshInstance3D, spec: Dictionary) -> void:
	var frames := _frame_range(ribbon.mesh)
	var material := ribbon.material_override as ShaderMaterial
	var arc_half: float = float(material.get_shader_parameter(&"arc_half")) if material != null else 0.85
	var half: float = spec.half
	var scale_m := half / maxf(arc_half, 0.001)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0 * PLANE_SIDE * scale_m, (PLANE_FRONT + PLANE_TAIL) * scale_m)
	# Local -Z is the way the crescent opens: the node sits on the middle of its front edge.
	plane.center_offset = Vector3(0.0, 0.0, (PLANE_TAIL - PLANE_FRONT) * 0.5 * scale_m)
	ribbon.mesh = plane
	var basis := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, deg_to_rad(float(spec.pitch))) * Basis(Vector3.BACK, deg_to_rad(float(spec.roll)))
	ribbon.transform = Transform3D(basis, spec.at)
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ShaderParams.set_param(ribbon, &"half_width", half)
	ShaderParams.set_param(ribbon, &"frame_from", frames.x)
	ShaderParams.set_param(ribbon, &"frame_to", frames.y)
	ShaderParams.set_param(ribbon, &"sweep_flip", float(spec.flip))


## The clip frames the blade passed along a Blender ribbon: UV2.x times 100, smallest and largest.
static func _frame_range(mesh: Mesh) -> Vector2:
	if mesh == null or mesh.get_surface_count() == 0:
		return Vector2(0.0, 10.0)
	var uv2s: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	if uv2s.is_empty():
		return Vector2(0.0, 10.0)
	var low := INF
	var high := -INF
	for uv in uv2s:
		low = minf(low, uv.x * 100.0)
		high = maxf(high, uv.x * 100.0)
	return Vector2(low, high)


func _process(delta: float) -> void:
	if _skill_hidden:
		return
	for mesh: GeometryInstance3D in _ribbons:
		_track(mesh, _ribbons[mesh], delta)


## One ribbon: a new swing brings the full trail back; the clip hiding the ribbon, or a swing left
## alone for linger_hold, starts the fade of its light trail.
func _track(mesh: GeometryInstance3D, state: Dictionary, delta: float) -> void:
	var time_now := _trail_time(mesh)
	var swinging := not is_equal_approx(time_now, state.time)
	if swinging:
		state.idle = 0.0
		if time_now < state.time and mesh.visible:
			# The clip starts this ribbon's swing again: no trail is left over from the last one.
			state.fade = -1.0
	else:
		state.idle += delta
	state.time = time_now
	if mesh.visible and state.fade < 0.0:
		state.shown = true
		_set_linger(mesh, state, 1.0)
		if state.idle >= linger_hold:
			state.fade = 0.0
	elif state.shown and not mesh.visible and state.fade < 0.0:
		# The next hit's clip hid the ribbon: keep it up and fade it.
		mesh.visible = true
		state.fade = 0.0
	if state.fade >= 0.0:
		state.fade += delta / maxf(linger_fade_time, 0.01)
		_set_linger(mesh, state, 1.0 - clampf(state.fade, 0.0, 1.0))
		if state.fade >= 1.0:
			_end_ribbon(mesh, state)


## The clip's current trail_time on the ribbon's own material; -1000 (not swung yet) until a clip sets it.
func _trail_time(mesh: GeometryInstance3D) -> float:
	var material := mesh.material_override as ShaderMaterial
	var value: Variant = material.get_shader_parameter(&"trail_time") if material != null else null
	return float(value) if value != null else -1000.0


func _end_ribbon(mesh: GeometryInstance3D, state: Dictionary) -> void:
	mesh.visible = false
	state.shown = false
	state.fade = -1.0
	state.idle = 0.0
	_set_linger(mesh, state, 0.0)


func _set_linger(mesh: GeometryInstance3D, state: Dictionary, value: float) -> void:
	if is_equal_approx(state.linger, value):
		return
	state.linger = value
	ShaderParams.set_param(mesh, &"linger", value)


## Hides every trail while a skill plays a melee clip. When the skill ends the ribbons the clip
## turned on are hidden before the opacity comes back, so none of them shows up late; the next
## slash keys its own ribbon visible again.
func set_skill_hidden(hidden: bool) -> void:
	if hidden == _skill_hidden:
		return
	_skill_hidden = hidden
	for mesh: GeometryInstance3D in _ribbons:
		_end_ribbon(mesh, _ribbons[mesh])
	if not hidden:
		for mesh in find_children("*", "GeometryInstance3D", true, false):
			(mesh as GeometryInstance3D).visible = false
	_apply()


func is_skill_hidden() -> bool:
	return _skill_hidden


func _on_weapon_equipped(weapon_id: StringName) -> void:
	_weapon_id = weapon_id
	_apply_palette()


## Colours every mark with the equipped sword's palette.
func _apply_palette() -> void:
	var palette := (palettes.get(_weapon_id) if palettes.get(_weapon_id) is SkillPalette else palettes.get(BASE_WEAPON)) as SkillPalette
	if palette == null:
		return
	for mesh: GeometryInstance3D in _ribbons:
		ShaderParams.set_param(mesh, &"core_color", palette.core)
		ShaderParams.set_param(mesh, &"rim_color", palette.rim)
		ShaderParams.set_param(mesh, &"band_color", palette.band)
		ShaderParams.set_param(mesh, &"shard_color", palette.shard)
		ShaderParams.set_param(mesh, &"mid_color", palette.mid)
		ShaderParams.set_param(mesh, &"tail_color", palette.tail)


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true
		_apply()


func _apply() -> void:
	var opacity := 0.0 if _reduce_flash or _skill_hidden else 1.0
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		ShaderParams.set_param(mesh as GeometryInstance3D, &"opacity", opacity)
