extends Node3D
## Slash marks of the Fox Commander combo: one flat band of sword energy per combo hit, lying level on the
## sword's hit area, so what the mark covers is what the swing hits, and it looks the same size whichever
## way the fox faces under the raised camera. Every mark is an arc on the edge of the hit area
## (EDGE_INSET inside sword_range from the fox, across the hit's arc, the whole circle for the spin), swept the way the
## blade went. Each band
## runs band_depth metres in toward the fox, with glow_margin metres of glow past its edge (both set in the
## material; further out to the shader's outer shell when it has one), MARK_HEIGHT above the fox's feet. The Blender ribbons (the sword swept over each clip) are read
## once for the way the blade swept round the fox and the clip frame it passed each point (UV2.x), so the
## shader opens the band right behind the blade. The commander passes the hit area in with set_hit_shape.
## The melee clips key each mark's visible and trail_time (on its own material copy), so this script only
## gives each mark its life, frames and opacity.
## "Reduce flashing" (setting reduce_flash) hides the bright white trails through the shader's
## opacity instead of visible, which the clips would set back on the next hit.
## Once the blade has passed the end of a mark, the mark fades out smoothly over trail_duration seconds
## (the shader's linger, set here) instead of vanishing with the swing. The next melee clip hides the
## ribbon of the hit before it at once; the script catches that and lets the fade run to its end.
## A mark is drawn in the world, not on the fox: once the blade starts cutting it, it stays where it was
## cut while the fox moves on or turns, and goes back onto the fox for its next swing.
## Skills reuse the melee clips, so the commander hides the trails the same way while a skill runs
## (set_skill_hidden); the trails belong to the plain sword combo only. A mark a plain swing left on
## screen when a skill cuts in is handed to a copy that stays in the world and fades out on its own
## (_hand_off_marks), so the skill does not wipe it; the skill's clips key only the originals. When they come back, a ribbon
## the skill's clip swung stays see-through until a plain swing starts it again: the skill's clip
## still blends into the swing's for a moment and would key its own ribbon on.
## The trails stay out of the hit flash: its overlay would draw the whole ribbon in flat white,
## ignoring the shader's fade, so a hit during a slash showed a pale disc round the commander.

## Share of the tip's whole path dropped at each end of a swing, where the blade barely moves (the wind-up
## hold and the follow-through settle), so the band covers the cut only. Columns of the rebuilt band.
const STILL_TRIM := 0.05
const MARK_COLUMNS := 64
## The finisher's mark spans the finisher's arc, the spin's goes all the way round.
const FINISHER_MARK := &"VFX_SlashTrail_M3_Finisher"
const SPIN_MARK := &"VFX_SlashTrail_M3_Spin"
## Height above the fox's feet the marks lie at: low, on the bodies the swing hits, so a mark reads as the
## ground it covers under the raised camera.
const MARK_HEIGHT := 0.5
## Metres the outer edge of a mark sits inside the reach, so its bright edge and glow stay on the hit area.
const EDGE_INSET := 0.3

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

## Seconds a mark takes to fade out once the blade has passed its end.
@export var trail_duration := 0.4

var _reduce_flash := false
var _skill_hidden := false
## Copies of marks handed off when a skill cut in: {"mesh": the copy, "fade": 0..1 of its fade done}.
var _leftovers: Array[Dictionary] = []
var _weapon_id: StringName = BASE_WEAPON
## Per ribbon: {"time": last trail_time, "fade": 0..1 of the fade done or -1 while the mark is full,
## "shown": the clip has it visible, "linger": the opacity last sent to the shader, "pinned": it stays in
## the world instead of on the fox, "rest": its place on the fox,
## "blocked": left over from a skill's clip, see-through until its next swing,
## "done": faded out for this swing, kept dark until the clip starts the swing again}.
var _ribbons: Dictionary = {}
## The sword's hit area the marks lie on: its reach, and its arc for the plain hits and the finisher.
var _reach := 2.2
var _arc_deg := 90.0
var _finisher_arc_deg := 90.0
var _finisher_reach := 2.2
## Per mark: the blade's path read from its Blender ribbon (see _blade_path).
var _paths: Dictionary = {}


