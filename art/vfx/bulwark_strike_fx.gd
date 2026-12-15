extends MeshInstance3D
## World-locked ribbons. The boss drives the sweep from its hit window.
## One unshaded surface per effect, including the fading flecks.

enum Kind { SWEEP, THRUST, BREAK, SLAM }
const GOLD := Color(1.0, 0.46, 0.075)
const HOT := Color(1.0, 0.12, 0.025)
const EDGE := Color(1.0, 0.91, 0.61)
const FADE := 0.22
const BURST := 0.82

var kind: Kind
var progress := 0.0
var _reach := 0.0
var _arc := 0.0
var _width := 0.0
var _tint: Color
var _age := 0.0
var _geometry := ImmediateMesh.new()
var _opacity := 1.0


## size is the boss's own scale: ribbons, heights and flecks are drawn for a boss of size 1.
func setup(mode: Kind, origin: Vector3, forward: Vector3, stats: BossData, enraged: bool, size: float) -> void:
	kind = mode
	_tint = HOT if enraged else GOLD
	_reach = (stats.combo_slash_range if mode == Kind.SWEEP else stats.combo_stab_range) / size
	_arc = deg_to_rad(stats.combo_slash_arc_deg) * stats.combo_slash_sweep_sign
	_width = stats.combo_stab_width / size
	top_level = true
	global_transform = Transform3D(Basis.looking_at(forward, Vector3.UP, true).scaled(Vector3.ONE * size), origin)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _geometry
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	set_process(mode == Kind.BREAK)
	if mode == Kind.BREAK:
		_draw_effect()


func trace(fraction: float) -> void:
	progress = clampf(fraction, 0.01, 1.0)
	_draw_effect()


func trace_slam(fraction: float, landing: Vector3) -> void:
	_reach = landing.distance_to(global_position) / global_basis.get_scale().x
	trace(fraction)


func release_trail() -> void:
	set_process(true)


func _process(delta: float) -> void:
	_age += delta
	if _age >= (BURST if kind == Kind.BREAK else FADE):
		visible = false
		queue_free()
		return
	_draw_effect()


func _draw_effect() -> void:
	_geometry.clear_surfaces()
	_opacity = 0.35 if GameState.get_setting(&"reduce_flash", false) else 1.0
	_geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == Kind.BREAK:
		_draw_break()
	else:
		var fade := _age / FADE
		_opacity *= 1.0 - fade
		if kind == Kind.SLAM:
			_draw_slam(fade)
		elif kind == Kind.SWEEP:
			_arc_band(0.0, 1.08, _tint, 0.88, fade)
			_arc_band(0.07, 0.18, EDGE, 1.0, fade)
			_arc_band(0.34, 0.045, EDGE, 0.58, fade, 0.07)
			_arc_band(-0.07 - fade * 0.16, 0.04, _tint, 0.55, fade, 0.13)
			for i in 13:
				var t := progress - 0.045 * i
				if t <= 0.0:
					break
				var axis := Vector3.BACK.rotated(Vector3.UP, (0.5 - t) * _arc)
				var drift := (progress - t + fade) * 0.45
				var at := axis * (_reach + drift - 0.28 * (i % 3))
				at.y = 1.3 - 0.54 * t + sin(i * 3.7) * (0.12 + drift)
				var tangent := axis.cross(Vector3.UP) * signf(_arc)
				_diamond(at, at + tangent * (0.12 + (i % 4) * 0.06), Vector3.UP * 0.045, EDGE, 0.95)
		else:
			_draw_thrust(fade)
	_geometry.surface_end()


func _vertex(point: Vector3, color: Color, alpha: float) -> void:
	_geometry.surface_set_color(Color(color, alpha * _opacity))
	_geometry.surface_add_vertex(point)


func _diamond(a: Vector3, b: Vector3, side: Vector3, color: Color, alpha: float) -> void:
	var mid := a.lerp(b, 0.62)
	for sign_value in [-1.0, 1.0]:
		_vertex(a, color, 0.0)
		_vertex(mid + side * sign_value, color, alpha)
		_vertex(b, color, alpha * 0.85)


func _arc_band(inset: float, width: float, color: Color, alpha: float, fade: float, lag := 0.0) -> void:
	var head := progress - lag
	if head <= 0.0:
		return
	var tail := maxf(0.0, head - 0.8) + minf(head, 0.8) * fade * 0.88
	var prev := Vector3.ZERO
	var inner := Vector3.ZERO
	var opacity := 0.0
	for i in 29:
		var u := i / 28.0
		var t := lerpf(tail, head, u)
		var radial := Vector3.BACK.rotated(Vector3.UP, (0.5 - t) * _arc)
		var edge := radial * (_reach - inset) + Vector3.UP * (1.24 - 0.54 * t)
		var taper := sqrt(u) * (1.0 - smoothstep(0.83, 1.0, u))
		var inside := edge - (radial + Vector3.UP * 0.32) * width * taper
		var strength := alpha * u
		if i > 0:
			_vertex(prev, color, opacity)
			_vertex(inner, color, opacity * 0.12)
			_vertex(edge, color, strength)
			_vertex(edge, color, strength)
			_vertex(inner, color, opacity * 0.12)
			_vertex(inside, color, strength * 0.12)
		prev = edge
		inner = inside
		opacity = strength


