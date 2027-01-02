extends "res://levels/cave/enemies/break_fx.gd"
## A change of Viêm Long's shape as a scene of its own. The break stage (boss_break_cutscene.gd) holds
## the battle, frames the picture and gives the time; this moves the dragon by it, lays out its effects
## and says where the lens is (view). Each change is a file beside this one with its STYLE, LENGTH,
## BURST (when the new shape is put on) and SHOT, and:
##     _open()          the first picture: cues and camera are laid out
##     _play(t, step)   what goes on between the cues
##     _swap()          the burst
##     _shut()          leaves the dragon as the fight takes it on, whether the scene ran out or was skipped
## The camera is a list of stretches (_stretch), cut from one to the next, and taken one of TAKES ways:
## from either side and nearer or farther, never the same twice running while another is as clear.

const InfernoFx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const ShotAngles := preload("res://entities/enemy/cutscene/shot_angles.gd")
## The middle of the field it fights over.
const MIDDLE := Vector3(2.0, 0.0, 0.0)
## The side the lens is on and how far off it stands, for each way of filming.
const TAKES: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.22), Vector2(-1.0, 1.22)]
## Seconds its last effects stay after it.
const LINGER := 2.0
## A lens this near a thing standing on the field (metres past its radius) goes over it: no lower than CLEARS.
const CROWDED := 1.6
const CLEARS := 2.9
## Where no take sees past something, the lens looks down from this high.
const HIGH_EYE := 9.0

static var _last_take := {}

## Which of TAKES it is filmed by.
var take := 0
var dragon: Node3D
## Effects, which stay where they are put while the dragon moves.
var world: Node3D
## Seconds into the scene.
var now := 0.0
## Where the dragon stood as it began.
var home := Vector3.ZERO
var side := 1.0
var wide := 1.0

var _style := &""
## [seconds, Callable], in order.
var _cues: Array[Array] = []
## {from, eye, eye_to, at, at_to, fov, fov_to}, in order.
var _stretches: Array[Dictionary] = []
var _jolt := 0.0
## Where the lens follows the body: its chest, smoothed.
var _followed := Vector3.ZERO
var _done := false
var _left := LINGER


func setup(boss: Node3D, style: StringName) -> void:
	super(boss, style)
	dragon = boss
	_style = style


func _build() -> void:
	world = Node3D.new()
	world.top_level = true
	add_child(world)
	home = dragon.global_position
	_take_skeleton()
	_open()
	_followed = body_point()


## The stage lets so many seconds of the scene go by.
func run(seconds: float) -> void:
	if _done or seconds <= 0.0:
		return
	now += seconds
	while not _cues.is_empty() and _cues[0][0] <= now:
		(_cues.pop_front()[1] as Callable).call()
	_play(now, seconds)
	_followed = _followed.lerp(body_point(), 1.0 - exp(-14.0 * seconds))


## Ends it now: what was still to come is left out, and the dragon is put as the fight takes it on.
func finish() -> void:
	if _done:
		return
	burst()
	_done = true
	_cues.clear()
	dragon.rotation = Vector3(0.0, dragon.rotation.y, 0.0)
	if dragon.anim_player != null:
		dragon.anim_player.speed_scale = 1.0
	_shut()


func burst() -> void:
	if _since >= 0.0:
		return
	_since = 0.0
	_swap()
	_take_skeleton()


func _process(delta: float) -> void:
	_time += delta
	if _since >= 0.0:
		_since += delta
	if not _done:
		if not is_instance_valid(dragon):
			queue_free()
		return
	_left -= delta
	_light.light_energy = maxf(0.0, _light.light_energy - delta * 4.0)
	if _left <= 0.0:
		queue_free()


## Where the lens is now, what it looks at, how wide, and the jolt it has just been given.
func view() -> Dictionary:
	var i := 0
	while i + 1 < _stretches.size() and _stretches[i + 1].from <= now:
		i += 1
	var stretch := _stretches[i]
	var until: float = _stretches[i + 1].from if i + 1 < _stretches.size() else _length()
	var u := smoothstep(0.0, 1.0, (now - float(stretch.from)) / maxf(until - float(stretch.from), 0.01))
	var shake := _jolt
	_jolt = 0.0
	var eye: Vector3 = (stretch.eye as Vector3).lerp(stretch.eye_to, u)
	eye.y = maxf(eye.y, 0.35)
	return {"eye": eye, "at": _spot(stretch.at).lerp(_spot(stretch.at_to), u),
			"fov": lerpf(stretch.fov, stretch.fov_to, u), "shake": shake}


# ---------------------------------------------------------------- for the scene's own script

func _open() -> void:
	pass


func _play(_t: float, _step: float) -> void:
	pass


