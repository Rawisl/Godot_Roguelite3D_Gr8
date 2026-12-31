class_name AbyssBlade
extends MeshInstance3D
## The cut of an abyssal sword as a solid blade of force: a sickle swept round a point, or a lance straight ahead. Its
## bright tip runs along the stroke, embers fly off it the way it goes, and it breaks into flakes. Runs on arena time.

const LOOK := preload("res://art/materials/abyss_blade.tres")
const SOFT := preload("res://art/materials/abyss_soft_blade.tres")
## Degrees between two places embers leave the edge at.
const EMBER_STEP := 12.0

var _swing := 0.14
var _fade := 0.22
var _wait := 0.0
var _hold := 0.0
var _age := 0.0
var _clock := 0.0
## Followed when set, from this far off.
var _bearer: Node3D
var _from_bearer := Vector3.ZERO
var _embers := Callable()
var _breaks := Callable()


## Swept round middle over way, arc_deg wide, from the left to the right or back with a negative arc. lean turns its plane
## round way: 0 flat, 90 upright with its stroke coming down. turn moves the whole arc round in its own plane.
static func sweep(parent: Node, middle: Vector3, way: Vector3, radius: float, arc_deg: float, look: DemonFxLook,
		band: float = 1.4, thick: float = 0.45, lean: float = 0.0, swing: float = 0.14, turn: float = 0.0) -> AbyssBlade:
	CoopMode.echo(&"abyss_blade", &"sweep", [parent, middle, way, radius, arc_deg, look, band, thick, lean, swing, turn])
	var blade := _take(parent, middle, way, lean, look, swing)
	blade.rotate_object_local(Vector3.UP, deg_to_rad(turn))
	var deep := minf(band, radius * 0.72)
	if look.soft:
		blade.mesh = AbyssShapes.slash(radius, absf(arc_deg), minf(deep * 1.3, radius * 0.85), thick)
	else:
		blade.mesh = AbyssShapes.crescent(radius, absf(arc_deg), deep, thick, 0.6, signf(arc_deg))
	var side := signf(arc_deg)
	ShaderParams.set_param(blade, &"side", side)
	blade._show()
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	var steps := maxi(3, roundi(absf(arc_deg) / EMBER_STEP))
	for i in steps + 1:
		var angle := deg_to_rad(arc_deg) * (0.5 - float(i) / steps)
		points.append(blade.global_transform * (Vector3(sin(angle), 0.0, cos(angle)) * radius * 0.97))
		# Along the stroke, a little outward.
		ways.append((blade.global_basis * (Vector3(-cos(angle), 0.0, sin(angle)) * side + Vector3(sin(angle), 0.0, cos(angle)) * 0.35)).normalized())
	blade._embers = func(count: int, speed: float) -> void:
		AbyssSparks.throw_from(parent, AbyssSparks.Kind.EMBER, points, ways, count, look, speed)
	blade._breaks = func(count: int, speed: float) -> void:
		AbyssSparks.throw_from(parent, AbyssSparks.Kind.CHIP, points, ways, count, look, speed, 35.0)
	CoopMode.track(blade)
	return blade


## Straight from a point along way.
static func thrust(parent: Node, from: Vector3, way: Vector3, length: float, width: float, look: DemonFxLook,
		thick: float = 0.4, swing: float = 0.1) -> AbyssBlade:
	CoopMode.echo(&"abyss_blade", &"thrust", [parent, from, way, length, width, look, thick, swing])
	var blade := _take(parent, from, way, 0.0, look, swing)
	blade.mesh = AbyssShapes.spear(length, width * 1.25) if look.soft else AbyssShapes.lance(length, width, thick)
	ShaderParams.set_param(blade, &"side", 1.0)
	blade._show()
	blade._embers = func(count: int, speed: float) -> void:
		var points := PackedVector3Array()
		var ways := PackedVector3Array()
		for i in 7:
			points.append(from + way * length * (0.2 + 0.13 * i))
			ways.append((way + Vector3.UP * 0.2).normalized())
		AbyssSparks.throw_from(parent, AbyssSparks.Kind.EMBER, points, ways, count, look, speed)
	blade._breaks = func(count: int, speed: float) -> void:
		AbyssSparks.throw(parent, AbyssSparks.Kind.CHIP, from + way * length * 0.85, way, count, look, speed, 40.0, 0.3)
	CoopMode.track(blade)
	return blade


