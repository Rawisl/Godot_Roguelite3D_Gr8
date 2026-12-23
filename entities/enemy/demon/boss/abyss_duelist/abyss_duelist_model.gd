class_name AbyssDuelistModel
extends DemonBossModel
## The Abyss Duelist. On top of the shared poses it has its own, a second sword it draws from its back in the second
## stage, a back that is bare while its three swords stand in the ground, a red rim while it guards and a whirl. An echo wears the same model without a boss and is told
## its pose.

const AURA := preload("res://art/materials/abyss_aura_armour.tres")
const AURA_LOOK := preload("res://art/vfx/demon/looks/abyss.tres")
## Seconds the power takes to spread over the armour, and to go.
const AURA_TIME := 0.18
const OWN_POSES: Dictionary[StringName, Dictionary] = {
	&"guard": {"ArmR": [Vector3(-78, -46, 0), Vector3(-78, -46, 0)],
			"Weapon": [Vector3(-42, 0, 18), Vector3(-42, 0, 18)], "ArmL": [Vector3(-62, 38, 0), Vector3(-62, 38, 0)],
			"Body": [Vector3(12, 16, 0), Vector3(12, 16, 0)], "Head": [Vector3(-8, -12, 0), Vector3(-8, -12, 0)],
			"LegL": [Vector3(-24, 0, 0), Vector3(-24, 0, 0)], "LegR": [Vector3(26, 0, 0), Vector3(26, 0, 0)]},
	# A cut coils the body one way and throws it the other. As the arm swings the blade lies out along it, so that it is
	# the steel that cuts; the head stays on whoever is cut at.
	&"sweep": {"ArmR": [Vector3(-62, 104, 0), Vector3(-74, -98, 0)], "Weapon": [Vector3(-34, 0, 0), Vector3(66, 0, 0)],
			"ArmL": [Vector3(-34, 0, -24), Vector3(42, 0, -46)], "Body": [Vector3(10, 58, -6), Vector3(22, -60, 8)],
			"Head": [Vector3(-6, -40, 0), Vector3(-12, 40, 0)], "LegL": [Vector3(-10, 0, 0), Vector3(-42, 0, 0)],
			"LegR": [Vector3(30, 0, 0), Vector3(40, 0, 0)]},
	&"back_cut": {"ArmR": [Vector3(-66, -98, 0), Vector3(-74, 88, 0)], "Weapon": [Vector3(-20, 0, 0), Vector3(66, 0, 0)],
			"ArmL": [Vector3(-30, 0, -16), Vector3(46, 0, -44)], "Body": [Vector3(14, -58, 8), Vector3(20, 56, -8)],
			"Head": [Vector3(-8, 40, 0), Vector3(-10, -38, 0)], "LegL": [Vector3(26, 0, 0), Vector3(38, 0, 0)],
			"LegR": [Vector3(-14, 0, 0), Vector3(-40, 0, 0)]},
	# From beside the knee up over the other shoulder.
	&"rise_cut": {"ArmR": [Vector3(18, -52, 0), Vector3(-138, 62, 0)], "Weapon": [Vector3(34, 0, 0), Vector3(52, 0, 0)],
			"ArmL": [Vector3(24, 0, -20), Vector3(30, 0, -58)], "Body": [Vector3(34, -48, 10), Vector3(-10, 46, -8)],
			"Head": [Vector3(-26, 32, 0), Vector3(4, -30, 0)], "LegL": [Vector3(-34, 0, 0), Vector3(18, 0, 0)],
			"LegR": [Vector3(32, 0, 0), Vector3(-22, 0, 0)]},
	&"left_cut": {"ArmL": [Vector3(-62, -104, 0), Vector3(-74, 98, 0)],
			"ArmR": [Vector3(-34, 0, 24), Vector3(42, 0, 46)], "SecondSword": [Vector3(-34, 0, 0), Vector3(66, 0, 0)],
			"Body": [Vector3(10, -58, 6), Vector3(22, 60, -8)], "Head": [Vector3(-6, 40, 0), Vector3(-12, -40, 0)],
			"LegL": [Vector3(30, 0, 0), Vector3(40, 0, 0)], "LegR": [Vector3(-10, 0, 0), Vector3(-42, 0, 0)]},
	# The two that end the flurry come down across each other, one from each shoulder.
	&"cross_right": {"ArmR": [Vector3(-150, 58, 0), Vector3(-34, -62, 0)],
			"Weapon": [Vector3(-30, 0, 0), Vector3(60, 0, 0)], "ArmL": [Vector3(-20, 0, -30), Vector3(38, 0, -30)],
			"Body": [Vector3(-12, 46, -10), Vector3(34, -44, 10)], "Head": [Vector3(8, -32, 0), Vector3(-22, 30, 0)],
			"LegL": [Vector3(-14, 0, 0), Vector3(-46, 0, 0)], "LegR": [Vector3(20, 0, 0), Vector3(40, 0, 0)]},
	&"cross_left": {"ArmL": [Vector3(-152, -58, 0), Vector3(-34, 62, 0)],
			"ArmR": [Vector3(-34, -62, 0), Vector3(44, 0, 44)], "SecondSword": [Vector3(-30, 0, 0), Vector3(60, 0, 0)],
			"Body": [Vector3(-14, -48, 10), Vector3(40, 48, -10)], "Head": [Vector3(8, 34, 0), Vector3(-26, -32, 0)],
			"LegL": [Vector3(22, 0, 0), Vector3(44, 0, 0)], "LegR": [Vector3(-16, 0, 0), Vector3(-50, 0, 0)]},
	&"strike": {"ArmR": [Vector3(-184, 0, 10), Vector3(-32, 0, 0)], "Weapon": [Vector3(-40, 0, 0), Vector3(46, 0, 0)],
			"ArmL": [Vector3(-160, 0, -10), Vector3(-26, 0, 14)], "Body": [Vector3(-26, 0, 0), Vector3(48, 0, 0)],
			"Head": [Vector3(22, 0, 0), Vector3(-34, 0, 0)], "LegL": [Vector3(-30, 0, 0), Vector3(-50, 0, 0)],
			"LegR": [Vector3(26, 0, 0), Vector3(44, 0, 0)]},
	&"crouch": {"Body": [Vector3(52, 0, 0), Vector3(30, 0, 0)], "ArmR": [Vector3(66, 0, 14), Vector3(-96, 0, 0)],
			"Weapon": [Vector3(8, 0, 0), Vector3(66, 0, 0)], "ArmL": [Vector3(-24, 0, -34), Vector3(56, 0, -30)],
			"Head": [Vector3(-40, 0, 0), Vector3(-24, 0, 0)], "LegL": [Vector3(-52, 0, 0), Vector3(-58, 0, 0)],
			"LegR": [Vector3(44, 0, 0), Vector3(52, 0, 0)]},
	&"leap": {"ArmR": [Vector3(-186, 0, 6), Vector3(-28, 0, 0)], "ArmL": [Vector3(-178, 0, -6), Vector3(-28, 0, 0)],
			"Weapon": [Vector3(-46, 0, 0), Vector3(44, 0, 0)], "Body": [Vector3(-28, 0, 0), Vector3(54, 0, 0)],
			"Head": [Vector3(26, 0, 0), Vector3(-36, 0, 0)], "LegL": [Vector3(-62, 0, 0), Vector3(-54, 0, 0)],
			"LegR": [Vector3(30, 0, 0), Vector3(46, 0, 0)]},
	# A salute, then the point of the sword at whoever is challenged.
	&"point": {"ArmR": [Vector3(-122, 30, 0), Vector3(-88, -4, 0)], "Weapon": [Vector3(-58, 0, 0), Vector3(66, 0, 0)],
			"ArmL": [Vector3(30, 0, -18), Vector3(52, 0, -40)], "Body": [Vector3(-10, 16, 0), Vector3(16, -34, 0)],
			"Head": [Vector3(16, -14, 0), Vector3(-12, 30, 0)], "LegL": [Vector3(0, 0, 0), Vector3(-38, 0, 0)],
			"LegR": [Vector3(0, 0, 0), Vector3(32, 0, 0)]},
	&"whirl": {"ArmR": [Vector3(-14, 0, 70), Vector3(-10, 0, 86)], "Weapon": [Vector3(30, -10, 0), Vector3(66, 0, 0)],
			"ArmL": [Vector3(-20, 0, -60), Vector3(-10, 0, -86)], "Body": [Vector3(22, -70, 0), Vector3(12, 0, 0)],
			"Head": [Vector3(-16, 40, 0), Vector3(-10, 0, 0)], "LegL": [Vector3(-34, 0, 0), Vector3(-26, 0, 0)],
			"LegR": [Vector3(32, 0, 0), Vector3(28, 0, 0)]},
	&"plant": {"ArmR": [Vector3(-172, 0, 0), Vector3(-26, 0, 0)], "ArmL": [Vector3(-164, 0, 0), Vector3(-26, 0, 0)],
			"Body": [Vector3(-24, 0, 0), Vector3(50, 0, 0)], "Head": [Vector3(18, 0, 0), Vector3(-28, 0, 0)],
			"LegL": [Vector3(-18, 0, 0), Vector3(-48, 0, 0)], "LegR": [Vector3(18, 0, 0), Vector3(44, 0, 0)]},
	# Held from the planted swords to the cut that ends the duel, which is thrown out of the same stance.
	&"gather": {"ArmR": [Vector3(-172, 0, -18), Vector3(-172, 0, -18)],
			"ArmL": [Vector3(-156, 0, 22), Vector3(-156, 0, 22)], "Weapon": [Vector3(-24, 0, 0), Vector3(-24, 0, 0)],
			"Body": [Vector3(-16, 0, 0), Vector3(-16, 0, 0)], "Head": [Vector3(-14, 0, 0), Vector3(-14, 0, 0)],
			"LegL": [Vector3(-10, 0, -6), Vector3(-10, 0, -6)], "LegR": [Vector3(20, 0, 6), Vector3(20, 0, 6)]},
	&"final_cut": {"ArmR": [Vector3(-190, 26, -10), Vector3(-40, -48, 0)],
			"ArmL": [Vector3(-172, 20, 10), Vector3(-30, -30, 0)], "Weapon": [Vector3(-44, 0, 0), Vector3(60, 0, 0)],
			"Body": [Vector3(-32, 24, 0), Vector3(54, -34, 0)], "Head": [Vector3(28, -16, 0), Vector3(-40, 24, 0)],
			"LegL": [Vector3(-30, 0, 0), Vector3(-58, 0, 0)], "LegR": [Vector3(28, 0, 0), Vector3(50, 0, 0)]},
}
## What the whole body does with a pose, round its hips: [metres it is moved (x, y up, z ahead) wound up, the same as the
## blow lands, degrees it leans over wound up, the same as the blow lands].
const STEPS: Dictionary[StringName, Array] = {
	&"sweep": [Vector3(0.1, 0.0, -0.35), Vector3(-0.1, 0.0, 0.7), Vector3(-4, 0, -4), Vector3(8, 0, 6)],
	&"pivot_cut": [Vector3(0.0, -0.1, 0.0), Vector3(0.0, 0.0, 0.8), Vector3(10, 0, 0), Vector3(10, 0, -6)],
	&"back_cut": [Vector3(-0.1, 0.0, -0.35), Vector3(0.1, 0.0, 0.7), Vector3(-4, 0, 4), Vector3(8, 0, -6)],
	&"rise_cut": [Vector3(0.0, -0.25, -0.2), Vector3(0.0, 0.25, 0.55), Vector3(8, 0, 6), Vector3(-6, 0, -6)],
	&"left_cut": [Vector3(-0.1, 0.0, -0.35), Vector3(0.1, 0.0, 0.7), Vector3(-4, 0, 4), Vector3(8, 0, -6)],
	&"cross_right": [Vector3(0.0, 0.3, -0.5), Vector3(0.0, 0.0, 0.9), Vector3(-8, 0, -6), Vector3(14, 0, 8)],
	&"cross_left": [Vector3(0.0, 0.45, -0.4), Vector3(0.0, 0.0, 1.1), Vector3(-10, 0, 6), Vector3(16, 0, -8)],
	&"strike": [Vector3(0.0, 0.2, -0.5), Vector3(0.0, 0.0, 1.0), Vector3(-10, 0, 0), Vector3(14, 0, 0)],
	&"crouch": [Vector3(0.0, -0.25, -0.6), Vector3(0.0, 0.0, 0.6), Vector3(6, 0, 0), Vector3(26, 0, 0)],
	&"leap": [Vector3(0.0, 0.0, -0.2), Vector3(0.0, 0.0, 0.7), Vector3(-14, 0, 0), Vector3(16, 0, 0)],
	&"point": [Vector3(0.0, 0.0, -0.3), Vector3(0.0, 0.0, 0.5), Vector3(-4, 0, 0), Vector3(6, 0, 0)],
	&"whirl": [Vector3(0.0, -0.2, 0.0), Vector3(0.0, -0.1, 0.0), Vector3(8, 0, 0), Vector3(0, 0, 0)],
	&"plant": [Vector3(0.0, 0.5, 0.0), Vector3(0.0, 0.0, 0.2), Vector3(-10, 0, 0), Vector3(12, 0, 0)],
	&"guard": [Vector3(0.0, -0.1, -0.35), Vector3(0.0, -0.1, -0.35), Vector3(0, 0, 0), Vector3(0, 0, 0)],
	&"final_cut": [Vector3(0.0, 0.9, -0.7), Vector3(0.0, 0.0, 1.4), Vector3(-16, 0, 0), Vector3(18, 0, 0)],
}
## What it goes through outside of its moves: driven to its knees behind its sword, and up again with a roar.
const ACTS: Dictionary[StringName, Dictionary] = {
	&"broken": {"Body": Vector3(50, 6, 0), "Head": Vector3(26, 0, 0), "ArmR": Vector3(-86, -14, 0), "Weapon": Vector3(82, 0, 0),
			"ArmL": Vector3(-8, 0, -16), "LegL": Vector3(-64, 0, 0), "LegR": Vector3(62, 0, 0)},
	&"roar": {"Body": Vector3(-24, 0, 0), "Head": Vector3(-34, 0, 0), "ArmR": Vector3(-44, 0, 74), "Weapon": Vector3(50, 0, 0),
			"ArmL": Vector3(-44, 0, -74), "LegL": Vector3(-28, 0, -6), "LegR": Vector3(26, 0, 6)},
}
## Seconds before the end of its stagger it roars.
const ROAR_TIME := 0.55
## Drawing the second sword: seconds the hand takes to the back, and until the blade is down at its side.
const REACH_TIME := 0.28
const DRAW_TIME := 0.7
const REACH := Vector3(-172, 0, 34)
const DRAWN := Vector3(-52, 30, -46)
## How it stands between moves: low, blade ready, never quite still.
const STANCE: Dictionary[String, Vector3] = {
	"Body": Vector3(12, 14, 0), "Head": Vector3(-10, -12, 0), "ArmR": Vector3(-14, 12, 12), "Weapon": Vector3(10, 0, 0),
	"ArmL": Vector3(-26, 0, -18), "LegL": Vector3(-20, 0, -3), "LegR": Vector3(20, 0, 3),
}
## Stiffness and drag of each part as it winds up, as it strikes, and as it comes to rest. The body starts a blow, the arm
## goes after it and the blade is dragged last and whips past its mark: less drag, more swing.
const SPRINGS: Dictionary[String, Array] = {
	"Body": [Vector2(150, 21), Vector2(1500, 58), Vector2(70, 14)],
	"Head": [Vector2(170, 23), Vector2(700, 40), Vector2(80, 15)],
	"ArmR": [Vector2(150, 21), Vector2(1100, 44), Vector2(60, 12)],
	"ArmL": [Vector2(150, 21), Vector2(1000, 42), Vector2(60, 12)],
	"Weapon": [Vector2(120, 15), Vector2(620, 27), Vector2(50, 9)],
	"SecondSword": [Vector2(120, 15), Vector2(620, 27), Vector2(50, 9)],
	"LegL": [Vector2(200, 26), Vector2(900, 50), Vector2(90, 17)],
	"LegR": [Vector2(200, 26), Vector2(900, 50), Vector2(90, 17)],
}
const ROOT_SPRING: Array[Vector2] = [Vector2(120, 20), Vector2(700, 44), Vector2(55, 13)]
## The longest step a spring is reckoned in, in seconds.
const SPRING_STEP := 0.008
## Its hips, in metres over its feet: it leans and turns over round them.
const HIPS := 2.3
## A body that turns right round while it winds up: degrees, and the shares of the wind-up it begins and ends at.
const PIVOT := Vector3(-360, 0.0, 0.7)
const SOMERSAULT := Vector3(360, 0.1, 0.6)
## Blows that stop for an instant as they bite: seconds after the blow, and for how long.
const HEAVY: Array[StringName] = [&"strike", &"leap", &"cross_left", &"final_cut", &"plant"]
const BITE_AT := 0.07
const BITE_TIME := 0.06

