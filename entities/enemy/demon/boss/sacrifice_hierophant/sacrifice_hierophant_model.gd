class_name SacrificeHierophantModel
extends DemonBossModel
## The Sacrifice Hierophant, an altar that lives. It glides on the heap it grew from. Its arms are told where their hands
## go (HierophantPoses) and bend at the elbow by themselves; every part moves on a spring, so the breast starts a move, the
## arms go after it and the heap is dragged last. What hangs on it has weight (SoftBody): the heap bends and trails, the hands
## come late, the hides stream. It moves on in pulls, as if it hauled itself along. On top of that it is never still: the blood in its breast beats, the
## dead under it twitch, the eyes on its hands shut and look about. The later the stage, the more of it wakes.

const LOOK := preload("res://art/vfx/demon/looks/blood.tres")
const LIQUID := preload("res://art/materials/hierophant_drop.tres")
const BASIN := preload("res://art/materials/hierophant_basin.tres")
const SPILL := preload("res://art/materials/hierophant_spill.tres")
const HIDE := preload("res://art/materials/hierophant_hide.tres")
const FLESH := preload("res://art/materials/hierophant_flesh.tres")
const EDGE := preload("res://art/materials/hierophant_scythe_veins.tres")
const THREAD := preload("res://art/materials/blood_thread.tres")
const CHANNELS: Array[String] = ["Body", "Head", "Heap", "Root", "Lean", "ArmL", "PalmL", "WristL", "FingersL", "ArmR", "Scythe",
		"Pray", "Ribs", "Basin"]
## Stiffness and drag of a channel as it winds up, as the blow falls, and between moves.
const SPRINGS: Dictionary[String, Array] = {
	"Body": [Vector2(90, 17), Vector2(620, 38), Vector2(46, 11)],
	"Head": [Vector2(80, 14), Vector2(420, 30), Vector2(44, 10)],
	"Heap": [Vector2(38, 7), Vector2(110, 13), Vector2(26, 6)],
	"Root": [Vector2(70, 15), Vector2(380, 32), Vector2(30, 9)],
	"Lean": [Vector2(70, 15), Vector2(380, 32), Vector2(30, 9)],
	"ArmL": [Vector2(95, 16), Vector2(520, 33), Vector2(42, 10)],
	"ArmR": [Vector2(90, 16), Vector2(560, 32), Vector2(42, 10)],
	"PalmL": [Vector2(110, 17), Vector2(420, 28), Vector2(44, 10)],
	"WristL": [Vector2(80, 11), Vector2(330, 19), Vector2(40, 8)],
	"FingersL": [Vector2(75, 10), Vector2(360, 20), Vector2(38, 7)],
	"Scythe": [Vector2(85, 14), Vector2(430, 25), Vector2(42, 9)],
	"Pray": [Vector2(60, 11), Vector2(240, 19), Vector2(30, 8)],
	"Ribs": [Vector2(60, 9), Vector2(300, 17), Vector2(34, 7)],
	"Basin": [Vector2(60, 9), Vector2(260, 12), Vector2(36, 6)],
}
## How it moves as it dies: loose, and down with a jerk.
const DEATH_SPRING := Vector2(85, 11)
const DEATH_ROOT_SPRING := Vector2(70, 13)
## The longest step a spring is reckoned in, in seconds.
const SPRING_STEP := 0.008
## The share of a wind-up it draws back for, before it goes to the end of it.
const DRAWN_BACK := 0.32
## Seconds a channel comes later than the breast, so that no two parts set out at once. In a blow it is a third of that.
const LATE: Dictionary[String, float] = {
	"Head": 0.05, "Heap": 0.09, "ArmL": 0.06, "PalmL": 0.1, "WristL": 0.12, "FingersL": 0.15, "ArmR": 0.04, "Scythe": 0.09, "Pray": 0.1, "Ribs": 0.05,
	"Basin": 0.03,
}
## How far a channel wanders while it is held, so that no pose is a statue.
const WANDER: Dictionary[String, Vector3] = {
	"Body": Vector3(1.6, 2.4, 1.6), "Head": Vector3(2.6, 3.6, 2.2), "ArmL": Vector3(5.0, 4.5, 0.03), "PalmL": Vector3(0.12, 0.1, 0.12),
	"WristL": Vector3(7.0, 0, 0), "FingersL": Vector3(9.0, 6.0, 0), "ArmR": Vector3(3.5, 3.5, 0.02), "Scythe": Vector3(3.0, 4.0, 3.0), "Pray": Vector3(1.5, 2.5, 2.5),
	"Ribs": Vector3(2.0, 0, 0),
}
## Metres from where the heap hangs to its lower end, and from a hide's to its hem.
const HEAP_LENGTH := 2.3
const HIDE_LENGTH := 2.2
## Where the things that have weight are on the body.
const WEIGHTS: Dictionary[String, Vector3] = {
	"mid": Vector3(0, 1.3, 0), "low": Vector3(0, 0.1, 0), "hand_l": Vector3(-1.4, 2.4, 1.0), "hand_r": Vector3(1.5, 2.4, 1.0), "blade": Vector3(1.7, 5.4, 0.8),
	"head": Vector3(0, 4.4, 0.4), "pray": Vector3(0, 6.3, 0), "hem": Vector3(0, 0.5, -1.2),
}
## Which way the edge of the scythe looks as it stands upright: degrees from straight ahead to its right.
const EDGE_REST := 38.5
const REACHES := 8
const FACES := 5
const HIDES := 5
## The parts whose veins show, and those that come last as it takes shape again out of a cloud.
const VEINED: Array[String] = ["Body", "Head", "Heap", "ArmL", "ArmR", "ForeL", "ForeR", "HandL", "HandR", "PrayL", "PrayR", "PrayForeL",
		"PrayForeR", "PrayHandL", "PrayHandR"]
const LIMBS: Array[String] = ["ArmL", "ArmR", "PrayL", "PrayR", "Head"]
## The part of its shape it takes back before its limbs come.
const BREAST_FIRST := 0.45
## Metres off the ground of the middle of its breast.
const HEART := Vector3(0.0, 3.2, 0.7)
## Where the drops go when they are wanted: over the raised hands, one to each orb.
const ORB_ROW := Vector3(1.9, 6.4, 1.6)

