class_name FourthEdgePassive
extends PassiveEffect
## Fourth Edge: the `combo_step`-th swing of the sword combo (the 4th: the flat sideways cut) sends a Sword Wave
## along the cut when its blade lands, drawn as the Sword Wave of the skills and laid flat like that cut. The
## wave flies `range` metres, `width` metres across, deals `wave_damage` percent of a sword hit and goes through
## `pierce` enemies after the first. On that swing the blade lights gold-white from the hilt to the tip and keeps
## the light through the cut; each enemy the wave hits gets a small flash with a few sparks.

const SPEED := 20.0
## Metres ahead of the commander the wave appears, as Phantom Echo's.
const START := 0.3
## The blade light: seconds to run up the blade, and seconds it stays after the blade lands.
const BLADE_RUN := 0.12
const BLADE_AFTER := 0.2

## Waves waiting for their blade to land: {left: game seconds, dir}.
var _pending: Array[Dictionary] = []


func on_swing_started(swing: Dictionary) -> void:
	if int(swing.get("combo_step", 0)) != int(value(&"combo_step")):
		return
	var strike := float(swing.get("strike_in", 0.0))
	_pending.append({"left": strike, "dir": swing.get("direction", Vector3.FORWARD)})
	var look := fx()
	if look != null:
		look.request_swing(look.edge_color, 1.0, 40, BLADE_RUN, strike + BLADE_AFTER)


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
	var look := fx()
	if look != null:
		bolt.struck.connect(func(_enemy: Node3D, point: Vector3) -> void: look.edge_hit(point, dir))
	var fx := who.get_tree().get_first_node_in_group(&"skill_fx")
	if fx != null and fx.has_method(&"play_sword_wave"):
		fx.call(&"play_sword_wave", who.global_position, dir, width, distance, SPEED, START)
	return bolt
