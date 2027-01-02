extends "res://levels/inferno/siege_machine.gd"
## A demon siege wagon rolling down one of the trenches with part of the wave in its hull. It lets
## them out behind it as it goes. Break it on the way and whoever is still inside burns with it (and
## pays their gold); let it reach the gate and everyone left jumps out, and it stays there ramming the
## wall until it is broken.

## It reached the gate; the director lets the rest out.
signal docked

const MODEL_SIZE := 2.6
## Metres short of the lane's end it stops, its ram at the gate.
const END_GAP := 2.3
## Over the last metres of the lane the two trenches' wagons draw apart, to stand side by side.
const SPREAD_OVER := 18.0
const GATE_SPREAD := 2.4
## Metres kept to a wagon ahead on the same lane.
const FOLLOW_GAP := 8.0
## At the gate: damage of each blow on the Fortress (out of its 1000) and the game seconds between.
const RAM_DAMAGE := 40
const RAM_EVERY := 5.0
## Game seconds of one turn of the wheels' sound.
const ROLL_EVERY := 1.15
## HP before the wave's scaling: a flat part and a share of the HP it carries.
const HP_BASE := 420.0
const HP_PER_HELD := 0.4
const HP_MIN := 500
const HP_MAX := 1500

## The units still inside.
var share: Array[PackedScene] = []
## Enemy scene -> its gold, for what breaking it early pays.
var gold_of: Dictionary = {}
var lane: Path3D
var travelled := 0.0
## Game seconds toward the next unit; the director's.
var release_clock := 0.0
var arrived := false
## Game seconds since the last blow on the gate.
var ram_clock := 0.0

var _count: Label3D
var _whole: Node3D
var _wheels: Array[Dictionary] = []
var _dust_clock := 0.0
var _roll_clock := 0.0
## Where a co-op client last showed it.
var _seen_at := Vector3.ZERO


static func wagon_hp(held: int) -> int:
	return clampi(roundi(HP_BASE + held * HP_PER_HELD), HP_MIN, HP_MAX)


func _ready() -> void:
	# The director gives it numbers of its own; the copy of a co-op client has none.
	if data == null:
		data = preload("res://levels/inferno/siege_wagon_data.tres")
	super()
	add_to_group(&"siege_wagon")
	_whole = _make_wagon()
	$Model.add_child(_whole)
	_count = make_label(4.2)
	_count.modulate = Color(1.0, 0.8, 0.35)
	_place()


## A plate of words over the wagon.
func make_label(height: float) -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 56
	label.outline_size = 18
	label.pixel_size = 0.01
	label.position.y = height
	add_child(label)
	return label


#region Co-op
## Server: what a player's machine cannot see: units aboard, at the gate, seconds to the next blow on it, and the gold it
## pays when it is broken now.
func pack() -> Array:
	return [share.size(), arrived, ceili(RAM_EVERY - ram_clock) if arrived else 0, _gold_aboard()]


## Client: as the server has it.
func follow(state: Array) -> void:
	_count.visible = state[1] or int(state[0]) > 0
	_count.text = tr(&"inferno.wagon.ramming") % int(state[2]) if state[1] else tr(&"inferno.wagon.load") % int(state[0])
	if state[1]:
		_count.modulate = Color(1.0, 0.35, 0.25)
	if data.gold_reward != int(state[3]):
		data = data.duplicate()
		data.gold_reward = state[3]


## Client: a frame of its own, once the server's place for it is shown: the wheels, their dust, and the commander out of
## its way.
func roll_along(delta: float) -> void:
	_shove_commander(delta)
	var step := global_position - _seen_at
	_seen_at = global_position
	var rolled := step.dot(heading())
	if absf(rolled) < 1.0:
		_turn_wheels(rolled)
		if rolled > 0.001:
			_raise_dust(delta * TimeManager.arena_scale_for(self))
