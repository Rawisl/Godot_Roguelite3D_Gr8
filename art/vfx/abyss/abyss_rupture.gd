class_name AbyssRupture
extends Node3D
## Ground broken by a blow, in the order it would happen: the crack runs along the stroke, side cracks fork off it, light
## wells up through them, slabs tilt and stones fly as the crack reaches them, and where a move asks for it crystal is
## forced out of the crack along the push of the blow. Then it all cools, sinks and closes. Runs on arena time.
##     AbyssRupture.along(level, from, way, 6.0, look).with_stones(8, 10).with_crystals(5).smoulder(1.6)

const Footing := preload("res://entities/enemy/demon/demon_footing.gd")
const RIFT := preload("res://art/materials/abyss_rift.tres")
const GUSH := preload("res://art/materials/abyss_gush.tres")
const STONE := preload("res://art/materials/abyss_stone.tres")
const CRYSTAL := preload("res://art/materials/abyss_crystal.tres")
const SOFT_RIFT := preload("res://art/materials/abyss_soft_rift.tres")
const SOFT_GUSH := preload("res://art/materials/abyss_soft_gush.tres")
const SOFT_STONE := preload("res://art/materials/abyss_soft_stone.tres")
const SOFT_CRYSTAL := preload("res://art/materials/abyss_soft_crystal.tres")
## A soft crack is laid this much wider: the scorched and lit ground beside it is part of it.
const SOFT_WIDER := 3.4
const LIFT := 0.06
## Metres from one bend of a crack to the next.
const STEP := 0.55
const THROW_PULL := 15.0
const SINK_TIME := 0.45
## Seconds a slab takes to tilt up and a crystal to be forced out.
const SLAB_TIME := 0.1
const CRYSTAL_TIME := 0.13
## Seconds a crystal comes after the crack has reached its place: the ground opens first.
const CRYSTAL_WAIT := 0.1

## [where, second the crack gets there, way it runs, half its width there].
var _places: Array[Array] = []
var _look: DemonFxLook
var _weight := 1.0
var _age := 0.0
var _life := 1.2
var _glow := 0.8
var _height := 0.0
## The second its crystals break, never when below 0.
var _shatter_at := -1.0
## Its pieces wear materials of another ground: see made_of().
var _other_ground := false
var _rift: MeshInstance3D
var _gush: MeshInstance3D
var _slabs: MultiMeshInstance3D
var _rocks: MultiMeshInstance3D
var _crystals: MultiMeshInstance3D
## Per piece: slabs and crystals [resting transform, second it comes up], rocks [from, velocity, size, turn axis, second].
var _slab_facts: Array[Array] = []
var _crystal_facts: Array[Array] = []
var _rock_facts: Array[Array] = []
var _rift_tool: SurfaceTool
var _gush_tool: SurfaceTool


#region Laying it out
## One long crack from a point along way, run through in seconds.
static func along(parent: Node, from: Vector3, way: Vector3, length: float, look: DemonFxLook, weight: float = 1.0,
		seconds: float = 0.14) -> AbyssRupture:
	CoopMode.echo(&"abyss_rupture", &"along", [parent, from, way, length, look, weight, seconds])
	var rupture := _take(parent, from, look, weight)
	rupture._crack(from, way, length, 0.0, seconds, 0.34 * weight, 0.9)
	CoopMode.track(rupture)
	return rupture._finish()


## Cracks out of one point on all sides, or over spread_deg round way.
static func burst(parent: Node, middle: Vector3, radius: float, rays: int, look: DemonFxLook, weight: float = 1.0,
		way: Vector3 = Vector3.BACK, spread_deg: float = 360.0) -> AbyssRupture:
	CoopMode.echo(&"abyss_rupture", &"burst", [parent, middle, radius, rays, look, weight, way, spread_deg])
	var rupture := _take(parent, middle, look, weight)
	var is_round := spread_deg >= 360.0
	for i in rays:
		var turn := (i + randf_range(-0.25, 0.25)) / rays if is_round else (i + 0.5) / rays - 0.5
		var out := way.rotated(Vector3.UP, deg_to_rad(spread_deg) * turn)
		rupture._crack(middle, out, radius * randf_range(0.65, 0.95), 0.0, 0.16, 0.26 * weight, 0.6)
	CoopMode.track(rupture)
	return rupture._finish()