## How fast it comes down out of its leap.
@export var drop_rate: float = 15.0
## Seconds it stays in the end of a blow, and takes to come out of it.
@export var hold_after: float = 0.16
@export var ease_after: float = 0.5
@export var breath_speed: float = 1.7
@export var breath_deg: float = 2.6
## Metres it floats over its planted swords by the end of the channel.
@export var float_height: float = 0.8
## Turns a second while it whirls.
@export var whirl_speed: float = 2.2
## And as the whirl ends.
@export var whirl_speed_end: float = 4.2
## How fast it gets up to that, in turns a second each second.
@export var whirl_start: float = 9.0

## The pose an echo was told, wound up and thrown as a boss's.
var held_pose: StringName = &""
var _held_wind := 0.0
var _held_blow := 0.0
var _two_swords := false
var _planted := false
var _whirl := 0.0
## Radians it has turned round in the whirl.
var _heading := 0.0
var _pace: Dictionary[String, Vector3] = {}
var _root := Vector3.ZERO
var _root_pace := Vector3.ZERO
var _lean := Vector3.ZERO
var _lean_pace := Vector3.ZERO
## The pose of the last blow, and the seconds since it fell.
var _thrown: StringName = &""
var _since_blow := 100.0
var _last_blow := 0.0
var _turned_over := Vector3.ZERO
var _act: StringName = &""
## Seconds of its stagger that are left.
var _stagger := 0.0
## Seconds since it reached for the second sword, more than DRAW_TIME when it is not at it.
var _drawing := 100.0
var _aura_top := 1.0
var _rim: Array[MeshInstance3D] = []
var _aura := 0.0
var _aura_clock := 0.0