@export_group("Glide")
@export var hover: float = 0.14
@export var hover_drift: float = 0.1
## Degrees it leans into its way for each metre a second.
@export var glide_lean: float = 3.8
## Pulls a second it moves on by at its own speed, metres each carries it ahead of itself and lifts it, and degrees it rolls and
## turns from one side to the other with them.
@export var pull_rate: float = 0.95
@export var pull_reach: float = 0.42
@export var pull_lift: float = 0.28
@export var pull_roll: float = 9.0
@export var pull_turn: float = 15.0
## Stiffness and drag its body turns with, on its way and when it strikes. The heap comes after it.
@export var turning := Vector2(30.0, 8.6)
@export var turning_in_move := Vector2(260.0, 30.0)
@export var heap_turning := Vector2(20.0, 5.0)
## How much its flesh crawls by itself.
@export var crawl: float = 0.05
@export_group("Between moves")
## Game seconds from one beat of its heart to the next, in each stage, and at the end of a wind-up.
@export var heartbeat: Array[float] = [1.25, 0.9, 0.66]
@export var heartbeat_cast: float = 0.42
## Game seconds between two twitches of the dead, in each stage.
@export var twitch_every: Array[float] = [1.1, 0.55, 0.3]
@export var blink_every := Vector2(2.2, 5.5)
@export_group("Moves")
## Game seconds it stays in a blow, and the most it trembles by at the end of a wind-up, in degrees.
@export var hold_after: float = 0.26
@export var tremble_deg: float = 1.1
@export var hand_size: float = 1.3
@export_group("Drops")
## Turns a second of the drops round it, at rest and at the end of a wind-up, and how fast that changes.
@export var halo_speed: float = 0.25
@export var halo_cast_speed: float = 1.2
@export var halo_quickening: float = 1.4
@export var halo_radius := Vector2(2.6, 1.95)
## Seconds the ribbon behind a drop lasts, in each stage.
@export var halo_tail: Array[float] = [0.16, 0.26, 0.36]
@export_group("Stages")
## How bright the veins under its skin are in each stage.
@export var stage_veins: Array[float] = [0.0, 0.5, 0.85]

var _value: Dictionary[String, Vector3] = {}
var _pace: Dictionary[String, Vector3] = {}
var _joints: Dictionary[String, Node3D] = {}
var _places: Dictionary[String, Transform3D] = {}
var _since_blow := 100.0
var _last_blow := 0.0
var _beat := 0.0
var _drift := Vector3.ZERO
var _was_at := Vector3.INF
## For each of the dead's arms: [seconds until it moves, seconds into the move, how far it goes].
var _reach_out: Array[Vector3] = []
## name -> how far what hangs there is off its place, in the space of the body.
var _off: Dictionary[String, Vector3] = {}
var _soft: Dictionary[String, SoftBody] = {
	"mid": SoftBody.new(95.0, 12.0), "low": SoftBody.new(30.0, 6.2, 0.0, 1.5), "hand_l": SoftBody.new(70.0, 9.0, 0.35, 0.8), "hand_r": SoftBody.new(80.0, 11.0, 0.45, 0.6),
	"blade": SoftBody.new(60.0, 7.5, 0.55, 1.2), "head": SoftBody.new(95.0, 11.0, 0.4, 0.5), "pray": SoftBody.new(62.0, 7.5, 0.45, 0.9), "hem": SoftBody.new(26.0, 5.2, 0.0, 1.8),
}
## Radians its breast looks past where the boss looks, and its heap past its breast, each with its pace.
var _yaw := 0.0
var _yaw_pace := 0.0
var _heap_yaw := 0.0
var _heap_yaw_pace := 0.0
var _boss_yaw := INF
## How far it is in its pulls, and 1 while it is on its way.
var _pull := 0.0
var _gliding := 0.0
var _speed_now := 0.0
## [pose, key] now and before, and the seconds since it changed.
var _keyed: Array = [&"", -1]
var _keyed_before: Array = [&"", -1]
var _since_key := 10.0
## Seconds since it died, below 0 while it lives.
var _dying := -1.0
var _light: OmniLight3D
var _heap_mid := Vector3.ZERO
var _heap_low := Vector3.ZERO
var _blink_in := 2.0
var _blink := 0.0
var _gaze := Vector2.ZERO
var _looks_at := Vector3.ZERO
var _look_in := 1.0
var _eyes := 1.0
var _drops: Array[MeshInstance3D] = []
var _tails: Array[BloodTail] = []
var _drop_size: Array[float] = [1.0, 1.0, 1.0]
var _drop_at: Array[Vector3] = []
var _spin := 0.25
var _orbit := 0.0
var _veins: BloodVeins
var _edge: BloodVeins
var _veins_now := 0.0
var _edge_now := 0.0
var _net: Array[DemonBeam] = []
var _shroud: BloodSpray
var _drip: BloodSpray
## 1 as it is, 0 melted away; where that is going, and how fast.
var _form := 1.0
var _form_to := 1.0
var _form_rate := 1.0
var _shield := 0.0
var _hit := 0.0
var _act_left := 0.0
var _dice := RandomNumberGenerator.new()

@onready var _shell := %Shell as MeshInstance3D
@onready var _halo := %Halo as Node3D


func _ready() -> void:
	super()
	_dice.randomize()
	for body: Node3D in find_children("*", "MeshInstance3D", true, false):
		_joints[String(body.name)] = body
		_places[String(body.name)] = body.transform
	for channel in CHANNELS:
		_value[channel] = HierophantPoses.STANCE[channel]
		_pace[channel] = Vector3.ZERO
	for i in REACHES:
		_reach_out.append(Vector3(_dice.randf() * 2.0, -1.0, 0.0))
	show_part("Offering", false)
	# From far above the hand that points and grasps has to be read before the arm is.
	_places["HandL"].basis = _places["HandL"].basis.scaled(Vector3.ONE * hand_size)
	for i in HIDES:
		_soften(_joints["Hide%d" % (i + 1)] as MeshInstance3D, HIDE, HIDE_LENGTH)
	_soften(_joints["Heap"] as MeshInstance3D, FLESH, HEAP_LENGTH)
	(_joints["Basin"] as MeshInstance3D).material_override = BASIN
	(_joints["Spill"] as MeshInstance3D).material_override = SPILL
	_shell.visible = false
	_shell.add_to_group(DarkVeil.SHOWN_GROUP)
	_shell.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_veins = BloodVeins.new(self, VEINED, LOOK)
	_edge = BloodVeins.new(self, ["Weapon"], LOOK, EDGE)
	for shell in _joints["Heap"].get_children():
		if shell.name == &"Veins":
			ShaderParams.set_param(shell as MeshInstance3D, &"bend_length", HEAP_LENGTH)
	_make_drops()
	# What burns in its breast falls on its own face and hands and on the ground before it.
	_light = OmniLight3D.new()
	_light.name = "HeartLight"
	_light.light_color = LOOK.glow.lerp(LOOK.core, 0.2)
	_light.omni_range = 6.5
	_light.shadow_enabled = false
	_light.position = HEART + Vector3(0.0, 0.3, 1.2)
	add_child(_light)
	_drip = BloodSpray.stream(_joints["Heap"], BloodSpray.Kind.DROP, 5, LOOK, 0.6)
	_drip.position.y = -1.7
	var priest := _boss as SacrificeHierophant
	if priest == null:
		return
	_drip.flow(true)
	priest.shell_struck.connect(_on_shell_struck)
	priest.melting.connect(func(seconds: float) -> void: _shape_to(0.0, seconds))
	priest.forming.connect(_on_forming)
	priest.stage_changed.connect(_on_stage)


