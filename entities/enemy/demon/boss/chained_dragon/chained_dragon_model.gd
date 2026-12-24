class_name ChainedDragonModel
extends DemonBossModel
## The Chained Dragon on its skeleton (ChainedDragonRig). Under everything it breathes, watches the commander and drags its
## tail; it walks on four feet that stay where they stand (ChainedDragonGait), hobbled while its hind legs are chained, and beats its wings in
## the air. Over that it plays the motion of a pose (ChainedDragonMotions): act() winds one up, strike() lets it go. Every
## part is on a spring, and each part of the neck and the tail comes after the one before it, the iron ball last. Its irons
## heat up and its cracks light up as the moves ask. Without a boss it stands bound.

## A foot was put down there, in the world.
signal stepped(at: Vector3)

## Its own hide: darker than the other demons', so that iron and the light in its cracks stand out on it.
const HIDE := preload("res://art/materials/chained_dragon_hide.tres")
const FLESH := preload("res://art/materials/demon_flesh.tres")
const LINK_LOOK := preload("res://art/materials/chained_dragon_irons.tres")
const CRACK_LOOK := preload("res://art/materials/chained_dragon_cracks.tres")
const LOOK := preload("res://art/vfx/demon/looks/chain.tres")
const TURNED: Array[String] = ["Lean", "Chest", "Hips", "Neck1", "Neck2", "Neck3", "Neck4", "Head", "Jaw", "Tail1", "Tail2", "Tail3", "Tail4", "Mace"]
const PLACED: Array[String] = ["Step", "HandL", "HandR", "PawL", "PawR", "FootL", "FootR", "Stretch"]
## Seconds a part comes after the start of a motion: the body first, then the parts out along the neck and the tail.
const LAGS: Dictionary[String, float] = {
	"Lean": 0.0, "Chest": 0.015, "Hips": 0.03, "Neck1": 0.0, "Neck2": 0.02, "Neck3": 0.04, "Neck4": 0.055, "Head": 0.065, "Jaw": 0.0,
	"Tail1": 0.03, "Tail2": 0.07, "Tail3": 0.115, "Tail4": 0.16, "Mace": 0.21,
}
## How fast a spring answers (rounds of it in 2 PI seconds) and how soon it is still (1 at once): winding up, striking, at rest.
const PACE: Array[Vector2] = [Vector2(14.0, 0.95), Vector2(40.0, 0.6), Vector2(7.5, 0.55)]
const JAW_PACE: Array[Vector2] = [Vector2(15.0, 0.9), Vector2(70.0, 0.75), Vector2(11.0, 0.8)]
const WING_PACE: Array[Vector2] = [Vector2(14.0, 0.7), Vector2(30.0, 0.55), Vector2(8.0, 0.5)]
## The base of the tail is stiff, its end loose: the ball whips past its mark and swings out.
const TAIL_PACE: Array[Vector2] = [Vector2(12.0, 0.85), Vector2(30.0, 0.5), Vector2(6.0, 0.34)]
## At rest and on the walk the neck comes after the breast, the head last.
const NECK_LATE: Dictionary[String, float] = {"Neck2": 0.92, "Neck3": 0.84, "Neck4": 0.78, "Head": 0.8}
const LOOSER: Dictionary[String, float] = {"Tail1": 1.0, "Tail2": 0.92, "Tail3": 0.82, "Tail4": 0.72, "Mace": 0.6}
## The longest step a spring is reckoned in, in seconds.
const SPRING_STEP := 0.008
## Where the feet hang in the air, in metres from where they stand under the body.
const TUCKED_HAND := Vector3(0.05, 1.05, -0.9)
const TUCKED_FOOT := Vector3(-0.1, 1.0, -2.0)
const TUCKED_PAW := Vector3(70.0, 0.0, 0.0)
## Metres it stands lower than with its legs straight, in each stage: free, it carries itself higher.
const CROUCH: Array[float] = [0.34, 0.22, 0.14]
## Metres its tail stays over the ground, and the share of a turn of the body its feet go along with.
const TAIL_CLEAR := 0.55
const FEET_TURN := 0.45
## How it comes round after its boss: how fast that spring answers and the most radians a second, on the walk and in a move.
const TURN_WALK := Vector2(4.6, 2.7)
const TURN_MOVE := Vector2(11.0, 9.0)
## Degrees each part of it bends into a turn for each radian a second.
const BEND := 5.5
## Each part of the tail goes round after the one before it, the farther out the later: how fast it answers, and the most
## degrees it lags.
const TRAIL: Array[Vector2] = [Vector2(9.0, 13.0), Vector2(7.6, 17.0), Vector2(6.4, 20.0), Vector2(5.4, 23.0), Vector2(4.6, 28.0)]
const TRAIL_CALM := 0.42
## Metres the joint of its skull and its chin stay over the ground.
const HEAD_CLEAR := Vector2(1.35, 0.25)
## The same once it lies dead.
const TAIL_LIES := 0.12
const HEAD_LIES := Vector2(0.75, 0.0)
## Degrees its head turns after the commander at most.
const MOST_LOOK := Vector2(24.0, 58.0)
## Where its mouth, its brow, the eyes its chains hang on and the rest are, from the bone they are on.
const MARKS: Dictionary[String, Array] = {
	"Body": ["Body", Vector3.ZERO], "Head": ["Head", Vector3.ZERO], "Jaw": ["Jaw", Vector3.ZERO], "Mouth": ["Head", Vector3(0.0, -1.05, 1.55)],
	"Throat": ["Head", Vector3(0.0, -0.6, 0.6)], "Brow": ["Head", Vector3(0.0, 0.35, 1.1)], "ChainL": ["Neck3", Vector3(1.1, -0.63, 0.2)], "ChainR": ["Neck3", Vector3(-1.1, -0.63, 0.2)],
	"CuffEyeL": ["HockL", Vector3(0.0, -0.19, -0.62)], "CuffEyeR": ["HockR", Vector3(0.0, -0.19, -0.62)],
	"ArmL": ["HandL", Vector3(0.0, -0.05, 0.6)], "ArmR": ["HandR", Vector3(0.0, -0.05, 0.6)], "LegL": ["FootL", Vector3.ZERO], "LegR": ["FootR", Vector3.ZERO],
	"Tail": ["Mace", Vector3(0.0, 0.0, -0.37)], "TailRoot": ["Tail4", Vector3.ZERO], "Belly": ["Body", Vector3(0.0, -1.2, 0.3)], "Back": ["Body", Vector3(0.0, 1.6, 0.0)],
	"WingL": ["WingForeL", Vector3.ZERO], "WingR": ["WingForeR", Vector3.ZERO],
}
## Motions the ball on its tail strikes in.
const TAIL_BLOWS: Array[StringName] = [&"tail_left", &"tail_right", &"lash", &"sweep", &"sweep_back"]
const IRONS: Array[String] = ["Collar", "CuffL", "CuffR", "Mace", "WingChain"]
const CRACKS: Array[String] = ["CracksFace", "CracksBody", "HornGlow"]
## How bright its cracks are by themselves in each stage: what is in it comes out as the chains go.
const RAGE: Array[float] = [0.28, 0.5, 0.95]
const FIDGETS: Array[StringName] = [&"tug", &"rake", &"mantle"]
const FIDGET_TIME := 0.95
const REEL_TIME := 1.1
## Blows heavy enough that all of it stops for an instant as they land, while its chains fly on: seconds after the blow, and
## for how long.
const HEAVY: Array[StringName] = [&"lunge", &"haul_bite", &"tear_legs", &"dive", &"slam_right", &"slam_left", &"slam_both", &"sweep_back"]
const BITE_AT := 0.045
const BITE_TIME := 0.065
## At a run: the share of a round each foot starts at and stands for, metres it reaches and is lifted, and the most rounds a
## second.
const RUN: Dictionary[String, float] = {"ArmL": 0.0, "ArmR": 0.12, "LegL": 0.5, "LegR": 0.62}
const RUN_STANDS := 0.42
const RUN_REACH := 1.55
const RUN_LIFT := 0.85
const RUN_ROUNDS := 4.2
const HEAT_IN := 1.4
const HEAT_OUT := 0.8