func _ready() -> void:
	super()
	# The second sword is a part to be swung, as the first is.
	var second := find_child("SecondSword") as Node3D
	if second != null:
		_parts["SecondSword"] = second
		_rest["SecondSword"] = second.transform
		_turn["SecondSword"] = Vector3.ZERO
	fall_rate = drop_rate
	show_second_sword(false)
	var duelist := _boss as AbyssDuelist
	if duelist == null:
		return
	show_second_sword(duelist.stage >= 2)
	duelist.stage_changed.connect(func(stage: int) -> void:
		if stage >= 2 and not _two_swords:
			_drawing = 0.0)
	_build_rim()


func own_poses() -> Dictionary:
	return OWN_POSES


func show_second_sword(shown: bool) -> void:
	_two_swords = shown
	show_part("SecondSword", shown)
	_show_back()


func _show_back() -> void:
	show_part("BackSword1", not _planted)
	show_part("BackSword2", not _planted and not _two_swords)
	show_part("BackSword3", not _planted)


func copy_pose(pose_name: StringName, wind: float, blow: float) -> void:
	held_pose = pose_name
	_held_wind = wind
	_held_blow = blow


## A shell over every part that lights up along its cracks and edges while it guards. It is not part of the body, so the
## dark and the hit flash leave it alone.
func _build_rim() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		var shell := MeshInstance3D.new()
		shell.name = "Rim"
		shell.mesh = mesh.mesh
		shell.material_override = AURA
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.visible = false
		shell.add_to_group(DarkVeil.SHOWN_GROUP)
		shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		mesh.add_child(shell)
		AURA_LOOK.paint(shell)
		_rim.append(shell)


