class_name PassiveShards
extends PassivePart
## The ice of the Frost Circle. The shards that guard the commander sail round it, each on a spring of its own, lean into
## their way and close the gap when one is spent; the one nearest to a foe that comes in points at it. To stop a lunge a shard
## draws back, darts into the enemy and breaks there. A layer of cold is a small crystal that sails round the enemy; as it
## freezes the crystals drive home and ice stands up round its feet until it thaws. All of it is one draw call.

const ICE := preload("res://art/materials/passive_ice_shard.tres")
## Seconds a shard takes to grow, to draw back and to fly.
const GROW_TIME := 0.5
const DRAW_TIME := 0.05
const FLY_TIME := 0.1
const BREAK_TIME := 0.2
## Seconds the crystals take to drive into who freezes, and the ice at its feet to stand up and to break.
const SLAM_TIME := 0.09
const RISE_TIME := 0.16
## Shards of ice round the feet of a frozen enemy.
const FEET := 5

@export var radius := 1.15
@export var height := 1.15
@export var round_speed := 1.7
@export var size := 0.85
@export var crystal_size := 0.5
@export var feet_size := 0.75

## The shards round the commander in their order: {turn, place, axis (PassiveSpring), spin, age}.
var _pieces: Array[Dictionary] = []
## Shards on their way into an enemy: {from, axis, enemy (untyped: may be freed), to, spin, age}.
var _thrown: Array[Dictionary] = []
## Enemies with cold on them by instance id: {target (untyped), ages (one for each crystal), slam (seconds since it froze,
## -1 before), stay, turn}.
var _cold: Dictionary[int, Dictionary] = {}
var _round := 0.0
var _foe := Vector3.INF
## 0 calm to 1 with a foe close by.
var _alert := 0.0


## lit shards sail round the commander.
func hold(lit: int) -> void:
	while _pieces.size() > lit:
		_pieces.pop_back()
		_settle_round()
	while _pieces.size() < lit:
		_grow_one()


## The foe that came closest, INF without one.
func watch(foe: Vector3) -> void:
	_foe = foe


## The shard nearest to enemy goes for it. Returns where it leaves from.
func throw_at(enemy: Node3D) -> Vector3:
	var middle := enemy.global_position + Vector3.UP
	if _pieces.is_empty():
		return props.at + Vector3.UP * height
	var near := 0
	for i in _pieces.size():
		if _where(i).distance_squared_to(middle) < _where(near).distance_squared_to(middle):
			near = i
	var piece: Dictionary = _pieces.pop_at(near)
	_settle_round()
	var from: Vector3 = piece.place.at
	_thrown.append({"from": from, "axis": (piece.axis.at as Vector3).normalized(), "enemy": enemy, "to": middle,
			"spin": piece.spin, "age": 0.0})
	return from


## target has layers of cold on it now.
func chill(target: Node3D, layers: int) -> void:
	var entry: Dictionary = _cold.get_or_add(target.get_instance_id(), {"target": target, "ages": [], "slam": -1.0, "stay": 0.0,
			"turn": randf() * TAU})
	if float(entry.slam) >= 0.0:
		entry.slam = -1.0
		entry.ages = []
	while (entry.ages as Array).size() < layers:
		entry.ages.append(0.0)


## target freezes for seconds.
func freeze(target: Node3D, seconds: float) -> void:
	chill(target, 3)
	_cold[target.get_instance_id()].slam = 0.0
	_cold[target.get_instance_id()].stay = seconds


## The cold went off target. Returns where its crystals were.
func thaw(target: Node3D) -> Array[Vector3]:
	var were: Array[Vector3] = []
	var entry: Dictionary = _cold.get(target.get_instance_id(), {})
	if entry.is_empty() or float(entry.slam) >= 0.0:
		return were
	for i in (entry.ages as Array).size():
		were.append(_crystal(entry, i).origin)
	_cold.erase(target.get_instance_id())
	return were


func clear() -> void:
	super()
	_pieces.clear()
	_thrown.clear()
	_cold.clear()


func _where(i: int) -> Vector3:
	return _pieces[i].place.at


