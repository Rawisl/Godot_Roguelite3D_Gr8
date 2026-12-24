class_name BroodHearth
extends Node3D
## The fire round the nest on the Brood Queen's back: low while she is calm, higher, wilder and closer with every whelp
## she has to avenge, its colours always the same. Hangs on the middle of her nest and turns with her.

const FIRE_LOOK := preload("res://art/vfx/demon/looks/brood.tres")
const LOOK := preload("res://art/materials/brood_queen_flame.tres")
const TONGUES := 30
## Half the nest across and along, in metres.
const RIM := Vector2(1.62, 1.66)
## By level, 0 calm to 4: metres high, share of the tongues that burn, embers in the air.
const LEVELS: Array[Vector3] = [Vector3(0.9, 0.5, 0.0), Vector3(1.35, 0.65, 6.0), Vector3(1.8, 0.8, 9.0), Vector3(2.4, 0.9, 13.0), Vector3(3.0, 1.0, 16.0)]
## Every so many tongues one is a spike of fire, from this level on.
const SPIKE_EVERY := 4
const SPIKES_FROM := 3

## Whelps to avenge that show, 0 to 4.
var level := 0

var _bed: MultiMeshInstance3D
var _embers: AbyssSparks
var _glow: BroodGlow
var _age := 0.0
var _flare := 0.0
var _heat := 0.0


func _ready() -> void:
	_bed = BroodFire.bed(TONGUES, LOOK)
	_bed.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_child(_bed)
	FIRE_LOOK.paint(_bed)
	_glow = BroodGlow.hang(self, 6.5, FIRE_LOOK, 0.0)
	_glow.position = Vector3.UP * 0.6
	_plant()


## share: how much of her most wrath she has, which goes on growing after the last level.
func burn(new_level: int, share: float) -> void:
	_heat = share
	if new_level == level:
		return
	if new_level > level:
		_flare = 1.0
	level = clampi(new_level, 0, LEVELS.size() - 1)
	_plant()


func _plant() -> void:
	var facts := LEVELS[level]
	var burning := roundi(TONGUES * facts.y)
	_bed.multimesh.visible_instance_count = burning
	for i in burning:
		# A golden turn from one to the next, so that they stand all round however many burn.
		var out := Vector3(sin(i * 2.4), 0.0, cos(i * 2.4))
		var at := out * Vector3(RIM.x, 1.0, RIM.y) + Vector3.UP * (0.5 - out.z * 0.3)
		var is_spike := level >= SPIKES_FROM and i % SPIKE_EVERY == 0
		var tall := facts.x * (1.55 if is_spike else 0.65 + 0.45 * absf(sin(i * 1.7)))
		BroodFire.set_flame(_bed, i, at, Vector3.UP + out * 0.25, tall, tall * (0.45 if is_spike else 0.8), 0.95 if is_spike else 0.6)
	if facts.z <= 0.0:
		return
	if _embers == null:
		_embers = AbyssSparks.stream(self, AbyssSparks.Kind.MOTE, 16, FIRE_LOOK)
		_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		_embers.emission_ring_axis = Vector3.UP
		_embers.emission_ring_radius = RIM.x
		_embers.emission_ring_inner_radius = RIM.x * 0.7
		_embers.emission_ring_height = 0.2
		_embers.direction = Vector3.UP
		_embers.spread = 25.0
		_embers.initial_velocity_min = 1.0
		_embers.initial_velocity_max = 2.6
		_embers.lifetime = 1.1
	_embers.amount = roundi(facts.z)
	_embers.flow(true)


func _process(delta: float) -> void:
	var pace := TimeManager.arena_scale_for(self)
	delta *= pace
	_age += delta * (1.0 + level * 0.16)
	_flare = maxf(0.0, _flare - delta * 1.6)
	var gust := 0.12 * sin(_age * 2.3) * (0.5 + level * 0.25)
	ShaderParams.set_param(_bed, &"power", 0.92 + _heat * 0.2 + gust + sin(PI * _flare) * 0.9)
	ShaderParams.set_param(_bed, &"clock", _age)
	_glow.strength = 0.1 + level * 0.13 + sin(PI * _flare) * 0.6
