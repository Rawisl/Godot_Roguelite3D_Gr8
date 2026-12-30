class_name SpiritFox
extends Node3D
## A ghost fox of the Spirit Fox card: a fox with fur of cold blue fire and one great brush that runs in circles round the
## commander, evenly spaced from the others (mates). It always runs the way it looks and turns in curves, its body bent
## along them, and never through the commander: neither on its rounds nor on a leap or the way back. As its next hunt
## comes near it grows, brightens and crouches; then it springs at an enemy in an arc with a trail of fire behind it, and
## with the bite burns away. Once it is rested it takes shape again at the commander's side. Time is game time.

const FIRE := preload("res://art/materials/passive_spirit_fox.tres")
const TRAIL := preload("res://art/materials/passive_trail_fox.tres")
## When each leg comes down, as shares of a stride: at a trot the crossed pairs together, at a gallop the hind pair, then the
## front one. The hind legs first.
const TROT: Array[float] = [0.0, 0.5, 0.5, 0.0]
const GALLOP: Array[float] = [0.0, 0.12, 0.5, 0.62]
## Share of a stride a paw is on the ground, and the metres a stride takes it on: at a trot, at a gallop.
const ON_GROUND := Vector2(0.46, 0.32)
const STRIDE := Vector2(1.04, 1.9)
## Metres behind its hip a hind paw stands, so that the hock is over it.
const HIND_BACK := 0.08
## The height of its spine, about which spirit_fox.gdshader bends its back.
const SPINE := 0.57
## Metres from its middle to its throat and to the root of its tail, and how near those come to its master.
const LENGTH := 0.85
const NARROW := 0.9
## Whether it is there: on its rounds or in a leap, burning away, gone, or taking shape again.
enum Presence { HERE, VANISHING, GONE, COMING }
## Farther from its place than this it is set down there: its master was moved.
const LOST := 22.0

## Metres from the middle of its master it runs its rounds, and how near it ever comes.
@export var ring := 1.75
@export var clear := 1.05
## Metres farther out it is before and behind a master that runs, where its length points at it.
@export var longer := 0.9
## Metres a second on its rounds, and on its way back from a hunt; the share of its rounds it keeps while its master
## runs, and the fastest it goes to keep up.
@export var round_speed := 2.5
@export var return_speed := 10.0
@export var on_the_run := 0.6
## Metres it keeps from the middle of another fox on foot, and how fast it makes that room.
@export var room := 1.4
@export var room_rate := 9.0
@export var most_speed := 17.0
## The sharpest it turns, in radians a second.
@export var most_turn := 9.0
@export var pounce_speed := 32.0
@export var pounce_height := 1.2
## The shortest it is in the air, in seconds.
@export var least_flight := 0.15
## Seconds it gathers itself before it leaves the ground, out of the seconds until the bite.
@export var crouch_time := 0.08
## Seconds more it takes when it has to turn right round to its prey.
@export var turn_time := 0.1
## Metres from the middle of its prey it lands.
@export var bite_gap := 0.6
## How high a paw is lifted.
@export var lift := 0.13
## Metres a second at which its trot begins to turn into a gallop, and at which it has.
@export var trot_speed := 3.2
@export var gallop_speed := 5.5
## How far it leans into a turn, as a share of what would balance it, and at most.
@export var bank := 0.55
@export var most_bank := 0.32
## Size just after a hunt and right before the next.
@export var small := 0.95
@export var big := 1.3
@export var ember_color := Color(0.3, 0.7, 1.0)
@export var ember_gap := 0.09
@export var trail_width := 0.55
@export var trail_life := 0.3
## Seconds it takes to burn away, and to take shape again.
@export var vanish_time := 0.22
@export var appear_time := 0.2