#endregion


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	_tick_status(delta)
	_count.visible = arrived or not share.is_empty()
	# One wording a tick: a label given two builds its text twice over.
	if not arrived:
		_count.text = tr(&"inferno.wagon.load") % share.size()
	_shove_commander(delta)
	# Back on its lane first, whatever a skill or a shove did to it.
	_place()
	if arrived:
		ram_clock += delta
		if ram_clock >= RAM_EVERY:
			_ram()
		# The time left before the next blow, so it is plain what leaving it there costs.
		_count.text = tr(&"inferno.wagon.ramming") % ceili(RAM_EVERY - ram_clock)
		_count.modulate = Color(1.0, 0.35, 0.25)
		return
	if lane == null:
		return
	release_clock += delta
	if _held_back():
		return
	var rolled := data.move_speed * get_slow_factor() * delta
	travelled = minf(travelled + rolled, _stop_at())
	_place()
	_turn_wheels(rolled)
	_raise_dust(delta)
	_roll_clock -= delta
	if _roll_clock <= 0.0:
		_roll_clock = ROLL_EVERY
		EventBus.sfx_requested.emit(&"siege_roll", global_position, -1)
	if travelled >= _stop_at():
		arrived = true
		_ram()
		docked.emit()


func _turn_wheels(rolled: float) -> void:
	for wheel in _wheels:
		var node := wheel.node as Node3D
		wheel.turn = float(wheel.turn) - rolled / (0.2 * MODEL_SIZE)
		var spin := Transform3D(Basis(Vector3.BACK, wheel.turn), Vector3.ZERO)
		var hub: Vector3 = wheel.hub
		node.transform = Transform3D(Basis(), hub) * spin * Transform3D(Basis(), -hub) * (wheel.base as Transform3D)


## A puff behind the wheels, by game seconds rolled.
func _raise_dust(delta: float) -> void:
	_dust_clock += delta
	if _dust_clock >= 0.45:
		_dust_clock = 0.0
		Fx.burst(get_parent(), global_position - heading() * 2.4 + Vector3.UP * 0.2, Color(0.32, 0.24, 0.21), 8, 2.0,
				0.35, 0.9, -0.3)


## One still waiting out of sight has nothing to show: it is gone at once.
func go_with_boss() -> bool:
	if is_dead or visible:
		return super()
	is_dead = true
	share.clear()
	_emit_died_without_reward()
	queue_free()
	return true


## The next wave is not called while more than its last few are still aboard.
func units_held() -> int:
	return share.size()


func _stop_at() -> float:
	return lane.curve.get_baked_length() - END_GAP


## The way it rolls, along the ground.
func heading() -> Vector3:
	return global_basis.x


## A slowed wagon ahead is waited for, so two never stand in each other.
func _held_back() -> bool:
	for node in get_tree().get_nodes_in_group(&"siege_wagon"):
		var other := node as Enemy
		if other == self or other.is_dead or not other.visible or other.get(&"lane") != lane:
			continue
		var ahead := float(other.get(&"travelled")) - travelled
		if ahead > 0.0 and ahead < FOLLOW_GAP:
			return true
	return false


func _on_lane(offset: float) -> Vector3:
	var curve := lane.curve
	var at := lane.to_global(curve.sample_baked(offset))
	var side := signf(lane.to_global(curve.get_point_position(0)).z)
	var spread := smoothstep(curve.get_baked_length() - SPREAD_OVER, curve.get_baked_length() - END_GAP, offset)
	return Vector3(at.x, 0.0, at.z + side * GATE_SPREAD * spread)


func _place() -> void:
	if lane == null:
		return
	global_position = _on_lane(travelled)
	var way := _on_lane(minf(travelled + 1.5, lane.curve.get_baked_length())) - _on_lane(maxf(travelled - 1.5, 0.0))
	if Vector2(way.x, way.z).length_squared() > 0.001:
		rotation.y = atan2(-way.z, way.x)
	nav_progress = travelled


