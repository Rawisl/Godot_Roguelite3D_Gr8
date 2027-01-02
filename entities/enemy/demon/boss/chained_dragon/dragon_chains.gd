class_name DragonChains
extends Node3D
## The loose chains on the Chained Dragon's body: two long ones on its collar, each with a barbed head, that it swings,
## lashes and throws, and the torn ends on its hind legs once the leg chain has broken. Left alone they hang, drag and
## clatter by their own weight.

## The end of a chain came down on the ground, and one scrapes over it at speed.
signal landed(at: Vector3)
signal scraped(at: Vector3, way: Vector3)

const TRAIL := preload("res://art/materials/iron_trail.tres")
const TRAIL_LOOK := preload("res://art/vfx/demon/looks/chain.tres")
## Where along a chain its trail begins: only the end of it cuts.
const TRAIL_FROM := 0.6
## Radians a second a whirl gets up to, and seconds they fly on for once thrown back.
const WHIRL_PACE := 17.0
const THROW_TIME := 0.3
const HANGING := 3.1
const TORN := 1.5
## Links while a chain is a weapon, times the size they hang at.
const WIELDED := 1.45
## Metres a trail lies under the chain that leaves it: the iron is always seen over it.
const UNDER := 0.35
## Metres a second an end moves at to scrape, and to clatter as it lands. Game seconds between two scrapes.
const SCRAPE_SPEED := 4.5
const FALL_SPEED := 5.0
const SCRAPE_EVERY := 0.06

var _model: ChainedDragonModel
var _long: Array[IronRope] = []
var _torn: Array[IronRope] = []
var _trails: Array[AbyssTrail] = []
var _mace_trail: AbyssTrail
var _traced: Array[bool] = [false, false]
var _last_ends: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _was_up: Array[bool] = [false, false]
var _next_scrape := 0.0
var _heat_goal := 0.0
var _heat := 0.0
## Called every frame while a move swings them, with the frame's seconds.
var _swing := Callable()
## The whirl [seconds in it, radians the first end is at, radians a second, metres out].
var _whirl := {}


func setup(model: ChainedDragonModel) -> void:
	name = "Chains"
	_model = model
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_mace_trail = AbyssTrail.new()
	_mace_trail.material_override = TRAIL
	add_child(_mace_trail)
	_mace_trail.wear(TRAIL_LOOK)
	for i in 2:
		var rope := IronRope.new()
		rope.length = HANGING
		rope.wanted_length = HANGING
		add_child(rope)
		_long.append(rope)
		var trail := AbyssTrail.new()
		trail.material_override = TRAIL
		add_child(trail)
		trail.wear(TRAIL_LOOK)
		_trails.append(trail)
		var stub := IronRope.new()
		stub.length = TORN
		stub.wanted_length = TORN
		stub.show_head(false)
		add_child(stub)
		_torn.append(stub)


func rope(side: int) -> IronRope:
	return _long[side]


func show_torn(shown: bool) -> void:
	for stub in _torn:
		stub.visible = shown


## How hot they are to get, 0 to 1. The heat runs from the collar to the ends.
func heat_up(to: float) -> void:
	CoopMode.act_out(self, &"heat_up", [to])
	_heat_goal = to


## Hangs all of them where the model is now.
func follow(delta: float) -> void:
	_heat = move_toward(_heat, _heat_goal, delta * (1.3 if _heat_goal > _heat else 0.7))
	if _swing.is_valid() and delta > 0.0:
		_swing.call(delta)
	_next_scrape -= delta
	for i in 2:
		_long[i].heat = _heat
		_long[i].follow(_model.mark("ChainL" if i == 0 else "ChainR").global_position, delta)
		_listen(i, delta)
		_trails[i].draw(_traced[i])
		_trails[i].follow(_long[i].along(TRAIL_FROM) + Vector3.DOWN * UNDER, _long[i].end() + Vector3.DOWN * UNDER, delta)
		if _torn[i].visible:
			_torn[i].follow(_model.mark("CuffEyeL" if i == 0 else "CuffEyeR").global_position, delta)


## The ball on the tail leaves a trail while the tail is a weapon.
func trace_mace(on: bool, delta: float) -> void:
	_mace_trail.draw(on)
	var ball := _model.mark("Tail").global_position
	_mace_trail.follow(ball.lerp(_model.mark("TailRoot").global_position, 0.55) + Vector3.DOWN * UNDER, ball + Vector3.DOWN * UNDER, delta)