var master: Node3D
## The foxes that run with it, itself among them.
var mates: Array[SpiritFox] = []
## How near the next hunt is, 0 to 1. 0 while it has none to come.
var charge := 0.0
## It has slept off its last hunt: gone after a bite, it may come back.
var rested := true
var _body: MeshInstance3D
var _fire: ShaderMaterial
var _sprites: SkillSprites
var _trail: PassiveRibbon
var _anchor: Node3D
var _time := 0.0
var _stride := 0.0
## 0 standing to 1 stepping out, and 0 at a trot to 1 at a gallop.
var _pace := 0.0
var _gallop := 0.0
## The way it runs and looks, how fast that turns, and its speed.
var _heading := 0.0
var _turn := 0.0
var _speed := 0.0
var _master_at := Vector3.ZERO
var _master_speed := Vector3.ZERO
var _size := 1.0
var _heat := 0.0
## The lean of its body, and where its paws are, from the body's own origin.
var _pitch := 0.0
var _roll := 0.0
var _height := 0.0
## How its back is bent: to the side along a turn, with the swing of its steps besides, and up as it gathers its legs.
var _curl := 0.0
var _bend := 0.0
var _arch := 0.0
## How its head turns on the neck, up and to the left.
var _nod := Vector2.ZERO
var _paws: Array[Vector3] = []
var _tail := FoxTail.new()
var _presence := Presence.HERE
## How much of it the fire has eaten, 0 to 1.
var _eaten := 0.0
var _ember_wait := 0.0
## The pounce: {prey (untyped: may be freed), from, speed and looked (as it began), crouch (seconds), outwards (it turns to the right, whichever way is shorter), up (where it leaves the ground), to, round (from
## its master to the point it bends round, or INF), age, time}; empty while it follows.
var _leap := {}


func _ready() -> void:
	top_level = true
	_sprites = SkillSprites.new()
	_sprites.top_level = true
	add_child(_sprites)
	_fire = FIRE.duplicate() as ShaderMaterial
	_body = _part(PassiveShapes.fox(), _fire, Vector3.ZERO)
	# The legs reach out of the box of the mesh as it runs.
	_body.extra_cull_margin = 0.8
	_fire.set_shader_parameter(&"hips", PackedVector3Array(PassiveShapes.FOX_HIPS))
	_fire.set_shader_parameter(&"thigh", PassiveShapes.FOX_THIGH)
	_fire.set_shader_parameter(&"shin", PassiveShapes.FOX_SHIN)
	_fire.set_shader_parameter(&"tail_length", PassiveShapes.FOX_TAIL)
	for hip in PassiveShapes.FOX_HIPS:
		_paws.append(Vector3(hip.x, 0.0, hip.z))
	_size = small
	if is_instance_valid(master):
		_master_at = master.global_position
		_set_down()