func _process(delta: float) -> void:
	var duelist := _boss as AbyssDuelist
	_watch_blow(delta)
	_act_on(delta)
	super(delta)
	if _boss != null and ((_boss.is_dead and not plays_dead) or TimeManager.is_paused):
		return
	_carry_body(delta)
	if duelist == null:
		return
	_show_aura(duelist.guarding or _act != &"", delta)
	if duelist.channeling != _planted:
		_planted = duelist.channeling
		_show_back()
	if TimeManager.is_paused:
		return
	if duelist.spinning:
		_whirl = move_toward(_whirl, lerpf(whirl_speed, whirl_speed_end, duelist.spin_share()), whirl_start * delta)
		_heading = wrapf(_heading + TAU * _whirl * delta, -PI, PI)
	else:
		_whirl = 0.0
		_heading = lerp_angle(_heading, 0.0, minf(1.0, delta * follow))


func _show_aura(on: bool, delta: float) -> void:
	if not on and _aura <= 0.0:
		return
	_aura = move_toward(_aura, 1.0 if on else 0.0, delta / AURA_TIME)
	_aura_clock += delta
	for shell in _rim:
		shell.visible = _aura > 0.0
		ShaderParams.set_param(shell, &"power", _aura * _aura_top * (0.55 + 0.45 * sin(_aura_clock * 13.0) if _act == &"broken" else 1.0))
		ShaderParams.set_param(shell, &"clock", _aura_clock)


