class_name FourthEdgePassive
extends PassiveEffect
## Fourth Edge: every `swings`-th plain swing also sends a sword wave straight ahead at the moment the blade
## lands. The wave deals `wave_damage` percent of a sword hit and goes through `pierce` enemies after the first.

const MATERIAL := preload("res://art/materials/passive_wave.tres")
const SPEED := 20.0
## Size of the wave's look: across, thick, deep.
const LOOK_SIZE := Vector3(1.6, 0.06, 0.35)

## Swings counted towards the next wave.
var count := 0
## Waves waiting for their blade to land: {left: game seconds, dir}.
var _pending: Array[Dictionary] = []


func on_swing_started(swing: Dictionary) -> void:
	count += 1
	if count < int(value(&"swings")):
		return
	count = 0
	_pending.append({"left": float(swing.get("strike_in", 0.0)), "dir": swing.get("direction", Vector3.FORWARD)})


func on_removed() -> void:
	_pending.clear()


func _physics_process(delta: float) -> void:
	tick(delta)


## delta is game time.
func tick(delta: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i].left -= delta
		if _pending[i].left <= 0.0:
			var dir: Vector3 = _pending[i].dir
			_pending.remove_at(i)
			fire(dir)


## Sends one wave along dir from the commander. Null when the commander is gone.
func fire(dir: Vector3) -> PassiveBolt:
	var who := caster()
	if who == null:
		return null
	var mesh := BoxMesh.new()
	mesh.size = LOOK_SIZE
	var bolt := PassiveBolt.send(who, sword_hit_info(value(&"wave_damage"), dir), who.global_position, dir, mesh, MATERIAL)
	if bolt == null:
		return null
	bolt.speed = SPEED
	bolt.distance = value(&"range")
	bolt.radius = value(&"width") * 0.5
	bolt.hits = int(value(&"pierce")) + 1
	return bolt