func _part(mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	node.position = at
	add_child(node)
	return node


## Which of the foxes that run together this is: they start a stride and a breath apart, evenly round their master.
func step_ahead(nth: int, of: int) -> void:
	_stride = float(nth) / maxi(of, 1)
	_time = 1.7 * nth
	_heading = TAU * nth / maxi(of, 1)


## Leaps at prey, round its master when that is in the way. Returns the game seconds until it bites.
func pounce(prey: Node3D) -> float:
	if _presence == Presence.GONE:
		_appear(_flat(prey.global_position - master.global_position))
	var up := _clear_of_master(global_position + _way_of(_heading) * _speed * crouch_time * 0.5)
	var to := _beside(prey, up)
	var around := _way_round(up, to)
	var length := up.distance_to(to)
	if around.is_finite():
		length = 0.5 * (length + up.distance_to(master.global_position + around) + to.distance_to(master.global_position + around))
	var way := (master.global_position + around if around.is_finite() else to) - up
	var turns := angle_difference(_heading, atan2(-way.x, -way.z))
	# Its master is on its left: it does not swing its head through it to look back.
	var outwards := turns > 1.9 and _flat(up - master.global_position).length() < ring * 1.5
	if outwards:
		turns -= TAU
	var crouch := crouch_time + turn_time * absf(turns) / PI
	var time := crouch + maxf(length / pounce_speed, least_flight)
	_leap = {"prey": prey, "from": global_position, "speed": _speed, "looked": _heading, "up": up, "to": to, "round": around,
			"outwards": outwards, "age": 0.0, "crouch": crouch, "time": time}
	return time


func is_pouncing() -> bool:
	return not _leap.is_empty()


func is_vanishing() -> bool:
	return _presence == Presence.VANISHING


## Out of the round of the others: on a leap, or not there.
func is_away() -> bool:
	return is_pouncing() or is_vanishing() or _presence == Presence.GONE


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not is_instance_valid(master):
		return
	if _presence == Presence.GONE:
		if not rested:
			return
		_appear()
	if is_pouncing():
		_fly(delta)
	elif is_vanishing():
		_run_out(delta)
	else:
		_follow(delta)
	_burn(delta)
	_pace = lerpf(_pace, clampf(_speed / 1.4, 0.0, 1.0), _soft(9.0, delta))
	_gallop = lerpf(_gallop, smoothstep(trot_speed, gallop_speed, _speed), _soft(7.0, delta))
	# It grows with its charge, and shrinks back softly after the leap.
	_size = lerpf(_size, lerpf(small, big, charge), _soft(7.0, delta))
	scale = Vector3.ONE * _size
	_heat = lerpf(_heat, 1.0 if is_pouncing() else charge * charge * 0.7, _soft(12.0, delta))
	_run(delta)
	_fire.set_shader_parameter(&"game_time", _time)
	_fire.set_shader_parameter(&"heat", _heat)
	_ember_wait -= delta
	if _ember_wait <= 0.0:
		_ember_wait = ember_gap
		_sprites.spawn(SkillSprites.KIND_SPARK, _tail.tip(), Vector3.UP * 0.7, 0.1, 0.45, ember_color, 1.0)


func _fly(delta: float) -> void:
	_leap.age = float(_leap.age) + delta
	var age := float(_leap.age)
	var up: Vector3 = _leap.up
	var prey = _leap.prey
	if is_instance_valid(prey):
		_leap.to = _beside(prey, up)
	var to: Vector3 = _leap.to
	var around: Vector3 = _leap.round
	var middle := master.global_position + around if around.is_finite() else (up + to) * 0.5
	var crouch := float(_leap.crouch)
	if age < crouch:
		# It slows down, turns to its prey and sinks on its haunches.
		var from: Vector3 = _leap.from
		var slowed := age / crouch
		global_position = from.lerp(up, slowed * (2.0 - slowed))
		_speed = float(_leap.speed) * (1.0 - slowed)
		var way := middle - up
		var turns := angle_difference(float(_leap.looked), atan2(-way.x, -way.z))
		if bool(_leap.outwards) and turns > 0.0:
			turns -= TAU
		_look(float(_leap.looked) + turns * smoothstep(0.0, 1.0, slowed), delta)
		return
	if _trail == null:
		_leave_ground()
	var share := clampf((age - crouch) / maxf(float(_leap.time) - crouch, 0.01), 0.0, 1.0)
	# Slow off the ground, fastest as it strikes.
	var gone := share * share * 0.45 + share * 0.55
	var next := _clear_of_master(up.lerp(middle, gone).lerp(middle.lerp(to, gone), gone)) + Vector3.UP * sin(PI * gone) * pounce_height
	_speed = minf(_flat(next - global_position).length() / maxf(delta, 0.0001), most_speed)
	var goes := next - global_position
	if _flat(goes).length_squared() > 0.0001:
		_look(lerp_angle(_heading, atan2(-goes.x, -goes.z), _soft(24.0, delta)), delta)
	global_position = next
	if share >= 1.0:
		_land()


## Turns to that heading, and bends as it does.
func _look(heading: float, delta: float) -> void:
	var turned := angle_difference(_heading, heading) / maxf(delta, 0.0001)
	_turn = lerpf(_turn, clampf(turned, -most_turn, most_turn), _soft(20.0, delta))
	_heading = wrapf(heading, -PI, PI)
	rotation.y = _heading


## Where it lands to bite prey: this side of it, and not on its master.
func _beside(prey: Node3D, from: Vector3) -> Vector3:
	var way := _flat(prey.global_position - from)
	return _clear_of_master(prey.global_position - way.limit_length(bite_gap))


## From its master to the point a leap bends round, so that it passes by it; INF when it is not in the way.
func _way_round(from: Vector3, to: Vector3) -> Vector3:
	var way := _flat(to - from)
	var at := master.global_position
	if way.length_squared() < 0.01:
		return Vector3.INF
	var past := _flat(from - at) + way * clampf(_flat(at - from).dot(way) / way.length_squared(), 0.0, 1.0)
	if past.length() >= clear:
		return Vector3.INF
	# By the side it passes already; straight at its master, by the one it runs to.
	var side := way.normalized().rotated(Vector3.UP, PI * 0.5)
	if side.dot(past if past.length() > 0.25 else _way_of(_heading)) < 0.0:
		side = -side
	# Prey that stands by its master is bitten from there, so the end of the bend may graze it.
	var out := clear
	for i in 7:
		out += 0.35
		if _nearest(from - at, side * out, to - at) >= clear * 0.8:
			break
	return side * out


## How near a bend through these three points comes to the middle, over the floor.
static func _nearest(from: Vector3, middle: Vector3, to: Vector3) -> float:
	var near := INF
	for i in 11:
		var share := i / 10.0
		near = minf(near, _flat(from.lerp(middle, share).lerp(middle.lerp(to, share), share)).length())
	return near


## The point, or the nearest one to it that is not on its master.
func _clear_of_master(point: Vector3) -> Vector3:
	var out := _flat(point - master.global_position)
	if out.length() >= clear:
		return point
	var way := out.normalized() if out.length_squared() > 0.0001 else _way_of(_heading)
	var moved := master.global_position + way * clear
	return Vector3(moved.x, point.y, moved.z)


static func _flat(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


static func _way_of(heading: float) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, heading)


func _leave_ground() -> void:
	_anchor = Node3D.new()
	add_child(_anchor)
	_anchor.position = Vector3(0.0, 0.6, 0.3)
	_trail = PassiveRibbon.follow(self, _anchor, TRAIL, trail_width * scale.x, trail_life)
	for i in 5:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5.0)
		_sprites.spawn(SkillSprites.KIND_GLOW, global_position + out * 0.2, out * 1.8 + Vector3.UP * 0.5, 0.45, 0.35, ember_color, 3.0)