@export_group("At rest")
@export var breath_speed: float = 1.25
@export var breath_deg: float = 1.8
## Share its breast swells by with a breath.
@export var breath_swell: float = 0.03
## Share of the stretch the motions ask for that the neck takes.
@export_range(0.0, 1.5) var neck_stretch_share: float = 1.0
@export_group("In the air")
## Rounds of the wings in a second, and the degrees they go up and down by.
@export var beats_a_second: float = 0.85
@export var beat_up_deg: float = 32.0
@export var beat_down_deg: float = 34.0

var rig: ChainedDragonRig
var chains: DragonChains

var _dragon: ChainedDragon
var _goal: Dictionary[String, Vector3] = {}
var _now: Dictionary[String, Vector3] = {}
var _speed_of: Dictionary[String, Vector3] = {}
## The wings [open, raised, swept], and what comes after the arm: how far the forearm and the fingers are open and raised.
var _wing := Vector3.ZERO
var _wing_speed := Vector3.ZERO
var _late_open := Vector2.ZERO
var _drag := Vector2.ZERO
var _drag_speed := Vector2.ZERO

var _motion: StringName = &""
var _seconds := 0.0
var _wind := 1.0
var _blown := INF
## 1 in the motion, falling to 0 as it comes out of it.
var _weight := 0.0
var _let_go := false
## Where each part stood as the motion began.
var _from: Dictionary[String, Vector3] = {}
var _strain := 0.0

var _marks_of: Dictionary[String, Node3D] = {}
var _round := 0.0
var _gait := ChainedDragonGait.new()
var _down: Dictionary[String, bool] = {}
var _homes: Dictionary[String, Vector3] = {}
## The way it faces in the world, coming round after its boss, and radians a second it does.
var _heading := INF
var _spin := 0.0
var _velocity := Vector3.ZERO
var _last_at := Vector3.INF
## Metres a second each second it gains, or loses when below 0.
var _push := 0.0
var _speed_before := 0.0
## The parts of the tail in the world: radians they are turned to, and how fast.
var _trail: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _trail_speed: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
## Degrees each of them lags this frame.
var _lag: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _look := Vector2.ZERO
var _yaw_speed := 0.0
var _yaw := 0.0
var _climb := 0.0
var _lift_before := 0.0
var _iron_of: Dictionary[String, MeshInstance3D] = {}
var _heat: Dictionary[String, float] = {}
var _heat_goal: Dictionary[String, float] = {}
var _crack_of: Dictionary[String, MeshInstance3D] = {}
var _light: Dictionary[String, float] = {}
var _light_goal: Dictionary[String, float] = {}
var _dimmed := 1.0
var _exhausted := false
## Its blow falls by itself at the end of the wind-up: no move of the boss's stands behind it.
var _by_itself := false
var _lost: Dictionary[String, bool] = {}
## Share of its light it loses in a second as it dies.
var _going_out := 0.0
var _eyes_shut := false
var _skin: MeshInstance3D
var _reeling := false
var _gallop_left := 0.0
var _gallop := 0.0


func _ready() -> void:
	super()
	_dragon = _boss as ChainedDragon
	rig = ChainedDragonRig.new(find_child("Skeleton3D", true, false) as Skeleton3D)
	for bone in TURNED + PLACED:
		_now[bone] = Vector3.ZERO
		_speed_of[bone] = Vector3.ZERO
	for spot_name in MARKS:
		var spot := Marker3D.new()
		spot.name = spot_name
		add_child(spot)
		_marks_of[spot_name] = spot
	_skin = find_child("Skin", true, false) as MeshInstance3D
	for i in _skin.mesh.get_surface_count():
		if _skin.mesh.surface_get_material(i) == FLESH:
			_skin.set_surface_override_material(i, HIDE)
	for iron in IRONS:
		var mesh := find_child("Iron" + iron, true, false) as MeshInstance3D
		mesh.material_override = LINK_LOOK
		_iron_of[iron] = mesh
		_heat[iron] = 0.0
		_heat_goal[iron] = 0.0
	for crack in CRACKS:
		var mesh := find_child(crack, true, false) as MeshInstance3D
		mesh.material_override = CRACK_LOOK
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		LOOK.paint(mesh)
		ShaderParams.set_param(mesh, &"along_horn", 1.0 if crack == "HornGlow" else 0.0)
		_crack_of[crack] = mesh
		_light[crack] = 0.0
		_light_goal[crack] = 0.0
	chains = DragonChains.new()
	add_child(chains)
	chains.setup(self)
	for foot in ChainedDragonGait.FEET:
		_homes[foot] = rig.joints[_ankle_of(foot)]
	_gait.landed.connect(_on_landed)
	_clock = randf() * 10.0
	_move_on(0.0)