func _ready() -> void:
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	# The first write copies the shared material for each ribbon, so the clips can key trail_time
	# per ribbon. Each ribbon states its own life in its "trail_life" metadata.
	for mesh in find_children("*", "GeometryInstance3D", true, false):
		if mesh is MeshInstance3D:
			_paths[mesh] = _blade_path((mesh as MeshInstance3D).mesh)
			_build_mark(mesh as MeshInstance3D)
		if mesh.has_meta(&"trail_life"):
			ShaderParams.set_param(mesh as GeometryInstance3D, &"life", float(mesh.get_meta(&"trail_life")))
			ShaderParams.set_param(mesh as GeometryInstance3D, &"linger", 0.0)
			_ribbons[mesh] = {"time": -1000.0, "fade": -1.0, "shown": false, "linger": 0.0, "pinned": false,
				"rest": (mesh as Node3D).transform, "blocked": false, "blocked_at": -1000.0, "done": false}
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	var run_state := get_tree().get_first_node_in_group(&"run_state")
	if run_state != null and run_state.get(&"equipped_weapon") is StringName:
		_weapon_id = run_state.get(&"equipped_weapon")
	_apply_palette()
	_apply()
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)


## Lays the marks on the sword's hit area: reach metres from the fox (finisher_reach for the third hit's
## marks, reach when not given), across arc_deg for the plain hits and finisher_arc_deg for the finisher.
## Rebuilds them only when it changed.
func set_hit_shape(reach: float, arc_deg: float, finisher_arc_deg: float, finisher_reach := -1.0) -> void:
	if finisher_reach <= 0.0:
		finisher_reach = reach
	if is_equal_approx(reach, _reach) and is_equal_approx(arc_deg, _arc_deg) \
			and is_equal_approx(finisher_arc_deg, _finisher_arc_deg) and is_equal_approx(finisher_reach, _finisher_reach):
		return
	_reach = reach
	_finisher_reach = finisher_reach
	_arc_deg = arc_deg
	_finisher_arc_deg = finisher_arc_deg
	for mesh: MeshInstance3D in _paths:
		_build_mark(mesh)


## Builds the flat band of one mark on the hit area, timed by the frames the blade swept round the fox.
func _build_mark(ribbon: MeshInstance3D) -> void:
	var path: Dictionary = _paths.get(ribbon, {})
	if path.is_empty():
		return
	var material := ribbon.material_override as ShaderMaterial
	var depth := _material_float(material, &"band_depth", 0.95)
	var margin := _material_float(material, &"glow_margin", 0.15)
	# The band reaches out past the edge far enough for the shader's outer shell too.
	if _material_float(material, &"shell_alpha", 0.0) > 0.0:
		margin = maxf(margin, _material_float(material, &"shell_gap", 0.0) + _material_float(material, &"shell_width", 0.0))
	var sweep := _sweep(path.tip)
	var name_id := StringName(ribbon.name)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	for i in MARK_COLUMNS + 1:
		var t := float(i) / MARK_COLUMNS
		var span := TAU if name_id == SPIN_MARK else deg_to_rad(_finisher_arc_deg if name_id == FINISHER_MARK else _arc_deg)
		var from: float = float(sweep.start) if name_id == SPIN_MARK else -float(sweep.way) * span * 0.5
		var angle: float = from + float(sweep.way) * span * t
		var out := Vector3(sin(angle), 0.0, cos(angle))
		var reach := _finisher_reach if name_id == SPIN_MARK or name_id == FINISHER_MARK else _reach
		var edge := out * maxf(reach - EDGE_INSET, 0.1)
		var inward := -out
		edge.y = MARK_HEIGHT
		var frame := _frame_at(sweep.progress, path.frame, t)
		for row: float in [-margin, 0.0, depth]:
			verts.append(edge + inward * row)
			uvs.append(Vector2(t, row))
			uv2s.append(Vector2(frame / 100.0, 0.0))
	var indices := PackedInt32Array()
	for i in MARK_COLUMNS:
		for r in 2:
			var a0 := i * 3 + r
			var b0 := a0 + 3
			indices.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_INDEX] = indices
	var band := ArrayMesh.new()
	band.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	ribbon.mesh = band
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ShaderParams.set_param(ribbon, &"frame_from", float(path.frame[0]))
	ShaderParams.set_param(ribbon, &"frame_to", float(path.frame[path.frame.size() - 1]))


## How the blade tip swept round the fox, seen from above: "way" 1 when it turned toward +X (the fox's
## left), -1 toward -X; "start" the angle it started at (0 straight ahead, along +Z); "progress" the share
## of the turn done at each point of the path (0 to 1, never going back).
static func _sweep(tips: PackedVector3Array) -> Dictionary:
	var angles := PackedFloat32Array()
	for p in tips:
		var angle := atan2(p.x, p.z)
		if not angles.is_empty():
			angle = angles[angles.size() - 1] + wrapf(angle - angles[angles.size() - 1], -PI, PI)
		angles.append(angle)
	var turn := angles[angles.size() - 1] - angles[0]
	var way := 1.0 if turn >= 0.0 else -1.0
	var progress := PackedFloat32Array()
	var furthest := 0.0
	for angle in angles:
		furthest = maxf(furthest, clampf((angle - angles[0]) / turn, 0.0, 1.0) if absf(turn) > 0.001 else 0.0)
		progress.append(furthest)
	return {"way": way, "start": angles[0], "progress": progress}