func own_poses() -> Dictionary:
	return HierophantPoses.POSES


func _soften(body: MeshInstance3D, material: Material, length: float) -> void:
	body.material_override = material
	ShaderParams.set_param(body, &"bend_length", length)


func _process(delta: float) -> void:
	if _boss != null and ((_boss.is_dead and _dying < 0.0) or _is_held()):
		return
	delta *= TimeManager.arena_scale_for(self)
	_clock += delta
	if _dying >= 0.0:
		_dying += delta
	_watch_blow(delta)
	_move_springs(delta)
	_feel_the_way(delta)
	_place_body(delta)
	_let_hang(delta)
	_place_heap()
	_place_arm("L", _value["ArmL"])
	_place_arm("R", _value["ArmR"])
	_place_praying()
	_beat_heart(delta)
	_stir_the_dead(delta)
	_look_about(delta)
	_move_drops(delta)
	_show_light(delta)
	_show_shell(delta)
	_take_shape(delta)


func stand_here() -> void:
	super()
	_was_at = Vector3.INF
	_boss_yaw = INF
	_yaw = 0.0
	_yaw_pace = 0.0
	_heap_yaw = 0.0
	_heap_yaw_pace = 0.0


#region Poses
func _wind() -> float:
	return _boss.pose_wind if _boss != null else 0.0


func _stage() -> int:
	return clampi(_boss.stage if _boss != null else 1, 1, 3)


func _watch_blow(delta: float) -> void:
	_since_blow += delta
	_act_left = maxf(0.0, _act_left - delta)
	if _boss == null:
		return
	if _boss.pose_blow > _last_blow:
		_since_blow = 0.0
	_last_blow = _boss.pose_blow


## 0 to 3 as in HierophantPoses, -1 between moves.
func _key() -> int:
	if _boss == null or _boss.pose == &"" or not HierophantPoses.POSES.has(_boss.pose):
		return -1
	if _boss.pose_wind > 0.0:
		return 0 if _boss.pose_wind < DRAWN_BACK else 1
	if _since_blow < hold_after:
		return 2
	return 3 if _boss.move != null else -1


func _move_springs(delta: float) -> void:
	if _dying >= 0.0:
		_move_in_death(delta)
		return
	var key := _key()
	var mode := 2 if key < 0 or key == 3 else (1 if key == 2 else 0)
	var pose := _boss.pose if key >= 0 else &""
	if key < 0 and _act_left > 0.0:
		pose = &"wide"
		key = 2
		mode = 0
	_since_key += delta
	if _keyed[0] != pose or _keyed[1] != key:
		_keyed_before = _keyed
		_keyed = [pose, key]
		_since_key = 0.0
	var haste := 0.33 if mode == 1 else 1.0
	for channel in CHANNELS:
		var due: Array = _keyed if _since_key >= LATE.get(channel, 0.0) * haste else _keyed_before
		var wanted := HierophantPoses.key_of(due[0], channel, due[1])
		if mode != 1:
			wanted += _wander(channel)
		_spring(channel, wanted, SPRINGS[channel][mode], delta)


## Slow, and each channel on its own time.
func _wander(channel: String) -> Vector3:
	var far: Vector3 = WANDER.get(channel, Vector3.ZERO)
	var own := CHANNELS.find(channel) * 1.7
	return far * Vector3(sin(_clock * 0.83 + own) * 0.6 + sin(_clock * 1.9 + own * 2.0) * 0.4, sin(_clock * 0.71 + own * 1.3) * 0.6 + sin(_clock * 1.6 + own) * 0.4,
			sin(_clock * 0.9 + own * 0.7))


func _spring(channel: String, wanted: Vector3, spring: Vector2, delta: float) -> void:
	var left := delta
	while left > 0.0:
		var step := minf(left, SPRING_STEP)
		_pace[channel] += ((wanted - _value[channel]) * spring.x - _pace[channel] * spring.y) * step
		_value[channel] += _pace[channel] * step
		left -= step


## How it moves over the ground, in its own space, and how far it is in its pulls.
func _feel_the_way(delta: float) -> void:
	if _boss == null or delta <= 0.0:
		return
	var at := _boss.global_position
	var way := (at - _was_at) / delta if _was_at.is_finite() else Vector3.ZERO
	_was_at = at
	if way.length() > JUMP_SPEED:
		way = Vector3.ZERO
	way *= Vector3(1.0, 0.0, 1.0)
	_drift = _drift.lerp((_boss.global_basis * Basis(Vector3.UP, _yaw)).inverse() * way, minf(1.0, delta * 3.5))
	_speed_now = lerpf(_speed_now, way.length(), minf(1.0, delta * 5.0))
	_gliding = move_toward(_gliding, clampf(_speed_now / 1.6, 0.0, 1.0) if _key() < 0 else 0.0, delta * 2.2)
	# Held back before a pull, quick in it.
	var hurry := 1.0 + 0.55 * sin(_pull)
	_pull = wrapf(_pull + TAU * pull_rate * hurry * delta * clampf(0.35 + _speed_now / 2.6, 0.35, 1.5), 0.0, TAU * 2.0)
	_turn_after(delta)