## The wings fold and open by themselves.
func open_wings(_open: bool) -> void:
	pass


## A place on its body that moves with it: see MARKS.
func mark(at: String) -> Node3D:
	return _marks_of[at]


#region Being told
## Winds up a motion over seconds.
func act(motion: StringName, seconds: float) -> void:
	if not ChainedDragonMotions.has(motion):
		return
	_from.clear()
	if _weight > 0.01 and _motion != &"":
		# The next begins where this one is.
		var now := _motion_now()
		for bone in now:
			_from[bone] = now[bone] * _weight
	_motion = motion
	_seconds = 0.0
	_wind = maxf(seconds, 0.01)
	_blown = INF
	_weight = 1.0
	_let_go = false
	_by_itself = false
	_exhausted = motion == &"spent"


## The blow falls.
func strike() -> void:
	if _motion != &"" and _blown == INF and not (ChainedDragonMotions.facts(_motion)["blow"] as Dictionary).is_empty():
		_blown = _seconds


## Something it does between its moves, by how free it is. Not while it is in a motion.
func fidget() -> void:
	if _motion != &"" or plays_dead:
		return
	act(FIDGETS[_stage()], FIDGET_TIME)
	_by_itself = true


## Runs all out for seconds: front legs and hind legs by turns, the body bounding over them.
func gallop(seconds: float) -> void:
	_gallop_left = seconds


## Comes out of the motion now, whatever is left of it.
func let_go() -> void:
	_let_go = true
	_exhausted = false


## Leans into the chain, 0 to 1.
func strain(share: float) -> void:
	_strain = share


## Throws part of it, in degrees a second.
func jolt(bone: String, push: Vector3) -> void:
	_speed_of[bone] += push


## How hot an iron is to get, 0 to 1. See IRONS.
func heat(iron: String, to: float) -> void:
	_heat_goal[iron] = to


## How bright cracks are to be on top of their own light. See CRACKS.
func light_up(crack: String, to: float) -> void:
	_light_goal[crack] = to


func cool_down() -> void:
	for iron in IRONS:
		_heat_goal[iron] = 0.0
	for crack in CRACKS:
		_light_goal[crack] = 0.0


## Its last motion. DragonDeath tells it what comes when.
func fall(seconds: float) -> void:
	plays_dead = true
	act(&"death", seconds)


## One of its irons is gone from it for good, or all its loose chains with "Chains".
func lose(iron: String) -> void:
	_lost[iron] = true
	if iron == "Chains":
		chains.hide()


## The light in it goes out over seconds.
func go_out(seconds: float) -> void:
	_going_out = 1.0 / maxf(seconds, 0.05)


## Burnt to coal, 0 to 1, and crumbled away from the end of the tail to the head, 0 to 1.
func burn_away(charred: float, gone: float) -> void:
	if gone > 0.0 and not _eyes_shut:
		_eyes_shut = true
		for i in _skin.mesh.get_surface_count():
			_skin.set_surface_override_material(i, HIDE)
	ShaderParams.set_param(_skin, &"charred", charred)
	ShaderParams.set_param(_skin, &"gone", gone)
	_skin.visible = gone < 1.0


## Where it crumbles at a share of the way, in the world: from the end of the tail along the back to the skull.
func crumbling_at(gone: float) -> Vector3:
	var way: Array[String] = ["Tail", "TailRoot", "Back", "ChainL", "Head", "Mouth"]
	var place := clampf(gone, 0.0, 1.0) * (way.size() - 1)
	var first := mini(floori(place), way.size() - 2)
	return mark(way[first]).global_position.lerp(mark(way[first + 1]).global_position, place - first)
#endregion


func _process(delta: float) -> void:
	if _boss != null and ((_boss.is_dead and not plays_dead) or TimeManager.is_paused):
		return
	_move_on(delta * TimeManager.arena_scale_for(self))


func _move_on(delta: float) -> void:
	_clock += delta
	_measure_speed(delta)
	_come_round(delta)
	_rise(delta)
	_time_motion(delta)
	_walk(delta)
	_watch(delta)
	_goal.clear()
	for bone in TURNED + PLACED:
		_goal[bone] = Vector3.ZERO
	var wing := _blend_motion(_at_ease())
	_spring_all(delta, wing)
	_swing_trail(delta)
	_pose()
	_shine(delta)
	_show_irons()
	chains.follow(delta)
	chains.trace_mace(TAIL_BLOWS.has(_motion) and _stage_of_motion() == 1 and (_blown == INF or _seconds - _blown < 0.3), delta)


func _stage() -> int:
	return clampi(_boss.stage, 1, 3) - 1 if _boss != null else 0


func _legs_free() -> bool:
	return _dragon != null and _dragon.legs_free


func _wings_free() -> bool:
	return _dragon != null and _dragon.wings_free


#region Time
func _rise(delta: float) -> void:
	var height := _boss.lift if _boss != null else 0.0
	_lift = lerpf(_lift, height, minf(1.0, delta * (rise_rate if height > _lift else fall_rate)))
	position.y = _lift
	if delta > 0.0:
		_climb = lerpf(_climb, (_lift - _lift_before) / delta, minf(1.0, delta * 10.0))
	_lift_before = _lift