#region Weight
## Notes when a blow falls.
func _watch_blow(delta: float) -> void:
	var blow := _boss.pose_blow if _boss != null else _held_blow
	_since_blow += delta
	if blow > _last_blow + 0.2:
		_since_blow = 0.0
		_thrown = _pose_now()
	_last_blow = blow


func _pose_now() -> StringName:
	return _boss.pose if _boss != null else held_pose


func _wind_now() -> float:
	return _boss.pose_wind if _boss != null else _held_wind


## 0 winding up, 1 striking, 2 at rest.
func _stage_of_motion() -> int:
	if _act != &"":
		return 1 if _act == &"roar" else 0
	if _last_blow > 0.0:
		return 1
	return 0 if _wind_now() > 0.0 else 2


## How much of the end of the last blow is still in its body, 1 to 0.
func _aftermath() -> float:
	return 1.0 - smoothstep(hold_after, hold_after + ease_after, _since_blow - 0.33)


func _bites() -> bool:
	return HEAVY.has(_thrown) and _since_blow > BITE_AT and _since_blow < BITE_AT + BITE_TIME


## Its armour has broken: it reels, goes down on its sword for that many seconds and gets up again.
func stagger(seconds: float) -> void:
	_stagger = seconds
	_act = &"broken"
	jolt(1.7)