static func _material_float(material: ShaderMaterial, param: StringName, fallback: float) -> float:
	var value: Variant = material.get_shader_parameter(param) if material != null else null
	return float(value) if value != null else fallback


## The blade's tip and hilt (the ribbon's outer and inner rows, UV.y 0 and 1) per clip frame, cut to the part
## of the swing that moves, with t the share of the tip's path covered so far (0 to 1). Empty when the
## ribbon is not a swept grid.
static func _blade_path(mesh: Mesh) -> Dictionary:
	if mesh == null or mesh.get_surface_count() == 0:
		return {}
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uv2s: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	if uvs.size() != verts.size() or uv2s.size() != verts.size():
		return {}
	var tips := {}
	var hilts := {}
	var frames := {}
	for i in verts.size():
		var column := snappedf(uvs[i].x, 0.0001)
		if uvs[i].y < 0.001:
			tips[column] = verts[i]
			frames[column] = uv2s[i].x * 100.0
		elif uvs[i].y > 0.999:
			hilts[column] = verts[i]
	var columns := tips.keys().filter(func(c: float) -> bool: return hilts.has(c))
	columns.sort()
	if columns.size() < 4:
		return {}
	var run := PackedFloat32Array([0.0])
	for i in range(1, columns.size()):
		run.append(run[i - 1] + (tips[columns[i]] as Vector3).distance_to(tips[columns[i - 1]]))
	var total := run[run.size() - 1]
	if total <= 0.001:
		return {}
	var first := 0
	while first < columns.size() - 2 and run[first + 1] <= total * STILL_TRIM:
		first += 1
	var last := columns.size() - 1
	while last > first + 1 and run[last - 1] >= total * (1.0 - STILL_TRIM):
		last -= 1
	var span := maxf(run[last] - run[first], 0.001)
	var path := {"t": PackedFloat32Array(), "tip": PackedVector3Array(), "hilt": PackedVector3Array(), "frame": PackedFloat32Array()}
	for i in range(first, last + 1):
		path.t.append((run[i] - run[first]) / span)
		path.tip.append(tips[columns[i]])
		path.hilt.append(hilts[columns[i]])
		path.frame.append(frames[columns[i]])
	return path


## The clip frame the blade passed the share t of its cut, between the frames either side.
static func _frame_at(ts: PackedFloat32Array, frames: PackedFloat32Array, t: float) -> float:
	for i in range(1, ts.size()):
		if t <= ts[i]:
			var gap := ts[i] - ts[i - 1]
			var w := (t - ts[i - 1]) / gap if gap > 0.0001 else 1.0
			return lerpf(frames[i - 1], frames[i], clampf(w, 0.0, 1.0))
	return frames[frames.size() - 1]


func _process(delta: float) -> void:
	_fade_leftovers(delta)
	if _skill_hidden:
		return
	for mesh: GeometryInstance3D in _ribbons:
		_track(mesh, _ribbons[mesh], delta)


## One ribbon: a new swing brings the full mark back; once the blade has passed its end (or the next hit's
## clip hides it first), the mark fades out smoothly over trail_duration seconds, kept up until it is gone.
func _track(mesh: GeometryInstance3D, state: Dictionary, delta: float) -> void:
	var time_now := _trail_time(mesh)
	var restarted: bool = time_now < float(state.time) - 0.001 and mesh.visible
	if state.blocked:
		# Measured against the swing time the skill left, not the last frame's: a swing that blends in
		# from the hit before winds trail_time back while the ribbon is still hidden.
		state.time = time_now
		if not (time_now < float(state.blocked_at) - 0.001 and mesh.visible):
			return
		restarted = true
		state.blocked = false
		_apply()
	if restarted:
		# The clip starts this ribbon's swing again: no trail is left over from the last one.
		state.fade = -1.0
		state.done = false
		_follow_fox(mesh, state)
	if time_now < float(state.time) - 0.001:
		# The clip went back to an earlier frame: a new swing, even before it keys the ribbon visible.
		state.done = false
	state.time = time_now
	if state.done:
		# Faded out already while the clip plays on (the finisher's runs long past its cut): the clip
		# keeps keying the ribbon visible, so without this the mark would light up and fade again.
		return
	if state.fade < 0.0:
		if mesh.visible:
			state.shown = true
			_set_linger(mesh, state, 1.0)
			if time_now >= _frame_param(mesh, &"frame_from"):
				_pin_to_world(mesh, state)
			if time_now >= _frame_param(mesh, &"frame_to"):
				state.fade = 0.0
		elif state.shown:
			# The next hit's clip hid the ribbon before its swing was over: fade it from here.
			state.fade = 0.0
	if state.fade < 0.0:
		return
	mesh.visible = true
	state.fade += delta / maxf(trail_duration, 0.01)
	_set_linger(mesh, state, 1.0 - smoothstep(0.0, 1.0, state.fade))
	if state.fade >= 1.0:
		_end_ribbon(mesh, state)