func _time_motion(delta: float) -> void:
	_gallop_left -= delta
	_gallop = move_toward(_gallop, 1.0 if _gallop_left > 0.0 else 0.0, delta * 9.0)
	_reel()
	if _motion == &"":
		return
	_seconds += delta
	if _by_itself and _seconds >= _wind:
		_by_itself = false
		strike()
	if _blown == INF:
		# It waits at the top of the wind-up for the blow.
		_seconds = minf(_seconds, _wind)
	var motion := ChainedDragonMotions.facts(_motion)
	var stays: bool = motion.get("stays", false)
	if _blown < INF and _seconds > _blown + ChainedDragonMotions.last_blow_key(_motion) + (motion["hold"] as float):
		_let_go = true
	if _let_go and (_blown == INF or stays or _seconds > _blown + ChainedDragonMotions.last_blow_key(_motion)):
		_weight = move_toward(_weight, 0.0, delta / maxf(motion["ease"], 0.05))
		if _weight <= 0.0:
			_motion = &""


## Its armour has just broken: it is thrown back and stays down until it has it behind it.
func _reel() -> void:
	var broken := _boss != null and _boss.current_phase == Enums.BossPhase.TRANSITION
	if broken == _reeling:
		return
	_reeling = broken
	if broken:
		act(&"reel", REEL_TIME)
		jolt("Tail2", Vector3(300.0, 200.0, 0.0))
	elif _motion == &"reel":
		let_go()


func _bites() -> bool:
	return _blown < INF and HEAVY.has(_motion) and _seconds > _blown + BITE_AT and _seconds < _blown + BITE_AT + BITE_TIME


## 0 winding up, 1 striking, 2 at rest.
func _stage_of_motion() -> int:
	if _motion == &"" or _weight < 1.0:
		return 2
	return 1 if _blown < INF or _seconds > _wind * (ChainedDragonMotions.facts(_motion)["fast"] as float) else 0
#endregion


#region At ease
## Fills in what it does by itself and returns the wings.
func _at_ease() -> Vector3:
	var ground := _on_ground()
	var walk := clampf(_speed / 1.5, 0.0, 1.0) * ground
	var stage := _stage()
	var tired := 1.9 if _exhausted else 1.0 + stage * 0.22
	var breath := sin(_clock * breath_speed * tired)
	var deep := 3.2 if _exhausted else 1.0
	var still := 1.0 - walk
	_goal["Step"] += Vector3(sin(_clock * 0.41) * 0.06 * still, breath * 0.04 * deep - CROUCH[stage], 0.0)
	_goal["Chest"] += Vector3(-breath * breath_deg * deep, 0.0, 0.0)
	# In irons it carries its head low; free, higher.
	var low := 7.0 - stage * 4.0
	_goal["Neck1"] += Vector3(low + breath * 1.4 * deep, sin(_clock * 0.33) * 2.5, 0.0)
	_goal["Neck2"] += Vector3(low * 0.4 - breath * 0.8, sin(_clock * 0.33 - 0.5) * 2.5, 0.0)
	_goal["Head"] += Vector3(-low * 1.2 - breath * 0.6, sin(_clock * 0.57) * 2.0, sin(_clock * 0.27) * 5.0 * still)
	_goal["Jaw"] += Vector3(3.0 + maxf(0.0, breath) * (3.0 + stage * 2.0) * minf(deep, 2.0), 0.0, 0.0)
	for i in ChainedDragonMotions.TAIL_PARTS.size():
		_goal[ChainedDragonMotions.TAIL_PARTS[i]] += Vector3(sin(_clock * 0.8 - i * 0.7) * 1.2, sin(_clock * 1.05 - i * 0.7) * tail_sway_deg * 0.5, 0.0)
	for part in ChainedDragonMotions.NECK_PARTS:
		_goal[part] += Vector3(_look.x, _look.y, 0.0) * 0.18
	_goal["Head"] += Vector3(_look.x, _look.y, 0.0) * 0.28
	_at_the_chain()
	_on_its_feet(ground)
	_into_the_turn()
	return _wings_at_ease(breath, walk).lerp(_in_the_air(1.0 - ground), 1.0 - ground)


## Leaning into the chain, trembling: low in front, hind legs hauled back.
func _at_the_chain() -> void:
	if _strain <= 0.0:
		return
	var pull := smoothstep(0.0, 0.5, _strain)
	var heave := maxf(0.0, sin(_clock * 3.1)) * pull
	_goal["Step"] += Vector3(0.0, -0.2, 0.55 + heave * 0.35) * pull
	_goal["Lean"] += Vector3(7.0, 0.0, sin(_clock * 1.6) * 3.0) * pull
	_goal["Neck1"] += Vector3(5.0 + heave * 4.0, 0.0, 0.0) * pull
	_goal["Head"] += Vector3(-14.0 + heave * 6.0, 0.0, 0.0) * pull
	_goal["Jaw"] += Vector3(12.0 * heave, 0.0, 0.0)
	_goal["Chest"] += Vector3(sin(_clock * 43.0) * 0.7, 0.0, 0.0) * _strain


## Under the chain they only twitch at it; free and folded they are held a little off the flanks.
func _wings_at_ease(breath: float, walk: float) -> Vector3:
	var twitch := pow(maxf(0.0, sin(_clock * 0.9)), 14.0) * maxf(0.0, sin(_clock * 21.0))
	if not _wings_free():
		return Vector3(0.05 * twitch, 1.0 * breath + 4.0 * twitch, 0.0)
	return Vector3(0.09 + 0.02 * breath + 0.03 * twitch, 6.0 + 2.0 * breath + (_gait.raised.x + _gait.raised.y) * 2.0 * walk, 0.0)


