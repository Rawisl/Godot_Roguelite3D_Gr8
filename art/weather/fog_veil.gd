class_name FogVeil
extends Node
## Hides units lost in the fog: they fade out with the dither the fortress wall fades with, then nothing of them is
## drawn and Enemy.in_dark keeps their bars and markers away. Coming back they fade in again. The towers do not read
## in_dark, so they still shoot them.
##
## A mesh fades on private copies of its materials and gets its own back once it shows whole. One whose material
## cannot fade goes and comes at the middle of the fade.

const TOON_DITHER := preload("res://art/shaders/toon_dither.gdshader")
## The same for what takes no light.
const UNSHADED_DITHER := preload("res://art/shaders/unshaded_dither.gdshader")
## The toon shaders that cannot fade; toon_dither draws the same with their parameters.
const TOON_SOLID: Array[Shader] = [preload("res://art/shaders/toon.gdshader"), preload("res://art/shaders/toon_cloth_tint.gdshader")]
## Fades already, at its own dither_alpha.
const TOON_STEALTH := preload("res://art/shaders/toon_stealth.gdshader")

## Seconds a unit takes to fade out, or in again.
var fade_time := 0.4
## Units whose materials are copied in one frame, so that a fog taking many at once costs no long frame. The rest wait
## their turn as they were.
var copies_a_frame := 6

## Unit instance id -> {"unit", "shown": 0 gone to 1 whole, "goal": 0 or 1, "covered": whether its parts are taken,
## "parts": geometry instance id -> part, "added": the child watcher}. A part is {"layers", "looks": [[surface, -1 the override, its own material, the copy,
## the opacity it had]]}.
var _veiled: Dictionary = {}


## Whether the unit is gone or going.
func is_hiding(unit: Enemy) -> bool:
	var entry: Dictionary = _veiled.get(unit.get_instance_id(), {})
	return not entry.is_empty() and entry["goal"] == 0.0


## How much of the unit shows, from 0 to 1.
func shown_of(unit: Enemy) -> float:
	var entry: Dictionary = _veiled.get(unit.get_instance_id(), {})
	return entry.get("shown", 1.0)


func hide_unit(unit: Enemy) -> void:
	var id := unit.get_instance_id()
	if not _veiled.has(id):
		var added := func(node: Node) -> void: _cover_late.call_deferred(id, node)
		_veiled[id] = {"unit": unit, "shown": 1.0, "goal": 0.0, "covered": false, "parts": {}, "added": added}
		unit.child_entered_tree.connect(added)
		unit.tree_exiting.connect(restore_id.bind(id), CONNECT_ONE_SHOT)
	_veiled[id]["goal"] = 0.0
	unit.in_dark = true


## Gone without a fade, for one that comes into being where it cannot be seen.
func hide_unit_at_once(unit: Enemy) -> void:
	hide_unit(unit)
	var entry: Dictionary = _veiled[unit.get_instance_id()]
	_take_unit(entry)
	entry["shown"] = 0.0
	_apply_all(entry)


## Fades the unit in again, from wherever it is.
func show_unit(unit: Enemy) -> void:
	var entry: Dictionary = _veiled.get(unit.get_instance_id(), {})
	if not entry.is_empty():
		entry["goal"] = 1.0


func show_all() -> void:
	for entry: Dictionary in _veiled.values():
		entry["goal"] = 1.0


## The unit is whole and as it was, at once.
func restore_id(id: int) -> void:
	if not _veiled.has(id):
		return
	var entry: Dictionary = _veiled[id]
	_veiled.erase(id)
	for part_id: int in entry["parts"]:
		var geometry := instance_from_id(part_id) as GeometryInstance3D
		if geometry != null:
			_give_back(geometry, entry["parts"][part_id])
	if not is_instance_valid(entry["unit"]):
		return
	var unit := entry["unit"] as Enemy
	unit.in_dark = false
	if unit.child_entered_tree.is_connected(entry["added"]):
		unit.child_entered_tree.disconnect(entry["added"])
	if unit.tree_exiting.is_connected(restore_id):
		unit.tree_exiting.disconnect(restore_id)


func restore_all() -> void:
	for id: int in _veiled.keys():
		restore_id(id)


func _process(delta: float) -> void:
	step(delta)


## Moves every fade on by delta seconds.
func step(delta: float) -> void:
	var copies := copies_a_frame
	for id: int in _veiled.keys():
		var entry: Dictionary = _veiled[id]
		if not is_instance_valid(entry["unit"]):
			_veiled.erase(id)
			continue
		var goal: float = entry["goal"]
		var was: float = entry["shown"]
		if not entry["covered"] and goal != was:
			if copies <= 0:
				continue
			copies -= 1
			_take_unit(entry)
		var shown: float = goal if fade_time <= 0.0 else move_toward(was, goal, delta / fade_time)
		entry["shown"] = shown
		if goal == 1.0 and shown >= 1.0:
			restore_id(id)
			continue
		if goal == 1.0 and shown >= 0.5:
			(entry["unit"] as Enemy).in_dark = false
		# One that has gone for good costs nothing while it stays gone.
		if shown != was:
			_apply_all(entry)


func _apply_all(entry: Dictionary) -> void:
	for part_id: int in entry["parts"]:
		var geometry := instance_from_id(part_id) as GeometryInstance3D
		if geometry != null:
			_apply(geometry, entry["parts"][part_id], entry["shown"])