## Cracks out of one point like a web: rays on all sides, and jagged rounds of cracks from ray to ray.
static func web(parent: Node, middle: Vector3, radius: float, rays: int, look: DemonFxLook, weight: float = 1.0) -> AbyssRupture:
	CoopMode.echo(&"abyss_rupture", &"web", [parent, middle, radius, rays, look, weight])
	var rupture := _take(parent, middle, look, weight)
	var outs: Array[Vector3] = []
	for i in rays:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + randf_range(-0.22, 0.22)) / rays)
		outs.append(out)
		rupture._crack(middle, out, radius * randf_range(0.7, 1.0), 0.0, 0.2, 0.27 * weight, 0.45)
	for share: float in [0.36, 0.66]:
		for i in rays:
			# Here and there a piece of a round is missing.
			if randf() < 0.22:
				continue
			var from := middle + outs[i] * radius * share * randf_range(0.88, 1.08)
			var to := middle + outs[(i + 1) % rays] * radius * share * randf_range(0.88, 1.08)
			rupture._crack(from, (to - from).normalized(), from.distance_to(to), 0.2 * share, 0.06, 0.13 * weight, 0.0)
	CoopMode.track(rupture)
	return rupture._finish()


## No crack at all: only stones and crystal out of the ground at these points, for a blow that does not split it.
static func loose(parent: Node, points: PackedVector3Array, way: Vector3, look: DemonFxLook, weight: float = 1.0) -> AbyssRupture:
	CoopMode.echo(&"abyss_rupture", &"loose", [parent, points, way, look, weight])
	var rupture := _take(parent, points[0], look, weight)
	for i in points.size():
		rupture._places.append([points[i] * Vector3(1.0, 0.0, 1.0), 0.1 * i / points.size(), way, 0.15])
	rupture._show()
	rupture._rift.mesh = null
	rupture._gush.mesh = null
	CoopMode.track(rupture)
	return rupture


## Cracks from many points at once, each its own way: [from, way, length] in each.
static func from_places(parent: Node, starts: Array, look: DemonFxLook, weight: float = 1.0) -> AbyssRupture:
	CoopMode.echo(&"abyss_rupture", &"from_places", [parent, starts, look, weight])
	var middle: Vector3 = starts[0][0]
	var rupture := _take(parent, middle, look, weight)
	for start: Array in starts:
		rupture._crack(start[0], start[1], start[2], 0.0, 0.16, 0.24 * weight, 0.5)
	CoopMode.track(rupture)
	return rupture._finish()


static func _take(parent: Node, middle: Vector3, look: DemonFxLook, weight: float) -> AbyssRupture:
	var rupture := AbyssPool.take(parent, AbyssRupture, look.soft) as AbyssRupture
	rupture.name = "Rupture"
	rupture._build(look.soft)
	rupture._look = look
	rupture._weight = weight
	rupture._age = 0.0
	rupture._shatter_at = -1.0
	rupture._glow = 0.55 + 0.45 * weight
	rupture._life = rupture._glow + 0.5
	rupture._height = middle.y if Footing.is_raised(middle) else 0.0
	rupture.global_position = Vector3(0.0, rupture._height, 0.0)
	rupture._places.clear()
	rupture._slab_facts.clear()
	rupture._crystal_facts.clear()
	rupture._rock_facts.clear()
	if rupture._other_ground:
		rupture._other_ground = false
		rupture._gush.visible = true
		var stone := SOFT_STONE if look.soft else STONE
		for part: Array in [[rupture._slabs, stone], [rupture._rocks, stone], [rupture._crystals, SOFT_CRYSTAL if look.soft else CRYSTAL],
				[rupture._rift, SOFT_RIFT if look.soft else RIFT]]:
			(part[0] as Node).remove_meta(ShaderParams.OWNED_META)
			(part[0] as GeometryInstance3D).material_override = part[1]
	for many: MultiMeshInstance3D in [rupture._slabs, rupture._rocks, rupture._crystals]:
		many.multimesh.visible_instance_count = 0
		look.paint(many)
	look.paint(rupture._rift)
	look.paint(rupture._gush)
	rupture._rift_tool = SurfaceTool.new()
	rupture._rift_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	rupture._gush_tool = SurfaceTool.new()
	rupture._gush_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return rupture


