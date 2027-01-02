class_name BroodRibbon
extends MeshInstance3D
## A stroke of fire that runs out along a way: a hot line with a torn tail behind it, and flames that spring up along it as
## it passes. It cools, is torn apart from its tail on, and the line goes last. A claw mark, the stroke of a tail, a
## stretch of a flight, a line between two eggs. Only a picture. Runs on arena time.
##     BroodRibbon.arc(level, middle, way, 7.0, -170.0, look, 2.0, 0.8).timed(0.2, 0.1, 0.4).with_flames(24, 1.6)

const FIRE := preload("res://art/materials/brood_queen_ribbon.tres")
const LINK := preload("res://art/materials/brood_queen_link.tres")
const VEIL := preload("res://art/materials/brood_queen_veil.tres")
const FLAME := preload("res://art/materials/brood_queen_flame.tres")
## Metres from one bend to the next.
const STEP := 0.55
const FOREVER := 1000000.0
## Where the hot line lies in an arc: near its outer edge, the tail to the inside.
const OUTSIDE := 0.16

var _wait := 0.0
var _swing := 0.15
var _hold := 0.1
var _fade := 0.35
var _age := 0.0
var _grows_from := 1.0
var _points := PackedVector3Array()
var _look: DemonFxLook
var _flames: MultiMeshInstance3D
## It holds for as long as all of these stand.
var _held_by: Array[Node3D] = []


## hot: where the hot line lies, 0 on its left edge to 1 on its right one.
static func along(parent: Node, points: PackedVector3Array, look: DemonFxLook, width: float, height: float, hot: float = 0.5, blunt: float = 0.0) -> BroodRibbon:
	CoopMode.echo(&"brood_ribbon", &"along", [parent, points, look, width, height, hot, blunt])
	var middle := points[points.size() / 2]
	var own := PackedVector3Array()
	for point in points:
		own.append(point - middle)
	var made := _lay(parent, middle, own, width, height, hot, blunt, look)
	CoopMode.track(made)
	return made


## Round a middle, from the left of way to its right, or back with a negative arc. radius is that of its hot line. blunt
## keeps its ends that wide, for a whole ring.
static func arc(parent: Node, middle: Vector3, way: Vector3, radius: float, arc_deg: float, look: DemonFxLook, width: float, height: float, blunt: float = 0.0) -> BroodRibbon:
	CoopMode.echo(&"brood_ribbon", &"arc", [parent, middle, way, radius, arc_deg, look, width, height, blunt])
	var points := PackedVector3Array()
	var steps := maxi(6, ceili(deg_to_rad(absf(arc_deg)) * radius / STEP))
	for i in steps + 1:
		points.append(way.rotated(Vector3.UP, deg_to_rad(arc_deg) * (0.5 - float(i) / steps)) * radius)
	# It sits on the middle it was drawn round, so that it can grow out of there.
	var made := _lay(parent, middle, points, width, height, OUTSIDE if arc_deg > 0.0 else 1.0 - OUTSIDE, blunt, look)
	CoopMode.track(made)
	return made


static func _lay(parent: Node, at: Vector3, points: PackedVector3Array, width: float, height: float, hot: float, blunt: float, look: DemonFxLook) -> BroodRibbon:
	var ribbon := BroodRibbon.new()
	ribbon.name = "Ribbon"
	ribbon._points = points
	ribbon._look = look
	ribbon.mesh = BroodShapes.band(points, width, height, hot, blunt)
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbon.extra_cull_margin = 2.0
	parent.add_child(ribbon)
	ribbon.global_position = at
	ribbon._wear(FIRE)
	ribbon._show()
	return ribbon


func _wear(material: Material) -> void:
	material_override = material
	_look.paint(self)
	var metres := 0.0
	for i in _points.size() - 1:
		metres += _points[i].distance_to(_points[i + 1])
	ShaderParams.set_param(self, &"metres", metres)


