extends DemonEliteMove
## From its pillar it draws a long bead on the commander, and on nobody else. The thread of its aim follows until
## elite_seconds before the shot, then stays where it is: the strip under it is what the thorn goes through.

const THREAD := 0.07
const CHEST := Vector3(0.0, 0.9, 0.0)
const SHOT_TIME := 0.25
const SHOT_WIDTH := 0.7

var _thread: DemonBeam
var _mark: Node3D
var _lane: DemonArea


func _wants() -> bool:
	return _seen() != null


func _seen() -> Node3D:
	var stalker := unit as PillarStalker
	var who := hero()
	if who == null or stalker.perch_state != PillarStalker.Perch.UP or stalker._pillar == null or unit._flat_distance_to(who) > data().elite_range:
		return null
	return who if stalker._sees(stalker._top_of(stalker._pillar), who.global_position) else null


func _begin() -> void:
	_lane = null
	_mark = Node3D.new()
	unit.get_parent().add_child(_mark)
	_mark.global_position = hero().global_position
	var stalker := unit as PillarStalker
	stalker._drop_aim()
	# Longer than the aim: the shot is drawn with it.
	_thread = DemonBeam.link(unit.get_parent(), _muzzle(), _mark, unit.look_of_fx(), data().elite_windup + 1.0, THREAD)
	_thread.set_lifts(Vector3.ZERO, CHEST)
	unit.play_strike(&"attack", data().elite_windup)
	unit.charge_on(PillarStalker.SPIKE_PARTS[0], data().elite_windup, 1.0, PillarStalker.SPIKE_TIPS[0])


func _muzzle() -> Node3D:
	var place := unit.place_on("ArmR", PillarStalker.SPIKE_TIPS[0])
	return place[0] if not place.is_empty() else unit


func _run(_delta: float) -> void:
	if _lane == null:
		var who := _seen()
		if who == null:
			# Out of sight: it loses the bead.
			cut()
			return
		_mark.global_position = who.global_position
		face(who.global_position)
		if age >= data().elite_windup - data().elite_seconds:
			_lock()
		return
	if age >= data().elite_windup:
		_shoot()


func _lock() -> void:
	var way := face(_mark.global_position)
	var gap := unit._flat_distance_to(_mark)
	_lane = DemonArea.line(feet(), way, minf(gap + data().elite_length, data().elite_range), data().elite_width)
	_lane.mark(data().elite_seconds)
	_thread.width = THREAD * 2.5
	unit._sound_attack(&"sniper_lock")


func _shoot() -> void:
	var who := hero()
	if who != null and _lane.touches(who.global_position, Enemy.HERO_HIT_RADIUS) and _seen() != null:
		who.call(&"take_damage", hit(data().elite_power)._hit(1.0, unit, _lane.way, data().elite_push))
	# The thread of its aim flares up into the shot and is gone.
	if is_instance_valid(_thread):
		_thread.width = SHOT_WIDTH
		_thread.retie(_mark, SHOT_TIME)
	DemonImpact.play(unit.get_parent(), DemonArea.circle(_mark.global_position, 1.1), unit.look_of_fx(), 1.0)
	unit._sound_attack(&"sniper_shot")
	finish()
	_thread = null
	_let_go()


func _let_go() -> void:
	if is_instance_valid(_thread):
		_thread.snap_off()
	if is_instance_valid(_mark):
		_mark.queue_free()
	_mark = null


func _cut() -> void:
	if _lane != null:
		_lane.unmark()
	unit._drop_charges()
	_let_go()