## The body goes by what its feet do. Its breast and its hips each turn to the foot that is ahead, against each other, so the
## back winds from side to side; the shoulder over a lifted foot rises and the weight goes over to the one that stands; it
## is drawn along over its feet, not pushed at one speed. The neck makes up for it, late, and the tail swings after the hips.
func _on_its_feet(ground: float) -> void:
	if _gallop > 0.0:
		_bound()
	var share := ground * (1.0 - _gallop)
	if share <= 0.0:
		return
	var heavy := 1.25 - _stage() * 0.12
	var ahead := _gait.ahead.limit_length(2.2)
	var raised := _gait.raised
	_goal["Chest"] += Vector3(-raised.abs().x * 2.5, -ahead.x * 8.0, raised.x * 6.5 * heavy) * share
	_goal["Hips"] += Vector3(raised.abs().y * 2.0, -ahead.y * 9.0, raised.y * 7.5 * heavy) * share
	_goal["Step"] += Vector3(-(raised.x + raised.y) * 0.17 * heavy, -0.06 * (raised.abs().x + raised.abs().y), clampf(_gait.spread, -0.8, 0.8) * 0.3) * share
	_goal["Lean"] += Vector3((raised.abs().y - raised.abs().x) * 2.6, 0.0, (raised.x + raised.y) * 1.8) * share
	# Late, and the other way: the head stays on what it looks at.
	for i in ChainedDragonMotions.NECK_PARTS.size():
		_goal[ChainedDragonMotions.NECK_PARTS[i]] += Vector3(raised.abs().x * (2.2 - i * 1.1), ahead.x * 2.2, -raised.x * 1.2) * share
	_goal["Head"] += Vector3(-raised.abs().x * 1.5, ahead.x * 1.4, -raised.x * 2.5) * share
	# Setting off it is thrown back on its hind legs, stopping it goes on over its front ones.
	_goal["Lean"] += Vector3(-_push * 1.5, 0.0, 0.0) * share
	_goal["Step"] += Vector3(0.0, 0.0, -_push * 0.07) * share
	_goal["Neck1"] += Vector3(_push * 1.4, 0.0, 0.0) * share
	_goal["Head"] += Vector3(_push * 0.9, 0.0, 0.0) * share


## Into a turn it goes head first, the breast after it, the hips last, leaning over to the inside.
func _into_the_turn() -> void:
	var bend := clampf(_spin, -4.0, 4.0) * BEND
	_goal["Chest"] += Vector3(0.0, bend * 0.8, 0.0)
	_goal["Hips"] += Vector3(0.0, -bend * 0.7, 0.0)
	_goal["Lean"] += Vector3(0.0, 0.0, -bend * 0.75)
	for part in ChainedDragonMotions.NECK_PARTS:
		_goal[part] += Vector3(0.0, bend * 0.45, 0.0)
	_goal["Head"] += Vector3(0.0, bend * 0.4, -bend * 0.5)


## At a run the back bends and opens: the hind legs reach in under it as the front lifts, and it comes down on its hands.
func _bound() -> void:
	var up := sin(_round * TAU + 0.6)
	var after := sin(_round * TAU - 0.3)
	_goal["Step"] += Vector3(0.0, 0.18 + up * 0.3, 0.0) * _gallop
	_goal["Lean"] += Vector3(-up * 9.0, 0.0, 0.0) * _gallop
	_goal["Chest"] += Vector3(after * 8.0, 0.0, 0.0) * _gallop
	_goal["Hips"] += Vector3(-after * 13.0, 0.0, 0.0) * _gallop
	_goal["Neck1"] += Vector3(up * 6.0, 0.0, 0.0) * _gallop
	_goal["Head"] += Vector3(up * 5.0, 0.0, 0.0) * _gallop
	for i in ChainedDragonMotions.TAIL_PARTS.size():
		_goal[ChainedDragonMotions.TAIL_PARTS[i]] += Vector3(sin(_round * TAU - 0.9 - i * 0.7) * 8.0, 0.0, 0.0) * _gallop


## It hangs heavily under its wings: up as they come down, tipped on the way it goes.
func _in_the_air(share: float) -> Vector3:
	if share <= 0.0:
		return Vector3.ZERO
	var beat := _clock * TAU * beats_a_second
	# Down fast, up slowly and half shut.
	var turned := beat + 0.5 * sin(beat)
	var up := cos(turned)
	var going := clampf(_speed / 6.0, 0.0, 1.0)
	_goal["Step"] += Vector3(0.0, -sin(turned - 0.5) * 0.38, 0.0) * share
	_goal["Lean"] += Vector3(-9.0 + going * 16.0 + sin(turned) * 3.0 - clampf(_climb, -3.0, 3.0) * 3.0, 0.0, clampf(-_yaw_speed * 9.0, -20.0, 20.0)) * share
	_goal["Neck1"] += Vector3(-6.0, 0.0, 0.0) * share
	_goal["Neck2"] += Vector3(-4.0 - sin(turned) * 2.5, 0.0, 0.0) * share
	_goal["Head"] += Vector3(16.0 - going * 6.0, 0.0, 0.0) * share
	for i in ChainedDragonMotions.TAIL_PARTS.size():
		_goal[ChainedDragonMotions.TAIL_PARTS[i]] += Vector3(-2.5 + sin(turned - 0.8 - i * 0.65) * 4.5, clampf(_yaw_speed * 6.0, -14.0, 14.0), 0.0) * share
	return Vector3(1.0 - 0.25 * maxf(0.0, -sin(turned)), up * (beat_up_deg if up > 0.0 else beat_down_deg) + 4.0, 3.0 + going * 7.0 - sin(turned) * 5.0)


## Turns its head after the one it fights.
func _watch(delta: float) -> void:
	var facing := global_rotation.y if is_inside_tree() else 0.0
	if delta > 0.0:
		_yaw_speed = lerpf(_yaw_speed, clampf(angle_difference(_yaw, facing) / delta, -6.0, 6.0), minf(1.0, delta * 8.0))
	_yaw = facing
	var wanted := Vector2.ZERO
	var target: Node3D = _boss.current_target if _boss != null else null
	if is_instance_valid(target) and target.is_inside_tree() and _boss.is_inside_tree() and not _boss.is_dead and not _exhausted:
		var to := to_local(target.global_position + Vector3.UP) - Vector3(0.0, 3.5, 3.6)
		var aside := rad_to_deg(atan2(to.x, to.z))
		if absf(aside) < 130.0:
			wanted = Vector2(clampf(rad_to_deg(atan2(-to.y, maxf(Vector2(to.x, to.z).length(), 1.0))) - 8.0, -8.0, MOST_LOOK.x), clampf(aside, -MOST_LOOK.y, MOST_LOOK.y))
	# A motion says where the head goes.
	_look = _look.lerp(wanted * (1.0 - _weight * 0.9), minf(1.0, delta * 3.0))
#endregion


