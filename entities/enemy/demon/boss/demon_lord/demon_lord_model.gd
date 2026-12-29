class_name DemonLordModel
extends DemonBossModel
## The Demon Lord. The plates (children named Plate...) are its armour: they break off side by
## side in the first stage and all of them as the second begins, where cracks (Crack...) show and only its cape and skirt
## are left. Those go in the third, when the wings and what grew under it (Growth...) show and the jaws in its breast
## (MawL, MawR) stand open. Under a false lord it stands in armour and strikes with it.
## Its arms and legs get an elbow, a knee and an ankle as it is built, and its trunk a waist (LimbJoint). Every part moves
## on a spring, so weight runs out from the hips to the point of the sword (LordPoses). Between two moves its feet stay on
## the ground they stand on and its legs are bent to reach them (LordGait), with the walk of its trunk laid over that.

## A foot is set down.
signal stepped
## Its heart beats, in the last stage.
signal heart_beat
## A blow is thrown, in that pose.
signal swung(pose: StringName)
## A plate of its armour strikes the ground.
signal plate_fell(at: Vector3)
## Its wings have come out to their full span.
signal wings_out

const LordPoses := preload("res://entities/enemy/demon/boss/demon_lord/lord_poses.gd")
const LordGait := preload("res://entities/enemy/demon/boss/demon_lord/lord_gait.gd")
const LordShed := preload("res://entities/enemy/demon/boss/demon_lord/lord_shed.gd")
## In its left hand for as long as it is in armour: a plate like the others, so it goes with them.
const HAMMER := preload("res://contents/assets/characters/demons/bosses/demon_lord_hammer.glb")
const HAMMER_PART := "PlateHammer"
## Its left hand in the rite, larger than the fist it has in armour, with fingers that open and shut.
const CLAW := preload("res://contents/assets/characters/demons/bosses/demon_lord_claw.glb")
const HAND := "HandL"
const FINGERS := 4
## Where its left wrist is, in the space of the forearm, and degrees the hand hangs forward of straight down there.
const WRIST := Vector3(-0.09, -0.92, 0.26)
const WRIST_LAP := 0.05
const HAND_HANGS := -20.0
## Degrees a finger and its end turn by, wide open and shut in a fist, and how far each is spread to the side, open.
const FINGER_TURN := Vector2(-12.0, 72.0)
const TIP_TURN := Vector2(-8.0, 84.0)
const FINGER_SPREAD: Array[float] = [-11.0, -4.0, 4.0, 13.0]
## Seconds its claw takes to grow as the armour goes.
const CLAW_TIME := 0.7
const FIST_L := Vector3(-0.13, -1.24, 0.31)
const CORE_LOOK := preload("res://art/materials/abyss_soft_charge.tres")
const CAPE := preload("res://art/materials/demon_lord_cape.tres")
const WING := preload("res://art/materials/demon_lord_wing.tres")
const AURA := preload("res://art/materials/demon_lord_armour_cracks.tres")
## Where its elbows and knees are, in the space of the arm and of the leg on its left; mirrored for the right.
const ELBOW := Vector3(0.48, -1.21, -0.11)
const KNEE := Vector3(0.28, -1.14, 0.35)
const ELBOW_LAP := 0.26
const KNEE_LAP := 0.22
## Where its ankles are, in the space of the shin, and its waist, in the space of the trunk.
const ANKLE := Vector3(-0.04, -1.36, -0.49)
const ANKLE_LAP := 0.09
const WAIST := Vector3(0.0, 0.3, 0.0)
const WAIST_LAP := 0.24
## Its hips over the ground, and how much of a turn of its trunk they go along with: pitch, yaw, roll.
const HIPS := 2.87
const HIPS_FOLLOW := Vector3(0.3, 0.4, 0.3)
const SIDES: Array[String] = ["L", "R"]
## Seconds its legs take from a pose back to standing on their own feet.
const FEET_TIME := 0.3
## A turn of more than this in one frame, in radians, is one its body has to make up for; how fast it does.
const SNAP := 0.35
const MAKE_UP := 11.0
## Degrees its toes hang by in the air, and the most an ankle bends.
const TOES_HANG := 34.0
const ANKLE_MOST := 52.0
## Where the core sits, in the space of the body.
const CORE_AT := Vector3(0.0, 1.03, 0.6)
## Moves that open it all the way.
const CORE_MOVES: Array[StringName] = [&"abyss_eye", &"abyss_breath", &"black_apocalypse", &"soul_reap"]
## The longest step a spring is reckoned in, in seconds.
const SPRING_STEP := 0.008
## Seconds a blow is thrown before it lands, and it stops for as it bites: it is held from the moment the hit stop comes
## (BossFeelCue.stop_after), so that the two are one.
const THROW_LEAD := 0.09
const BITE_AT := 0.035
const BITE_TIME := 0.07
## What it does as it dies, and the seconds each lasts: struck through, down on its knees behind its sword, a hand held out
## to whoever felled it, and over on its face.
const DEATH: Array[Array] = [[&"struck", 0.45], [&"broken", 1.0], [&"grasp", 0.75], [&"fallen", 100.0]]
## The plates on each side of it, in the order of LordArmour.Flank.
const SIDE_PLATES: Array[Array] = [
	["PlateWholeChest", "PlateChest", "PlateWholeMask"],
	["PlateShoulderR", "PlateForeR", "PlateThighR", "PlateShinR"],
	["PlateCape", "PlateSkirt", "PlateBelt"],
	["PlateWholeShoulderL", "PlateWholeForeL", "PlateThighL", "PlateWholeShinL"],
]
## What it wears in the second stage still: no armour, only what hangs on it.
const CLOTHES: Array[String] = ["PlateCape", "PlateSkirt", "PlateBelt"]
## How strongly the plates of an open side glow, against armour that is about to burst.
const OPEN_GLOW := 0.42
## Seconds it roars as its armour goes.
const BURST_TIME := 1.1
## Seconds its wings take to come out: joint by joint.
const WING_TIME := 1.15