## The commander standing in its way is pushed to the side, never pinned: the push stops at walls.
func _shove_commander(delta: float) -> void:
	# Each player's own machine moves that player's commander.
	if CoopMode.is_on() and not CoopMode.is_client():
		return
	var hero := get_tree().get_first_node_in_group(&"commander") as CharacterBody3D
	if hero == null:
		return
	var local := to_local(hero.global_position)
	if absf(local.x) > 3.0 or absf(local.z) > 1.9 or local.y > 2.5:
		return
	hero.move_and_collide(global_basis.z * (7.0 if local.z >= 0.0 else -7.0) * delta)


func _ram() -> void:
	ram_clock = 0.0
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	if fortress != null:
		fortress.take_damage(DamageInfo.new(RAM_DAMAGE, Enums.DamageType.PHYSICAL, self))
	EventBus.screen_shake_requested.emit(0.45, &"inferno_siege")
	show_ram()


## The body goes back, lunges at the gate and settles.
func show_ram() -> void:
	CoopMode.act_out(self, &"show_ram", [])
	var blow := create_tween()
	blow.tween_property($Model, "position:x", -0.6, 0.25)
	blow.tween_property($Model, "position:x", 0.9, 0.1)
	blow.tween_callback(func() -> void:
		# The server's own is heard on every machine.
		if not CoopMode.is_client():
			EventBus.sfx_requested.emit(&"siege_ram", global_position, -1)
		Fx.burst(get_parent(), global_position + heading() * 3.0 + Vector3.UP * 1.3, Color(0.5, 0.45, 0.42), 30, 6.0, 0.25))
	blow.tween_property($Model, "position:x", 0.0, 0.4)


func _on_died() -> void:
	if is_dead:
		return
	# The gold of a co-op client's copy came from the server.
	if net_link == null:
		data.gold_reward = _gold_aboard()
	share.clear()
	super()
	_count.visible = false
	EventBus.sfx_requested.emit(&"siege_break", global_position, -1)
	break_apart(_whole)


## The end of a co-op client's copy.
func fall_here() -> void:
	_count.visible = false
	break_apart(_whole)


func _gold_aboard() -> int:
	var gold := 0
	for scene in share:
		gold += int(gold_of.get(scene, 0))
	return gold


## The ram on wheels, with the demons' red banners, a skull on its nose and fire in its belly.
func _make_wagon() -> Node3D:
	var kit := InfernoKit.new()
	var body := kit.model("castle/siege-ram", Vector3.ZERO, MODEL_SIZE, 0.0, Color(0.5, 0.3, 0.28))
	for part: Node3D in body.find_children("wheel*", "Node3D", true, false):
		var mesh := part as MeshInstance3D
		if mesh == null:
			continue
		var hub: Vector3 = mesh.transform * mesh.get_aabb().get_center()
		_wheels.append({"node": mesh, "base": mesh.transform, "hub": hub, "turn": 0.0})
	var iron := kit.toon(Color(0.2, 0.15, 0.16), 0.4)
	var cloth := kit.toon(Color(0.5, 0.06, 0.05), 0.3)
	for side: float in [-1.0, 1.0]:
		kit.rod(Vector3(-1.3, 1.2, side * 1.1), Vector3(-1.3, 3.6, side * 1.1), 0.08, 0.06, iron)
		kit.box(Vector3(0.9, 0.9, 0.05), Vector3(-1.75, 3.0, side * 1.1), cloth)
		kit.box(Vector3(0.14, 0.14, 0.14), Vector3(2.75, 1.55, side * 0.28), kit.shine(Color(1.0, 0.5, 0.1), 2.2))
	kit.kit("halloween/skull", Vector3(2.5, 1.05, 0.0), 1.5, PI / 2.0, kit, Color(0.75, 0.68, 0.6))
	kit.box(Vector3(1.8, 0.5, 0.9), Vector3(0.0, 1.0, 0.0), kit.shine(Color(1.0, 0.36, 0.05), 1.1))
	return kit
