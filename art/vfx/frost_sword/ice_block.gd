class_name IceBlock
extends SwordFxPart
## The block of ice a frozen enemy stands in (FrostNova): it shoots up round the unit, holds it while the freeze
## lasts, and bursts into splinters when it thaws or dies. As big as the unit's hurt box and body, never smaller
## than smallest. Shown under "Reduce flashing" too: it tells the unit cannot move. The ice itself is drawn by
## IceBlocks, for all of them at once; the splinters and the sound are here.

## Metres of ice round the unit, and the least it measures: x from the middle to a side, y its height.
@export var margin := Vector2(0.14, 0.18)
@export var smallest := Vector2(0.5, 1.1)
@export var largest := Vector2(1.6, 3.4)
## Seconds it takes to come up and to break.
@export var grow_time := 0.14
@export var break_time := 0.34
@export var break_sounds: Array[AudioStream] = []

const SIDES := 7
## Rings of corners from the ground up: x the share of the height, y the share of the width.
const RINGS: Array[Vector2] = [Vector2(0.0, 1.1), Vector2(0.34, 1.0), Vector2(0.72, 0.94), Vector2(0.94, 0.62)]

## Frame of the last burst that was heard: a crowd that thaws together is heard once.
static var _heard_frame := -1
static var _shape: ArrayMesh

## Who froze the one in it (IceBlocks.holder).
var holder: Node3D
var _held: Enemy
var _size := Vector2.ONE
var _age := -1.0
var _broken := -1.0
## A number of its own, 0..1.
var _own := 0.0

@onready var _bits := $Bits as GPUParticles3D
@onready var _sound := $Sound as AudioStreamPlayer3D


func _ready() -> void:
	super()
	hide()


## Closes round an enemy that was frozen just now.
func wrap(enemy: Enemy) -> void:
	_held = enemy
	_size = _measure(enemy)
	enemy.cover_stun_stars()
	_age = 0.0
	_broken = -1.0
	global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU), enemy.global_position)
	_own = randf()
	show()


func is_free() -> bool:
	return _age < 0.0


func is_whole() -> bool:
	return _age >= 0.0 and _broken < 0.0


func holds(enemy: Enemy) -> bool:
	return is_whole() and _held == enemy


## False once it has all gone to splinters.
func has_ice() -> bool:
	return _age >= 0.0 and _broken < break_time


func ice_place() -> Transform3D:
	return global_transform.scaled_local(Vector3(_size.x, _size.y, _size.x))


## What frost_sword_block.gdshader reads of it: how far it has come up, how far it is broken, and its own number.
func ice_state() -> Color:
	return Color(clampf(_age / grow_time, 0.0, 1.0), clampf(_broken / break_time, 0.0, 1.0), _own)


## The mesh of all of them.
static func shape() -> ArrayMesh:
	if _shape == null:
		_shape = _build()
	return _shape


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta
	if _broken < 0.0:
		if not is_instance_valid(_held) or _held.is_dead or _held.frozen_timer <= 0.0:
			_burst_open()
		else:
			global_position = _held.global_position
		return
	_broken += delta
	if _broken >= maxf(break_time, _bits.lifetime):
		_age = -1.0
		_held = null
		hide()


func _burst_open() -> void:
	_held = null
	_broken = 0.0
	_set_motion(_bits, &"from_point", Vector3(0.0, _size.y * 0.15, 0.0))
	_set_motion(_bits, &"to_point", Vector3(0.0, _size.y * 0.85, 0.0))
	_set_motion(_bits, &"ring", _size.x * 0.7)
	_burst(_bits)
	var frame := Engine.get_process_frames()
	if frame == _heard_frame or break_sounds.is_empty() or not SkillActor.is_heard(holder):
		return
	_heard_frame = frame
	_sound.stream = break_sounds.pick_random()
	_sound.play()


## Half the width and the height of the block for a unit.
func _measure(enemy: Enemy) -> Vector2:
	var wide := 0.0
	var hurt := enemy.get_node_or_null(^"HurtBox/CollisionShape3D") as CollisionShape3D
	if hurt != null and hurt.shape != null:
		var shape := hurt.shape
		if shape is CapsuleShape3D or shape is CylinderShape3D or shape is SphereShape3D:
			wide = shape.get(&"radius")
		elif shape is BoxShape3D:
			wide = maxf((shape as BoxShape3D).size.x, (shape as BoxShape3D).size.z) * 0.5
		wide *= hurt.global_basis.get_scale().x
	return (Vector2(wide, enemy.head_height()) + margin).clamp(smallest, largest)


## A block one metre high and one metre from its middle to a side, with a few crystals at its foot.
static func _build() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var tool_ := IceCrystals.begin()
	var corners: Array[PackedVector3Array] = []
	for ring in RINGS:
		var row := PackedVector3Array()
		for i in SIDES:
			var turn := TAU * (i + rng.randf_range(-0.22, 0.22)) / SIDES
			row.append(Vector3(cos(turn), 0.0, sin(turn)) * ring.y * rng.randf_range(0.88, 1.08) + Vector3.UP * (ring.x + (rng.randf_range(-0.05, 0.05) if ring.x > 0.0 else 0.0)))
		corners.append(row)
	for ring in RINGS.size() - 1:
		for i in SIDES:
			var j := (i + 1) % SIDES
			IceCrystals.quad(tool_, [corners[ring][i], corners[ring][j], corners[ring + 1][i], corners[ring + 1][j]],
					[Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)], Vector3.ZERO, Vector3.UP, Vector2(0.0, rng.randf()))
	var top := Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(-0.12, 0.12))
	for i in SIDES:
		# The lid looks up: measured from below the block instead of from its middle line.
		IceCrystals.face(tool_, [corners[-1][i], corners[-1][(i + 1) % SIDES], top], [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)],
				Vector3(0.0, -4.0, 0.0), Vector3.RIGHT, Vector2(0.0, rng.randf()))
	for i in 9:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * (i + rng.randf_range(-0.3, 0.3)) / 9)
		var height := rng.randf_range(0.18, 0.46)
		IceCrystals.add(tool_, way * rng.randf_range(0.85, 1.12), (Vector3.UP + way * rng.randf_range(0.2, 0.6)).normalized() * height, rng.randf_range(0.08, 0.15), 1.0, rng)
	return tool_.commit()
