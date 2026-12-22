class_name FourthEdgePassive
extends PassiveEffect
## Fourth Edge: the `combo_step`-th swing of the sword combo (the 4th: the flat sideways cut) sends a Sword Wave
## along the cut when its blade lands, drawn as the Sword Wave of the skills and laid flat like that cut. The
## wave flies `range` metres, `width` metres across, deals `wave_damage` percent of a sword hit and goes through
## `pierce` enemies after the first.

const SPEED := 20.0
## Metres ahead of the commander the wave appears, as Phantom Echo's.
const START := 0.3

## Waves waiting for their blade to land: {left: game seconds, dir}.
var _pending: Array[Dictionary] = []


func on_swing_started(swing: Dictionary) -> void:
	if int(swing.get("combo_step", 0)) != int(value(&"combo_step")):
		return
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
	var width := value(&"width")
	var distance := value(&"range")
	var bolt := PassiveBolt.send(who, sword_hit_info(value(&"wave_damage"), dir), who.global_position, dir, null, null)
	if bolt == null:
		return null
	bolt.speed = SPEED
	bolt.distance = distance
	bolt.radius = width * 0.5
	bolt.hits = int(value(&"pierce")) + 1
	var fx := who.get_tree().get_first_node_in_group(&"skill_fx")
	if fx != null and fx.has_method(&"play_sword_wave"):
		fx.call(&"play_sword_wave", who.global_position, dir, width, distance, SPEED, START)
	return bolt
