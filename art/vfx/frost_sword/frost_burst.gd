class_name FrostBurst
extends SwordSlam
## What the last blow of the ice sword drives out of the ground: crystals that shoot up round the commander, ring
## after ring from the inside out, throwing splinters and cold dust, over rime that covers the whole circle. The
## inner ones break up while the rim still stands. The rime lies there for as long as the ground slows (stays), cold
## dust drifting over it. The enemies it freezes and slows are FrostNova's, which keeps time with it.

## Metres it reaches where the weapon does not say.
@export var radius := 6.5
## Metres round the commander that stay free of crystals.
@export var clear_radius := 1.15
## Rings of crystals, and metres between two clusters of a ring.
@export var rings := 6
@export var gap := 1.0
@export var per_cluster := 3
## Heights of a cluster's tall crystal and of its low ones, in metres.
@export var tall := Vector2(0.65, 1.3)
@export var low := Vector2(0.22, 0.55)
## Seconds the last dust and glitter hang once the ice has lain its time.
@export var fade_time := 1.3

const GROUND_LIFT := 0.06

var _age := -1.0
var _rate := 1.0

@onready var _spikes := $Spikes as MeshInstance3D
@onready var _rime := $Rime as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _mist := $Mist as GPUParticles3D


func _ready() -> void:
	super()
	top_level = true
	for mesh: MeshInstance3D in [_spikes, _rime]:
		ShaderParams.set_param(mesh, &"grow_time", FrostNova.SPREAD_TIME)
	_build()
	hide()


func is_playing() -> bool:
	return _age >= 0.0


func launch(from: Vector3, way: Vector3, distance: float, rate: float) -> void:
	var flat := Vector3(way.x, 0.0, way.z).normalized()
	if flat.is_zero_approx():
		return
	if distance > 0.0 and not is_equal_approx(distance, radius):
		radius = distance
		_build()
	# Turned another way every time, so two blows never leave the same crystals.
	global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), standing(from, flat))
	_age = 0.0
	_rate = maxf(rate, 0.1)
	ShaderParams.set_param(_rime, &"seed", randf())
	ShaderParams.set_param(_rime, &"lie_time", stays * _rate)
	show()
	_thin_out()
	for emitter: GPUParticles3D in [_bits, _mist]:
		emitter.restart()
		emitter.emitting = ParticleBudget.has_room(get_tree(), roundi(emitter.amount * emitter.amount_ratio), true)
	_show_age()


func front() -> Vector3:
	return global_position


## Metres from the commander the ice has come to.
func reach() -> float:
	return radius * clampf(_age / FrostNova.SPREAD_TIME, 0.0, 1.0)


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta * _rate
	if _age >= FrostNova.SPREAD_TIME + stays * _rate + fade_time:
		_age = -1.0
		hide()
		return
	_show_age()


func _show_age() -> void:
	ShaderParams.set_param(_spikes, &"age", _age)
	ShaderParams.set_param(_rime, &"age", _age)
	if _age < FrostNova.SPREAD_TIME:
		for emitter: GPUParticles3D in [_bits, _mist]:
			_set_motion(emitter, &"ring", maxf(reach(), clear_radius * 0.7))
		return
	_bits.emitting = false
	if _age >= FrostNova.SPREAD_TIME + stays * _rate:
		_mist.emitting = false
	elif _mist.emitting:
		# As much of it over every metre of the ice.
		_set_motion(_mist, &"ring", radius * sqrt(randf()))


func _build() -> void:
	_spikes.mesh = _crystals()
	var rows := MeshRows.new()
	var half := radius + 1.2
	rows.quad([Vector3(-half, GROUND_LIFT, -half), Vector3(half, GROUND_LIFT, -half), Vector3(-half, GROUND_LIFT, half), Vector3(half, GROUND_LIFT, half)],
			[Vector2(-half, -half), Vector2(half, -half), Vector2(-half, half), Vector2(half, half)], Vector2.ZERO)
	_rime.mesh = rows.done()
	ShaderParams.set_param(_rime, &"radius", radius)


## All the crystals as one mesh; UV2.x is a crystal's share of the way out (see frost_sword_spikes.gdshader).
func _crystals() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tool_ := IceCrystals.begin()
	for ring in rings:
		var out := lerpf(clear_radius, radius - 0.3, float(ring) / maxi(rings - 1, 1))
		var clusters := maxi(roundi(TAU * out / gap), 3)
		var start := rng.randf() * TAU
		for c in clusters:
			var turn := start + TAU * (c + rng.randf_range(-0.25, 0.25)) / clusters
			for i in per_cluster:
				var way := Vector3.BACK.rotated(Vector3.UP, turn + (0.0 if i == 0 else rng.randf_range(-0.5, 0.5) * gap / out))
				var foot := way * minf(out + rng.randf_range(-0.32, 0.32), radius)
				var heights := tall if i == 0 else low
				var height := rng.randf_range(heights.x, heights.y) * lerpf(0.65, 1.1, out / radius)
				var lean := (Vector3.UP + way * rng.randf_range(0.25, 0.75) + way.cross(Vector3.UP) * rng.randf_range(-0.3, 0.3)).normalized()
				IceCrystals.add(tool_, foot, lean * height, height * rng.randf_range(0.1, 0.16) + 0.03, foot.length() / radius, rng)
	return tool_.commit()