## The boss may look elsewhere at once; its body comes round, and what it stands on after that.
func _turn_after(delta: float) -> void:
	var yaw := _boss.global_rotation.y
	if _boss_yaw != INF:
		var turned := angle_difference(_boss_yaw, yaw)
		_yaw = wrapf(_yaw - turned, -PI, PI)
	_boss_yaw = yaw
	var spring := turning if _boss.move == null else turning_in_move
	var left := delta
	while left > 0.0:
		var step := minf(left, SPRING_STEP)
		_yaw_pace += (-_yaw * spring.x - _yaw_pace * spring.y) * step
		_yaw += _yaw_pace * step
		_heap_yaw_pace += (-_heap_yaw * heap_turning.x - _heap_yaw_pace * heap_turning.y) * step
		_heap_yaw += (_heap_yaw_pace - _yaw_pace) * step
		left -= step
	_heap_yaw = clampf(_heap_yaw, -1.1, 1.1)


## Which side it hauls itself along on now, -1 to 1: it changes with every pull.
func _side() -> float:
	return sin(_pull * 0.5)


func _place_body(delta: float) -> void:
	var tremble := 0.0
	var wind := _wind()
	if wind > 0.55:
		tremble = tremble_deg * (wind - 0.55) / 0.45
	if _dying >= 0.0:
		tremble = 2.0 * (1.0 - clampf(_dying / 2.6, 0.0, 1.0))
	var shake := Vector3(sin(_clock * 47.0), sin(_clock * 39.0 + 1.0), sin(_clock * 53.0 + 2.0)) * tremble
	var going := _drift.normalized() if _drift.length() > 0.05 else Vector3.BACK
	var hauled := sin(_pull)
	var lean := _value["Lean"] + Vector3(_drift.z, 0.0, -_drift.x) * glide_lean * (1.0 + 0.45 * _gliding * sin(_pull + 1.2))
	lean.z += _side() * pull_roll * _gliding
	# Up and down, never twice the same; on its way it rises into every pull and sinks after it.
	var bobbing := (sin(_clock * 1.7) * 0.6 + sin(_clock * 2.63 + 1.0) * 0.4) * hover_drift * (1.0 - _gliding * 0.6)
	var hang := hover if _dying < 0.0 else hover * maxf(0.0, 1.0 - _dying)
	position = _value["Root"] + Vector3.UP * (hang + bobbing + pull_lift * _gliding * (0.5 + 0.5 * sin(_pull + 0.7)))
	position += Basis(Vector3.UP, _yaw) * going * pull_reach * hauled * _gliding
	basis = Basis(Vector3.UP, _yaw) * _turn_of(lean)
	var breath := sin(_clock * 1.35)
	_set_turn("Body", _value["Body"] + shake + Vector3(breath * 1.8 + _gliding * 5.0 * sin(_pull + 2.0), _side() * pull_turn * _gliding, -_side() * 3.5 * _gliding))
	_joints["Body"].basis = _joints["Body"].basis.scaled_local(Vector3(1.0 + breath * 0.012, 1.0 - breath * 0.008, 1.0 + breath * 0.02))
	_set_turn("Head", _value["Head"] - shake * 1.6 + Vector3(sin(_pull + 0.6) * 5.0 * _gliding, -_side() * pull_turn * 0.8 * _gliding, sin(_clock * 0.9) * 2.0))
	_set_turn("RibsL", Vector3(0.0, -_value["Ribs"].x - breath * 2.0, 0.0))
	_set_turn("RibsR", Vector3(0.0, _value["Ribs"].x + breath * 2.0, 0.0))


## Everything that has weight comes after the body, by as much as the body has just moved.
func _let_hang(delta: float) -> void:
	if not is_inside_tree():
		return
	var inside := global_basis.orthonormalized().inverse()
	for part: String in WEIGHTS:
		_off[part] = inside * (_soft[part] as SoftBody).follow(to_global(WEIGHTS[part]), delta)
	var head := _off["head"]
	_joints["Head"].basis = _tipped(head, 1.3, 0.5) * _joints["Head"].basis


## The turn of something that tall whose far end is off its place.
static func _tipped(off: Vector3, tall: float, most: float) -> Basis:
	var axis := Vector3.UP.cross(off)
	if axis.length_squared() < 0.000001:
		return Basis.IDENTITY
	return Basis(axis.normalized(), clampf((off * Vector3(1.0, 0.0, 1.0)).length() / tall, 0.0, most))


## The heap bends from the waist down, turns after the breast, and all that grows out of it goes with it.
func _place_heap() -> void:
	var body := _value["Body"]
	_set_turn("Heap", _value["Heap"] + body * Vector3(0.3, 0.35, 0.3) + Vector3(sin(_clock * 1.9), 0.0, sin(_clock * 1.45 + 1.0)) * 0.9
			+ Vector3(-4.0 * sin(_pull + 0.4), -_side() * pull_turn * 0.7, _side() * 3.0) * _gliding)
	var heap := _joints["Heap"] as MeshInstance3D
	var inside := heap.basis.inverse()
	_heap_mid = inside * _off["mid"]
	_heap_low = inside * _off["low"]
	for skin: MeshInstance3D in [heap, _joints["Spill"], heap.get_node_or_null(^"Veins")]:
		if skin == null:
			continue
		ShaderParams.set_param(skin, &"bend_mid", _heap_mid)
		ShaderParams.set_param(skin, &"bend_low", _heap_low)
		ShaderParams.set_param(skin, &"bend_twist", -_heap_yaw)
		ShaderParams.set_param(skin, &"crawl", crawl * (1.0 + 0.5 * (_stage() - 1) + _wind()))
		ShaderParams.set_param(skin, &"crawl_clock", _clock)


## Where a thing that is fixed to the heap is now that the heap is bent.
func _on_heap(rest: Vector3) -> Vector3:
	return SoftBody.bent(rest, HEAP_LENGTH, _heap_mid, _heap_low, _heap_yaw)


static func _turn_of(degrees: Vector3) -> Basis:
	return Basis.from_euler(degrees * (PI / 180.0))


func _set_turn(part: String, degrees: Vector3) -> void:
	var rest := _places[part]
	_joints[part].transform = Transform3D(rest.basis * _turn_of(degrees), rest.origin)