func _build(soft: bool) -> void:
	if _rift != null:
		return
	_rift = MeshInstance3D.new()
	_rift.material_override = SOFT_RIFT if soft else RIFT
	_gush = MeshInstance3D.new()
	_gush.material_override = SOFT_GUSH if soft else GUSH
	var stone := SOFT_STONE if soft else STONE
	_slabs = _many(AbyssShapes.slab(), stone)
	_rocks = _many(AbyssShapes.rock(), stone)
	_crystals = _many(AbyssShapes.crystal(), SOFT_CRYSTAL if soft else CRYSTAL)
	for part: GeometryInstance3D in [_rift, _gush, _slabs, _rocks, _crystals]:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)


func _many(piece: Mesh, material: Material) -> MultiMeshInstance3D:
	var many := MultiMeshInstance3D.new()
	many.multimesh = MultiMesh.new()
	many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	many.multimesh.mesh = piece
	many.multimesh.instance_count = 40
	many.multimesh.visible_instance_count = 0
	many.material_override = material
	# The pieces fly: the box of the first frame says nothing about where they are.
	many.extra_cull_margin = 16.0
	return many


## A jagged crack from a point, side cracks forking off it. forks is how likely one is at each bend.
func _crack(from: Vector3, way: Vector3, length: float, start: float, seconds: float, width: float, forks: float) -> void:
	var points := PackedVector3Array([from])
	var steps := maxi(2, roundi(length / STEP))
	var right := way.cross(Vector3.UP)
	var aside := 0.0
	for i in range(1, steps + 1):
		aside = clampf(aside + randf_range(-0.22, 0.22), -0.4, 0.4)
		points.append(from + way * length * i / steps + right * aside)
	points = _lay(points, start, seconds, width)
	var side := 1.0 if randf() < 0.5 else -1.0
	for i in range(1, points.size() - 1):
		if randf() > forks:
			continue
		side = -side
		var out := way.rotated(Vector3.UP, side * randf_range(0.6, 1.1))
		var reach := randf_range(0.5, 1.2) * lerpf(1.0, 0.5, float(i) / points.size()) * (0.6 + 0.4 * _weight)
		var bend := points[i] + out * reach * 0.5 + right * randf_range(-0.12, 0.12)
		_lay(PackedVector3Array([points[i], bend, points[i] + out * reach]), start + seconds * i / steps + 0.03, 0.09, width * 0.5)


## Draws a crack through points, up to the first that is not on the same ground. Returns the ones it went through.
func _lay(points: PackedVector3Array, start: float, seconds: float, width: float) -> PackedVector3Array:
	var kept := PackedVector3Array()
	var world := get_world_3d()
	for point in points:
		var height := Footing.height_at(world, point, _height)
		# Not (off by less): NAN over rock is no ground either.
		if not absf(height - _height) < Footing.RAISED:
			break
		kept.append(Vector3(point.x, 0.0, point.z))
	if kept.size() < 2:
		return kept
	var count := kept.size()
	var edges: Array[Array] = []
	for i in count:
		var way := (kept[mini(i + 1, count - 1)] - kept[maxi(i - 1, 0)]).normalized()
		var share := float(i) / (count - 1)
		var half := width * (1.0 - share * 0.85) * randf_range(0.75, 1.25) * (0.6 if i == 0 else 1.0)
		var when := start + seconds * share
		edges.append([kept[i], way.cross(Vector3.UP) * half, when])
		_places.append([kept[i], when, way, half])
	var wider := SOFT_WIDER if _look.soft else 1.0
	for i in count - 1:
		var a := edges[i]
		var b := edges[i + 1]
		var side_a: Vector3 = a[1] * wider
		var side_b: Vector3 = b[1] * wider
		_quad(_rift_tool, a[0] - side_a, a[0] + side_a, b[0] + side_b, b[0] - side_b, a[2], b[2], LIFT)
		var tall_a := randf_range(0.35, 1.0) * _weight * 1.3
		var tall_b := randf_range(0.35, 1.0) * _weight * 1.3
		_sheet(a[0], b[0], tall_a, tall_b, a[2], b[2])
	return kept