## Comes up from the floor in the widest gap between the others.
func _grow_one() -> void:
	var turn := _round
	var after := _pieces.size()
	var widest := 0.0
	for i in _pieces.size():
		var gap := fposmod(float(_pieces[(i + 1) % _pieces.size()].turn) - float(_pieces[i].turn), TAU)
		if gap <= 0.001:
			gap = TAU
		if gap > widest:
			widest = gap
			after = i + 1
			turn = float(_pieces[i].turn) + gap * 0.5
	var out := Vector3(cos(turn), 0.0, sin(turn))
	var place := PassiveSpring.new(props.at + out * radius * 0.7 + Vector3.UP * 0.1)
	place.speed = Vector3.UP * 3.0
	_pieces.insert(after, {"turn": turn, "place": place, "axis": PassiveSpring.new(Vector3.UP), "spin": randf() * TAU, "age": 0.0})
	_settle_round()


## The even places lie as near as can be to where the shards are now, so nobody runs all the way round for them.
func _settle_round() -> void:
	var sum := Vector2.ZERO
	for i in _pieces.size():
		sum += Vector2.from_angle(float(_pieces[i].turn) - TAU * i / _pieces.size())
	if not sum.is_zero_approx():
		_round = sum.angle()


func tick(delta: float) -> void:
	if _pieces.is_empty() and _thrown.is_empty() and _cold.is_empty():
		if _batch != null and _batch.visible:
			_batch.start(props.clock)
			_batch.finish()
		return
	_alert = move_toward(_alert, 1.0 if _foe.is_finite() else 0.0, delta * 5.0)
	_begin(PassiveShapes.shard(), ICE)
	_sail(delta)
	_fly(delta)
	_cool(delta)
	_batch.finish()


func _sail(delta: float) -> void:
	var goes := delta * round_speed * (1.0 + 0.5 * _alert)
	_round += goes
	var nearest := -1
	if _foe.is_finite():
		for i in _pieces.size():
			if nearest == -1 or _where(i).distance_squared_to(_foe) < _where(nearest).distance_squared_to(_foe):
				nearest = i
	for i in _pieces.size():
		var piece := _pieces[i]
		piece.age = float(piece.age) + delta
		piece.turn = lerp_angle(float(piece.turn) + goes, _round + TAU * i / _pieces.size(), soft(4.0, delta))
		var out := Vector3(cos(piece.turn), 0.0, sin(piece.turn))
		var ahead := Vector3(-out.z, 0.0, out.x)
		var bob := 0.13 * sin(props.clock * 2.1 + i * 2.1) + 0.04 * sin(props.clock * 5.3 + i)
		var place: PassiveSpring = piece.place
		place.pull(props.at + out * radius + Vector3.UP * (height + bob), 12.0, 0.6, delta, props.velocity * 0.9)
		place.at = props.off_the_body(place.at, 0.6)
		# It leans into its way and is left behind by its own weight.
		var lean := Vector3.UP + ahead * 0.5 + out * 0.15 - (place.speed - props.velocity) * 0.1
		if i == nearest:
			lean = lean.lerp((_foe + Vector3.UP - place.at).normalized() * 1.6, _alert * 0.85)
		var axis: PassiveSpring = piece.axis
		axis.pull(lean.normalized(), 13.0, 0.45, delta)
		var grown := clampf(float(piece.age) / GROW_TIME, 0.0, 1.0)
		piece.spin = float(piece.spin) + delta * (1.1 + 16.0 * (1.0 - grown) * (1.0 - grown))
		_batch.add(Transform3D(along(axis.at, piece.spin, maxf(size * springy(grown), 0.01)), place.at),
				Color((1.0 - grown) * 0.5, 0.37 * i, 0.0, 0.0))


