class_name ShadowDouble
extends DemonProp
## A false Shadow Dragon: it walks and bites like the true one, weaker, and breaks after a few hits. It has no red
## eyes, and in the dark nothing of it shows but the mark of its bite.

var layer: ShadowDragon
## Where energy gathers in its jaw, in the jaw's own space.
const MOUTH := Vector3(0.0, 0.2, 1.4)

## Game seconds until its next bite.
var wait := 1.0
## What its model shows, as on a DemonBoss.
var pose_wind := 0.0
var pose_blow := 0.0

var _wind := 0.0
var _area: DemonArea


## Unlike other props it goes under in the dark like any unit.
func _enter_tree() -> void:
	pass


func _ready() -> void:
	super()
	broken.connect(_drop_mark)
	broken.connect(_puff_away)
	var veil := get_node_or_null(^"DarkVeil")
	if veil != null:
		# The dark shows a pair of eyes for every unit; a copy has none.
		(veil.get_node(^"Eyes") as MeshInstance3D).mesh = null


func _exit_tree() -> void:
	_drop_mark()


func _tick_prop(delta: float) -> void:
	velocity = Vector3.ZERO
	pose_blow = move_toward(pose_blow, 0.0, delta * 3.0)
	if not is_instance_valid(layer) or layer.is_dead or layer.own().double_bite == null:
		return
	if _area != null:
		_tick_bite(delta)
		return
	wait -= delta
	var who := layer.hero()
	if who == null:
		return
	if _flat_distance_to(who) > layer.own().attack_range:
		_walk(who)
	elif wait <= 0.0:
		_wind_up(who)


func _walk(who: Node3D) -> void:
	if nav.target_position.distance_to(who.global_position) > 0.4:
		nav.target_position = who.global_position
	_move_towards_direction(nav.get_next_path_position() - global_position)
	velocity *= TimeManager.arena_scale_for(self)
	move_and_slide()


func _wind_up(who: Node3D) -> void:
	var m := layer.own().double_bite
	var way := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	way = way.normalized() if way.length_squared() > 0.01 else _facing()
	rotation.y = atan2(way.x, way.z)
	_area = DemonArea.cone(global_position * Vector3(1.0, 0.0, 1.0), way, m.size, m.arc_deg)
	_wind = m.windup
	_area.mark(m.windup)
	charge_on("Jaw", m.windup, 0.8, MOUTH)


func _tick_bite(delta: float) -> void:
	var m := layer.own().double_bite
	_wind -= delta
	pose_wind = clampf(1.0 - _wind / maxf(m.windup, 0.01), 0.01, 1.0)
	if _wind > 0.0:
		return
	layer.strike_of(m.power).land_in(get_tree(), _area)
	_show_bite()
	_area = null
	pose_wind = 0.0
	pose_blow = 1.0
	wait = m.cooldown


## Everything it does is dimmer than what the true one does.
func _show_bite() -> void:
	var spikes := BURST.instantiate() as DemonBurst
	get_parent().add_child(spikes)
	spikes.burst(_area, blow_material, look_of_fx(), blow_strength)


func _puff_away() -> void:
	DemonDust.puff_at(get_parent(), global_position + Vector3.UP * 1.5, look_of_fx(), 10, 1.4)


## Stands somewhere else from now on; a bite it was winding up is off.
func carry_to(point: Vector3) -> void:
	_drop_mark()
	global_position = Vector3(point.x, global_position.y, point.z)


func _drop_mark() -> void:
	pose_wind = 0.0
	_drop_charges()
	if _area == null:
		return
	_area.unmark()
	_area = null