func is_staggered() -> bool:
	return _act != &""


## Its last fall. It stays down and burns out of its own cracks.
func fall() -> void:
	plays_dead = true
	_stagger = 100.0
	_act = &"broken"
	_aura_top = 2.6
	jolt(2.2)


func _act_on(delta: float) -> void:
	_drawing += delta
	if _drawing >= REACH_TIME and not _two_swords and _drawing < 50.0:
		show_second_sword(true)
	if _act == &"":
		return
	_stagger -= delta
	if _stagger <= ROAR_TIME:
		_act = &"roar"
	if _stagger <= 0.0:
		_act = &""


## Thrown back by a blow it caught, in degrees a second.
func jolt(strength: float) -> void:
	_pace["Body"] = _pace.get("Body", Vector3.ZERO) + Vector3(-260, 70, 0) * strength
	_pace["ArmR"] = _pace.get("ArmR", Vector3.ZERO) + Vector3(-420, -260, 0) * strength
	_pace["Weapon"] = _pace.get("Weapon", Vector3.ZERO) + Vector3(-600, 0, 200) * strength
	_root_pace += Vector3(0.0, 0.0, -7.0) * strength


func _turned(part: String, wanted: Vector3, delta: float) -> Vector3:
	if not SPRINGS.has(part):
		return super(part, wanted, delta)
	if _bites():
		return _turn[part]
	var spring: Vector2 = SPRINGS[part][_stage_of_motion()]
	var moved := _sprung(_turn[part], _pace.get(part, Vector3.ZERO), wanted, spring, delta)
	_pace[part] = moved[1]
	return moved[0]