func _land() -> void:
	_leap = {}
	_speed *= 0.3
	_presence = Presence.VANISHING
	_flare(global_position, _way_of(_heading), 9)
	# The trail runs out by itself once its anchor is gone.
	if is_instance_valid(_anchor):
		_anchor.queue_free()
	_anchor = null
	_trail = null


## Burnt away or taking shape, a little more each frame.
func _burn(delta: float) -> void:
	match _presence:
		Presence.VANISHING:
			_eaten = minf(_eaten + delta / vanish_time, 1.0)
			if _eaten >= 1.0:
				_presence = Presence.GONE
				_body.hide()
		Presence.COMING:
			_eaten = maxf(_eaten - delta / appear_time, 0.0)
			if _eaten <= 0.0:
				_presence = Presence.HERE
	_fire.set_shader_parameter(&"gone", _eaten)


## Takes shape on its rounds: on that side of its master, or where the others leave the most room.
func _appear(side := Vector3.ZERO) -> void:
	var way := side.normalized()
	if side.length_squared() < 0.01:
		var widest := -1.0
		for i in 12:
			var at := _way_of(_heading + TAU * i / 12.0)
			var free := TAU
			for mate in mates:
				if mate != self and is_instance_valid(mate) and not mate.is_away():
					free = minf(free, at.angle_to(_flat(mate.global_position - master.global_position)))
			if free > widest + 0.01:
				widest = free
				way = at
	# On its rounds it has its master on its left.
	var along := way.rotated(Vector3.UP, PI * 0.5)
	_heading = atan2(-along.x, -along.z)
	_presence = Presence.COMING
	_eaten = 1.0
	_heat = 1.0
	_size = small
	_set_down()
	_tail.hang_anew()
	_body.show()
	_flare(global_position, Vector3.ZERO, 6)