func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, first: float, second: float, height: float) -> void:
	for corner: Array in [[a, 0.0, first], [b, 1.0, first], [c, 1.0, second], [a, 0.0, first], [c, 1.0, second], [d, 0.0, second]]:
		tool.set_uv(Vector2(corner[2], corner[1]))
		tool.add_vertex((corner[0] as Vector3) + Vector3.UP * height)


func _sheet(a: Vector3, b: Vector3, tall_a: float, tall_b: float, first: float, second: float) -> void:
	var over_a := a + Vector3.UP * tall_a
	var over_b := b + Vector3.UP * tall_b
	for corner: Array in [[a, 0.0, first], [over_a, 1.0, first], [over_b, 1.0, second], [a, 0.0, first], [over_b, 1.0, second], [b, 0.0, second]]:
		_gush_tool.set_uv(Vector2(corner[2], corner[1]))
		_gush_tool.add_vertex(corner[0])


func _finish() -> AbyssRupture:
	_rift.mesh = _rift_tool.commit() if _places.size() > 1 else null
	_gush.mesh = _gush_tool.commit() if _places.size() > 1 else null
	_rift_tool = null
	_gush_tool = null
	ShaderParams.set_param(_gush, &"calm", 0.4 if GameState.get_setting(&"reduce_flash", false) == true else 1.0)
	_show()
	return self


## Where its cracks run: [point, second the crack gets there, way it runs, half its width] each.
func places() -> Array[Array]:
	return _places


## Its slabs, stones, crystals and cracks of other ground than the abyss's, and no light welling up through them.
func made_of(stone: Material, crystal: Material, rift: Material) -> AbyssRupture:
	CoopMode.refine(self, &"made_of", [stone, crystal, rift])
	_gush.visible = false
	for part: Array in [[_slabs, stone], [_rocks, stone], [_crystals, crystal]]:
		var many := part[0] as MultiMeshInstance3D
		many.remove_meta(ShaderParams.OWNED_META)
		many.material_override = part[1]
		_look.paint(many)
	_rift.remove_meta(ShaderParams.OWNED_META)
	_rift.material_override = rift
	_look.paint(_rift)
	_other_ground = true
	_show()
	return self


## Slabs tilted up beside the cracks, and stones thrown off them.
func with_stones(slabs: int, rocks: int, throw_way: Vector3 = Vector3.ZERO) -> AbyssRupture:
	CoopMode.refine(self, &"with_stones", [slabs, rocks, throw_way])
	if _places.is_empty():
		return self
	for i in mini(slabs, 40):
		var place: Array = _places.pick_random()
		var side := 1.0 if i % 2 == 0 else -1.0
		var out := (place[2] as Vector3).cross(Vector3.UP) * side
		var size := randf_range(0.35, 0.75) * (0.6 + 0.4 * _weight)
		# Its near edge is thrown up by the crack, the far one stays down.
		var tilt := Basis((place[2] as Vector3).normalized(), side * randf_range(0.35, 0.75)) * Basis(Vector3.UP, randf() * TAU)
		_slab_facts.append([Transform3D(tilt.scaled(Vector3.ONE * size), (place[0] as Vector3) + out * (place[3] + size * 0.45)), place[1]])
	for i in mini(rocks, 40):
		var place: Array = _places.pick_random()
		var out := (place[2] as Vector3).cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0)
		var flung := out * randf_range(0.8, 2.8) + throw_way * randf_range(1.5, 4.5) + Vector3.UP * randf_range(3.5, 7.0) * (0.55 + 0.45 * _weight)
		_rock_facts.append([place[0], flung, randf_range(0.14, 0.36) * (0.6 + 0.4 * _weight),
				Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5).normalized(), place[1]])
	_slabs.multimesh.visible_instance_count = _slab_facts.size()
	_rocks.multimesh.visible_instance_count = _rock_facts.size()
	_show()
	return self