#region Motion
## The motion as it is this moment, name -> value, Wings among them.
func _motion_now() -> Dictionary[String, Vector3]:
	var out: Dictionary[String, Vector3] = {}
	var wound := ChainedDragonMotions.rows_of(_motion, "wind")
	var thrown := ChainedDragonMotions.rows_of(_motion, "blow")
	for bone: String in wound.keys() + thrown.keys():
		if out.has(bone):
			continue
		var late: float = LAGS.get(bone, 0.0)
		var at := maxf(minf(_seconds, minf(_blown, _wind)) - late, 0.0) / _wind
		if _blown == INF and _seconds >= _wind:
			at = 1.0
		var value := ChainedDragonMotions.value_at(wound.get(bone, []), at, _from.get(bone, Vector3.ZERO))
		if _blown < INF:
			value = ChainedDragonMotions.value_at(thrown.get(bone, []), _seconds - _blown - late, value)
		out[bone] = value
	return out


func _blend_motion(wing: Vector3) -> Vector3:
	if _motion == &"" or _weight <= 0.0:
		return wing
	var now := _motion_now()
	var share := smoothstep(0.0, 1.0, _weight)
	for bone in now:
		if _goal.has(bone):
			_goal[bone] += now[bone] * share
	if now.has("Wings"):
		wing = wing.lerp(now["Wings"], share * smoothstep(0.0, 0.2, _seconds / _wind))
	_tremble(share)
	return wing


## What it strains against goes through all of it.
func _tremble(share: float) -> void:
	var hard: float = ChainedDragonMotions.facts(_motion).get("shakes", 0.0)
	if hard <= 0.0:
		return
	var force := share * hard * (smoothstep(0.15, 0.9, _seconds / _wind) if _blown == INF else 1.0 - smoothstep(0.6, 1.0, _seconds - _blown))
	_goal["Neck2"] += Vector3(sin(_clock * 57.0) * 1.8, sin(_clock * 41.0) * 1.6, 0.0) * force
	_goal["Head"] += Vector3(sin(_clock * 49.0) * 2.0, sin(_clock * 67.0) * 1.8, 0.0) * force
	_goal["Chest"] += Vector3(sin(_clock * 45.0) * 1.3, 0.0, sin(_clock * 38.0) * 1.0) * force
	_goal["Hips"] += Vector3(sin(_clock * 51.0) * 1.2, 0.0, 0.0) * force
#endregion


#region Springs
func _spring_all(delta: float, wing: Vector3) -> void:
	var stage := _stage_of_motion()
	if _bites():
		return
	for bone in _goal:
		var pace := PACE[stage]
		if LOOSER.has(bone):
			pace = TAIL_PACE[stage] * Vector2(LOOSER[bone], lerpf(0.75, 1.0, LOOSER[bone]))
		elif stage == 2 and NECK_LATE.has(bone):
			pace *= NECK_LATE[bone]
		elif bone == "Jaw":
			pace = JAW_PACE[stage]
		elif bone.begins_with("Hand") or bone.begins_with("Paw") or bone.begins_with("Foot"):
			pace = PACE[stage] * Vector2(1.3, 1.4)
		elif bone == "Step":
			pace = PACE[stage] * Vector2(0.85, 1.05)
		elif bone == "Stretch":
			pace = PACE[stage] * Vector2(1.2, 1.2)
		var moved := _sprung(_now[bone], _speed_of[bone], _goal[bone], pace, delta)
		_now[bone] = moved[0]
		_speed_of[bone] = moved[1]
	# In the air it is the beat that drives them, not the pose.
	var pace := WING_PACE[stage] if _motion != &"" else WING_PACE[2].lerp(Vector2(20.0, 0.9), 1.0 - _on_ground())
	var moved := _sprung(_wing, _wing_speed, wing, pace, delta)
	_wing = moved[0]
	_wing_speed = moved[1]
	# The frame opens from the shoulder out.
	_late_open.x = lerpf(_late_open.x, _wing.x, minf(1.0, delta * 16.0))
	_late_open.y = lerpf(_late_open.y, _late_open.x, minf(1.0, delta * 12.0))
	var steps := _steps(delta)
	for i in steps:
		var step := minf(delta, SPRING_STEP * 12.0) / steps
		_drag_speed.x += ((_wing.y - _drag.x) * 560.0 - _drag_speed.x * 28.0) * step
		_drag.x += _drag_speed.x * step
		_drag_speed.y += ((_drag.x - _drag.y) * 330.0 - _drag_speed.y * 19.0) * step
		_drag.y += _drag_speed.y * step


static func _steps(delta: float) -> int:
	return clampi(ceili(delta / SPRING_STEP), 1, 12)


static func _sprung(at: Vector3, speed: Vector3, wanted: Vector3, pace: Vector2, delta: float) -> Array[Vector3]:
	var steps := _steps(delta)
	var step := minf(delta, SPRING_STEP * 12.0) / steps
	for i in steps:
		speed += ((wanted - at) * pace.x * pace.x - speed * 2.0 * pace.x * pace.y) * step
		at += speed * step
	return [at, speed]
#endregion


#region Walking
func _leg_length() -> float:
	return rig.joints["ArmL"].y if rig != null else 0.0


static func _ankle_of(foot: String) -> String:
	return foot.replace("Arm", "Hand").replace("Leg", "Foot")


## The boss is turned at once; its body comes round with the weight it has, and sooner when it means to strike.
func _come_round(delta: float) -> void:
	var above := get_parent() as Node3D
	var wanted := above.global_rotation.y if above != null and above.is_inside_tree() else 0.0
	if not is_finite(_heading) or _boss == null or delta <= 0.0:
		_heading = wanted
		_spin = 0.0
		for i in _trail.size():
			_trail[i] = wanted
	else:
		var turn := TURN_MOVE if _motion != &"" and not _by_itself else TURN_WALK
		var steps := _steps(delta)
		for i in steps:
			var step := minf(delta, SPRING_STEP * 12.0) / steps
			_spin += (angle_difference(_heading, wanted) * turn.x * turn.x - _spin * 2.0 * turn.x * 0.88) * step
			_spin = clampf(_spin, -turn.y, turn.y)
			_heading = wrapf(_heading + _spin * step, -PI, PI)
	rotation.y = angle_difference(wanted, _heading)
	var body := _walker()
	if body == null or delta <= 0.0:
		return
	var at := body.global_position * Vector3(1.0, 0.0, 1.0)
	if _last_at.is_finite():
		var moved := (at - _last_at) / delta
		_velocity = _velocity.lerp(moved if moved.length() < JUMP_SPEED else Vector3.ZERO, minf(1.0, delta * 14.0))
	_last_at = at
	var speed := _velocity.length()
	_push = lerpf(_push, clampf((speed - _speed_before) / delta, -9.0, 9.0), minf(1.0, delta * 7.0))
	_speed_before = speed


