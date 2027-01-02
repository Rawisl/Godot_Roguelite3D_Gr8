class_name IronImpact
extends RefCounted
## What every blow of the Chained Dragon does to the ground, in five layers: a flash with corners where it strikes, a wave
## out to the edge of the blow, cracks with fire in them, dust thrown the way of the blow, and spikes of iron. A move picks
## how much of each:
##     IronImpact.strike(level, area, look, 1.2).spikes(10).stones(6, 8)

const STONE := preload("res://art/materials/chained_dragon_stone.tres")
const SPIKE := preload("res://art/materials/iron_spike.tres")
const RIFT := preload("res://art/materials/iron_rift.tres")
const Footing := preload("res://entities/enemy/demon/demon_footing.gd")
## Seconds the cracks glow for a weight of 1.
const SMOULDER := 1.1

var _parent: Node
var _area: DemonArea
var _look: DemonFxLook
var _weight := 1.0
var _middle: Vector3
var _reach := 1.0
var _ruptures: Array[AbyssRupture] = []


## Flash, wave, cracks and dust over the ground of a blow. weight 0.5 is a light one, 1.6 the heaviest.
static func strike(parent: Node, area: DemonArea, look: DemonFxLook, weight: float = 1.0) -> IronImpact:
	CoopMode.echo(&"iron_impact", &"strike", [parent, area, look, weight])
	var impact := IronImpact.new()
	impact._parent = parent
	impact._area = area
	impact._look = look
	impact._weight = weight
	impact._place()
	impact._break_ground()
	return impact


func _place() -> void:
	var raised := Footing.is_raised(_area.origin)
	_middle = _area.origin * Vector3(1.0, 1.0 if raised else 0.0, 1.0)
	_reach = _area.reach
	match _area.shape:
		DemonArea.Shape.LINE:
			_middle += _area.way * _area.reach * 0.5
			_reach = maxf(_area.width, 1.0)
		DemonArea.Shape.CONE:
			_middle += _area.way * _area.reach * 0.55
			_reach = _area.reach * 0.45
	if raised:
		_reach = minf(_reach, maxf(Footing.room_on_top((_parent as Node3D).get_world_3d(), _area.origin, _area.reach), 0.4))


func _break_ground() -> void:
	var way := _area.way if _area.shape != DemonArea.Shape.CIRCLE else Vector3.ZERO
	if _area.shape == DemonArea.Shape.LINE:
		var start := _area.origin + _area.way * minf(1.5, _area.reach * 0.2)
		_ruptures.append(AbyssRupture.along(_parent, start, _area.way, _area.reach * 0.92, _look, _weight * 0.9))
	else:
		var heavy := _weight >= 1.15
		var rays := clampi(roundi(5.0 + _reach * 0.6), 6, 11)
		_ruptures.append(AbyssRupture.web(_parent, _middle, _reach * 0.92, rays, _look, _weight) if heavy
				else AbyssRupture.burst(_parent, _middle, _reach * 0.85, rays, _look, _weight * 0.9))
		IronWave.roll(_parent, _middle + Vector3.UP * 0.05, _reach * 1.04, _look, 0.35 + 0.4 * _weight, 0.26 + 0.02 * _reach, 0.7 + 1.1 * _weight)
	for rupture in _ruptures:
		rupture.made_of(STONE, SPIKE, RIFT).smoulder(SMOULDER * _weight)
		IronVents.out_of(_parent, rupture.places(), roundi(20.0 * _weight + _reach * 1.5), 0.7 + 1.0 * _weight, _middle.y, _look)
	IronDust.burst(_parent, _middle, minf(_reach, 5.0), _weight, _look, way)
	if _weight >= 0.9:
		IronDust.puff(_parent, IronDust.Kind.FIRE, _middle, minf(_reach * 0.5, 2.5), roundi(7.0 * _weight), _look, 3.0 + 2.5 * _weight, way)


func spikes(count: int, tall: float = 1.2) -> IronImpact:
	IronSpikes.field(_parent, _look, 0.25 + 0.3 * _weight).over(_area, count, tall)
	return self


## Slabs tilted up beside the cracks and stones thrown off them.
func stones(slabs: int, rocks: int) -> IronImpact:
	for rupture in _ruptures:
		rupture.with_stones(slabs, rocks, _area.way if _area.shape != DemonArea.Shape.CIRCLE else Vector3.ZERO)
	return self


## Sparks off iron, thrown along a way, or on all sides.
func sparks(count: int, at: Vector3, way: Vector3 = Vector3.UP) -> IronImpact:
	AbyssSparks.throw(_parent, AbyssSparks.Kind.EMBER, at, way, count, _look, 11.0, 38.0 if way != Vector3.UP else 75.0, 0.3)
	return self


func light(peak: float = 4.0) -> IronImpact:
	AbyssFlash.light(_parent, _middle + Vector3.UP * 1.4, _look, _reach + 6.0, peak * _weight, 0.32)
	return self
