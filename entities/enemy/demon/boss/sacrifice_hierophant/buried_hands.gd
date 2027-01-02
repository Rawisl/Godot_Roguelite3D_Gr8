class_name BuriedHands
extends Node3D
## Hands of the dead that feel their way up out of the ground: before what is called comes up whole, and round the priest
## when they take it down with them. They reach, clutch, and go under again. Only a picture.

const MODEL := preload("res://contents/assets/characters/demons/bosses/sacrifice_hierophant.glb")
const FLESH := preload("res://art/materials/hierophant_hide.tres")
## An arm of the priest's heap, all in one piece, and the way it reaches there.
const ARM := "Reach3"
const ARM_WAY := Vector3(-0.17, -0.06, 0.98)
const COUNT := 3
const DEPTH := 1.1

var _hands: Array[MeshInstance3D] = []
var _seconds := 1.0
var _age := 0.0
var _size := 1.0
var _pulls := false
var _whole: Array[Basis] = []

static var _arm: Mesh


## Within metres of its middle, for so many seconds.
func reach(metres: float, seconds: float) -> void:
	CoopMode.repeat(self, &"reach", [metres, seconds])
	_rise(metres * 0.35, metres * 0.75, seconds, COUNT, 1.0, 0.0)


## A ring of them that many metres out that lean in over the middle and pull: size times as long.
func drag_down(metres: float, seconds: float, count: int, size: float) -> void:
	CoopMode.repeat(self, &"drag_down", [metres, seconds, count, size])
	_pulls = true
	_rise(metres * 0.85, metres * 1.1, seconds, count, size, 0.62)


func _rise(near: float, far: float, seconds: float, count: int, size: float, lean: float) -> void:
	_seconds = maxf(seconds, 0.05)
	_size = size
	if _arm == null:
		var parts := MODEL.instantiate()
		_arm = (parts.find_child(ARM, true, false) as MeshInstance3D).mesh
		parts.free()
	for i in count:
		var hand := MeshInstance3D.new()
		hand.mesh = _arm
		hand.material_override = FLESH
		hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(hand)
		var angle := TAU * (i + randf() * 0.5) / count
		var out := Vector3(cos(angle), 0.0, sin(angle))
		hand.position = out * randf_range(near, far)
		var upright := Basis(Vector3.UP, randf() * TAU) * Basis(Quaternion(ARM_WAY.normalized(), Vector3.UP))
		hand.basis = (Basis(Vector3.UP.cross(-out).normalized(), lean * randf_range(0.7, 1.2)) * upright).scaled(Vector3.ONE * size * randf_range(0.85, 1.15))
		_hands.append(hand)
		_whole.append(hand.basis)
	_show()


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	_show()


func _show() -> void:
	for i in _hands.size():
		var late := 0.12 * i if not _pulls else 0.22 * fposmod(i * 0.618, 1.0)
		var share := clampf((_age / _seconds - late) * 1.3, 0.0, 1.0)
		var up := smoothstep(0.0, 0.3 if _pulls else 0.55, share) * (1.0 - smoothstep(0.86, 1.0, share))
		# Those that pull go in and down with a jerk, let go a little, and pull again.
		var tug := pow(0.5 + 0.5 * sin(_age * 7.0 + i * 1.9), 3.0) * 0.35 if _pulls else 0.0
		_hands[i].position.y = -DEPTH * _size * (1.0 - up * (1.0 - tug * 0.5)) + 0.05 * sin(_age * 14.0 + i * 2.0) * up
		var sway := Vector3(sin(_age * 3.1 + i), 0.0, cos(_age * 2.7 + i * 1.7)) * 0.16 + Vector3(sin(i * 2.0), 0.0, cos(i * 2.0)) * tug
		_hands[i].basis = Basis.from_euler(sway) * _whole[i]