## Profile of the overhead swing in the boss's locked facing plane.
## The outside edge continues down into the existing floor impact.
func _slam_path(t: float) -> Vector3:
	var scale_factor := _reach / 3.96
	var a := Vector3(-0.1, 3.25, -0.32)
	var b := Vector3(-0.2, 4.65, 1.65)
	var c := Vector3(-0.35, 3.2, 4.15)
	return a.bezier_interpolate(b, c, Vector3(0, 0.04, 3.96), t) * scale_factor


func _draw_slam(fade: float) -> void:
	var tail := maxf(0.0, progress - 0.83)
	tail = lerpf(tail, progress, fade)
	for layer in 5:
		var prev := Vector3.ZERO
		var inner := Vector3.ZERO
		var opacity := 0.0
		var wind := layer >= 3
		var color := EDGE if layer == 1 or wind else _tint
		for i in 25:
			var u := i / 24.0
			var t := lerpf(tail, progress, u)
			var center := _slam_path(t)
			var tangent := (_slam_path(t + 0.002) - center).normalized()
			var normal := tangent.cross(Vector3.RIGHT)
			var taper := sin(PI * u) * (0.5 + u)
			var edge := center
			var across := normal
			var width := 0.82
			var strength := 0.86 * sqrt(u)
			if wind:
				var side := 1.0 if layer == 3 else -1.0
				edge += Vector3.RIGHT * side * (0.26 + 0.44 * t + fade * 0.45)
				edge += normal * (0.18 + fade * 0.25)
				width = 0.075
				strength *= 0.65
			elif layer == 1:
				edge += normal * 0.035
				width = 0.16
			elif layer == 2:
				across = Vector3.RIGHT
				width = 0.48
				edge += across * taper * width * 0.5
			var inside := edge - across * width * taper
			if i > 0:
				_vertex(prev, color, opacity)
				_vertex(inner, color, opacity * 0.15)
				_vertex(edge, color, strength)
				_vertex(edge, color, strength)
				_vertex(inner, color, opacity * 0.15)
				_vertex(inside, color, strength * 0.15)
			prev = edge
			inner = inside
			opacity = strength
	for i in 12:
		var t := progress - 0.048 * i
		if t <= 0.0:
			break
		var drift := Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * (0.28 + fade * 0.65)
		var at := _slam_path(t) + drift
		var end := _slam_path(minf(t + 0.05, 1.0)) + drift
		_diamond(at, end, Vector3.RIGHT * 0.04, EDGE, 0.86)


func _draw_thrust(fade: float) -> void:
	# The mace travels on the boss's right, along the side of the telegraphed box.
	var tip := Vector3(-0.32 * _width, 1.28, _reach)
	var start := Vector3(-0.35 * _width, 1.46, _reach * lerpf(0.19, 0.88, fade))
	var spread := _width * (0.1 + sin(progress * PI) * 0.13)
	_diamond(start, tip, Vector3.RIGHT * spread, _tint, 0.8)
	_diamond(start, tip, Vector3.UP * spread, _tint, 0.68)
	_diamond(start, tip, Vector3.RIGHT * 0.075, EDGE, 1.0)
	for i in 8:
		var axis := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 8.0)
		var offset := axis * spread
		_diamond(start + offset, tip + offset * 0.28, axis * 0.045, EDGE, 0.7)
		var center := tip - Vector3.BACK * 0.25
		_diamond(center, center + axis * spread * 1.5, axis.cross(Vector3.BACK) * 0.05, _tint, 1.0)


func _draw_break() -> void:
	# Fragments fan out from the core, arc down and cool as the ground ring disperses.
	var t := _age / BURST
	_opacity *= 1.0 - smoothstep(0.3, 1.0, t)
	var core := Vector3(0, 2.1, 0.55)
	for i in 32:
		var axis := Vector3.BACK.rotated(Vector3.UP, i * 2.4)
		var velocity := axis * (1.6 + (i % 7) * 0.55) + Vector3.UP * (i % 9 - 2.0)
		var pos := core + velocity * _age - Vector3.UP * 9.8 * _age * _age
		if pos.y < 0.06:
			continue
		var tangent := axis.cross(Vector3.UP)
		var shard := i % 4 == 0
		var tint := Color(0.31, 0.2, 0.15) if shard else EDGE.lerp(_tint, t)
		_diamond(pos - (velocity - Vector3.UP * 19.6 * _age) * 0.085, pos,
			tangent * (0.14 if shard else 0.045), tint, 1.0)
	var radius := 2.8 * (1.0 - pow(1.0 - t, 3.0))
	for i in 48:
		var a := Vector3.BACK.rotated(Vector3.UP, TAU * i / 48.0)
		var b := a.rotated(Vector3.UP, TAU / 48.0)
		var outer := radius + 0.04
		var inner := maxf(0.0, radius - 0.4 * (1.0 - t))
		var lift := Vector3.UP * 0.055
		_vertex(a * outer + lift, _tint, 0.85)
		_vertex(b * outer + lift, _tint, 0.85)
		_vertex(a * inner + lift, _tint, 0.0)
		_vertex(a * inner + lift, _tint, 0.0)
		_vertex(b * outer + lift, _tint, 0.85)
		_vertex(b * inner + lift, _tint, 0.0)