## Tells when an end hits the ground or is dragged over it.
func _listen(i: int, delta: float) -> void:
	var at := _long[i].end()
	if _last_ends[i].is_finite() and delta > 0.0:
		var speed := (at - _last_ends[i]) / delta
		var down := at.y <= IronRope.GROUND + 0.03
		if down and _was_up[i] and -speed.y > FALL_SPEED:
			landed.emit(at)
		elif down and _next_scrape <= 0.0 and Vector2(speed.x, speed.z).length() > SCRAPE_SPEED and speed.length() < 60.0:
			_next_scrape = SCRAPE_EVERY
			scraped.emit(at, speed.normalized())
		_was_up[i] = at.y > 0.8 or (_was_up[i] and not down)
	_last_ends[i] = at


## Lets them hang again; they fly on with what speed they have first.
func rest() -> void:
	CoopMode.act_out(self, &"rest", [])
	_swing = Callable()
	_traced.assign([false, false])
	_heat_goal = 0.0
	for one in _long:
		one.let_go()
		one.shiver = 0.0
		one.pay_out(HANGING, 9.0)
		one.stout = 1.0


func tremble(metres: float) -> void:
	CoopMode.act_out(self, &"tremble", [metres])
	for one in _long:
		one.shiver = metres


#region What it does with them
## Swings both round it, faster and faster, their ends lagging behind, to be at their fastest after seconds. way is 1 or -1,
## the side they go round. They begin where they are, so that a second whirl takes up the first. It goes on until
## throw_back() or rest().
func whirl(seconds: float, reach: float, way: float) -> void:
	CoopMode.act_out(self, &"whirl", [seconds, reach, way])
	var out := (_long[0].end() - _model.global_position) * Vector3(1.0, 0.0, 1.0)
	_whirl = {"age": 0.0, "turn": atan2(out.x, out.z) if out.length_squared() > 0.01 else 0.0, "pace": 0.0, "wide": out.length()}
	for one in _long:
		one.stout = WIELDED
		one.pay_out(reach + 1.5, reach / maxf(seconds * 0.6, 0.1))
	heat_up(1.0)
	_swing = func(delta: float) -> void:
		_whirl.age += delta
		var share := clampf(_whirl.age / seconds, 0.0, 1.0)
		_whirl.pace = lerpf(2.0, WHIRL_PACE, share * share) * way
		_whirl.turn += _whirl.pace * delta
		_whirl.wide = lerpf(_whirl.wide, reach, minf(1.0, delta * (3.0 + 9.0 * share)))
		_traced.assign([share > 0.3, share > 0.3])
		_lead_round(lerpf(0.4, 1.35, share) * way, lerpf(0.35, 1.15, share), 0.34)


## Leads both along a spiral: bend is how many radians the end lags behind the collar, high how high it runs.
func _lead_round(bend: float, high: float, hold: float) -> void:
	var middle := _model.global_position * Vector3(1.0, 0.0, 1.0)
	for i in 2:
		var from := _long[i].along(0.0)
		# The end is where the turn says; the rest of it runs ahead.
		var angle: float = _whirl.turn + PI * i
		var wide: float = maxf(_whirl.wide, 2.4)
		_long[i].drive(func(along: float) -> Vector3:
			var out := Vector3.BACK.rotated(Vector3.UP, angle + bend * (1.0 - along))
			# Up and down a little, each its own way.
			var wave := sin(along * 7.0 + _whirl.age * 21.0 + PI * i) * 0.16 * along
			return middle + out * lerpf(1.6, wide, pow(along, 0.8)) + Vector3.UP * (lerpf(from.y, high, minf(along * 1.6, 1.0)) + wave), hold)


## Lets a whirl go: they are snatched back a little, fly on by themselves and come down.
func throw_back() -> void:
	CoopMode.act_out(self, &"throw_back", [])
	if _whirl.is_empty() or not _swing.is_valid():
		rest()
		return
	var pace: float = _whirl.pace
	var state := {"left": THROW_TIME}
	_swing = func(delta: float) -> void:
		state.left -= delta
		_whirl.age += delta
		_whirl.turn += pace * delta * clampf(state.left / THROW_TIME, 0.0, 1.0)
		_lead_round(1.6 * signf(pace), 0.9, 0.2)
		if state.left <= 0.0:
			rest()


## Lets both trail behind it over the ground while it runs, for seconds.
func drag(seconds: float) -> void:
	CoopMode.act_out(self, &"drag", [seconds])
	var state := {"left": seconds, "age": 0.0}
	for one in _long:
		one.stout = 1.25
		one.pay_out(5.4, 24.0)
	_swing = func(delta: float) -> void:
		state.left -= delta
		state.age += delta
		var back := -_model.global_basis.z.normalized()
		var side := back.cross(Vector3.UP)
		for i in 2:
			var from := _long[i].along(0.0)
			_long[i].drive(func(along: float) -> Vector3:
				# Slithering from side to side, each out to its own.
				var aside := sin(along * 5.0 - state.age * 26.0 + PI * i) * 0.5 * along + (1.9 if i == 0 else -1.9) * minf(along * 2.2, 1.0)
				var at := from + back * along * 5.0 + side * aside
				return Vector3(at.x, lerpf(from.y, 0.12, minf(along * 2.4, 1.0)), at.z), 0.3)
		if state.left <= 0.0:
			for one in _long:
				one.let_go()