## Degrees each jaw in its breast stands open by in the third stage, and how far they work as it breathes.
@export var maw_deg: float = 44.0
@export var maw_breath_deg: float = 9.0
@export_group("Weight")
## Seconds it stays in the end of a blow, and takes to come out of it.
@export var hold_after: float = 0.22
@export var ease_after: float = 0.75
@export var breath_speed: float = 1.25
@export var breath_deg: float = 2.4
@export_group("Walk")
## By stage: metres its hips come down in a walk, sway to each side, and rise and fall.
@export var walk_crouch: Vector3 = Vector3(0.2, 0.16, 0.42)
@export var walk_sway: Vector3 = Vector3(0.17, 0.1, 0.2)
@export var walk_bob: Vector3 = Vector3(0.09, 0.05, 0.08)
## By stage: how far its trunk turns against its hips, against the whole of it.
@export var walk_roll: Vector3 = Vector3(1.0, 0.7, 1.3)
## Degrees it leans for each metre a second it gains in a second, and for each radian it turns by in a second.
@export var lean_gain: float = 1.7
@export var bank_gain: float = 2.6
@export_group("Core")
## The light in its open breast in the third stage: metres across, and how far it swells at rest, in a fight and in its
## last moves, 0 to 1.
@export var core_width: float = 2.0
@export_range(0.0, 1.0) var core_rest: float = 0.12
@export_range(0.0, 1.0) var core_plain: float = 0.45
@export_range(0.0, 1.0) var core_full: float = 1.0
## Beats a second at rest and in its last moves.
@export var heart_rate: float = 0.75
@export var heart_rate_last: float = 1.6

var _plates: Array[Node] = []
var _wings: Array[Node] = []
var _shown_stage := 0
var _maws: Array[Node3D] = []
var _core: MeshInstance3D
var _core_share := 0.0
var _core_spin := 0.0
## Added to the core as something is drawn into it, and goes again.
var _core_fed := 0.0
var _heart := 0.0
var _pace: Dictionary[String, Vector3] = {}
var _root := Vector3.ZERO
var _root_pace := Vector3.ZERO
var _lean := Vector3.ZERO
var _lean_pace := Vector3.ZERO
## The pose of the last blow, and the seconds since it fell.
var _thrown: StringName = &""
var _since_blow := 100.0
var _was_blow := false
## Its claw: finger by finger, how far it is shut (0 wide open, 1 a fist), and how much of it has grown.
var _fingers: Array[Node3D] = []
var _tips: Array[Node3D] = []
var _thumb: Node3D
var _fist: Node3D
var _grip := 0.4
var _claw_out := 1.0
var _act: StringName = &""
var _act_left := 0.0
var _wing_out := 1.0
var _gait := LordGait.new()
## How much its legs stand on their own feet, 1, and how much they take a pose, 0.
var _on_feet := 0.0
var _hips: Node3D
var _hips_turn := Vector3.ZERO
## Metres a second it goes over the ground, what it gains in a second and radians it turns by, all smoothed.
var _going := Vector3.ZERO
var _gaining := Vector3.ZERO
var _turning := 0.0
var _went_from := Vector3.INF
var _went_facing := 0.0
## Radians its body still has to turn after the boss was faced another way all at once.
var _behind := 0.0
## What the walk and the weight lay over each part, in degrees.
var _over: Dictionary[String, Vector3] = {}
## How far the cape and the wings hang back, in their own space: [middle, middle's pace, end, end's pace].
var _cloth: Dictionary[String, Array] = {}
var _death_step := -1
var _next_twitch := 2.0
## Shells over the plates that light up along their cracks as the armour gives way.
var _cracks: Array[MeshInstance3D] = []
var _crack_powers: Array[float] = []
## Names of the plates that glow because their side is open, and of those torn off.
var _open_plates: Array[String] = []
var _lost_plates: Array[String] = []


func _ready() -> void:
	_give_joints()
	super()
	_take_hammer()
	_take_claw()
	for joint: String in ["ForeL", "ForeR", "ShinL", "ShinR", "PlateCape", HAMMER_PART, HAND]:
		_add_part(joint)
	_hips = find_child("Hips") as Node3D
	_gait.landed.connect(_on_foot_down)
	bob = 0.0
	# Its legs walk by themselves: see LordGait.
	step_height = 0.0
	leg_swing_deg = 0.0
	_plates = find_children("Plate*", "Node3D", true, false)
	_wings = find_children("Wing?", "Node3D", true, false)
	for maw: String in ["MawL", "MawR"]:
		_maws.append(find_child(maw) as Node3D)
	_dress_skins()
	_build_core()
	_dress(1)


#region Body
func _give_joints() -> void:
	for side: String in ["L", "R"]:
		var mirror := Vector3(1.0 if side == "L" else -1.0, 1.0, 1.0)
		var arm := find_child("Arm" + side) as MeshInstance3D
		if arm != null:
			LimbJoint.bend(arm, ELBOW * mirror, ELBOW_LAP, "Fore" + side, ["PlateWholeFore" + side, "PlateFore" + side, "Weapon"],
					["GrowthArm" + side])
		var leg := find_child("Leg" + side) as MeshInstance3D
		if leg != null:
			var shin := LimbJoint.bend(leg, KNEE * mirror, KNEE_LAP, "Shin" + side,
					["PlateWholeShin" + side, "PlateShin" + side, "CrackShin" + side])
			LimbJoint.bend(shin, ANKLE * mirror, ANKLE_LAP, "Foot" + side, [], ["PlateWholeShin" + side, "PlateShin" + side])
	var body := find_child("Body") as MeshInstance3D
	if body == null:
		return
	# Its hips stay with its legs while the trunk turns over them.
	var hips := LimbJoint.bend(body, WAIST, WAIST_LAP, "Hips", ["PlateBelt", "PlateSkirt"])
	hips.reparent(body.get_parent(), false)
	hips.position = body.position + WAIST


func _take_hammer() -> void:
	var hand := find_child("ForeL", true, false) as Node3D
	var kit := HAMMER.instantiate()
	var hammer := kit.find_child(HAMMER_PART, true, false) as Node3D
	if hand != null and hammer != null:
		hammer.owner = null
		hammer.get_parent().remove_child(hammer)
		hand.add_child(hammer)
		hammer.position = FIST_L
	kit.queue_free()