## Bends an arm so that its hand comes to a place: out to the side, up, and how far (see HierophantPoses).
func _place_arm(side: String, wanted: Vector3) -> void:
	var outward := -1.0 if side == "L" else 1.0
	# On its way the arms row, one against the other: forward and up, then back along the side.
	var row := _side() * outward
	wanted += Vector3(-row * 46.0, (0.4 - cos(_pull * 0.5) * outward * 0.7 + 0.4 * row) * 34.0, 0.08 * row) * _gliding * (1.0 if side == "L" else 0.6)
	wanted.y = clampf(wanted.y, -78.0, 86.0)
	var arm := _joints["Arm" + side]
	var fore := _joints["Fore" + side]
	var hand := _joints["Hand" + side]
	var upper_rest := _places["Fore" + side].origin
	var fore_rest := _places["Hand" + side].origin
	var a := upper_rest.length()
	var b := fore_rest.length()
	var way := Vector3(sin(deg_to_rad(wanted.x)) * outward * cos(deg_to_rad(wanted.y)), sin(deg_to_rad(wanted.y)),
			cos(deg_to_rad(wanted.x)) * cos(deg_to_rad(wanted.y)))
	var far := clampf(wanted.z, 0.3, 0.995) * (a + b)
	# The hand comes late: it is where it was a moment ago.
	var goal := way * far + _joints["Body"].basis.orthonormalized().inverse() * _off["hand_l" if side == "L" else "hand_r"]
	far = clampf(goal.length(), 0.3 * (a + b), 0.995 * (a + b))
	way = goal.normalized()
	# The elbow stands off outward and down, behind the line to the hand.
	var pole := Vector3(outward * 0.75, -0.7, -0.45)
	pole = (pole - way * pole.dot(way)).normalized()
	var along := (a * a - b * b + far * far) / (2.0 * far)
	var elbow := way * along + pole * sqrt(maxf(a * a - along * along, 0.0))
	var hinge := pole.cross(way)
	var rest_pole := upper_rest - (upper_rest + fore_rest) * (upper_rest.dot(upper_rest + fore_rest) / (upper_rest + fore_rest).length_squared())
	var rest_hinge := rest_pole.cross(upper_rest + fore_rest)
	var arm_turn := _between(upper_rest, rest_hinge, elbow, hinge)
	var fore_turn := _between(fore_rest, rest_hinge, way * far - elbow, hinge)
	arm.transform = Transform3D(arm_turn, _places["Arm" + side].origin)
	fore.transform = Transform3D(arm_turn.inverse() * fore_turn, upper_rest)
	var held := _hand_turn((way * far - elbow).normalized()) if side == "L" else _swung_scythe()
	hand.transform = Transform3D(fore_turn.inverse() * held * _places["Hand" + side].basis, fore_rest)
	if side == "L":
		var curl := _value["FingersL"]
		_set_turn("FingersL", Vector3(-curl.x * 0.8, 0.0, 0.0))
		_set_turn("TipsL", Vector3(-curl.x, 0.0, 0.0))
		_set_turn("ThumbL", Vector3(-curl.y, 0.0, curl.y))


## The turn that carries one bone with its hinge onto another.
static func _between(from: Vector3, from_hinge: Vector3, to: Vector3, to_hinge: Vector3) -> Basis:
	return _frame(to, to_hinge) * _frame(from, from_hinge).inverse()