## Crystal forced out of the cracks, leaning the way the blow pushes; out of the crack's own way when push is zero.
## tall is its height in metres.
func with_crystals(count: int, push: Vector3 = Vector3.ZERO, tall: float = 1.3) -> AbyssRupture:
	CoopMode.refine(self, &"with_crystals", [count, push, tall])
	if _places.is_empty():
		return self
	var open := _away_from_middle()
	for i in mini(count, 40 - _crystal_facts.size()):
		var place := open[floori((i + randf()) / count * open.size()) % open.size()]
		var lean := push if push != Vector3.ZERO else (place[2] as Vector3)
		var up := (Vector3.UP + lean.normalized() * randf_range(0.15, 0.45) + Vector3(randf() - 0.5, 0.0, randf() - 0.5) * 0.35).normalized()
		_grow_crystal(place[0], up, tall * randf_range(0.55, 1.15), (place[1] as float) + CRYSTAL_WAIT)
	return self


## Its crystals in colours of their own, whatever the ground glows in.
func crystals_of(look: DemonFxLook) -> AbyssRupture:
	CoopMode.refine(self, &"crystals_of", [look])
	look.paint(_crystals)
	return self


## Places out along the cracks, not where they all begin.
func _away_from_middle() -> Array[Array]:
	var start: Vector3 = _places[0][0]
	var far := 0.0
	for place in _places:
		far = maxf(far, start.distance_to(place[0]))
	return _places.filter(func(place: Array) -> bool: return start.distance_to(place[0]) >= far * 0.3)


## A cluster of crystal at one point, forced out at a second of its own.
func with_cluster(at: Vector3, up: Vector3, tall: float, when: float) -> AbyssRupture:
	CoopMode.refine(self, &"with_cluster", [at, up, tall, when])
	var ground := Vector3(at.x, 0.0, at.z)
	_grow_crystal(ground, up, tall, when)
	for i in 2:
		var off := Vector3(randf() - 0.5, 0.0, randf() - 0.5) * 0.9
		_grow_crystal(ground + off, (up + off * 0.7).normalized(), tall * randf_range(0.35, 0.6), when + 0.04 + 0.03 * i)
	return self


func _grow_crystal(at: Vector3, up: Vector3, tall: float, when: float) -> void:
	if _crystal_facts.size() >= 40:
		return
	var right := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var stance := Basis(right, up, right.cross(up)) * Basis(Vector3.UP, randf() * TAU)
	_crystal_facts.append([Transform3D(stance.scaled_local(Vector3(tall * 0.95, tall, tall * 0.95)), at), when])
	_crystals.multimesh.visible_instance_count = _crystal_facts.size()
	_show()


## One crystal out of the ground at a point, along up, at a second of its own.
func with_blade(at: Vector3, up: Vector3, tall: float, when: float) -> AbyssRupture:
	CoopMode.refine(self, &"with_blade", [at, up, tall, when])
	_grow_crystal(Vector3(at.x, 0.0, at.z), up.normalized(), tall, when)
	return self


## Its crystals fly to pieces after so many seconds instead of sinking back.
func shattering(seconds: float) -> AbyssRupture:
	CoopMode.refine(self, &"shattering", [seconds])
	_shatter_at = seconds
	_life = maxf(_life, seconds + 0.1)
	return self


## Seconds the cracks go on glowing, dull red, before they close.
func smoulder(seconds: float) -> AbyssRupture:
	CoopMode.refine(self, &"smoulder", [seconds])
	_glow = maxf(seconds, 0.1)
	_life = _glow + 0.5
	_show()
	return self