func _frame_param(mesh: GeometryInstance3D, param: StringName) -> float:
	var material := mesh.material_override as ShaderMaterial
	var value: Variant = material.get_shader_parameter(param) if material != null else null
	return float(value) if value != null else 0.0


## Leaves the mark where the fox was when the blade began to cut it: from then on it stays in the world
## while the fox moves or turns, until it has faded out.
func _pin_to_world(mesh: GeometryInstance3D, state: Dictionary) -> void:
	if state.pinned:
		return
	var placed := mesh.global_transform
	mesh.top_level = true
	mesh.global_transform = placed
	state.pinned = true


## Puts the mark back on the fox (its place in the trails scene) for its next swing.
func _follow_fox(mesh: GeometryInstance3D, state: Dictionary) -> void:
	if not state.pinned:
		return
	mesh.top_level = false
	mesh.transform = state.rest
	state.pinned = false


## The clip's current trail_time on the ribbon's own material; -1000 (not swung yet) until a clip sets it.
func _trail_time(mesh: GeometryInstance3D) -> float:
	var material := mesh.material_override as ShaderMaterial
	var value: Variant = material.get_shader_parameter(&"trail_time") if material != null else null
	return float(value) if value != null else -1000.0


func _end_ribbon(mesh: GeometryInstance3D, state: Dictionary) -> void:
	mesh.visible = false
	state.shown = false
	state.fade = -1.0
	state.done = true
	_follow_fox(mesh, state)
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
	if hidden:
		_hand_off_marks()
	for mesh: GeometryInstance3D in _ribbons:
		_end_ribbon(mesh, _ribbons[mesh])
	if not hidden:
		for mesh: GeometryInstance3D in _ribbons:
			mesh.visible = false
		for mesh: GeometryInstance3D in _ribbons:
			var state: Dictionary = _ribbons[mesh]
			state.time = _trail_time(mesh)
			state.blocked_at = state.time
			# A ribbon never swung has nothing left over to show.
			state.blocked = state.time > -999.0
	_apply()


func is_skill_hidden() -> bool:
	return _skill_hidden


## Number of handed-off marks still fading in the world.
func leftover_count() -> int:
	return _leftovers.size()


## Leaves a copy of every mark on screen where it lies, with its own material (the swing's current
## values), and lets it fade from where it was: a mark still being cut starts its fade now.
func _hand_off_marks() -> void:
	for mesh: GeometryInstance3D in _ribbons:
		var state: Dictionary = _ribbons[mesh]
		if not mesh.visible or float(state.linger) <= 0.0:
			continue
		var copy := mesh.duplicate(0) as GeometryInstance3D
		copy.name = String(mesh.name) + "_Leftover"
		copy.remove_meta(ShaderParams.OWNED_META)
		copy.material_override = (mesh.material_override as Material).duplicate()
		copy.top_level = true
		add_child(copy)
		copy.global_transform = mesh.global_transform
		copy.visible = true
		_leftovers.append({"mesh": copy, "fade": maxf(float(state.fade), 0.0)})


## Fades the handed-off marks out over trail_duration, like a mark left by its swing, then frees them.
func _fade_leftovers(delta: float) -> void:
	for i in range(_leftovers.size() - 1, -1, -1):
		var leftover := _leftovers[i]
		var copy: GeometryInstance3D = leftover.mesh
		if not is_instance_valid(copy):
			_leftovers.remove_at(i)
			continue
		leftover.fade = float(leftover.fade) + delta / maxf(trail_duration, 0.01)
		(copy.material_override as ShaderMaterial).set_shader_parameter(&"linger", 1.0 - smoothstep(0.0, 1.0, float(leftover.fade)))
		if float(leftover.fade) >= 1.0:
			copy.queue_free()
			_leftovers.remove_at(i)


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
	for mesh: GeometryInstance3D in _ribbons:
		var blocked := bool((_ribbons[mesh] as Dictionary).get("blocked", false))
		ShaderParams.set_param(mesh as GeometryInstance3D, &"opacity", 0.0 if blocked else opacity)