## Cuts the fist off its left arm, so that the claw can take its place.
func _take_claw() -> void:
	var fore := find_child("ForeL", true, false) as MeshInstance3D
	var kit := CLAW.instantiate()
	var hand := kit.find_child(HAND, true, false) as Node3D
	if fore != null and hand != null:
		_fist = LimbJoint.bend(fore, WRIST, WRIST_LAP, "FistL")
		_give_away(hand)
		hand.get_parent().remove_child(hand)
		fore.add_child(hand)
		hand.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(HAND_HANGS)), WRIST)
		_thumb = hand.find_child("Thumb", true, false) as Node3D
		for i in FINGERS:
			_fingers.append(hand.find_child("Finger%d" % i, true, false) as Node3D)
			_tips.append(hand.find_child("Tip%d" % i, true, false) as Node3D)
			(_tips[i] as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kit.queue_free()


func _give_away(node: Node) -> void:
	node.owner = null
	for child in node.get_children():
		_give_away(child)


func hammer() -> MeshInstance3D:
	return find_child(HAMMER_PART, true, false) as MeshInstance3D


func has_hammer() -> bool:
	return _shown_stage < 2


func _add_part(part_name: String) -> void:
	var part := find_child(part_name, true, false) as Node3D
	if part == null:
		return
	_parts[part_name] = part
	_rest[part_name] = part.transform
	_turn[part_name] = Vector3.ZERO


## Cloth and wing skin are wide flat faces: the light along the edges of its body would flood them, so theirs is dim.
func _dress_skins() -> void:
	for piece: Array in [["PlateCape", CAPE], ["WingL", WING], ["WingR", WING]]:
		var mesh := find_child(piece[0]) as MeshInstance3D
		if mesh != null:
			mesh.set_surface_override_material(0, piece[1])


func own_poses() -> Dictionary:
	return LordPoses.POSES


## A light in its breast, part of the picture and not of the body: the dark and the hit flash leave it alone.
func _build_core() -> void:
	var body := find_child("Body") as Node3D
	if _boss == null or body == null:
		return
	_core = MeshInstance3D.new()
	_core.name = "Core"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * core_width
	_core.mesh = quad
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core.material_override = CORE_LOOK
	_core.add_to_group(DarkVeil.SHOWN_GROUP)
	_core.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	body.add_child(_core)
	_core.position = CORE_AT
	_boss.look_of_fx().paint(_core)
#endregion


#region Running
func _process(delta: float) -> void:
	_watch_blow(delta)
	_act_on(delta)
	super(delta)
	if _boss != null and _boss.stage != _shown_stage:
		_dress(_boss.stage)
	if (_boss != null and _boss.is_dead and not plays_dead) or _is_held():
		return
	_feel_way(delta)
	_carry_body(delta)
	_stand_on_feet(delta)
	_lay_over()
	_work_fingers(delta)
	_hang_cloth(delta)
	_tick_core(delta)
	_work_maws()
	_show_cracks(delta)
	_unfold(delta)


## Dim while it kneels, swelling with its heart in the fight, wide open in its last moves.
func _tick_core(delta: float) -> void:
	if _core == null or not _core.visible:
		return
	delta *= TimeManager.arena_scale_for(self)
	var kneels := _boss.move != null and _boss.pose == &"kneel"
	var is_last := _boss.move != null and CORE_MOVES.has(_boss.move.id)
	var wanted := core_rest if kneels else (core_full if is_last else core_plain)
	if _death_step >= 0:
		# It flares once more and goes out.
		wanted = 0.0 if _act == &"fallen" else core_full
	_core_share = move_toward(_core_share, wanted, delta * 1.2)
	_core_fed = move_toward(_core_fed, 0.0, delta * 1.5)
	var was := _heart
	_heart = fmod(_heart + delta * (heart_rate_last if is_last else heart_rate * (0.7 if kneels else 1.0)), 1.0)
	if _heart < was:
		heart_beat.emit()
	_core_spin += delta * lerpf(0.3, 1.6, _core_share)
	ShaderParams.set_param(_core, &"share", clampf(_core_share * (0.82 + 0.4 * _beat()) + _core_fed, 0.0, 1.3))
	ShaderParams.set_param(_core, &"spin", _core_spin)


## The two knocks of a heart, 0 to 1.
func _beat() -> float:
	return exp(-pow((_heart - 0.08) * 16.0, 2.0)) + 0.6 * exp(-pow((_heart - 0.3) * 16.0, 2.0))


## Something was drawn into its breast.
func feed_core(much: float) -> void:
	_core_fed = minf(_core_fed + much, 0.7)
	_pace["Body"] = _pace.get("Body", Vector3.ZERO) + Vector3(-60, 0, 0)


func _work_maws() -> void:
	if _shown_stage < 3:
		return
	var wide := maw_deg + maw_breath_deg * sin(_clock * breath_speed * 1.6)
	if _boss != null and _boss.move != null and CORE_MOVES.has(_boss.move.id):
		wide = maw_deg * 1.45
	for i in _maws.size():
		if _maws[i] != null:
			_maws[i].rotation.y = lerp_angle(_maws[i].rotation.y, deg_to_rad(wide) * (1.0 if i == 0 else -1.0) * _wing_out, 0.15)


## Its fingers go with the pose: open, shut, or hooked (LordPoses.GRIPS). Between two moves they play one after the other.
func _work_fingers(delta: float) -> void:
	if _shown_stage != 2 or _thumb == null:
		return
	var stage := _stage_of_motion()
	var rest := 0.34
	var wanted := rest
	var grips: Vector3 = LordPoses.GRIPS.get(_pose_now() if stage == 0 else _thrown, LordPoses.GRIP_PLAIN)
	if _act != &"":
		wanted = -0.3 if _act == &"burst" else 0.9
	elif stage == 0:
		var wind := _wind_now()
		wanted = lerpf(lerpf(rest, grips.x, _coiled(wind / LordPoses.FIRST_TILL)), grips.y, smoothstep(LordPoses.FIRST_TILL, 0.92, wind))
	else:
		wanted = grips.z if stage == 1 else lerpf(rest, grips.z, _aftermath())
	_grip = lerpf(_grip, wanted, 1.0 - exp(-delta * (30.0 if stage == 1 else 9.0)))
	var plays := 0.17 if stage == 2 else 0.05
	for i in FINGERS:
		var shut := _grip + plays * sin(_clock * 2.7 - i * 0.8)
		_fingers[i].rotation_degrees = Vector3(lerpf(FINGER_TURN.x, FINGER_TURN.y, shut), 0.0, FINGER_SPREAD[i] * (1.0 - shut))
		_tips[i].rotation_degrees = Vector3(lerpf(TIP_TURN.x, TIP_TURN.y, maxf(shut, -0.2)), 0.0, 0.0)
	_thumb.rotation_degrees = Vector3(lerpf(-10.0, 36.0, _grip), 0.0, lerpf(-18.0, 44.0, _grip))
	if _claw_out < 1.0:
		_claw_out = minf(_claw_out + delta / CLAW_TIME, 1.0)
	_parts[HAND].scale = Vector3.ONE * lerpf(0.35, 1.0, smoothstep(0.0, 1.0, _claw_out))


## The left arm jerks by itself in the last stage.
func _twitch(delta: float) -> void:
	_next_twitch -= delta
	if _shown_stage < 3 or _next_twitch > 0.0:
		return
	_next_twitch = randf_range(1.4, 3.2)
	_pace["ForeL"] = _pace.get("ForeL", Vector3.ZERO) + Vector3(randf_range(-420, -220), 0, randf_range(-160, 160))
	_pace["ArmL"] = _pace.get("ArmL", Vector3.ZERO) + Vector3(randf_range(-120, 60), 0, randf_range(40, 130))


## A step is heard as the foot takes the weight, and felt in all it wears.
func _on_foot_down() -> void:
	if _boss == null or _boss.is_dead:
		return
	stepped.emit()
	_root_pace += Vector3(0.0, -0.9 if _shown_stage != 2 else -0.4, 0.0)
	_pace["Weapon"] = _pace.get("Weapon", Vector3.ZERO) + Vector3(26.0, 0.0, 0.0)
	_pace["Head"] = _pace.get("Head", Vector3.ZERO) + Vector3(18.0, 0.0, 0.0)
#endregion


#region Weight
## Notes when a blow falls. It is thrown a moment before it lands.
func _watch_blow(delta: float) -> void:
	_since_blow += delta
	var is_blow := _is_blow()
	if is_blow and not _was_blow:
		_since_blow = 0.0
		_thrown = _pose_now()
		swung.emit(_thrown)
	_was_blow = is_blow


func _is_blow() -> bool:
	if _boss == null:
		return false
	if _boss.pose_blow > 0.0:
		return true
	return _boss.pose_wind > 0.0 and LordPoses.THROWN_EARLY.has(_boss.pose) and (_boss as DemonLord).seconds_to_blow() <= THROW_LEAD


func _pose_now() -> StringName:
	return _boss.pose if _boss != null else &""


func _wind_now() -> float:
	return _boss.pose_wind if _boss != null else 0.0


## 0 winding up, 1 striking, 2 at rest.
func _stage_of_motion() -> int:
	if _act != &"":
		return 1 if _act == &"burst" else 0
	if _was_blow or _is_rushing():
		return 1
	return 0 if _wind_now() > 0.0 else 2


## On its way along the ground with a blow that carries it there.
func _is_rushing() -> bool:
	return _boss != null and _boss.move != null and _boss.is_sliding() and LordPoses.RUSHES.has(_thrown)


## How much of the end of the last blow is still in its body, 1 to 0.
func _aftermath() -> float:
	return 1.0 - smoothstep(hold_after, hold_after + ease_after, _since_blow - 0.33)


func _bites() -> bool:
	return LordPoses.HEAVY.has(_thrown) and _since_blow > THROW_LEAD + BITE_AT and _since_blow < THROW_LEAD + BITE_AT + BITE_TIME


## It bends under armour that is about to go, for that many seconds.
func strain(seconds: float) -> void:
	_act = &"strain"
	_act_left = seconds + 0.5
	jolt(1.4)


## It throws off what held it in, with a roar.
func throw_open() -> void:
	_act = &"burst"
	_act_left = BURST_TIME


func stand_here() -> void:
	super()
	_behind = 0.0
	_went_from = Vector3.INF
	_went_facing = _walker().global_rotation.y if _walker() != null else 0.0


## Its last fall: see DEATH.
func fall() -> void:
	plays_dead = true
	_death_step = 0
	_act = DEATH[0][0]
	_act_left = DEATH[0][1]
	jolt(2.0)


func _act_on(delta: float) -> void:
	if _death_step < 0:
		_twitch(delta)
	if _act == &"":
		return
	if _death_step >= 0:
		_act_left -= delta
		if _act_left <= 0.0 and _death_step < DEATH.size() - 1:
			_death_step += 1
			_act = DEATH[_death_step][0]
			_act_left = DEATH[_death_step][1]
		return
	_act_left -= delta
	# A move it has begun is told by its own pose.
	if _act_left <= 0.0 or (_boss != null and _boss.move != null):
		_act = &""


## It moves again where it lies: up on its knees first, then bent under what grows in it (see LordPoses.ACTS).
func stir(act: StringName, seconds: float) -> void:
	plays_dead = false
	_death_step = -1
	_act = act
	_act_left = seconds


## Up again after a fall that was no death.
func rise() -> void:
	plays_dead = false
	_death_step = -1
	_act = &""


## The plates of these sides glow, all others are dull.
func crack_sides(sides: Array[int]) -> void:
	_open_plates.clear()
	for side in sides:
		for plate: String in SIDE_PLATES[side]:
			_open_plates.append(plate)


## The plates of one side fly off for good.
func shed_side(side: int) -> void:
	var lost: Array[MeshInstance3D] = []
	for plate in _plates:
		var mesh := plate as MeshInstance3D
		if mesh != null and mesh.visible and SIDE_PLATES[side].has(String(plate.name)):
			lost.append(mesh)
			_lost_plates.append(String(plate.name))
	_throw_off(lost)
	for mesh in lost:
		mesh.hide()
	jolt(1.2)


## Thrown back by a blow it took, in degrees a second.
func jolt(strength: float) -> void:
	_pace["Body"] = _pace.get("Body", Vector3.ZERO) + Vector3(-190, 50, 0) * strength
	_pace["Head"] = _pace.get("Head", Vector3.ZERO) + Vector3(-160, 0, 60) * strength
	_pace["ArmL"] = _pace.get("ArmL", Vector3.ZERO) + Vector3(-200, 0, 180) * strength
	_pace["ArmR"] = _pace.get("ArmR", Vector3.ZERO) + Vector3(-160, 0, -160) * strength
	_root_pace += Vector3(0.0, 0.0, -4.0) * strength


func _turned(part: String, wanted: Vector3, delta: float) -> Vector3:
	if not LordPoses.SPRINGS.has(part):
		return super(part, wanted, delta)
	if _bites():
		return _turn[part]
	var spring: Vector2 = LordPoses.DYING_SPRING if _death_step >= 0 else LordPoses.SPRINGS[part][_stage_of_motion()]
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


## Steps into its blows, sinks as its knees bend, leans. It all happens round its hips.
func _carry_body(delta: float) -> void:
	var stage := _stage_of_motion()
	var step := Vector3.ZERO
	var lean := Vector3.ZERO
	var pose := _pose_now()
	if _death_step >= 0:
		step = LordPoses.DEATH_STEPS[_act][0]
		lean = LordPoses.DEATH_STEPS[_act][1]
	elif stage == 0 and _act == &"" and LordPoses.STEPS.has(pose):
		var wind := _coiled(_wind_now())
		step = LordPoses.STEPS[pose][0] * wind
		lean = LordPoses.STEPS[pose][2] * wind
	elif stage != 0 and LordPoses.STEPS.has(_thrown):
		var left := _aftermath() if stage == 2 else 1.0
		step = LordPoses.STEPS[_thrown][1] * left
		lean = LordPoses.STEPS[_thrown][3] * left
	# It leans into what speeds it up and into its turns, and goes on for a moment as it stops.
	lean += Vector3(clampf(_going.z * 1.6, -5.0, 7.0) + clampf(_gaining.z * lean_gain, -9.0, 9.0), 0.0,
			-clampf(_gaining.x * lean_gain, -7.0, 7.0) - clampf(_turning * bank_gain, -6.0, 6.0)) * _on_feet
	if not _bites():
		var spring := LordPoses.DYING_ROOT if _death_step >= 0 else LordPoses.ROOT_SPRING[stage]
		var moved := _sprung(_root, _root_pace, step, spring, delta)
		_root = moved[0]
		_root_pace = moved[1]
		moved = _sprung(_lean, _lean_pace, lean, spring, delta)
		_lean = moved[0]
		_lean_pace = moved[1]
	var yaw := _behind + _whirled()
	rotation = Vector3(deg_to_rad(_lean.x), yaw, deg_to_rad(_lean.z))
	var hips := Vector3.UP * HIPS
	var down := lerpf(_sunk(), _walk_sunk(), smoothstep(0.0, 1.0, _on_feet))
	position = Vector3(0.0, position.y - down, 0.0) + hips - Basis.from_euler(rotation) * hips \
			+ (_root + _walk_shift() * _on_feet).rotated(Vector3.UP, yaw)


## Metres its hips come down so that the leg it stands on, or its knee, is on the ground, for legs that take a pose.
func _sunk() -> float:
	var over := 0.0
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var thigh: Vector3 = _turn.get("Leg" + SIDES[i], Vector3.ZERO)
		var shin: Vector3 = _turn.get("Shin" + SIDES[i], Vector3.ZERO)
		var foot := clampf(-(thigh.x + shin.x + _lean.x), -ANKLE_MOST, ANKLE_MOST)
		var sole := LordGait.ankle_over(maxf(thigh.x + shin.x + foot + _lean.x, 0.0)).x
		over = maxf(over, maxf(-LordGait.ankle_of(thigh, shin, side).y + sole, -LordGait.knee_of(thigh, side).y + 0.24))
	return maxf(HIPS - over, 0.0) * _on_ground()


## Metres a second it goes over the ground, in its own space, and what changes about that. It leads all that hangs on it.
func _feel_way(delta: float) -> void:
	var body := _walker()
	if body == null or delta <= 0.0:
		return
	var big := global_basis.get_scale().y
	var place := body.global_position
	var facing := body.global_rotation.y
	var moved := (place - _went_from) * Vector3(1.0, 0.0, 1.0) / delta if _went_from.is_finite() else Vector3.ZERO
	var turned := angle_difference(_went_facing, facing) / delta
	_went_from = place
	_went_facing = facing
	_behind *= exp(-MAKE_UP * delta)
	if absf(turned) * delta > SNAP:
		_behind = wrapf(_behind - turned * delta, -PI, PI)
		turned = 0.0
	if moved.length() > JUMP_SPEED:
		return
	var going := moved.rotated(Vector3.UP, -facing) / maxf(big, 0.01)
	var was := _going
	_going = _going.lerp(going, minf(1.0, delta * 9.0))
	_gaining = _gaining.lerp(((_going - was) / delta).limit_length(9.0), minf(1.0, delta * 7.0))
	_turning = lerpf(_turning, clampf(turned, -4.0, 4.0), minf(1.0, delta * 7.0))
#endregion


#region Walk
func _of_stage(by_stage: Vector3) -> float:
	return by_stage[clampi(_shown_stage, 1, 3) - 1]


## Its hips are lowest just after a foot has landed and highest as the other passes, and go over the foot that carries it.
func _walk_shift() -> Vector3:
	var round_at := TAU * _gait.phase
	var walk := _gait.walking
	var rest := sin(_clock * 0.55) * 0.07 * (1.0 - walk)
	return Vector3(sin(round_at) * _of_stage(walk_sway) * walk + rest, -cos(2.0 * (round_at - 0.55)) * _of_stage(walk_bob) * walk,
			sin(2.0 * round_at - 0.6) * 0.05 * walk)


func _walk_sunk() -> float:
	return lerpf(_stance_sunk(), _of_stage(walk_crouch), _gait.walking)


func _stance_sunk() -> float:
	var stance: Dictionary = LordPoses.STANCES[clampi(_shown_stage, 1, 3) - 1]
	var over := 0.0
	for i in 2:
		over = maxf(over, LordGait.ANKLE_HEIGHT - LordGait.ankle_of(stance["Leg" + SIDES[i]], stance["Shin" + SIDES[i]], 1.0 if i == 0 else -1.0).y)
	return maxf(HIPS - over, 0.0)


## Where its feet belong under it, on the ground, in the world. A walk draws them under its hips.
func _homes(ground: Node3D) -> Array[Vector3]:
	var stance: Dictionary = LordPoses.STANCES[clampi(_shown_stage, 1, 3) - 1]
	var homes: Array[Vector3] = []
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var ankle := LordGait.ankle_of(stance["Leg" + SIDES[i]], stance["Shin" + SIDES[i]], side)
		var hip := _rest["Leg" + SIDES[i]].origin
		var at := Vector3(hip.x + ankle.x, 0.0, hip.z + ankle.z)
		at = at.lerp(Vector3(at.x * 0.82, 0.0, -0.12), _gait.walking)
		homes.append(ground.to_global(at.rotated(Vector3.UP, _behind)))
	return homes


## Walks its feet, and lays its hips and legs: on their own feet, or as a pose has them.
func _stand_on_feet(delta: float) -> void:
	var ground := get_parent() as Node3D
	var free := _stage_of_motion() == 2 and _death_step < 0 and _act == &"" and ground != null
	_on_feet = move_toward(_on_feet, 1.0, delta / FEET_TIME) if free and _on_ground() > 0.9 else 0.0
	_turn_hips(delta)
	var yaw := ground.global_rotation.y + _behind if ground != null else 0.0
	if _on_feet <= 0.0 or ground == null:
		_take_pose_with_legs(ground, yaw)
		return
	_gait.tick(delta, _homes(ground), yaw, _going.rotated(Vector3.UP, yaw - _behind) * global_basis.get_scale().y, global_basis.get_scale().y)
	for i in 2:
		_reach_foot(i, ground, yaw)


## The hips go a part of the way with the trunk, and against it in a walk.
func _turn_hips(delta: float) -> void:
	if _hips == null:
		return
	var round_at := TAU * _gait.phase
	var body: Vector3 = _turn.get("Body", Vector3.ZERO)
	var wanted := body * (HIPS_FOLLOW if _act != &"fallen" else Vector3(0.62, 0.4, 0.3))
	_hips_turn = _hips_turn.lerp(wanted, minf(1.0, delta * 16.0))
	var walk := _gait.walking * _on_feet * _of_stage(walk_roll)
	var turn := _hips_turn + Vector3(0.0, -9.0 * cos(round_at), 5.0 * sin(round_at)) * walk
	_hips.transform.basis = Basis.from_euler(turn * (PI / 180.0))
	_hips.position = _rest["Body"].origin + _hips.transform.basis * WAIST


## Where a hip joint is as the hips are turned now.
func _socket(i: int) -> Vector3:
	var middle := _rest["Body"].origin
	var rest := _rest["Leg" + SIDES[i]].origin
	return middle + _hips.transform.basis * (rest - middle) if _hips != null else rest


## A pose has its legs: the soles lie flat where the ground lets them. Its feet are noted, to be stood on after it.
func _take_pose_with_legs(ground: Node3D, yaw: float) -> void:
	var ankles: Array[Vector3] = []
	for i in 2:
		var side := SIDES[i]
		var thigh: Vector3 = _turn.get("Leg" + side, Vector3.ZERO)
		var shin: Vector3 = _turn.get("Shin" + side, Vector3.ZERO)
		var level := clampf(-(thigh.x + shin.x + _lean.x), -ANKLE_MOST, ANKLE_MOST)
		_set_leg(i, thigh, shin, lerpf(TOES_HANG, level, _on_ground()), 0.0)
		ankles.append(to_global(_socket(i) + LordGait.ankle_of(thigh, shin, 1.0 if i == 0 else -1.0)))
	if ground != null:
		var floor_at := Vector3(1.0, 0.0, 1.0)
		var height := Vector3.UP * ground.global_position.y
		_gait.adopt(ankles[0] * floor_at + height, ankles[1] * floor_at + height, yaw)


func _reach_foot(i: int, ground: Node3D, yaw: float) -> void:
	var side := SIDES[i]
	var big := global_basis.get_scale().y
	var pitch := _gait.pitches[i]
	var off_yaw := clampf(angle_difference(yaw, _gait.yaws[i]), -0.8, 0.8)
	var over := LordGait.ankle_over(pitch) * big
	var ahead := Vector3.BACK.rotated(Vector3.UP, _gait.yaws[i])
	var ankle := _gait.spots[i] + Vector3.UP * (over.x + _gait.heights[i]) + ahead * over.y
	ankle.y += ground.global_position.y - _gait.spots[i].y
	var found := LordGait.reach(to_local(ankle) - _socket(i), 1.0 if i == 0 else -1.0)
	var thigh := found[0]
	var shin := found[1]
	# Out of a pose its legs come to their feet, and the next pose takes them from there.
	var share := smoothstep(0.0, 1.0, _on_feet)
	thigh = (_turn.get("Leg" + side, thigh) as Vector3).lerp(thigh, share)
	shin = (_turn.get("Shin" + side, shin) as Vector3).lerp(shin, share)
	if _on_feet >= 1.0:
		_turn["Leg" + side] = thigh
		_turn["Shin" + side] = shin
		_pace["Leg" + side] = Vector3.ZERO
		_pace["Shin" + side] = Vector3.ZERO
	_set_leg(i, thigh, shin, clampf(pitch - (thigh.x + shin.x + _lean.x), -ANKLE_MOST, ANKLE_MOST + 20.0), rad_to_deg(off_yaw))


func _set_leg(i: int, thigh: Vector3, shin: Vector3, foot_pitch: float, foot_yaw: float) -> void:
	var side := SIDES[i]
	var leg: Node3D = _parts.get("Leg" + side)
	var low: Node3D = _parts.get("Shin" + side)
	if leg == null or low == null:
		return
	leg.transform = Transform3D(_rest["Leg" + side].basis * Basis.from_euler(thigh * (PI / 180.0)), _socket(i))
	low.basis = _rest["Shin" + side].basis * Basis.from_euler(shin * (PI / 180.0))
	var foot := low.get_node_or_null("Foot" + side) as Node3D
	if foot != null:
		foot.basis = Basis.from_euler(Vector3(foot_pitch, foot_yaw, -thigh.z) * (PI / 180.0))


## The walk of its trunk and its arms, each a little after what carries it, and what their weight does as it starts, stops
## and turns. Laid over the springs, which would blur it.
func _lay_over() -> void:
	var walk := _gait.walking * _on_feet
	var much := walk * _of_stage(walk_roll)
	var c := TAU * _gait.phase
	var held := _on_feet
	_over.clear()
	_over["Body"] = Vector3(2.4 * cos(2.0 * (c - 0.75)), 10.0 * cos(c - 0.4), -3.6 * sin(c - 0.3)) * much
	_over["Head"] = Vector3(-2.6 * cos(2.0 * (c - 1.05)), -8.0 * cos(c - 0.55), 2.6 * sin(c - 0.6)) * much
	# In the rite its left hand is held up before it and does not swing.
	var swings := 0.2 if _shown_stage == 2 else 1.0
	_over["ArmL"] = Vector3(21.0 * cos(c - 0.5), 0.0, 3.5 * sin(2.0 * c - 1.2)) * much * swings
	_over["ForeL"] = Vector3(-9.0 + 11.0 * cos(c - 1.15), 0.0, 0.0) * much * swings
	_over["ArmR"] = Vector3(-11.0 * cos(c - 0.6), 0.0, -3.0 * sin(2.0 * c - 1.2)) * much
	_over["ForeR"] = Vector3(-4.0 - 6.0 * cos(c - 1.25), 0.0, 0.0) * much
	_over["Weapon"] = Vector3(4.5 * cos(2.0 * (c - 1.3)) - 4.0 * cos(c - 1.5), 5.0 * sin(c - 1.4), 0.0) * much
	for side: String in SIDES:
		var way := 1.0 if side == "L" else -1.0
		_over["Wing" + side] = Vector3(0.0, 3.0 * cos(2.0 * (c - 1.2)) * way, 5.0 * cos(2.0 * (c - 1.0)) * way + 3.0 * sin(c - 1.0)) * much
	# Its head looks where it turns before the rest of it is there, and its arms and its sword are left behind.
	var gains := _gaining.limit_length(6.0)
	_over["Head"] += Vector3(-gains.z * 0.9, clampf(_turning * 11.0, -24.0, 24.0), 0.0) * held
	_over["Body"] += Vector3(0.0, clampf(_turning * 5.0, -11.0, 11.0), 0.0) * held
	for part: String in ["ArmL", "ArmR"]:
		_over[part] += Vector3(gains.z * 2.6, 0.0, gains.x * 2.0 - _turning * 3.0) * held
	_over["Weapon"] += Vector3(gains.z * 2.2, -_turning * 7.0, 0.0) * held
	for part in _over:
		if _parts.has(part) and _over[part] != Vector3.ZERO:
			_parts[part].basis = _rest[part].basis * Basis.from_euler((_turn[part] + _over[part]) * (PI / 180.0))


## The cape and the skin of the wings trail behind what they hang on: two weights on a line, the lower one later.
func _hang_cloth(delta: float) -> void:
	for piece: Array in [["PlateCape", 1.0], ["WingL", 0.45], ["WingR", 0.45]]:
		var part := find_child(piece[0]) as MeshInstance3D
		if part == null or not part.visible:
			continue
		var facts: Array = _cloth.get_or_add(piece[0], [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, part.global_position])
		var big := maxf(global_basis.get_scale().y, 0.01)
		var root := part.global_position
		var moved := (root - (facts[4] as Vector3)) / maxf(delta, 0.001)
		facts[4] = root
		if moved.length() > JUMP_SPEED:
			moved = Vector3.ZERO
		var wind := part.global_basis.orthonormalized().inverse() * moved / big
		var swept: Vector3 = _pace.get(piece[0], Vector3.ZERO) if piece[0] != "PlateCape" else _pace.get("Body", Vector3.ZERO)
		wind += Vector3(0.0, 0.0, -swept.x * 0.012) if piece[0] == "PlateCape" else Vector3(0.0, swept.z * 0.022, -swept.y * 0.022)
		var blown := (wind * -0.2 * (piece[1] as float)).limit_length(1.5)
		if piece[0] == "PlateCape":
			# It is stopped by its own back.
			blown.z = minf(blown.z, 0.12)
			blown.y = 0.0
		var middle := _sprung(facts[0], facts[1], blown * 0.55, Vector2(46.0, 6.4), delta)
		var low := _sprung(facts[2], facts[3], blown * 1.25 + (middle[0] as Vector3) * 0.5, Vector2(24.0, 4.2), delta)
		facts[0] = middle[0]
		facts[1] = middle[1]
		facts[2] = low[0]
		facts[3] = low[1]
		ShaderParams.set_param(part, &"sway_middle", facts[0])
		ShaderParams.set_param(part, &"sway_end", facts[2])
		ShaderParams.set_param(part, &"clock", _clock)
		ShaderParams.set_param(part, &"gust", clampf(0.35 + blown.length() * 0.9, 0.0, 1.6))


## Its stance between two moves, breathing, never quite still.
func _at_ease() -> Dictionary:
	var stage := clampi(_shown_stage, 1, 3)
	var turns: Dictionary = LordPoses.STANCES[stage - 1].duplicate()
	var breath := sin(_clock * breath_speed * (1.0 + 0.25 * (stage - 1)))
	var deep := breath_deg * (1.0 + 0.45 * (stage - 1))
	turns["Body"] += Vector3(breath * deep, 0.0, 0.0)
	turns["Head"] += Vector3(-breath * deep * 0.6, sin(_clock * 0.5) * 6.0, 0.0)
	# The shoulders rise with it, one a little after the other.
	turns["ArmL"] += Vector3(-breath * deep * 0.8, 0.0, sin(_clock * breath_speed - 0.4) * deep)
	turns["ArmR"] += Vector3(-breath * deep * 0.8, 0.0, -sin(_clock * breath_speed - 0.7) * deep)
	# The sword is heavy: it follows late.
	turns["Weapon"] += Vector3(sin(_clock * breath_speed - 1.3) * 3.5, 0.0, 0.0)
	match stage:
		2:
			# The hands never rest from the rite.
			turns["ForeL"] += Vector3(sin(_clock * 2.1) * 9.0, sin(_clock * 1.3) * 8.0, 0.0)
			turns["ArmL"] += Vector3(sin(_clock * 1.1) * 6.0, 0.0, cos(_clock * 1.4) * 5.0)
			# His sword is never quite at rest either: it is drawn up behind him and let down again.
			turns["Weapon"] += Vector3(16.0 + 16.0 * sin(_clock * 0.8), 12.0 * sin(_clock * 0.53), 0.0)
			turns["HandL"] += Vector3(sin(_clock * 1.6 + 0.7) * 10.0, cos(_clock * 1.2) * 14.0, 0.0)
		3:
			var beat := sin(_clock * 2.0) * 5.0
			turns["WingL"] += Vector3(0.0, beat * 0.8, beat)
			turns["WingR"] += Vector3(0.0, -beat * 0.8, -beat)
	turns["PlateCape"] = Vector3(clampf(_going.z * 2.4, 0.0, 14.0) + sin(_clock * 1.4) * 2.0, sin(_clock * 0.9) * 2.0, 0.0)
	return turns


func _wanted_turns() -> Dictionary:
	var turns := _at_ease()
	if _act != &"":
		turns.merge(LordPoses.ACTS[_act], true)
		turns["Body"] += Vector3(sin(_clock * 23.0), 0.0, cos(_clock * 19.0)) * (LordPoses.SHAKES.get(_act, 1.2) as float)
	else:
		_blend_pose(turns)
	_fold_wings(turns)
	# The cape hangs down whichever way its back leans.
	turns["PlateCape"] = (turns.get("PlateCape", Vector3.ZERO) as Vector3) - Vector3((_turn.get("Body", Vector3.ZERO) as Vector3).x + _lean.x, 0.0, 0.0) * 0.8
	return turns


## The pose of its move over its stance.
func _blend_pose(turns: Dictionary) -> void:
	var stage := _stage_of_motion()
	var pose := _pose_now() if stage == 0 else _thrown
	var shape: Dictionary = LordPoses.POSES.get(pose, {})
	if shape.is_empty():
		return
	if has_hammer() and LordPoses.WITH_HAMMER.has(pose):
		shape = shape.merged(LordPoses.WITH_HAMMER[pose], true)
	var share := 1.0
	if stage == 0:
		share = _coiled(_wind_now())
	elif stage == 2:
		share = _aftermath()
	var first: Dictionary = LordPoses.FIRST.get(_pose_now(), {}) if stage == 0 else {}
	if not first.is_empty():
		_go_through(turns, first, shape)
	else:
		for part: String in shape:
			var goal: Vector3 = shape[part][0 if stage == 0 else 1]
			turns[part] = (turns.get(part, Vector3.ZERO) as Vector3).lerp(goal, share)
	if stage == 0:
		_work(turns)
		_strain(turns)


## A long wind-up in two parts: into one pose, and out of that into the one the blow is thrown from.
func _go_through(turns: Dictionary, first: Dictionary, shape: Dictionary) -> void:
	var wind := _wind_now()
	var into := _coiled(wind / LordPoses.FIRST_TILL)
	var out := smoothstep(LordPoses.FIRST_TILL, 0.92, wind)
	for part: String in shape:
		var rest: Vector3 = turns.get(part, Vector3.ZERO)
		turns[part] = rest.lerp(first.get(part, rest) as Vector3, into).lerp(shape[part][0], out)


## What it does over and over as it winds up, faster and faster: it hauls, it tears.
func _work(turns: Dictionary) -> void:
	var facts: Array = LordPoses.WORKS.get(_pose_now(), [])
	if facts.is_empty():
		return
	var wind := _wind_now()
	var round_at := TAU * (facts[0] as float) * wind * (0.6 + 0.4 * wind)
	var much := smoothstep(0.0, 0.25, wind)
	for part: String in facts[1]:
		turns[part] = (turns.get(part, Vector3.ZERO) as Vector3) + (facts[1][part] as Vector3) * sin(round_at) * much
	if facts.size() > 2:
		for part: String in facts[2]:
			turns[part] = (turns.get(part, Vector3.ZERO) as Vector3) + (facts[2][part] as Vector3) * cos(round_at) * much


## Radians it has still to go of the turn all the way round that a sweep takes it through.
func _whirled() -> float:
	if _stage_of_motion() == 0 or not LordPoses.WHIRLS.has(_thrown):
		return 0.0
	var share := clampf(_since_blow / LordPoses.WHIRL_TIME, 0.0, 1.0)
	return TAU * (1.0 - pow(1.0 - share, 2.0)) - TAU


## Its arms shake as the power is pressed into them.
func _strain(turns: Dictionary) -> void:
	var much := smoothstep(0.55, 1.0, _wind_now()) * 1.7
	for part: String in ["ArmR", "ArmL", "ForeL", "ForeR"]:
		turns[part] = (turns.get(part, Vector3.ZERO) as Vector3) + Vector3(sin(_clock * 57.0), sin(_clock * 43.0 + 2.0), 0.0) * much


## A wind-up goes back fast and then hangs there: the stance is read before the blow, not on its way to it.
static func _coiled(wind: float) -> float:
	var left := 1.0 - clampf(wind, 0.0, 1.0)
	return 1.0 - left * left * left
#endregion


#region Stages
## The plates this stage takes off burst away; none as it is dressed for the first time.
func _shed(stage: int) -> void:
	if _boss == null or _shown_stage == 0 or stage <= _shown_stage:
		return
	var lost: Array[MeshInstance3D] = []
	for plate in _plates:
		var mesh := plate as MeshInstance3D
		if mesh != null and mesh.visible and not _wears(plate, stage):
			lost.append(mesh)
	_throw_off(lost)


func _throw_off(lost: Array[MeshInstance3D]) -> void:
	if lost.is_empty():
		return
	var shed := LordShed.new()
	_boss.get_parent().add_child(shed)
	shed.clanked.connect(plate_fell.emit)
	shed.throw_off(lost, _boss, _boss.look_of_fx())


func _wears(plate: Node, stage: int) -> bool:
	if _lost_plates.has(String(plate.name)):
		return false
	return stage < 2 or (stage < 3 and CLOTHES.has(String(plate.name)))


func _dress(stage: int) -> void:
	_shed(stage)
	var grows := _shown_stage > 0 and stage >= 3 and _shown_stage < 3
	if stage > _shown_stage and _shown_stage > 0:
		throw_open()
	if _fist != null:
		if stage == 2 and _shown_stage == 1:
			_claw_out = 0.0
		_fist.visible = stage != 2
		_parts[HAND].visible = stage == 2
	_shown_stage = stage
	if _core != null:
		_core.visible = stage >= 3
	for plate: Node3D in _plates:
		plate.visible = _wears(plate, stage)
	for crack: Node3D in find_children("Crack*", "Node3D", true, false):
		crack.visible = stage == 2
	for growth: Node3D in find_children("Growth*", "Node3D", true, false):
		growth.visible = stage >= 3
	for wing: Node3D in _wings:
		wing.visible = stage >= 3
	_wing_out = 0.0 if grows else 1.0
	if stage < 3:
		for maw in _maws:
			maw.rotation.y = 0.0


## The wings come out of its back small and shut, then joint by joint to their full span; the arm swells with them.
func _unfold(delta: float) -> void:
	if _wing_out >= 1.0:
		return
	_wing_out = minf(_wing_out + delta / WING_TIME, 1.0)
	if _wing_out >= 1.0:
		wings_out.emit()
	var out := smoothstep(0.0, 0.7, _wing_out)
	for wing: Node3D in _wings:
		wing.scale = Vector3(lerpf(0.12, 1.0, out), lerpf(0.3, 1.0, smoothstep(0.1, 0.8, _wing_out)), lerpf(0.3, 1.0, smoothstep(0.3, 1.0, _wing_out)))
	var swollen := Vector3.ONE * lerpf(0.45, 1.0, smoothstep(0.15, 0.75, _wing_out))
	for part_name: String in ["GrowthArmL", "GrowthArmL" + LimbJoint.LOW, "GrowthBack", "GrowthTongue"]:
		var part := find_child(part_name) as Node3D
		if part != null:
			part.scale = swollen


## Shut along its back until they are out.
func _fold_wings(turns: Dictionary) -> void:
	if _wing_out >= 1.0:
		return
	var shut := 1.0 - smoothstep(0.35, 1.0, _wing_out)
	turns["WingL"] = (turns.get("WingL", Vector3.ZERO) as Vector3) + Vector3(0.0, 48.0, 34.0) * shut
	turns["WingR"] = (turns.get("WingR", Vector3.ZERO) as Vector3) + Vector3(0.0, -48.0, -34.0) * shut


## Light crawls over the plates in cracks while the armour gives way, brighter and brighter.
func _show_cracks(delta: float) -> void:
	var strains := _act == &"strain"
	if _cracks.is_empty():
		if not strains and _open_plates.is_empty():
			return
		_build_cracks()
	for i in _cracks.size():
		var shell := _cracks[i]
		var is_open := _open_plates.has(String(shell.get_parent().name))
		var wanted := 1.0 if strains else (OPEN_GLOW if is_open else 0.0)
		if wanted <= 0.0 and _crack_powers[i] <= 0.0:
			continue
		# A side that opens is seen at once, the whole armour gives way little by little.
		var pace := 4.0 if is_open or wanted <= 0.0 else 0.5
		_crack_powers[i] = move_toward(_crack_powers[i], wanted, delta * pace)
		shell.visible = _crack_powers[i] > 0.0
		ShaderParams.set_param(shell, &"power", _crack_powers[i] * (1.0 + 0.35 * sin(_clock * 9.0)))
		ShaderParams.set_param(shell, &"clock", _clock)


func _build_cracks() -> void:
	for plate in _plates:
		var mesh := plate as MeshInstance3D
		if mesh == null or mesh.name == &"PlateCape":
			continue
		var shell := MeshInstance3D.new()
		shell.name = "Rim"
		shell.mesh = mesh.mesh
		shell.material_override = AURA
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.add_to_group(DarkVeil.SHOWN_GROUP)
		shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		shell.hide()
		mesh.add_child(shell)
		_boss.look_of_fx().paint(shell)
		_cracks.append(shell)
		_crack_powers.append(0.0)
#endregion