## [where, pace] after delta seconds on a spring.
static func _sprung(at: Vector3, pace: Vector3, wanted: Vector3, spring: Vector2, delta: float) -> Array[Vector3]:
	var steps := clampi(ceili(delta / SPRING_STEP), 1, 12)
	var step := minf(delta, SPRING_STEP * 12.0) / steps
	for i in steps:
		pace += ((wanted - at) * spring.x - pace * spring.y) * step
		at += pace * step
	return [at, pace]


## Steps into its blows, sinks as its legs spread, leans, turns over in the air. It all happens round its hips.
func _carry_body(delta: float) -> void:
	var stage := _stage_of_motion()
	var step := Vector3.ZERO
	var lean := Vector3.ZERO
	var now: Array = STEPS.get(_pose_now(), [])
	if _act != &"":
		step.z = -0.3 if _act == &"broken" else 0.2
	elif stage == 0 and not now.is_empty():
		var wind := _coiled(_wind_now())
		step = now[0] * wind
		lean = now[2] * wind
	elif stage != 0 and STEPS.has(_thrown):
		var left := _aftermath() if stage == 2 else 1.0
		step = STEPS[_thrown][1] * left
		lean = STEPS[_thrown][3] * left
	lean.x += clampf(_speed * 1.6, 0.0, 14.0) * _on_ground() * (1.0 if stage == 2 else 0.0)
	var duelist := _boss as AbyssDuelist
	if duelist != null and duelist.channeling:
		step.y += float_height * smoothstep(0.0, 1.0, duelist.channel_share())
	if duelist != null and duelist.spinning:
		# It rocks as a top does, wider the faster it goes.
		var rock := lerpf(3.0, 9.0, duelist.spin_share())
		lean += Vector3(cos(_clock * 9.0), 0.0, sin(_clock * 9.0)) * rock
	if not _bites():
		var moved := _sprung(_root, _root_pace, step, ROOT_SPRING[stage], delta)
		_root = moved[0]
		_root_pace = moved[1]
		moved = _sprung(_lean, _lean_pace, lean, ROOT_SPRING[stage], delta)
		_lean = moved[0]
		_lean_pace = moved[1]
	_turned_over = _round_turn()
	rotation = Vector3(deg_to_rad(_lean.x + _turned_over.x), _heading + deg_to_rad(_turned_over.y), deg_to_rad(_lean.z))
	var hips := Vector3.UP * HIPS
	var off := hips - Basis.from_euler(rotation) * hips
	position = Vector3(0.0, position.y - _sunk(), 0.0) + off + Vector3(_root.x, _root.y, _root.z)


## Degrees of a whole turn it is through: round itself after a dash, head over heels in a leap.
func _round_turn() -> Vector3:
	var wind := _wind_now()
	if _boss == null or _act != &"" or _last_blow > 0.0 or wind <= 0.0:
		return Vector3.ZERO
	match _boss.pose:
		&"pivot_cut":
			return Vector3(0.0, PIVOT.x * smoothstep(PIVOT.y, PIVOT.z, wind), 0.0)
		&"leap":
			return Vector3(SOMERSAULT.x * smoothstep(SOMERSAULT.y, SOMERSAULT.z, wind), 0.0, 0.0)
	return Vector3.ZERO


## Metres its hips come down so that spread legs still stand on the ground.
func _sunk() -> float:
	var leg := _parts.get("LegL") as MeshInstance3D
	if leg == null or leg.mesh == null:
		return 0.0
	var length := -leg.mesh.get_aabb().position.y * leg.global_basis.get_scale().y
	var spread := minf(absf((_turn["LegL"] as Vector3).x), absf((_turn["LegR"] as Vector3).x))
	return length * (1.0 - cos(deg_to_rad(spread))) * _on_ground()


