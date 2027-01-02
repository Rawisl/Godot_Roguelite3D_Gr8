class_name BroodFlames
extends Node3D
## Low flames over ground that burns (DemonPool), taller along its edge, embers over them. They die down before
## the ground goes out. Goes with its pool. Runs on arena time.

const LOOK := preload("res://art/materials/brood_queen_flame.tres")
## Tongues for each square metre, and the most of them.
const DENSITY := 0.85
const MOST := 40
const RISE_TIME := 0.35
## Share of its time after which it dies down.
const DIES_FROM := 0.62

var _seconds := 4.0
## Game seconds the ground takes to burn to its edge, and how far that is.
var _spread := 0.2
var _reach := 3.0
var _age := 0.0
var _pool: GeometryInstance3D
var _bed: MultiMeshInstance3D
var _embers: AbyssSparks
var _smoke: AbyssSparks


static func over(pool: DemonPool, area: DemonArea, seconds: float, look: DemonFxLook, tall: float = 0.9, spread: float = 0.2) -> BroodFlames:
	CoopMode.echo(&"brood_flames", &"over", [pool, area, seconds, look, tall, spread])
	var flames := BroodFlames.new()
	flames.name = "Flames"
	flames._seconds = seconds
	flames._spread = spread
	flames._reach = area.reach + 1.5
	flames._pool = pool
	flames.top_level = true
	pool.add_child(flames)
	flames.global_transform = Transform3D(Basis.IDENTITY, area.origin * Vector3(1.0, 0.0, 1.0))
	flames._plant(area, look, tall)
	CoopMode.track(flames)
	return flames


func _plant(area: DemonArea, look: DemonFxLook, tall: float) -> void:
	var ground := PI * area.reach * area.reach * (area.arc_deg / 360.0 if area.shape == DemonArea.Shape.CONE else 1.0)
	var count := clampi(roundi(ground * DENSITY), 8, MOST)
	_bed = BroodFire.bed(count, LOOK)
	add_child(_bed)
	look.paint(_bed)
	for i in count:
		# Half of them stand along the edge and lean out.
		var on_edge := i % 2 == 0
		var share := 0.97 if on_edge else (i + randf()) / count
		var side := lerpf(-1.0, 1.0, (i + randf() * 0.8) / count) if on_edge else randf_range(-1.0, 1.0)
		var at := area.point_at(share, side) - area.origin
		var out := at.normalized() if at.length_squared() > 0.01 else Vector3.BACK
		var high := tall * (randf_range(0.65, 1.15) if on_edge else randf_range(0.5, 1.0))
		BroodFire.set_flame(_bed, i, at, Vector3.UP + out * 0.2, high, high * randf_range(0.8, 1.3), randf_range(0.2, 0.7))
	var smoke := AbyssSparks.stream(self, AbyssSparks.Kind.SMOKE, clampi(count / 6, 2, 5), look)
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	smoke.position = area.way * area.reach * 0.55 if area.shape == DemonArea.Shape.CONE else Vector3.ZERO
	smoke.emission_box_extents = Vector3(area.reach * 0.4, 0.2, area.reach * 0.4)
	smoke.direction = Vector3.UP
	smoke.initial_velocity_max = 1.2
	smoke.lifetime = 1.8
	smoke.flow(true)
	_smoke = smoke
	_embers = AbyssSparks.stream(self, AbyssSparks.Kind.MOTE, clampi(count / 3, 4, 12), look)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var half := area.reach * (0.45 if area.shape == DemonArea.Shape.CONE else 0.7)
	_embers.position = area.way * area.reach * 0.55 if area.shape == DemonArea.Shape.CONE else Vector3.ZERO
	_embers.emission_box_extents = Vector3(half, 0.1, half)
	_embers.direction = Vector3.UP
	_embers.spread = 20.0
	_embers.initial_velocity_min = 0.6
	_embers.initial_velocity_max = 1.6
	_embers.lifetime = 1.3
	_embers.flow(true)
	_show()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	_show()


func _show() -> void:
	var share := clampf(_age / _seconds, 0.0, 1.0)
	var left := 1.0 - smoothstep(DIES_FROM, 1.0, share)
	ShaderParams.set_param(_bed, &"power", maxf(smoothstep(_spread * 0.5, _spread + RISE_TIME, _age) * left, 0.01))
	ShaderParams.set_param(_bed, &"clock", _age)
	ShaderParams.set_param(_pool, &"caught", _reach * minf(_age / _spread, 1.0) + 0.5)
	ShaderParams.set_param(_pool, &"left", maxf(left, 0.12))
	if share > 0.8:
		_embers.flow(false)
		_smoke.flow(false)