func _take_unit(entry: Dictionary) -> void:
	if not entry["covered"]:
		entry["covered"] = true
		_cover(entry["unit"], entry["parts"])


## An effect hung on a unit while it is veiled is veiled with the rest.
func _cover_late(unit_id: int, node: Variant) -> void:
	if _veiled.has(unit_id) and _veiled[unit_id]["covered"] and is_instance_valid(node):
		_cover(node, _veiled[unit_id]["parts"])
		_apply_all(_veiled[unit_id])


func _cover(node: Node, parts: Dictionary) -> void:
	var geometry := node as GeometryInstance3D
	if geometry != null and not parts.has(geometry.get_instance_id()):
		parts[geometry.get_instance_id()] = _take(geometry)
	for child in node.get_children():
		_cover(child, parts)


## Gives geometry copies that can fade of what it draws with; none when any of it cannot.
func _take(geometry: GeometryInstance3D) -> Dictionary:
	var part := {"layers": geometry.layers, "looks": []}
	if geometry.material_override != null:
		var copy := _fading(geometry.material_override)
		if copy != null:
			part["looks"].append([-1, geometry.material_override, copy, _opacity(copy)])
			geometry.material_override = copy
		return part
	var mesh_instance := geometry as MeshInstance3D
	if mesh_instance == null or mesh_instance.mesh == null:
		return part
	var looks: Array = []
	for surface in mesh_instance.mesh.get_surface_count():
		var copy := _fading(mesh_instance.get_active_material(surface))
		if copy == null:
			return part
		looks.append([surface, mesh_instance.get_surface_override_material(surface), copy, _opacity(copy)])
	for look: Array in looks:
		mesh_instance.set_surface_override_material(look[0], look[2])
	part["looks"] = looks
	return part


## A copy of the material that can fade, null when it has none.
static func _fading(material: Material) -> Material:
	var standard := material as StandardMaterial3D
	if standard != null:
		return _fading_standard(standard)
	var own := material as ShaderMaterial
	if own == null or own.shader == null:
		return null
	var fades := own.shader == TOON_STEALTH or DitherFade.can_fade(own)
	if not fades and not TOON_SOLID.has(own.shader):
		return null
	var copy := own.duplicate() as ShaderMaterial
	if own.has_meta(DitherFade.FADING_SHADER_META):
		copy.shader = own.get_meta(DitherFade.FADING_SHADER_META)
	elif not fades:
		copy.shader = TOON_DITHER
	copy.next_pass = null
	return copy


## One that blends already fades by its colour. A solid one is drawn with the dithering shaders instead: alpha hash
## leaves it whole on the Compatibility renderer. Null for what neither can draw.
static func _fading_standard(standard: StandardMaterial3D) -> Material:
	if standard.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA \
			or standard.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
		var blended := standard.duplicate() as StandardMaterial3D
		blended.next_pass = null
		return blended
	if standard.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or standard.vertex_color_use_as_albedo:
		return null
	var unshaded := standard.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED
	var made := ShaderMaterial.new()
	made.shader = UNSHADED_DITHER if unshaded else TOON_DITHER
	made.set_shader_parameter(&"albedo_color", standard.albedo_color)
	if standard.albedo_texture != null:
		made.set_shader_parameter(&"albedo_texture", standard.albedo_texture)
	if not unshaded and standard.emission_enabled:
		made.set_shader_parameter(&"glow", standard.emission)
		made.set_shader_parameter(&"glow_energy", standard.emission_energy_multiplier)
		if standard.emission_texture != null:
			made.set_shader_parameter(&"glow_texture", standard.emission_texture)
	return made


static func _opacity(material: Material) -> float:
	var standard := material as StandardMaterial3D
	if standard != null:
		return standard.albedo_color.a
	var value: Variant = (material as ShaderMaterial).get_shader_parameter(DitherFade.ALPHA_PARAM)
	return 1.0 if value == null else float(value)


func _apply(geometry: GeometryInstance3D, part: Dictionary, shown: float) -> void:
	var looks: Array = part["looks"]
	var drawn := shown > 0.0 if not looks.is_empty() else shown >= 0.5
	geometry.layers = part["layers"] if drawn else 0
	for look: Array in looks:
		var copy: Material = look[2]
		if copy is StandardMaterial3D:
			(copy as StandardMaterial3D).albedo_color.a = look[3] * shown
		else:
			(copy as ShaderMaterial).set_shader_parameter(DitherFade.ALPHA_PARAM, look[3] * shown)
	# The outline, the ice and the flash of a blow would stay whole over a body that fades. What the mesh is due comes
	# back with _give_back, as after any effect that borrows the slot.
	geometry.material_overlay = null


func _give_back(geometry: GeometryInstance3D, part: Dictionary) -> void:
	geometry.layers = part["layers"]
	for look: Array in part["looks"]:
		var surface: int = look[0]
		# Left alone when something else has changed it meanwhile.
		if surface < 0:
			if geometry.material_override == look[2]:
				geometry.material_override = look[1]
		elif (geometry as MeshInstance3D).get_surface_override_material(surface) == look[2]:
			(geometry as MeshInstance3D).set_surface_override_material(surface, look[1])
	if geometry.material_overlay == null:
		geometry.material_overlay = UnitMarkers.base_overlay(geometry)