## Embers and smoke out of the cracks.
func with_embers(count: int, smoke: int = 0) -> AbyssRupture:
	CoopMode.refine(self, &"with_embers", [count, smoke])
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for place in _places:
		points.append((place[0] as Vector3) + Vector3.UP * (_height + 0.1))
		ways.append((Vector3.UP + (place[2] as Vector3) * 0.5).normalized())
	AbyssSparks.throw_from(get_parent().get_parent(), AbyssSparks.Kind.EMBER, points, ways, count, _look, 7.0, 25.0)
	AbyssSparks.throw_from(get_parent().get_parent(), AbyssSparks.Kind.SMOKE, points, ways, smoke, _look, 2.0, 30.0)
	return self
#endregion


#region Running
func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _shatter_at >= 0.0 and _age >= _shatter_at:
		_break_crystals()
	if _age >= _life:
		AbyssPool.give_back(self)
		return
	_show()


func _show() -> void:
	var heat := 1.0 - clampf(_age / _glow, 0.0, 1.0)
	for mesh: GeometryInstance3D in [_rift, _gush]:
		ShaderParams.set_param(mesh, &"age", _age)
	ShaderParams.set_param(_rift, &"smoulder", _glow)
	ShaderParams.set_param(_rift, &"life", _life)
	for many: GeometryInstance3D in [_slabs, _rocks, _crystals]:
		ShaderParams.set_param(many, &"heat", heat)
	var sunk := clampf((_age - (_life - SINK_TIME)) / SINK_TIME, 0.0, 1.0)
	sunk *= sunk
	for i in _slab_facts.size():
		_slabs.multimesh.set_instance_transform(i, _pushed_up(_slab_facts[i], SLAB_TIME, 0.3, sunk, 0.5))
	for i in _crystal_facts.size():
		var tall: float = (_crystal_facts[i][0] as Transform3D).basis.y.length()
		_crystals.multimesh.set_instance_transform(i, _pushed_up(_crystal_facts[i], CRYSTAL_TIME, tall, sunk, tall * 1.2))
	for i in _rock_facts.size():
		_rocks.multimesh.set_instance_transform(i, _thrown(_rock_facts[i], sunk))


func _break_crystals() -> void:
	_shatter_at = -1.0
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	for fact in _crystal_facts:
		var at: Transform3D = fact[0]
		points.append(at.origin + at.basis.y * 0.55 + Vector3.UP * _height)
		ways.append((at.basis.y.normalized() + Vector3.UP * 0.4).normalized())
	_crystal_facts.clear()
	_crystals.multimesh.visible_instance_count = 0
	var level := get_parent().get_parent()
	AbyssSparks.throw_from(level, AbyssSparks.Kind.CHIP, points, ways, points.size() * 2, _look, 6.0, 50.0)
	AbyssSparks.throw_from(level, AbyssSparks.Kind.MOTE, points, ways, points.size(), _look, 3.0, 60.0)


## Out of the ground along its own axis, a little too far and back, and straight down again at the end.
func _pushed_up(fact: Array, seconds: float, depth: float, sunk: float, sink_depth: float) -> Transform3D:
	var at: Transform3D = fact[0]
	var share := clampf((_age - fact[1]) / seconds, 0.0, 1.0)
	if share <= 0.0:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at.origin + Vector3.DOWN)
	var out := 1.0 + 2.2 * pow(share - 1.0, 3.0) + 1.2 * pow(share - 1.0, 2.0)
	at.origin += at.basis.y.normalized() * depth * (out - 1.0) + Vector3.DOWN * sink_depth * sunk
	return at


func _thrown(fact: Array, sunk: float) -> Transform3D:
	var since: float = _age - fact[4]
	if since <= 0.0:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), (fact[0] as Vector3) + Vector3.DOWN)
	var way: Vector3 = fact[1]
	var size: float = fact[2]
	# It lies where it comes down.
	var flight := minf(since, 2.0 * way.y / THROW_PULL)
	var at: Vector3 = fact[0] + way * flight + Vector3.DOWN * THROW_PULL * 0.5 * flight * flight
	return Transform3D(Basis(fact[3], flight * 11.0).scaled(Vector3.ONE * size), at + Vector3.UP * size * (0.35 - 1.5 * sunk))
#endregion