## Steps with every foot when it needs one; at a run in the bounds of a gallop.
func _walk(delta: float) -> void:
	if not is_inside_tree():
		return
	var body := Transform3D(Basis(Vector3.UP, _heading), global_position * Vector3(1.0, 0.0, 1.0))
	if _on_ground() < 0.5:
		_gait.set_down(body, _homes)
		return
	if _gallop > 0.5:
		_run(delta, body)
		return
	var turned := Basis(Vector3.UP, deg_to_rad(_now["Lean"].y) * FEET_TURN)
	var homes: Dictionary[String, Vector3] = {}
	for foot in _homes:
		homes[foot] = turned * _homes[foot]
	var short: Array[String] = []
	if not _legs_free():
		short.assign(["LegL", "LegR"])
	_gait.walk(delta, body, homes, _velocity, _spin, short)


## The weight comes down with the foot: the body gives, the wings and the tail go on.
func _on_landed(foot: String, at: Vector3, heavy: float) -> void:
	if _on_ground() < 0.8:
		return
	stepped.emit(at)
	var front := foot.begins_with("Arm")
	var left := 1.0 if foot.ends_with("L") else -1.0
	_speed_of["Step"] += Vector3(left * 0.35, -1.5, 0.0) * heavy
	_speed_of["Lean"] += Vector3(9.0 if front else -7.0, 0.0, -left * 7.0) * heavy
	_speed_of["Chest" if front else "Hips"] += Vector3(10.0 if front else -8.0, 0.0, -left * 16.0) * heavy
	_wing_speed.y -= 42.0 * heavy
	if front:
		_speed_of["Neck1"] += Vector3(16.0, 0.0, 0.0) * heavy
		_speed_of["Neck3"] += Vector3(-14.0, 0.0, 0.0) * heavy
		_speed_of["Head"] += Vector3(14.0, 0.0, 0.0) * heavy
	else:
		_speed_of["Tail1"] += Vector3(14.0, 0.0, 0.0) * heavy
		_speed_of["Tail3"] += Vector3(-22.0, 0.0, 0.0) * heavy
		_speed_of["Mace"] += Vector3(-34.0, 0.0, 0.0) * heavy


## A gallop: front feet and hind feet by turns, each pair nearly together.
func _run(delta: float, body: Transform3D) -> void:
	_round = fposmod(_round + clampf(_velocity.length() * RUN_STANDS / (2.0 * RUN_REACH), 1.5, RUN_ROUNDS) * delta, 1.0)
	for foot in RUN:
		var at := fposmod(_round + RUN[foot], 1.0)
		var up := 0.0
		var ahead := lerpf(RUN_REACH, -RUN_REACH, at / RUN_STANDS)
		if at >= RUN_STANDS:
			var share := (at - RUN_STANDS) / (1.0 - RUN_STANDS)
			ahead = lerpf(-RUN_REACH, RUN_REACH, smoothstep(0.0, 1.0, share))
			up = sin(PI * share) * RUN_LIFT
		var down := at < RUN_STANDS
		if down and not _down.get(foot, true):
			stepped.emit(body * (_homes[foot] + Vector3.BACK * ahead) * Vector3(1.0, 0.0, 1.0))
		_down[foot] = down
		_gait.carry(foot, body * (_homes[foot] + Vector3.BACK * ahead), _heading, up)
#endregion


#region The skeleton
func _pose() -> void:
	rig.shift(_now["Step"])
	rig.turn("Body", _now["Lean"])
	for bone in TURNED:
		if bone != "Lean":
			rig.turn(bone, _now[bone])
	_trail_tail()
	rig.stretch(1.0 + _now["Stretch"].x * neck_stretch_share)
	_clear_tail()
	_clear_head()
	var breath := 1.0 + breath_swell * sin(_clock * breath_speed) * (2.2 if _exhausted else 1.0) + _filled()
	rig.swell("Chest", Vector3(breath, 1.0 + (breath - 1.0) * 0.6, 1.0))
	var ground := _on_ground()
	var body := rig.place("Body")
	for side in ChainedDragonRig.SIDES:
		var opened := Vector3(_wing.x, _late_open.x, _late_open.y)
		rig.spread(side, opened, Vector3(_wing.y, _drag.x, _drag.y), _wing.z)
		_plant_hand(side, ground, body)
		_plant_foot(side, ground, body)
	for spot in MARKS:
		_marks_of[spot].transform = rig.place(MARKS[spot][0]).translated_local(MARKS[spot][1])


## Adds to each part of the tail how far it still is behind the one before it.
func _trail_tail() -> void:
	var before := _heading + deg_to_rad(_now["Lean"].y + _now["Hips"].y)
	for i in _trail.size():
		_lag[i] = clampf(rad_to_deg(angle_difference(before, _trail[i])), -TRAIL[i].y, TRAIL[i].y)
		before = _trail[i]
		var bone := ChainedDragonMotions.TAIL_PARTS[i]
		rig.turn(bone, _now[bone] + Vector3(0.0, _lag[i], 0.0))


## Swings the parts of the tail round, each after the one before.
func _swing_trail(delta: float) -> void:
	var steps := _steps(delta)
	var step := minf(delta, SPRING_STEP * 12.0) / steps
	for k in steps:
		var before := _heading + deg_to_rad(_now["Lean"].y + _now["Hips"].y)
		for i in _trail.size():
			var pace := TRAIL[i].x
			_trail_speed[i] += (angle_difference(_trail[i], before) * pace * pace - _trail_speed[i] * 2.0 * pace * TRAIL_CALM) * step
			_trail[i] = wrapf(_trail[i] + _trail_speed[i] * step, -PI, PI)
			# No farther than it can bend: past that it is dragged along.
			var most := deg_to_rad(TRAIL[i].y)
			var off := angle_difference(before, _trail[i])
			if absf(off) > most:
				_trail[i] = wrapf(before + signf(off) * most, -PI, PI)
				_trail_speed[i] *= 0.6
			before = _trail[i]