static func _frame(way: Vector3, hinge: Vector3) -> Basis:
	var y := way.normalized()
	var x := (hinge - y * hinge.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


## The open hand goes on where the forearm points, but turns toward the way its palm shall look.
func _hand_turn(fore: Vector3) -> Basis:
	var palm := _value["PalmL"].normalized()
	var flat := fore - palm * fore.dot(palm)
	var fingers := fore.lerp(flat.normalized(), 0.6).normalized() if flat.length() > 0.2 else fore
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	var bend := deg_to_rad(_value["WristL"].x)
	var bent := fingers * cos(bend) + palm * sin(bend)
	palm = palm * cos(bend) - fingers * sin(bend)
	return Basis((-bent).cross(palm), -bent, palm)


## With its weight in it: the blade drags behind the hand and swings past it.
func _swung_scythe() -> Basis:
	var swing := _joints["Body"].basis.orthonormalized().inverse() * (_off["blade"] - _off["hand_r"] * 0.5)
	return _tipped(swing, 3.6, 0.6) * _scythe_turn(_value["Scythe"] + Vector3(13.0 * _side(), 0.0, 14.0 * sin(_pull * 0.5 - 0.6)) * _gliding)


static func _scythe_turn(held: Vector3) -> Basis:
	var side := deg_to_rad(held.y)
	var axis := Vector3.UP.cross(Vector3(sin(side), 0.0, cos(side)))
	var edge := lerpf(EDGE_REST, held.y - 90.0, clampf(held.x / 90.0, 0.0, 1.0)) + held.z
	return Basis(axis.normalized(), deg_to_rad(held.x)) * Basis(Vector3.UP, deg_to_rad(edge - EDGE_REST))


func _place_praying() -> void:
	var pray := _value["Pray"]
	# In the last stage the thumbs have come off its eyes and do not go back.
	var bare := clampf(maxf((pray.x - 8.0) / 20.0, 1.0 if _stage() == 3 else 0.0), 0.0, 1.0)
	var off := _joints["Body"].basis.orthonormalized().inverse() * _off["pray"]
	for k: float in [-1.0, 1.0]:
		var side := "L" if k < 0.0 else "R"
		var alive := Vector3(sin(_clock * 0.9 + k) * 1.2, 0.0, 0.0)
		_set_turn("Pray" + side, Vector3(-pray.y, 0.0, -k * pray.x * 0.22) + alive)
		_set_turn("PrayFore" + side, Vector3(0.0, k * pray.x * 0.85, 0.0))
		_set_turn("PrayHand" + side, Vector3(-pray.y * 0.5, -k * pray.x * 0.25, 0.0))
		# The fingers are never quite still.
		_set_turn("PrayFingers" + side, Vector3(sin(_clock * 2.1 + k * 2.0) * 1.6, 0.0, -k * (pray.z + 1.2 + sin(_clock * 1.3 + k) * 1.2)))
		_set_turn("PrayThumb" + side, Vector3(-52.0 * bare + sin(_clock * 1.7 + k * 3.0) * 1.5, 0.0, 0.0))
		# A tower of arms that sways: each joint gives a little more than the one below it.
		_joints["Pray" + side].basis = _tipped(off, 3.4, 0.3) * _joints["Pray" + side].basis
		_joints["PrayHand" + side].basis = _tipped(off, 2.4, 0.4) * _joints["PrayHand" + side].basis
		_joints["PrayFingers" + side].basis = _tipped(off, 1.9, 0.5) * _joints["PrayFingers" + side].basis
#endregion


#region What never stops
## Two knocks, then a pause.
func _heart_curve() -> float:
	var second := _beat - 0.26
	return exp(-_beat * 9.0) + (0.7 * exp(-second * 9.0) if second > 0.0 else 0.0)


func _beat_heart(delta: float) -> void:
	var period := lerpf(heartbeat[_stage() - 1], heartbeat_cast, _wind())
	if _dying >= 0.0:
		period = 0.55 + _dying * 0.6
	_beat = fposmod(_beat + delta / maxf(period, 0.1), 1.0)
	var knock := _heart_curve()
	var pool := _value["Basin"]
	var rest := _places["Basin"]
	var high := pool.x + 0.045 * (_stage() - 1) + knock * 0.03
	var wide := maxf(0.2, 1.0 + pool.y + knock * 0.05)
	var basin := _joints["Basin"] as MeshInstance3D
	basin.transform = Transform3D(rest.basis.scaled(Vector3(wide, 1.0 + knock * 0.5 + maxf(pool.x, 0.0) * 4.0, wide)), rest.origin + Vector3.UP * high)
	ShaderParams.set_param(basin, &"clock", _clock)
	ShaderParams.set_param(basin, &"beat", knock)
	ShaderParams.set_param(basin, &"bright", maxf(pool.z, 0.0) + 0.25 * (_stage() - 1))
	var spill := _joints["Spill"] as MeshInstance3D
	# From the second stage on it runs up, back into the breast.
	ShaderParams.set_param(spill, &"flow", _clock * (1.0 if _stage() == 1 else -1.6))
	ShaderParams.set_param(spill, &"bright", maxf(pool.z, 0.0) * 0.6 + knock * 0.25)


func _stir_the_dead(delta: float) -> void:
	var gap := twitch_every[_stage() - 1] * lerpf(1.0, 0.4, _wind())
	for i in REACHES:
		var state := _reach_out[i]
		if state.y < 0.0:
			state.x -= delta
			if state.x <= 0.0:
				state = Vector3(0.0, 0.0, _dice.randf_range(-1.0, 1.0))
		else:
			state.y += delta
			if state.y > 0.9:
				state = Vector3(_dice.randf_range(0.5, 1.5) * gap * REACHES * 0.4, -1.0, 0.0)
		_reach_out[i] = state
		# Out with a jerk, a clutch at nothing, slowly in again.
		var out := 0.0
		if state.y >= 0.0:
			out = smoothstep(0.0, 0.12, state.y) * (1.0 - smoothstep(0.35, 0.9, state.y))
		var part := "Reach%d" % (i + 1)
		var rest := _places[part]
		var jerk := sin(state.y * 38.0) * 5.0 * out if state.y >= 0.0 else 0.0
		# On its way they pull: those on the side whose turn it is stretch out ahead and claw back, the others trail.
		var way := (rest.origin * Vector3(1.0, 0.0, 1.0)).normalized()
		var ahead := way.dot(_drift.normalized()) if _drift.length() > 0.05 else 0.0
		var haul := maxf(0.0, sin(_pull * 0.5 + (0.0 if way.x < 0.0 else PI) + 0.5)) * _gliding * (0.6 + 0.4 * ahead)
		out = maxf(out, haul)
		var turn := Vector3(sin(_clock * 1.2 + i) * 4.0 - out * 16.0 + jerk, state.z * 14.0 * out, sin(_clock * 0.8 + i * 2.0) * 4.0)
		var trail := _tipped((_heap_low * 0.9 - _drift * 0.08), 1.2, 0.9)
		_joints[part].transform = Transform3D(trail * rest.basis * _turn_of(turn).scaled(Vector3.ONE * (0.74 + 0.5 * out)), _on_heap(rest.origin))
	for i in FACES:
		var part := "Face%d" % (i + 1)
		var cry := pow(0.5 + 0.5 * sin(_clock * (0.7 + 0.13 * i) + i * 2.1), 6.0)
		var rest := _places[part]
		_joints[part].transform = Transform3D(rest.basis * _turn_of(Vector3(-7.0 * cry, sin(_clock * 0.6 + i) * 4.0, sin(_clock * 0.9 + i * 1.7) * 3.0))
				.scaled(Vector3(1.0 - 0.04 * cry, 1.0 + 0.12 * cry, 1.0)), _on_heap(rest.origin))
	var hem := _joints["Heap"].basis.inverse() * _off["hem"]
	for i in HIDES:
		var part := "Hide%d" % (i + 1)
		var rest := _places[part]
		var out := (rest.origin * Vector3(1.0, 0.0, 1.0)).normalized()
		# Cloth: it streams out behind and never goes in through the body. Its folds run down it.
		var into := minf(hem.dot(out), 0.0)
		var blown := hem - out * into * 1.4 + out * (absf(into) * 0.25 + 0.08 * sin(_clock * 1.6 + i * 1.3))
		var fold := out.cross(Vector3.UP) * sin(_clock * 3.1 + i * 2.1) * (0.06 + 0.05 * _speed_now)
		var body := _joints[part] as MeshInstance3D
		body.transform = Transform3D(rest.basis, _on_heap(rest.origin))
		ShaderParams.set_param(body, &"bend_mid", blown * 0.42 - fold)
		ShaderParams.set_param(body, &"bend_low", blown * 1.25 + fold + Vector3.UP * minf(blown.length() * 0.3, 0.5))


## The eyes on the backs of its praying hands: they shut now and then, look here and there, and are fixed wide open on
## whoever a rite is for.
func _look_about(delta: float) -> void:
	var rite := _boss != null and _boss.move != null and SacrificeHierophant.SACRIFICES.has(_boss.move.id)
	_blink_in -= delta
	if _blink_in <= 0.0:
		_blink_in = _dice.randf_range(blink_every.x, blink_every.y)
		_blink = 0.16
	_blink = maxf(0.0, _blink - delta)
	_look_in -= delta
	if _look_in <= 0.0:
		_look_in = _dice.randf_range(0.5, 1.8)
		_gaze = Vector2(_dice.randf_range(-16.0, 16.0), _dice.randf_range(-12.0, 12.0))
	var staring := rite or _stage() == 3
	_eyes = move_toward(_eyes, 0.08 if _blink > 0.0 and not staring else (1.55 if staring else 1.0), delta * 11.0)
	for side: String in ["L", "R"]:
		var part := "HandEye" + side
		var rest := _places[part]
		var gaze := Vector3(_gaze.y, _gaze.x, 0.0) if not staring else Vector3(sin(_clock * 23.0), sin(_clock * 19.0), 0.0) * 1.5
		_looks_at = _looks_at.lerp(gaze, minf(1.0, delta * 7.0))
		_joints[part].transform = Transform3D((rest.basis * _turn_of(_looks_at)).scaled_local(Vector3(_eyes, minf(_eyes * 1.2, 1.35), 1.0)), rest.origin)
#endregion


#region Its drops
func _make_drops() -> void:
	for i in 3:
		var drop := MeshInstance3D.new()
		drop.name = "Drop%d" % (i + 1)
		drop.mesh = BloodShapes.drop()
		drop.material_override = LIQUID
		drop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		drop.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		_halo.add_child(drop)
		_drops.append(drop)
		_drop_at.append(_place_on_orbit(i))
		_tails.append(BloodTail.behind(drop, LOOK, 0.3, halo_tail[0]))


func _place_on_orbit(i: int) -> Vector3:
	var angle := _orbit + TAU * i / 3.0 + 0.16 * sin(_clock * 0.8 + i * 2.0)
	var round_it := Vector3(cos(angle) * halo_radius.x, 2.75 + 0.28 * sin(angle * 2.0 + i) + 0.12 * i, sin(angle) * halo_radius.y)
	# Each on a way of its own, tipped into the wind.
	var tip := Basis(Vector3(cos(i * 2.1), 0.0, sin(i * 2.1)), 0.16) * _turn_of(Vector3(_drift.z, 0.0, -_drift.x) * -4.0)
	round_it -= _drift * 0.16 * (1.0 + 0.4 * sin(_pull + i))
	return Vector3.UP * 2.75 + tip * (round_it - Vector3.UP * 2.75)


func _move_drops(delta: float) -> void:
	var wind := _wind()
	var id: StringName = _boss.move.id if _boss != null and _boss.move != null else &""
	var stops := id == &"last_rite" and wind > 0.0
	_spin = move_toward(_spin, 0.0 if stops else lerpf(halo_speed, halo_cast_speed, wind), delta * halo_quickening * (3.0 if stops else 1.0))
	_orbit = wrapf(_orbit + TAU * delta * _spin, 0.0, TAU)
	if _dying >= 0.0:
		_let_drops_fall(delta)
		return
	for i in 3:
		var goal := _place_on_orbit(i)
		var size := 1.0
		var haste := 9.0
		match id:
			&"blood_orbs":
				if wind > 0.15:
					goal = Vector3((1 - i) * ORB_ROW.x, ORB_ROW.y, ORB_ROW.z)
					size = 1.0 if wind < 0.6 else 0.0
				elif wind <= 0.0:
					size = 0.0
			&"ring_of_sacrifice":
				# Out to the rim, to stand there as the three stones of the rite.
				if wind > 0.2 or wind <= 0.0:
					var stone := TAU * i / 3.0 + _clock * 0.25
					goal = Vector3(cos(stone), 0.0, sin(stone)) * _boss.move.size + Vector3.UP * (0.9 + 0.15 * sin(_clock * 3.0 + i))
					haste = 5.0
			&"last_rite":
				if wind > 0.45 or (wind <= 0.0 and _boss.move_time > _boss.move.windup):
					goal = HEART
					size = 1.0 - smoothstep(0.45, 0.9, wind) if wind > 0.0 else 0.0
			&"trade_lives":
				size = 1.0 - smoothstep(0.4, 0.8, wind) if wind > 0.0 else _form
		var before := _drop_at[i]
		_drop_at[i] = before.lerp(goal, minf(1.0, delta * haste))
		_drop_size[i] = move_toward(_drop_size[i], size * _form, delta * 5.0)
		var way := _drop_at[i] - before
		var drop := _drops[i]
		drop.visible = _drop_size[i] > 0.03
		var speed := way.length() / maxf(delta, 0.001)
		if speed > 0.05:
			var stretch := clampf(speed * 0.05, 0.0, 0.7)
			var up := way.normalized()
			var across := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
			var big := _drop_size[i] * (0.86 - 0.1 * i)
			drop.basis = Basis(across, up, across.cross(up)).scaled_local(Vector3(1.0 - stretch * 0.25, 1.0 + stretch, 1.0 - stretch * 0.25) * big)
		drop.position = _drop_at[i]
		ShaderParams.set_param(drop, &"clock", _clock + i * 3.7)
		_tails[i].life = halo_tail[_stage() - 1] * lerpf(1.0, 1.7, wind)
		_tails[i].width = 0.34 * _drop_size[i]
		_tails[i].follow(drop.global_position, delta)
#endregion


#region Light under its skin
func _show_light(delta: float) -> void:
	var wind := _wind()
	var id: StringName = _boss.move.id if _boss != null and _boss.move != null else &""
	var wanted := stage_veins[_stage() - 1] + _heart_curve() * 0.18 * (_stage() - 1)
	var reach := 100.0
	if id == &"last_rite" and wind > 0.0:
		# Everything it has runs to the heart and leaves the rest of it dark.
		wanted = 1.5
		reach = lerpf(6.0, 0.9, smoothstep(0.15, 0.95, wind))
	elif wind > 0.0:
		wanted = maxf(wanted, wind * 0.55)
	elif id == &"ring_of_sacrifice" or id == &"last_rite":
		wanted = maxf(wanted, 0.6 + 0.8 * _heart_curve())
	if _act_left > 0.0:
		wanted = 1.3
	if _dying >= 0.0:
		# It flares up once, runs to the heart and goes out.
		wanted = 1.6 if _dying < 0.6 else maxf(0.0, 1.4 - _dying * 0.5)
		reach = lerpf(6.0, 0.6, smoothstep(0.6, 2.4, _dying))
	_light.light_energy = (0.7 + 0.25 * _stage() + _heart_curve() * 0.9 + maxf(_value["Basin"].z, 0.0) * 1.5) * _form * (1.0 if _dying < 0.0 else maxf(0.0, 1.0 - _dying / 2.4))
	_veins_now = move_toward(_veins_now, wanted, delta * 4.0)
	_veins.show_power(_veins_now * _form, _clock, to_global(HEART), reach)
	var cutting := id == &"blood_scythe" and (wind > 0.0 or _since_blow < 0.3)
	_edge_now = move_toward(_edge_now, 2.0 if cutting else 0.0, delta * 3.5)
	_edge.show_power(_edge_now, _clock * 2.0, to_global(HEART))
	var offering := id == &"sacrifice_demon"
	show_part("Offering", offering)
	if offering:
		var heart := _joints["Offering"]
		heart.scale = Vector3.ONE * lerpf(0.3, 1.0, smoothstep(0.1, 0.7, wind) if wind > 0.0 else 1.0) * (1.0 + _heart_curve() * 0.1)


func _on_stage(stage: int) -> void:
	_act_left = 0.7
	BloodSpray.throw(_boss.get_parent(), BloodSpray.Kind.DROP, to_global(HEART), Vector3.UP + _boss.global_basis.z, 22, LOOK, 8.0, 60.0, 0.4)
	if stage < 3 or not _net.is_empty():
		return
	# In the end threads tie its parts to its heart, and mist hangs round it.
	for part: String in ["HandL", "HandR", "PrayHandL", "PrayHandR", "Head"]:
		var thread := DemonBeam.link(self, _joints["Basin"], _joints[part], LOOK, INF, 0.13).wind(THREAD, LOOK, BloodShapes.thread())
		thread.set_lifts(Vector3.UP * 0.1, Vector3.ZERO)
		thread.flow_speed = -2.4
		thread.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		_net.append(thread)
	_shroud = BloodSpray.stream(_joints["Heap"], BloodSpray.Kind.MIST, 12, LOOK, 1.7)
	_shroud.position.y = -1.0
	_shroud.flow(true)


## The shield runs up round it out of the ground, is nearly gone while nothing touches it, and gives where it is struck.
func _show_shell(delta: float) -> void:
	var priest := _boss as SacrificeHierophant
	_shield = move_toward(_shield, 1.0 if priest != null and priest.is_shielded() else 0.0, delta / 0.7)
	_shell.visible = priest != null and priest.is_shielded()
	if not _shell.visible:
		_shield = 0.0
		return
	_hit = maxf(0.0, _hit - delta / 0.55)
	ShaderParams.set_param(_shell, &"formed", _shield)
	ShaderParams.set_param(_shell, &"clock", _clock)
	ShaderParams.set_param(_shell, &"hit", _hit * (0.45 if GameState.get_setting(&"reduce_flash", false) == true else 1.0))


func _on_shell_struck(way: Vector3) -> void:
	if _hit > 0.6:
		return
	_hit = 1.0
	var from := _shell.global_basis.inverse() * -way
	ShaderParams.set_param(_shell, &"hit_dir", from.normalized() if from.length_squared() > 0.001 else Vector3.BACK)
#endregion


#region Melting and taking shape
func _shape_to(form: float, seconds: float) -> void:
	_form_to = form
	_form_rate = 1.0 / maxf(seconds, 0.05)


func _on_forming(seconds: float) -> void:
	_shape_to(1.0, seconds)
	for i in 3:
		_drop_at[i] = HEART
		_tails[i].cut()
	_was_at = Vector3.INF


## The breast is the last to go and the first to come back.
func _take_shape(delta: float) -> void:
	var before := _form
	_form = move_toward(_form, _form_to, delta * _form_rate)
	if _form >= 1.0 and before >= 1.0:
		return
	var breast := smoothstep(0.0, BREAST_FIRST, _form)
	var limbs := smoothstep(BREAST_FIRST * 0.7, 1.0, _form)
	for limb in LIMBS:
		_joints[limb].basis = _joints[limb].basis.scaled_local(Vector3.ONE * maxf(limbs, 0.02))
	_joints["Heap"].basis = _joints["Heap"].basis.scaled_local(Vector3(maxf(breast, 0.02), maxf(limbs, 0.02), maxf(breast, 0.02)))
	var melted := Vector3(1.0 + 0.35 * (1.0 - breast), breast, 1.0 + 0.35 * (1.0 - breast)) * lerpf(0.4, 1.0, breast)
	basis = basis.scaled_local(melted.max(Vector3.ONE * 0.02))
	position.y += HEART.y * (1.0 - melted.y) * 0.6
#endregion


#region Death
## Its end, over some seconds of game time: see HierophantPoses.DEATH. The boss lays the blood round it.
func fall() -> void:
	plays_dead = true
	_dying = 0.0
	_keyed = [&"", -1]
	_form_to = 1.0
	_form_rate = 8.0
	_shell.visible = false
	for thread in _net:
		if is_instance_valid(thread):
			thread.snap_off()
	_net.clear()
	for spray: BloodSpray in [_shroud, _drip]:
		if spray != null:
			spray.flow(false)


## The scythe is no longer in its hand.
func let_go_of_scythe() -> MeshInstance3D:
	var scythe := _joints["Weapon"] as MeshInstance3D
	scythe.hide()
	return scythe


func _move_in_death(delta: float) -> void:
	for channel in CHANNELS:
		var wanted := _value[channel]
		for key in HierophantPoses.DEATH:
			if _dying >= float(key[0]) + LATE.get(channel, 0.0) * 0.6 and (key[1] as Dictionary).has(channel):
				wanted = key[1][channel]
		_spring(channel, wanted, DEATH_SPRING if channel != "Root" else DEATH_ROOT_SPRING, delta)


## They drop out of the air and burst on the ground.
func _let_drops_fall(delta: float) -> void:
	for i in 3:
		var drop := _drops[i]
		if not drop.visible:
			continue
		var fell := maxf(0.0, _dying - 0.12 * i)
		_drop_at[i] += Vector3.DOWN * fell * 14.0 * delta
		drop.position = _drop_at[i]
		drop.basis = Basis(Vector3.RIGHT, PI).scaled_local(Vector3.ONE * 0.8)
		_tails[i].follow(drop.global_position, delta)
		if drop.global_position.y <= 0.15:
			drop.hide()
			_tails[i].cut()
			var at := drop.global_position * Vector3(1.0, 0.0, 1.0)
			BloodSplash.crown(_boss.get_parent(), at, 1.5, LOOK)
			BloodPuddle.lay(_boss.get_parent(), at, 0.8, LOOK, 3.0)
#endregion