## Game seconds it runs out in, stands, and takes to be torn apart.
func timed(swing: float, hold: float, fade: float) -> BroodRibbon:
	CoopMode.refine(self, &"timed", [swing, hold, fade])
	_swing = maxf(swing, 0.02)
	_hold = hold
	_fade = maxf(fade, 0.05)
	_show()
	return self


## Begins so many game seconds from now.
func after(seconds: float) -> BroodRibbon:
	CoopMode.refine(self, &"after", [seconds])
	_wait = seconds
	_show()
	return self


## Flames up to tall metres that spring up along it as it runs by, the tallest in the middle, bent the way it goes.
func with_flames(count: int, tall: float) -> BroodRibbon:
	CoopMode.refine(self, &"with_flames", [count, tall])
	_flames = BroodFire.bed(count, FLAME)
	add_child(_flames)
	_look.paint(_flames)
	var last := _points.size() - 1
	for i in count:
		var t := (i + randf_range(0.2, 0.8)) / count
		var place := t * last
		var step := mini(int(place), last - 1)
		var on := (_points[step + 1] - _points[step]).normalized()
		var at := _points[step].lerp(_points[step + 1], place - step) + on.cross(Vector3.UP) * randf_range(-0.2, 0.2)
		var high := tall * (0.35 + 0.65 * sin(PI * t)) * randf_range(0.6, 1.1)
		BroodFire.set_flame(_flames, i, at, Vector3.UP + on * randf_range(0.2, 0.6), high, high * randf_range(0.6, 0.95), randf_range(0.5, 1.0), t)
	_show()
	return self


## Air instead of fire, growing out from a share of its size.
func as_veil(from: float) -> BroodRibbon:
	CoopMode.refine(self, &"as_veil", [from])
	_wear(VEIL)
	_grows_from = from
	_show()
	return self


## A thin line, hot over more of its width and hardly torn, for what is to be seen from afar.
func as_line() -> BroodRibbon:
	CoopMode.refine(self, &"as_line", [])
	_wear(LINK)
	_show()
	return self


## A thin line that stands for as long as all of these do.
func held_by(posts: Array[Node3D]) -> BroodRibbon:
	CoopMode.refine(self, &"held_by", [posts])
	as_line()
	_held_by = posts
	_hold = FOREVER
	return self


## Is torn apart now.
func let_go() -> void:
	CoopMode.refine(self, &"let_go", [])
	_hold = minf(_hold, maxf(0.0, _age - _wait - _swing))
	_held_by.clear()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if not _held_by.is_empty() and not _held_by.all(func(post: Variant) -> bool: return is_instance_valid(post) and post.get(&"is_dead") != true):
		let_go()
	if _age >= _wait + _swing + _hold + _fade:
		queue_free()
		return
	_show()


func _show() -> void:
	var seconds := _age - _wait
	visible = seconds >= 0.0
	if not visible:
		return
	var share := minf(seconds / _swing, 1.0)
	var apart := clampf((seconds - _swing - _hold) / _fade, 0.0, 1.0)
	ShaderParams.set_param(self, &"share", share)
	ShaderParams.set_param(self, &"cooled", clampf((seconds - _swing) / maxf(_hold + _fade, 0.05), 0.0, 1.0))
	ShaderParams.set_param(self, &"apart", apart)
	ShaderParams.set_param(self, &"clock", _age)
	if _flames != null:
		ShaderParams.set_param(_flames, &"lit", share)
		ShaderParams.set_param(_flames, &"power", maxf(1.0 - 0.7 * smoothstep(0.1, 0.95, apart), 0.01))
		ShaderParams.set_param(_flames, &"tear", lerpf(0.36, 1.2, smoothstep(0.0, 1.0, apart)))
		ShaderParams.set_param(_flames, &"clock", _age)
	if _grows_from < 1.0:
		var grown := 1.0 - pow(1.0 - clampf(seconds / (_swing + _hold + _fade), 0.0, 1.0), 2.0)
		var size := lerpf(_grows_from, 1.0, grown)
		scale = Vector3(size, 1.0 - grown * 0.5, size)