## Holds the tail up out of the ground when the body leans back or sinks.
func _clear_tail() -> void:
	var up := 0.0
	var clear := TAIL_CLEAR if not plays_dead else TAIL_LIES
	for i in 5:
		var low := minf(rig.place("Tail3").origin.y, minf(rig.place("Tail4").origin.y, rig.place("Mace").origin.y - 0.45)) + _lift
		if low >= clear:
			return
		up += clampf((clear - low) * 6.0, 1.0, 9.0)
		for bone: String in ["Tail1", "Tail2", "Tail3"]:
			rig.turn(bone, _now[bone] + Vector3(up, _lag[ChainedDragonMotions.TAIL_PARTS.find(bone)], 0.0))


## Bends the neck up where a blow would drive the skull into the ground.
func _clear_head() -> void:
	var up := 0.0
	var clear := HEAD_CLEAR if not plays_dead else HEAD_LIES
	for i in 5:
		var head := rig.place("Head")
		var low := minf(head.origin.y - clear.x, (head * Vector3(0.0, -1.3, 1.9)).y - clear.y) + _lift
		if low >= 0.0:
			return
		up += clampf(-low * 12.0, 2.0, 14.0)
		rig.turn("Neck1", _now["Neck1"] - Vector3(up * 0.6, 0.0, 0.0))
		rig.turn("Neck2", _now["Neck2"] - Vector3(up * 0.4, 0.0, 0.0))
		rig.turn("Head", _now["Head"] - Vector3(up * 0.25, 0.0, 0.0))


## How much its breast is filled for a breath or a roar.
func _filled() -> float:
	if _motion != &"breath" and _motion != &"summon":
		return 0.0
	if _blown < INF:
		return 0.09 * (1.0 - smoothstep(0.0, 0.5, _seconds - _blown))
	return 0.09 * smoothstep(0.1, 0.85, _seconds / _wind)


## Where a foot stands and is turned to, in the space of the model.
func _stand_of(foot: String, bone: String) -> Array:
	var one := _gait.feet[foot]
	var at := global_transform.affine_inverse() * (one.at + Vector3.UP * (one.up + global_position.y))
	at.y += rig.joints[bone].y
	return [at, angle_difference(_heading, one.yaw), one.curl]


func _plant_hand(side: String, ground: float, body: Transform3D) -> void:
	var out := 1.0 if side == "L" else -1.0
	var rest := rig.joints["Hand" + side]
	var foot := _stand_of("Arm" + side, "Hand" + side)
	var stands: Vector3 = foot[0] + _now["Hand" + side]
	# Its heel comes up as the body goes ahead of it.
	var behind := clampf(rest.z - (foot[0] as Vector3).z, 0.0, 1.2) * 22.0
	var tipped := _now["Paw" + side] + Vector3((foot[2] as float) + behind, 0.0, 0.0)
	var hangs := body * (rest - rig.joints["Body"] + TUCKED_HAND * Vector3(out, 1.0, 1.0) + _now["Hand" + side] * 0.7)
	var flat := (Basis(Vector3.UP, foot[1]) * Basis.from_euler(tipped * (PI / 180.0))).get_rotation_quaternion()
	var limp := body.basis.get_rotation_quaternion() * Quaternion.from_euler((TUCKED_PAW + _now["Paw" + side]) * (PI / 180.0))
	rig.reach(side, hangs.lerp(stands, ground), Basis(limp.slerp(flat, ground)))


func _plant_foot(side: String, ground: float, body: Transform3D) -> void:
	var out := 1.0 if side == "L" else -1.0
	var rest := rig.joints["Foot" + side]
	var foot := _stand_of("Leg" + side, "Foot" + side)
	var behind := clampf(rest.z - (foot[0] as Vector3).z, 0.0, 1.2) * 20.0
	var pulled := (maxf(_now["Step"].z, 0.0) * 14.0 + behind) * ground
	var stands: Vector3 = foot[0] + _now["Foot" + side]
	var hangs := body * (rest - rig.joints["Body"] + TUCKED_FOOT * Vector3(out, 1.0, 1.0))
	var flat := (Basis(Vector3.UP, foot[1]) * Basis.from_euler(Vector3(deg_to_rad((foot[2] as float) * 0.7), 0.0, 0.0))).get_rotation_quaternion()
	var limp := body.basis.get_rotation_quaternion() * Quaternion.from_euler(TUCKED_PAW * (PI / 180.0))
	rig.step(side, hangs.lerp(stands, ground), Basis(limp.slerp(flat, ground)), pulled)
#endregion


#region Irons and cracks
## The chain on its wings is there until it breaks; torn ends hang from its hind legs once theirs has.
func _show_irons() -> void:
	for iron in _lost:
		if _iron_of.has(iron):
			_iron_of[iron].visible = false
	_iron_of["WingChain"].visible = not _wings_free() and not _lost.has("WingChain")
	chains.show_torn(_legs_free() or _boss == null)


func _shine(delta: float) -> void:
	for iron in IRONS:
		var goal := _heat_goal[iron]
		_heat[iron] = move_toward(_heat[iron], goal, delta * (HEAT_IN if goal > _heat[iron] else HEAT_OUT))
		ShaderParams.set_param(_iron_of[iron], &"heat", _heat[iron])
	if _going_out > 0.0:
		_dimmed = move_toward(_dimmed, 0.0, delta * _going_out)
	else:
		_dimmed = move_toward(_dimmed, 0.12 if _exhausted else 1.0, delta * 0.35)
	var beat := 0.85 + 0.15 * sin(_clock * (2.2 + _stage()))
	for crack in CRACKS:
		_light[crack] = move_toward(_light[crack], _light_goal[crack], delta * (3.5 if _light_goal[crack] > _light[crack] else 1.6))
		var own := RAGE[_stage()] * beat if crack != "HornGlow" else 0.0
		var power := (own + _light[crack]) * _dimmed
		_crack_of[crack].visible = power > 0.02
		ShaderParams.set_param(_crack_of[crack], &"power", power)
		ShaderParams.set_param(_crack_of[crack], &"clock", _clock)
#endregion