func _fly(delta: float) -> void:
	for i in range(_thrown.size() - 1, -1, -1):
		var shard := _thrown[i]
		shard.age = float(shard.age) + delta
		var age := float(shard.age)
		if age >= DRAW_TIME + FLY_TIME + BREAK_TIME:
			_thrown.remove_at(i)
			continue
		if is_instance_valid(shard.enemy) and shard.enemy.is_inside_tree():
			shard.to = shard.enemy.global_position + Vector3.UP
		var from: Vector3 = shard.from
		var to: Vector3 = shard.to
		var way := (to - from).normalized() if from.distance_squared_to(to) > 0.0001 else Vector3.FORWARD
		var drawn := clampf(age / DRAW_TIME, 0.0, 1.0)
		var flown := clampf((age - DRAW_TIME) / FLY_TIME, 0.0, 1.0)
		var broken := clampf((age - DRAW_TIME - FLY_TIME) / BREAK_TIME, 0.0, 1.0)
		var axis := (shard.axis as Vector3).slerp(way, drawn) if (shard.axis as Vector3).dot(way) > -0.99 else way
		var back := from - way * 0.35 * drawn
		var turn := float(shard.spin) + 26.0 * age
		_batch.add(Transform3D(along(axis, turn, size * (1.0 + 0.4 * flown + 0.5 * broken)), back.lerp(to, flown * flown)),
				Color(broken, 0.2, 0.0, 0.0))
		# Its own after-images make the streak behind it.
		if flown > 0.0 and broken < 0.5:
			for k in 3:
				var late := maxf(flown - 0.14 * (k + 1), 0.0)
				_batch.add(Transform3D(along(axis, turn - 0.5 * k, size * (1.1 - 0.2 * k)), back.lerp(to, late * late)),
						Color(0.4 + 0.17 * k, 0.2 + 0.3 * k, 0.0, 0.0))


## Where the i-th crystal of entry is.
func _crystal(entry: Dictionary, i: int) -> Transform3D:
	var target: Node3D = entry.target
	var age: float = entry.ages[i]
	var grown := springy(age / 0.25)
	var turn := float(entry.turn) + props.clock * 2.2 + TAU * i / 3.0
	var home := clampf(float(entry.slam) / SLAM_TIME, 0.0, 1.0)
	# It comes in on the blow, swings wide and settles into its round; to freeze it first pulls off, then drives in.
	var wide := 0.6 + 0.5 * (1.0 - clampf(age / 0.4, 0.0, 1.0)) + 0.35 * sin(minf(home * 2.0, 1.0) * PI * 0.5) - 0.95 * maxf(home * 2.0 - 1.0, 0.0)
	var out := Vector3(cos(turn), 0.0, sin(turn))
	var lean := (Vector3.UP + Vector3(-out.z, 0.0, out.x) * 0.7).normalized().slerp((-out - Vector3.UP * 0.2).normalized(), minf(home * 2.0, 1.0))
	return Transform3D(along(lean, props.clock * 3.0 + i, maxf(crystal_size * grown, 0.01)),
			target.global_position + out * wide + Vector3.UP * (1.25 + 0.1 * sin(props.clock * 3.0 + i)))


func _cool(delta: float) -> void:
	for key in _cold.keys():
		var entry: Dictionary = _cold[key]
		# Untyped: the enemy may have been freed since.
		var target = entry.target
		if not is_instance_valid(target) or not target.is_inside_tree() or target.get("is_dead") == true:
			_cold.erase(key)
			continue
		if float(entry.slam) >= 0.0:
			entry.slam = float(entry.slam) + delta
		var since := float(entry.slam)
		if since < SLAM_TIME:
			for i in (entry.ages as Array).size():
				entry.ages[i] = float(entry.ages[i]) + delta
				_batch.add(_crystal(entry, i), Color(0.0, 0.31 * i, 0.0, 0.0))
			continue
		var stood := since - SLAM_TIME
		var gone := clampf((since - float(entry.stay)) / BREAK_TIME, 0.0, 1.0)
		if gone >= 1.0:
			_cold.erase(key)
			continue
		for i in FEET:
			var up := springy((stood - 0.018 * i) / RISE_TIME)
			if stood <= 0.018 * i:
				continue
			var turn := float(entry.turn) + TAU * i / FEET + 0.35 * sin(i * 5.0)
			var out := Vector3(cos(turn), 0.0, sin(turn))
			var tall := feet_size * (0.8 + 0.35 * absf(sin(i * 2.3)))
			var axis := (Vector3.UP + out * (0.45 + 0.2 * sin(i * 3.7))).normalized()
			# It trembles just before it breaks.
			var shiver := sin(props.clock * 70.0 + i) * 0.03 * smoothstep(0.2, 0.0, float(entry.stay) - since) * (1.0 - gone)
			_batch.add(Transform3D(along(axis, i * 1.3, tall * (1.0 + 0.3 * gone)),
					target.global_position + out * (0.42 + shiver) + axis * tall * (0.34 * up - 0.45 * (1.0 - up))),
					Color(gone, 0.23 * i, 0.0, 0.0))