## Licks of its fire round that place, that drift off along way.
func _flare(at: Vector3, way: Vector3, count: int) -> void:
	for i in count:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / count)
		_sprites.spawn(SkillSprites.KIND_GLOW, at + out * 0.35 + Vector3.UP * (0.35 + 0.12 * (i % 3)), out * 0.9 + way * 2.0 + Vector3.UP * (0.8 + 0.4 * (i % 2)),
				0.5, 0.4, ember_color, 3.0)
		if i % 2 == 0:
			_sprites.spawn(SkillSprites.KIND_SPARK, at + out * 0.2 + Vector3.UP * 0.6, out * 2.2 + way * 2.5 + Vector3.UP * 1.6, 0.13, 0.5, ember_color, 1.5)


## Runs a last step on as it burns away.
func _run_out(delta: float) -> void:
	_speed = lerpf(_speed, 0.0, _soft(6.0, delta))
	global_position = _clear_of_master(global_position + _way_of(_heading) * _speed * delta)


## Runs its rounds, or back to them, in curves: it goes the way it looks, and turns no faster than most_turn.
func _follow(delta: float) -> void:
	var step := minf(delta, 0.05)
	var at := master.global_position
	_master_speed = _master_speed.lerp(_flat(at - _master_at) / maxf(delta, 0.0001), _soft(12.0, delta)).limit_length(most_speed)
	_master_at = at
	var out := _flat(global_position - at)
	if out.length() > LOST:
		_set_down()
		return
	var way := _wanted(out)
	var off := angle_difference(_heading, atan2(-way.x, -way.z))
	_turn = lerpf(_turn, clampf(off * 9.0, -most_turn, most_turn), _soft(20.0, step))
	_heading = wrapf(_heading + _turn * step, -PI, PI)
	# It slows down for a sharp turn.
	_speed = lerpf(_speed, minf(way.length(), most_speed) * maxf(cos(off), 0.35), _soft(8.0, step))
	var next := global_position + _way_of(_heading) * _speed * step
	for end: float in [-LENGTH, LENGTH]:
		var from_master := _flat(next + _way_of(_heading) * end * _size - at)
		if from_master.length() < NARROW:
			next += from_master.normalized() * (NARROW - from_master.length()) * _soft(30.0, step)
	next = _clear_of_master(next + _off_mates(next) * _soft(room_rate, step))
	next.y = lerpf(global_position.y, at.y, _soft(8.0, step))
	global_position = next
	rotation.y = _heading


## The way to go from there to be out of the bodies of the foxes on foot with it. Each of two goes its half.
func _off_mates(from: Vector3) -> Vector3:
	var off := Vector3.ZERO
	for mate in mates:
		if mate == self or not is_instance_valid(mate) or mate.is_away():
			continue
		var gap := _flat(from - mate.global_position)
		var away := gap.normalized() if gap.length_squared() > 0.0001 else _way_of(_heading + PI * 0.5)
		off += away * maxf(room - gap.length(), 0.0) * 0.5
	return off


## The speed it would like to have, out metres from its master: along the ring, onto it from wherever it is, and with it.
func _wanted(out: Vector3) -> Vector3:
	var far := out.length()
	var away := out / far if far > 0.01 else Vector3.RIGHT
	var along := away.rotated(Vector3.UP, PI * 0.5)
	var running := clampf(_master_speed.length() / 5.0, 0.0, 1.0)
	var lane := ring + longer * running * pow(away.dot(_master_speed.normalized()), 2.0)
	var goes := round_speed * lerpf(1.0, on_the_run, running)
	var even := TAU / maxi(mates.size(), 1)
	var ahead := TAU
	var free := 1.0
	for mate in mates:
		if mate == self or not is_instance_valid(mate) or mate.is_away():
			continue
		var theirs := _flat(mate.global_position - master.global_position)
		# It does not run up on the one before it.
		if (theirs - out).dot(_way_of(_heading)) > 0.0:
			free = minf(free, clampf((out.distance_to(theirs) - 1.5) / 1.8, 0.2, 1.0))
		if theirs.length() > ring * 2.0:
			continue
		ahead = minf(ahead, fposmod(away.signed_angle_to(theirs, Vector3.UP), TAU))
		# The one that comes back stays outside until there is room.
		if far > theirs.length():
			lane = maxf(lane, ring + 1.1 * clampf((2.8 - out.distance_to(theirs)) / 1.4, 0.0, 1.0))
	if ahead < TAU:
		goes *= 1.0 + 0.5 * clampf((ahead - even) / even, -1.0, 1.0)
	var over := far - lane
	var inwards := minf(over * 3.0, return_speed) if over > 0.0 else maxf(over * 4.0, -4.0)
	return _master_speed + (along * (goes + clampf(over, 0.0, 3.0) * 1.4) - away * inwards) * free