## Its stance, breathing: slow and deep, heavier the nearer it is to its end.
func _at_ease() -> Dictionary:
	var turns: Dictionary = STANCE.duplicate()
	var tired := (_boss.stage - 1) * 0.5 if _boss != null else 0.0
	var breath := sin(_clock * breath_speed * (1.0 + tired * 0.8)) * breath_deg * (1.0 + tired)
	turns["Body"] += Vector3(breath + tired * 8.0, 0.0, 0.0)
	turns["Head"] += Vector3(-breath * 0.6 - tired * 4.0, sin(_clock * 0.6) * 5.0, 0.0)
	turns["ArmR"] += Vector3(-breath * 1.4, 0.0, breath * 0.8)
	turns["ArmL"] += Vector3(-breath * 1.8, 0.0, -breath)
	turns["Weapon"] += Vector3(sin(_clock * 0.9) * 4.0, 0.0, 0.0)
	# The shoulders go against the hips as it walks, and the free arm with them.
	var walk := clampf(_speed / 1.5, 0.0, 1.0) * _on_ground()
	turns["Body"] += Vector3(4.0, sin(_phase) * 8.0, 0.0) * walk
	turns["ArmL"] += Vector3(-sin(_phase) * 24.0, 0.0, 0.0) * walk
	turns["ArmR"] += Vector3(sin(_phase) * 10.0 + 14.0, 0.0, 0.0) * walk
	if walk > 0.0:
		for leg: String in ["LegL", "LegR"]:
			turns[leg] = (turns[leg] as Vector3) * (1.0 - walk)
	return turns
#endregion


func _wanted_turns() -> Dictionary:
	var turns := _at_ease()
	if _act != &"":
		turns.merge(ACTS[_act], true)
		# Its breath shakes it while it is down.
		turns["Body"] += Vector3(sin(_clock * 5.0) * 3.0, 0.0, 0.0)
		return turns
	_blend_pose(turns)
	if _drawing < DRAW_TIME:
		turns["ArmL"] = REACH if _drawing < REACH_TIME else DRAWN
		turns["SecondSword"] = Vector3.ZERO if _drawing < REACH_TIME else Vector3(40, 0, 0)
	return turns


## The pose of its move over its stance.
func _blend_pose(turns: Dictionary) -> void:
	var stage := _stage_of_motion()
	var shape: Dictionary = _shape_of(_pose_now() if stage == 0 else _thrown)
	if shape.is_empty():
		return
	var share := 1.0
	if stage == 0:
		share = _coiled(_wind_now())
	elif stage == 2:
		share = _aftermath()
	for part: String in shape:
		var goal: Vector3 = shape[part][0 if stage == 0 else 1]
		turns[part] = (turns.get(part, Vector3.ZERO) as Vector3).lerp(goal, share)
	if stage == 0:
		_strain(turns)


func _shape_of(pose_name: StringName) -> Dictionary:
	# The cut after a dash is the back cut, out of a whole turn.
	var known := &"back_cut" if pose_name == &"pivot_cut" else pose_name
	return OWN_POSES.get(known, POSES.get(known, {}))


## The sword shakes in its hands as the power is pressed into it, and over the planted swords more and more.
func _strain(turns: Dictionary) -> void:
	var duelist := _boss as AbyssDuelist
	var much := smoothstep(0.6, 1.0, _wind_now()) * 1.6
	if duelist != null and duelist.channeling:
		much = lerpf(1.0, 7.0, duelist.channel_share())
	for part: String in ["ArmR", "ArmL", "Weapon"]:
		turns[part] = (turns.get(part, Vector3.ZERO) as Vector3) + Vector3(sin(_clock * 61.0), sin(_clock * 47.0 + 2.0), 0.0) * much


## A wind-up goes back fast and then hangs there: the stance is read before the cut, not on its way to it.
static func _coiled(wind: float) -> float:
	var left := 1.0 - clampf(wind, 0.0, 1.0)
	return 1.0 - left * left * left