func _swap() -> void:
	pass


func _shut() -> void:
	pass


## What is settled of the scene before it begins, where the dragon goes after the commander hero. The co-op server
## settles it for every machine.
static func plan(_dragon: Node3D, _hero: Node3D) -> Dictionary:
	return {}


## Leaves the dragon as the fight takes it on. Every scene has its own, for the co-op server, which films nothing.
static func leave(_dragon: Node3D, _plan: Dictionary) -> void:
	pass


func _length() -> float:
	return (get_script().get_script_constant_map()["LENGTH"] as float)


## Something to do so many seconds in.
func cue(seconds: float, act: Callable) -> void:
	var at := _cues.size()
	while at > 0 and _cues[at - 1][0] > seconds:
		at -= 1
	_cues.insert(at, [seconds, act])


## From so many seconds, the lens goes from eye to eye_to while it looks from at to at_to; either look
## may be a Callable that gives a place, such as following().
func _stretch(from: float, eye: Vector3, eye_to: Vector3, at: Variant, at_to: Variant, fov: float, fov_to: float) -> void:
	if ShotAngles.crowded(get_tree(), eye, CROWDED) or ShotAngles.crowded(get_tree(), eye_to, CROWDED):
		eye.y = maxf(eye.y, CLEARS)
		eye_to.y = maxf(eye_to.y, CLEARS)
	_stretches.append({"from": from, "eye": eye, "eye_to": eye_to, "at": at, "at_to": at_to, "fov": fov, "fov_to": fov_to})


## The dragon's chest, raised so many metres, wherever it gets to.
func following(raised := 0.0) -> Callable:
	return func() -> Vector3: return _followed + Vector3.UP * raised


## Picks the take: one that nothing on the field stands in the way of, and not the last one. Returns how
## many ends of its stretches are still hidden.
func _pick_take(lay: Callable) -> int:
	var clearest: Array[int] = []
	var least := 1000
	for i in TAKES.size():
		var lost := _lost(lay, i)
		if lost < least:
			least = lost
			clearest.clear()
		if lost == least:
			clearest.append(i)
	if clearest.size() > 1:
		clearest.erase(_last_take.get(_style, -1))
	take = clearest.pick_random()
	_last_take[_style] = take
	_stretches.clear()
	side = TAKES[take].x
	wide = TAKES[take].y
	lay.call()
	return least


## Lifts the lens over whatever it cannot see past.
func _lift_blocked() -> void:
	for stretch in _stretches:
		for pair: Array in [["eye", "at"], ["eye_to", "at_to"]]:
			var at: Vector3 = stretch[pair[1]] if stretch[pair[1]] is Vector3 else home + Vector3.UP * 2.0
			if not ShotAngles.sees(dragon, at, stretch[pair[0]]):
				var eye: Vector3 = stretch[pair[0]]
				eye.y = maxf(eye.y, HIGH_EYE)
				stretch[pair[0]] = eye


## How many ends of its stretches something stands in front of, in take i.
func _lost(lay: Callable, i: int) -> int:
	_stretches.clear()
	side = TAKES[i].x
	wide = TAKES[i].y
	lay.call()
	var lost := 0
	for stretch in _stretches:
		for pair: Array in [[stretch.eye, stretch.at], [stretch.eye_to, stretch.at_to]]:
			# What is followed is not there yet: the dragon's own place stands for it.
			var at: Vector3 = pair[1] if pair[1] is Vector3 else home + Vector3.UP * 2.0
			if not ShotAngles.sees(dragon, at, pair[0]):
				lost += 1
	return lost


func _spot(look: Variant) -> Vector3:
	return look if look is Vector3 else (look as Callable).call()


## A jolt of the lens.
func jolt(strength: float) -> void:
	_jolt = maxf(_jolt, strength)


## Plays one of its clips, coming into it over so many seconds; from: seconds into the clip that it is taken up.
func clip(name: StringName, blend := 0.15, speed := 1.0, from := 0.0) -> void:
	dragon.anim_player.speed_scale = speed
	dragon.anim_player.play(name, blend)
	if from > 0.0:
		dragon.anim_player.seek(from)


## Where one of its bones is in the world.
func bone(bone_name: String) -> Vector3:
	var index := _skeleton.find_bone(bone_name)
	if index < 0:
		return dragon.global_position
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(index).origin


func bone_frame(bone_name: String) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone_name))


func body_point() -> Vector3:
	return bone("chest")


## A number of extras, fewer on a phone.
func some(count: int) -> int:
	return maxi(1, count / 2) if lean else count


## The skeleton of the form it wears now.
func _take_skeleton() -> void:
	_skeleton = dragon.look.find_children("*", "Skeleton3D", true, false)[0]