static func _take(parent: Node, at: Vector3, way: Vector3, lean: float, look: DemonFxLook, swing: float) -> AbyssBlade:
	var blade := AbyssPool.take(parent, AbyssBlade, look.soft) as AbyssBlade
	blade.name = "Blade"
	blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if blade.material_override == null:
		blade.material_override = SOFT if look.soft else LOOK
	blade.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)) * Basis(Vector3.BACK, deg_to_rad(lean)), at)
	blade._swing = maxf(swing, 0.02)
	blade._fade = 0.22
	blade._wait = 0.0
	blade._hold = 0.0
	blade._age = 0.0
	blade._bearer = null
	blade._embers = Callable()
	blade._breaks = Callable()
	look.paint(blade)
	ShaderParams.set_param(blade, &"seed", randf() * 40.0)
	ShaderParams.set_param(blade, &"waver", 0.0)
	ShaderParams.set_param(blade, &"tail", 1.1)
	return blade


## Seconds it takes to break up after the stroke.
func linger(seconds: float) -> AbyssBlade:
	CoopMode.refine(self, &"linger", [seconds])
	_fade = maxf(seconds, 0.05)
	return self


## Hangs in the air whole for so long before it breaks up.
func held(seconds: float) -> AbyssBlade:
	CoopMode.refine(self, &"held", [seconds])
	_hold = seconds
	ShaderParams.set_param(self, &"tail", 90.0)
	return self


## Waits so long before it is seen.
func after(seconds: float) -> AbyssBlade:
	CoopMode.refine(self, &"after", [seconds])
	_wait = seconds
	_show()
	return self


## Embers thrown off its edge as it goes.
func with_embers(count: int, speed: float = 7.0) -> AbyssBlade:
	CoopMode.refine(self, &"with_embers", [count, speed])
	if _embers.is_valid():
		_embers.call(count, speed)
	return self


## Chips of the blade itself, flung on the way it was going.
func with_chips(count: int, speed: float = 9.0) -> AbyssBlade:
	CoopMode.refine(self, &"with_chips", [count, speed])
	if _breaks.is_valid():
		_breaks.call(count, speed)
	return self


## Goes along with a body that moves.
func carried_by(body: Node3D) -> AbyssBlade:
	CoopMode.refine(self, &"carried_by", [body])
	_bearer = body
	_from_bearer = global_position - body.global_position
	return self


## Its rim trembles: the cut of something that is not quite there.
func wavering(metres: float) -> AbyssBlade:
	CoopMode.refine(self, &"wavering", [metres])
	ShaderParams.set_param(self, &"waver", metres)
	return self


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	if _wait > 0.0:
		_wait -= delta
		_show()
		return
	_age += delta
	if _age >= _swing + _hold + _fade:
		_bearer = null
		_embers = Callable()
		_breaks = Callable()
		AbyssPool.give_back(self)
		return
	if is_instance_valid(_bearer):
		global_position = _bearer.global_position + _from_bearer
	_show()


func _show() -> void:
	# Fast through the middle of the stroke.
	var share := clampf(_age / _swing, 0.0, 1.0)
	ShaderParams.set_param(self, &"share", 0.0 if _wait > 0.0 else 1.0 - (1.0 - share) * (1.0 - share))
	ShaderParams.set_param(self, &"fade", 1.0 - clampf((_age - _swing - _hold) / _fade, 0.0, 1.0))
	ShaderParams.set_param(self, &"clock", _clock)