## Lashes both over the ground behind it, along a way, from one side to the other.
func lash(way: Vector3, reach: float, wide: float, seconds: float) -> void:
	CoopMode.act_out(self, &"lash", [way, reach, wide, seconds])
	var state := {"age": 0.0}
	for one in _long:
		one.stout = WIELDED
		one.pay_out(reach, reach / maxf(seconds * 0.7, 0.1))
	heat_up(0.9)
	_swing = func(delta: float) -> void:
		state.age += delta
		var share := clampf(state.age / seconds, 0.0, 1.0)
		# Drawn to one side first, then across.
		var side := lerpf(-1.15, 1.25, smoothstep(0.72, 1.12, state.age / seconds))
		var over := way.cross(Vector3.UP) * wide * 0.5
		_traced.assign([share > 0.7, share > 0.7])
		for i in 2:
			var from := _long[i].along(0.0) * Vector3(1.0, 0.0, 1.0)
			_long[i].drive(func(along: float) -> Vector3:
				var late := side - along * 0.55 * smoothstep(0.7, 1.0, share)
				return from + way * reach * along * lerpf(0.5, 1.0, share) + over * (late + (0.22 if i == 0 else -0.22)) \
						+ Vector3.UP * (0.15 + 2.6 * sin(PI * minf(along * 1.1, 1.0)) * (1.0 - smoothstep(0.7, 1.05, share))), 0.3)
		if state.age > seconds + 0.35:
			state.age = -INF
			rest()


## Draws both back, coiling, ready to be thrown at those two places.
func draw_back(ends: Array[Vector3]) -> void:
	CoopMode.act_out(self, &"draw_back", [ends])
	var state := {"age": 0.0}
	for one in _long:
		one.stout = WIELDED
		one.pay_out(4.6)
		one.shiver = 0.05
	heat_up(0.75)
	_swing = func(delta: float) -> void:
		state.age += delta
		var drawn := smoothstep(0.0, 0.5, state.age)
		for i in 2:
			var from := _long[i].along(0.0)
			var way := ((ends[i] - from) * Vector3(1.0, 0.0, 1.0)).normalized()
			var side := way.cross(Vector3.UP) * (-1.0 if i == 0 else 1.0)
			_long[i].drive(func(along: float) -> Vector3:
				# Back past the shoulder and round, the head turning beside it like a sling.
				var spin: float = state.age * 13.0 + PI * i
				var sling := (side * cos(spin) + Vector3.UP * sin(spin)) * 0.75 * drawn * along
				return from - way * sin(PI * along * 0.8) * 2.1 * drawn + side * 1.5 * along + Vector3.UP * (0.7 * along * drawn) + sling, 0.3)


## The same at two places, or at one it has caught, wherever that goes.
func throw_at(ends: Array[Vector3], caught: Node3D, seconds: float) -> void:
	CoopMode.act_out(self, &"throw_at", [ends, caught, seconds])
	throw_out(func(side: int) -> Vector3:
		if not is_instance_valid(caught):
			return ends[side]
		return caught.global_position + Vector3.UP * (0.75 + 0.45 * side), seconds)


## Throws both: their heads are where tip says for each side after seconds, and stay there, the chains taut.
func throw_out(tip: Callable, seconds: float) -> void:
	var state := {"age": 0.0}
	tremble(0.0)
	heat_up(1.0)
	_swing = func(delta: float) -> void:
		state.age += delta
		var share := clampf(state.age / seconds, 0.0, 1.0)
		_traced.assign([share < 1.0, share < 1.0])
		for i in 2:
			var from := _long[i].along(0.0)
			var to := from.lerp(tip.call(i), share)
			_long[i].length = from.distance_to(to) + 0.1
			_long[i].wanted_length = _long[i].length
			_long[i].drive(func(along: float) -> Vector3:
				# It rings from end to end as it is pulled straight.
				var ring := sin(PI * 3.0 * along) * sin(state.age * 60.0) * 0.3 * exp(-state.age * 9.0)
				return from.lerp(to, along) + Vector3.UP * (sin(PI * along) * 0.9 * (1.0 - share) + ring), 1.0)
#endregion
