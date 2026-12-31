class_name BroodOrb
extends Node3D
## A ball of fire: it gathers on a part of the Brood Queen while she winds up, embers and smoke drawn into
## it, or falls from her to the ground. Only a picture. Runs on arena time.

const FIRE := preload("res://art/materials/brood_queen_flame.tres")
const TONGUES := 9
const GO_TIME := 0.12

var _size := 1.0
var _seconds := 1.0
var _age := 0.0
var _going := -1.0
var _falls := false
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _heart: BroodGlow
var _tongues: MultiMeshInstance3D



## Grows on a part for seconds to size metres across, then is gone. streaks is how many embers it draws in.
static func gather(part: Node3D, seconds: float, look: DemonFxLook, size: float, offset := Vector3.ZERO, streaks: int = 14) -> BroodOrb:
	CoopMode.echo(&"brood_orb", &"gather", [part, seconds, look, size, offset, streaks])
	var orb := _make(part, look, size, seconds)
	orb.position = offset
	var drawn := AbyssSparks.gather(part.get_tree().current_scene if part.get_tree().current_scene != null else part, part.global_position, size * 1.5, seconds, streaks, look)
	if drawn != null:
		drawn.name = "Drawn"
	CoopMode.track(orb)
	return orb


## Falls from a place to the ground, there in seconds.
static func drop(parent: Node, from: Vector3, to: Vector3, seconds: float, look: DemonFxLook, size: float) -> BroodOrb:
	CoopMode.echo(&"brood_orb", &"drop", [parent, from, to, seconds, look, size])
	var orb := _make(parent, look, size, seconds)
	orb._falls = true
	orb._from = from
	orb._to = to
	orb._show()
	CoopMode.track(orb)
	return orb


static func _make(parent: Node, look: DemonFxLook, size: float, seconds: float) -> BroodOrb:
	var orb := BroodOrb.new()
	orb.name = "Orb"
	orb._size = size
	orb._seconds = maxf(seconds, 0.05)
	orb._heart = BroodGlow.hang(orb, 2.6, look, 0.0)
	ShaderParams.set_param(orb._heart, &"heart", 0.55)
	orb._tongues = BroodFire.bed(TONGUES, FIRE)
	orb.add_child(orb._tongues)
	look.paint(orb._tongues)
	for i in TONGUES:
		var out := Vector3(sin(i * 2.4), lerpf(-0.6, 0.9, float(i) / (TONGUES - 1)), cos(i * 2.4)).normalized()
		BroodFire.set_flame(orb._tongues, i, out * 0.1, out + Vector3.UP * 0.5, 0.95, 0.8, 0.9)
	parent.add_child(orb)
	orb._show()
	return orb


## The wind-up was cut short.
func stop() -> void:
	if _going < 0.0:
		_going = 0.0


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if _going >= 0.0:
		_going += delta
		if _going >= GO_TIME:
			queue_free()
			return
	elif _age >= _seconds:
		if _falls:
			queue_free()
			return
		_going = 0.0
	_show()


func _show() -> void:
	var share := minf(_age / _seconds, 1.0)
	var size := _size * (1.0 - clampf(_going / GO_TIME, 0.0, 1.0))
	if _falls:
		global_position = _from.lerp(_to, share * share)
	else:
		size *= 0.15 + 0.85 * share * share + 0.06 * sin(_age * 31.0) * share
	var above := get_parent() as Node3D
	var against := above.global_basis.get_scale().x if above != null else 1.0
	scale = Vector3.ONE * maxf(size / maxf(against, 0.01), 0.01)
	_heart.strength = 0.35 + 0.75 * share
	ShaderParams.set_param(_tongues, &"clock", _age * 1.6)
