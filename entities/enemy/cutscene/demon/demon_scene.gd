class_name DemonScene
extends "res://levels/cave/enemies/break_fx.gd"
## What one boss of the dark point does in its two staged moments: as it comes (boss_entrance.gd) and as its fight turns
## (boss_break_cutscene.gd). The stage has the view and the time; the scene moves the body by that time, with the motions
## and the effects of the boss's own moves, and lets them go on their cues. Each boss has a script of its own beside this,
## named after its id:
##     ENTER_SHOT, TURN_SHOT  how it is taken, by the words of SHOTS in the two stages. clear: metres round it kept free,
##                            shade: how much the picture is darkened round it (the map is dark enough by itself)
##     _enter(), _turn()      lay out the cues of either
##     _arrive(), _break_out()  the moment it is there (LAND), and the moment it bursts (DemonBoss.TURN_AT)
##     _each(t)               what goes on between the cues
##     place(t)               where the model is from where it stands, as it comes

const FOLDER := "res://entities/enemy/cutscene/demon/%s_scene.gd"
## Each with the colour of its scenes: the light on it, and the flash.
const BOSSES: Dictionary[StringName, Color] = {
	&"black_dragon": Color("a24dff"), &"brood_queen": Color("b95cff"), &"abyss_duelist": Color("ff3a5c"), &"shadow_dragon": Color("7a3cff"),
	&"sacrifice_hierophant": Color("e0203c"), &"chained_dragon": Color("ff6a1e"), &"demon_lord": Color("ff3d2e"),
}
## Seconds into the entrance that it is there: LAND in boss_entrance.gd.
const LAND := 0.75
## Degrees to either side of its face that are kept free: see ways_round.
const OPEN_SIDE := 58.0
## A step the body is moved by before the first picture, so that it is in its pose by then.
const WARM_STEP := 0.08
## Follows its height at once, whatever its weight does otherwise.
const AT_ONCE := 1000.0

static var _scripts: Dictionary[StringName, GDScript] = {}

var demon: DemonBoss
var body: DemonBossModel
var paint: DemonFxLook
## What its effects are put under.
var field: Node
## It comes; otherwise its fight turns.
var is_entering := false

## [seconds, Callable], in order.
## Strength of the light of its own colour that stays on it, so that a dark body is seen on a dark map.
var fill := 1.4

var _cues: Array[Array] = []
var _reached := 0.0
var _hangs := false
var _rates := Vector2.ZERO


static func has(boss_id: StringName) -> bool:
	return BOSSES.has(boss_id)


## A new scene of a boss, null for one that has none.
static func of(boss_id: StringName) -> DemonScene:
	return _script_of(boss_id).new() as DemonScene if has(boss_id) else null


## ENTER_SHOT or TURN_SHOT of a boss.
static func shot(boss_id: StringName, which: StringName) -> Dictionary:
	return _script_of(boss_id).get_script_constant_map()[which]


## Reads the scenes of all of them from disk, as their map is loaded and not as the first boss comes.
static func read_all() -> void:
	for boss_id in BOSSES:
		_script_of(boss_id)


static func _script_of(boss_id: StringName) -> GDScript:
	if not _scripts.has(boss_id):
		_scripts[boss_id] = load(FOLDER % boss_id) as GDScript
	return _scripts[boss_id]


func setup(boss: Node3D, style: StringName) -> void:
	super(boss, style)
	_color = BOSSES.get(style, _color)
	demon = boss as DemonBoss
	body = demon.body_model()
	paint = demon.look_of_fx()
	field = boss.get_parent()


func _build() -> void:
	is_entering = progress >= 0.0
	if is_entering:
		body.stand_here()
		_enter()
	else:
		_turn()


func _exit_tree() -> void:
	come_down()


#region For the boss's own script
func _enter() -> void:
	pass


func _turn() -> void:
	pass


func _arrive() -> void:
	pass


func _break_out() -> void:
	pass


func _each(_t: float) -> void:
	pass


func place(_t: float) -> Transform3D:
	return Transform3D.IDENTITY


## Something to do so many seconds in.
func cue(seconds: float, act: Callable) -> void:
	var at := _cues.size()
	while at > 0 and _cues[at - 1][0] > seconds:
		at -= 1
	_cues.insert(at, [seconds, act])


func feet() -> Vector3:
	return demon.feet()


func ahead() -> Vector3:
	return demon.global_basis.z.normalized()


## Ways out from it all round but for the side the lens looks from, so that nothing big stands before it.
func ways_round(count: int) -> Array[Vector3]:
	var ways: Array[Vector3] = []
	for i in count:
		ways.append(ahead().rotated(Vector3.UP, deg_to_rad(lerpf(OPEN_SIDE, 360.0 - OPEN_SIDE, (i + 0.5) / count))))
	return ways


## A number of extras, fewer on a phone.
func some(count: int) -> int:
	return maxi(1, count / 2) if lean else count


## Holds it so many metres up, its body with it at once.
func hang(metres: float) -> void:
	if not _hangs:
		_hangs = true
		_rates = Vector2(body.rise_rate, body.fall_rate)
		body.rise_rate = AT_ONCE
		body.fall_rate = AT_ONCE
	demon.lift = metres


func come_down() -> void:
	if not _hangs:
		return
	_hangs = false
	if is_instance_valid(demon):
		demon.lift = 0.0
	if is_instance_valid(body):
		body.rise_rate = _rates.x
		body.fall_rate = _rates.y


## Lets its body get into its pose before anybody looks.
func settle(steps: int = 6) -> void:
	for i in steps:
		demon.film_pose(WARM_STEP)
		body.film(WARM_STEP)
#endregion


#region Time
## The stage is t seconds in: what is due goes off and the body moves on by as much. moves_body false where the battle runs
## and the body moves by itself.
func run(t: float, moves_body := true) -> void:
	if not is_instance_valid(demon):
		return
	var step := t - _reached
	_reached = t
	while not _cues.is_empty() and _cues[0][0] <= t:
		(_cues.pop_front()[1] as Callable).call()
	_each(t)
	if step <= 0.0 or not is_instance_valid(body) or demon.is_dead:
		return
	# After a skip the boss may be in a move again, which counts its own time.
	if demon.move == null:
		demon.film_pose(step)
	if moves_body:
		body.film(step)


func _burst() -> void:
	if is_entering:
		come_down()
		_arrive()
	else:
		_break_out()


## Its own effects bring their light; this one only fills in.
func _tick_charge(_delta: float) -> void:
	_light.light_energy = maxf(_light.light_energy, fill)


func _tick_burst(_delta: float) -> void:
	_light.light_energy = maxf(_light.light_energy * 0.45, fill * clampf((AFTER - _since) / 0.6, 0.0, 1.0))
#endregion