## Sets it on its rounds, on the side of its master its heading leaves on its left.
func _set_down() -> void:
	var out := _way_of(_heading).rotated(Vector3.UP, -PI * 0.5)
	global_position = master.global_position + out * ring
	_speed = round_speed
	_turn = 0.0
	rotation.y = _heading


## The share of the way to go in delta seconds to close in at rate, the same at any frame rate.
static func _soft(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


## Moves the body and sets the paws: a trot that turns into a gallop, the paws down on the ground under a body that rocks over
## them and leans and bends into its turns; a crouch, a stretch through the air and back. Standing, it breathes.
func _run(delta: float) -> void:
	# A stride takes it as far as the paws do that are on the ground.
	_stride = fposmod(_stride + delta * _speed / (lerpf(STRIDE.x, STRIDE.y, _gallop) * _size), 1.0)
	var crouching := is_pouncing() and float(_leap.age) < float(_leap.crouch)
	var flying := is_pouncing() and not crouching
	var pitch := sin(TAU * (_stride + 0.06)) * 0.1 * _gallop - charge * charge * 0.05
	# At a trot it springs off each pair of legs, its hips and shoulders swinging against each other.
	var trots := (1.0 - _gallop) * _pace
	var height := sin(TAU * (_stride * 2.0 + 0.1)) * 0.034 * trots + cos(TAU * (_stride - 0.02)) * 0.05 * _gallop * _pace \
			- 0.05 * _pace + sin(_time * 2.2) * 0.008
	pitch += sin(TAU * (_stride * 2.0 + 0.3)) * 0.03 * trots
	var swing := sin(TAU * (_stride + 0.1)) * trots
	var arch := cos(TAU * (_stride + 0.05)) * 0.34 * _gallop
	if crouching:
		pitch = 0.12
		height = -0.15
		arch = 0.45
	elif flying:
		var crouch := float(_leap.crouch)
		var gone := clampf((float(_leap.age) - crouch) / maxf(float(_leap.time) - crouch, 0.01), 0.0, 1.0)
		pitch = lerpf(0.38, -0.42, gone)
		height = 0.0
		arch = lerpf(-0.3, 0.2, gone)
	_pitch = lerpf(_pitch, pitch, _soft(16.0, delta))
	_height = lerpf(_height, height, _soft(16.0, delta))
	_arch = lerpf(_arch, arch, _soft(16.0, delta))
	_roll = lerpf(_roll, clampf(_turn * _speed / 9.8 * bank, -most_bank, most_bank), _soft(8.0, delta))
	_curl = lerpf(_curl, clampf(_turn * _size / maxf(_speed, 1.5), -0.95, 0.95), _soft(9.0, delta))
	# Its head stays level over the rocking body, dips a little with each step, and looks where it turns before the body does.
	var nod := Vector2(-_pitch * 0.8 - sin(TAU * (_stride * 2.0 + 0.02)) * 0.06 * trots, clampf(_turn * 0.1, -0.4, 0.4) - swing * 0.05)
	_nod = _nod.lerp(Vector2(0.2 if crouching else (-_pitch * 0.5 if flying else nod.x), nod.y), _soft(14.0, delta))
	# It leans forward about its middle, not about the ground under it; into a turn about its paws.
	var middle := Vector3(0.0, 0.5, 0.0)
	var lean := Basis(Vector3.RIGHT, _pitch)
	_body.transform = Transform3D(Basis(Vector3.BACK, _roll + swing * 0.055)) * Transform3D(lean, middle - lean * middle + Vector3.UP * _height)
	var ground := _body.transform.affine_inverse()
	var bends := PackedVector3Array()
	for i in PassiveShapes.FOX_HIPS.size():
		var hip := PassiveShapes.FOX_HIPS[i]
		var hind := i < 2
		var goal: Vector3
		var flick := 0.0
		if flying:
			goal = hip + (Vector3(0.0, -0.3, 0.36) if hind else Vector3(0.0, -0.22, -0.38))
		else:
			var share := fposmod(_stride - lerpf(TROT[i], GALLOP[i], _gallop), 1.0)
			goal = ground * _paw_on_ground(hip, share)
			var swung := _swung(share)
			# The paw hangs back as it is lifted, and opens again before it comes down.
			flick = sin(TAU * swung) * (0.75 if swung < 0.5 else 0.3) * _pace
		_paws[i] = _paws[i].lerp(goal, _soft(16.0 if is_pouncing() else 34.0, delta))
		bends.append(leg_bend(_paws[i] - hip, hind, _pitch) - Vector3(0.0, 0.0, flick))
	_fire.set_shader_parameter(&"bends", bends)
	_bend = _curl + swing * 0.16
	_fire.set_shader_parameter(&"curl", _bend)
	_fire.set_shader_parameter(&"look", _nod)
	_fire.set_shader_parameter(&"arch", _arch)
	_tail.follow(global_transform * _body.transform, _rump(), minf(master.global_position.y, global_position.y), master.global_position, delta)
	_fire.set_shader_parameter(&"joints", _tail.bones)


## Where the tail grows on the bent back, as spirit_fox.gdshader bends it.
func _rump() -> Transform3D:
	var root := PassiveShapes.FOX_RUMP
	var aside := -_bend * root.z
	var turned := Basis(Vector3.UP, aside) * Basis(Vector3.RIGHT, _arch * root.z)
	return Transform3D(turned, turned * Vector3(0.0, root.y - SPINE, 0.0) + Vector3(-_bend * root.z * root.z * 0.5,
			SPINE - _arch * root.z * root.z * 0.5, root.z * (1.0 - aside * aside / 6.0)))


## The share of the way through the air a paw has come at that share of its stride, 0 on the ground.
func _swung(share: float) -> float:
	var down := lerpf(ON_GROUND.x, ON_GROUND.y, _gallop)
	return maxf(share - down, 0.0) / (1.0 - down)


## Where the paw under hip is at that share of its own stride: it goes back along the ground, then is lifted and swung forward.
func _paw_on_ground(hip: Vector3, share: float) -> Vector3:
	var down := lerpf(ON_GROUND.x, ON_GROUND.y, _gallop)
	var wide := lerpf(STRIDE.x, STRIDE.y, _gallop) * down * 0.5 * _pace
	var under := hip.z + (HIND_BACK * (1.0 - _gallop) if hip.z > 0.0 else 0.0)
	if share < down:
		return Vector3(hip.x, 0.0, under + lerpf(-wide, wide, share / down))
	var swing := _swung(share)
	# Up quickly, then reaching forward and down; a front paw higher than a hind one.
	var high := sin(PI * pow(swing, 0.75)) * lift * (1.0 if hip.z > 0.0 else 1.35)
	return Vector3(hip.x, high * _pace, under + lerpf(wide, -wide, smoothstep(0.0, 1.0, swing)))


## The turns of thigh, shin and paw that bring the sole to that place from the hip. A hind leg bends its hock back, a front one its
## knee forward. body_lean is the lean of the body, which the paw does not share.
static func leg_bend(to: Vector3, hind: bool, body_lean: float) -> Vector3:
	var upper := PassiveShapes.FOX_THIGH
	var lower := PassiveShapes.FOX_SHIN
	var ankle := to + Vector3.UP * PassiveShapes.FOX_PAW
	var far := clampf(Vector2(ankle.y, ankle.z).length(), absf(upper - lower) + 0.08, upper + lower - 0.004)
	var way := atan2(-ankle.z, -ankle.y)
	var side := -1.0 if hind else 1.0
	var thigh := way + side * acos(clampf((upper * upper + far * far - lower * lower) / (2.0 * upper * far), -1.0, 1.0))
	var shin := way - side * acos(clampf((lower * lower + far * far - upper * upper) / (2.0 * lower * far), -1.0, 1.0))
	return Vector3(thigh, shin - thigh, -body_lean * 0.8 - shin * 0.75)
