class_name SkillWave
extends MeshInstance3D
## A crescent that a skill sends flying, used with a sword that has an element: a band in the look of the sword's own
## cuts (the material of its SwordCut), bent to an arc, with the sword's bits falling behind it. Local -Z is the way it
## flies and the node lies on the middle of its front edge; the skill moves it and says how old and how faded it is
## (fly), so it follows x2 and x3 and holds on Pause.

## Half the angle of the arc, in degrees, and how deep the band is at its middle, as a part of the arc's radius.
const HALF_ARC := 58.0
const DEPTH := 0.72
const COLUMNS := 32
## Age the band shows while it flies, as a part of the life of a cut: fresh, but no longer all white.
const FRESH := 0.16
## Seconds it takes to grow to its size, and the size it starts at.
const FORM_TIME := 0.07
const START_SIZE := 0.5
## Share of the flight's speed its bits keep, and how much of the width they come off.
const BIT_PUSH := 0.3
const BIT_SPAN := 0.62

## The bands made so far, by the width of the wave.
static var _bands: Dictionary[float, ArrayMesh] = {}

var width := 3.0
var _bits: GPUParticles3D
var _last_at := Vector3.INF
var _quiet := 0.0
var _clock := randf() * 50.0


## A wave of sword's look, width metres from tip to tip, over the ground at floor_y.
static func of(sword: SwordFx, across: float, floor_y: float) -> SkillWave:
	var wave := SkillWave.new()
	wave.name = "SkillWave"
	wave.width = across
	wave.mesh = _band(across)
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wave.material_override = sword.cut_material()
	var radius := _radius(across)
	ShaderParams.set_param(wave, &"cut_length", radius * deg_to_rad(HALF_ARC) * 2.0)
	ShaderParams.set_param(wave, &"band_width", radius * DEPTH)
	ShaderParams.set_param(wave, &"cut_end", 1.0)
	ShaderParams.set_param(wave, &"closed", 1.0)
	ShaderParams.set_param(wave, &"tint", Color(1, 1, 1, 0))
	ShaderParams.set_param(wave, &"seed", randf())
	ShaderParams.set_param(wave, &"floor_y", floor_y)
	wave._bits = sword.new_bits()
	wave.add_child(wave._bits)
	return wave


static func _radius(across: float) -> float:
	return across * 0.5 / sin(deg_to_rad(HALF_ARC))


static func _band(across: float) -> ArrayMesh:
	if _bands.has(across):
		return _bands[across]
	var radius := _radius(across)
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var rows := SwordCut.ROWS
	for c in COLUMNS + 1:
		var u := float(c) / COLUMNS
		var angle := deg_to_rad(lerpf(-HALF_ARC, HALF_ARC, u))
		for row in rows:
			var out := radius * (1.0 - DEPTH * (1.0 - row))
			verts.append(Vector3(sin(angle) * out, 0.0, radius - cos(angle) * out))
			uvs.append(Vector2(u, row))
	for c in COLUMNS:
		for r in rows.size() - 1:
			var a := c * rows.size() + r
			var b := a + rows.size()
			indices.append_array([a, b, a + 1, a + 1, b, b + 1])
	# Every point was laid down at once, at second 0 of the wave.
	var born := PackedVector2Array()
	born.resize(verts.size())
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = born
	arrays[Mesh.ARRAY_INDEX] = indices
	var band := ArrayMesh.new()
	band.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_bands[across] = band
	return band


## How big it is t seconds into its flight; the skill puts it on the scale of the node.
static func size_at(t: float) -> float:
	return lerpf(START_SIZE, 1.0, smoothstep(0.0, FORM_TIME, t))


## Shows it t seconds into its flight; fade is 1 while it flies and falls to 0 as it goes out.
func fly(t: float, fade: float) -> void:
	# The shaders age a cut by the clock. Its life is drawn out here with the clock, so it stays fresh while it flies.
	var seconds := maxf(t, 0.01)
	var life := seconds / lerpf(1.0, FRESH, clampf(fade, 0.0, 1.0))
	ShaderParams.set_param(self, &"clock", seconds)
	ShaderParams.set_param(self, &"life", life)
	ShaderParams.set_param(self, &"light_time", life * 0.6)
	_throw_bits(fade >= 1.0)


func _throw_bits(flying: bool) -> void:
	var at := global_position
	var delta := get_process_delta_time()
	if not flying or not is_visible_in_tree():
		_bits.emitting = false
	elif _last_at != Vector3.INF and delta > 0.0 and at.distance_squared_to(_last_at) > 0.0001:
		var side := global_basis.x.normalized() * width * 0.5 * BIT_SPAN
		SwordFxPart._set_motion(_bits, &"from_point", at - side)
		SwordFxPart._set_motion(_bits, &"to_point", at + side)
		SwordFxPart._set_motion(_bits, &"push", (at - _last_at) / delta * BIT_PUSH)
		_bits.emitting = ParticleBudget.has_room(get_tree(), 0, true)
	_last_at = at


func _process(delta: float) -> void:
	_clock += delta
	ShaderParams.set_param(_bits, &"clock", _clock)
	_quiet = 0.0 if _bits.emitting else _quiet + delta


## The last bits it threw are gone.
func is_done() -> bool:
	return _quiet >= _bits.lifetime


func active_particles() -> int:
	return roundi(_bits.amount * _bits.amount_ratio) if _bits.emitting else 0
