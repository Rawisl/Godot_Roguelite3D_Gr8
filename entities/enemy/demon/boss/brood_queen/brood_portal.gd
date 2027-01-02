class_name BroodPortal
extends Node3D
## The portal the Brood Queen calls her whelps through: an upright mouth with arms of fire that wind out of it, the inner
## ones against the outer. It opens, bulges and
## draws together as each of them comes out, and falls in on itself when the last is through. Only a picture; the whelps
## are raised by her.

const LOOK := preload("res://art/vfx/demon/looks/brood.tres")
const FLAME := preload("res://art/materials/brood_queen_flame.tres")
const ARM := preload("res://art/materials/brood_queen_ribbon.tres")
const CLOSE_TIME := 0.4
## Game seconds it bulges before something comes out, draws together after, and by what share.
const SWELL_TIME := 0.18
const PINCH_TIME := 0.32
const SWELL := 0.14
const PINCH := 0.3
## Half its width and height, and how deep it goes, in metres.
const SIZE := Vector3(1.45, 1.9, 1.5)
const TONGUES := 20
## Arms of fire, from the outer ring to the inner: how many, degrees each is long, where it begins and ends from the
## middle (1 is the rim), metres wide, turns a second.
const ARMS: Array[Array] = [[3, 165.0, 0.96, 1.42, 0.95, 0.3], [4, 105.0, 0.78, 1.12, 0.55, -0.5]]

var _rate := 0.0
var _share := 0.0
var _closing := false
## Seconds since it was told that something comes, INF when nothing has.
var _since := INF
var _clock := 0.0
var _heat := 0.0
var _glow: BroodGlow

@onready var _face := %Face as MeshInstance3D
@onready var _mouth := %Mouth as Node3D
## By ring: what its arms hang on.
var _rings: Array[Node3D] = []
var _arms: Array[MeshInstance3D] = []
var _tongues: MultiMeshInstance3D


func _ready() -> void:
	_face.mesh = BroodShapes.funnel()
	_face.scale = SIZE
	for facts in ARMS:
		_rings.append(_wind_arms(facts))
	_tongues = BroodFire.bed(TONGUES, FLAME)
	_mouth.add_child(_tongues)
	LOOK.paint(_tongues)
	_glow = BroodGlow.hang(_mouth, 7.5, LOOK, 0.0)
	_glow.position.z = -0.6
	for i in TONGUES:
		var angle := TAU * i / TONGUES
		var out := Vector3(cos(angle), sin(angle), 0.0)
		var tall := 0.8 + 0.45 * sin(i * 2.7)
		# They all lie the same way round, along the rim more than away from it.
		var way := (out * 0.55 + Vector3(-out.y, out.x, 0.0) + Vector3.BACK * 0.15).normalized()
		BroodFire.set_flame(_tongues, i, out * Vector3(SIZE.x, SIZE.y, 1.0) * 0.95, way, tall * 1.5, tall * 0.95, 0.7)


## Arms that wind outward, their hot line to the inside, on a node that turns.
func _wind_arms(facts: Array) -> Node3D:
	var frame := Node3D.new()
	_mouth.add_child(frame)
	frame.scale = Vector3(SIZE.x, SIZE.y, 1.0)
	var ring := Node3D.new()
	frame.add_child(ring)
	var points := PackedVector3Array()
	for i in 17:
		var t := i / 16.0
		points.append(Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(facts[1] as float) * t) * lerpf(facts[2], facts[3], t * t))
	var body := BroodShapes.band(points, facts[4], 0.12, 0.8)
	for i: int in facts[0]:
		var arm := MeshInstance3D.new()
		arm.mesh = body
		arm.material_override = ARM
		arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Laid flat it winds round up; it stands on the rim of the mouth.
		arm.basis = Basis(Vector3.BACK, TAU * i / (facts[0] as int)) * Basis(Vector3.RIGHT, PI * 0.5)
		arm.position.z = 0.05 if facts[5] > 0.0 else 0.2
		ring.add_child(arm)
		LOOK.paint(arm)
		ShaderParams.set_param(arm, &"metres", 4.0)
		_arms.append(arm)
	return ring


## Grows to its full size in that many game seconds.
func open(seconds: float) -> void:
	CoopMode.repeat(self, &"open", [seconds])
	_rate = 1.0 / maxf(seconds, 0.05)
	AbyssRupture.burst(get_parent(), global_position, 2.4, 7, LOOK, 0.6).smoulder(seconds + 1.0)
	AbyssSparks.gather(get_parent(), global_position + Vector3.UP * SIZE.y, 2.6, seconds, 18, LOOK)
	_show()


## Something comes out: it bulges, then draws together behind it.
func pulse() -> void:
	CoopMode.repeat(self, &"pulse", [])
	_since = 0.0
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, _mouth.global_position, _mouth.global_basis.z, 12, LOOK, 7.0, 40.0, 0.6)


## Falls in on itself and is gone.
func close() -> void:
	CoopMode.repeat(self, &"close", [])
	_closing = true
	_rate = -1.0 / CLOSE_TIME


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	_since += delta
	_share = clampf(_share + _rate * delta, 0.0, 1.0)
	_show()
	if _rate < 0.0 and _share <= 0.0:
		AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, _mouth.global_position, Vector3.UP, 14, LOOK, 6.0, 180.0, 0.2)
		AbyssFlash.light(get_parent(), _mouth.global_position, LOOK, 6.0, 2.5, 0.2)
		queue_free()


func _show() -> void:
	var size := _share
	_heat = 0.0
	if _since < SWELL_TIME:
		_heat = sin(PI * 0.5 * _since / SWELL_TIME)
		size *= 1.0 + SWELL * _heat
	elif _since < SWELL_TIME + PINCH_TIME:
		var past := (_since - SWELL_TIME) / PINCH_TIME
		_heat = 1.0 - past
		size *= 1.0 - PINCH * sin(PI * past)
	if _closing:
		# It shudders before it goes.
		size *= 1.0 + 0.08 * sin(_clock * 70.0) * _share
	_mouth.scale = Vector3(maxf(size, 0.02), maxf(smoothstep(0.0, 0.75, size) * maxf(size, 0.6 * float(not _closing)), 0.02), maxf(size, 0.02))
	_mouth.position.y = SIZE.y * 1.02
	ShaderParams.set_param(_face, &"clock", _clock * (3.0 if _closing else 1.0))
	ShaderParams.set_param(_face, &"heat", _heat)
	_glow.strength = (0.45 + 0.7 * _heat) * _share
	ShaderParams.set_param(_tongues, &"clock", _clock)
	ShaderParams.set_param(_tongues, &"power", 0.8 + 0.5 * _heat)
	for i in _rings.size():
		_rings[i].rotation.z = TAU * (ARMS[i][5] as float) * _clock * (2.5 if _closing else 1.0)
	for arm in _arms:
		ShaderParams.set_param(arm, &"clock", _clock)
		ShaderParams.set_param(arm, &"cooled", 0.25 * (1.0 - _heat))
