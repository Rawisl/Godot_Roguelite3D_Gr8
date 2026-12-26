class_name PortalWarden
extends DemonEnemy
## Walks some way down its lane, stops and opens a portal: part of the next wave then comes out there
## instead of at the spawn zone. Its channel bar shows how long is left to kill or stagger it. With the
## portal open it marches on, and its blow tears a rift under a target some way off that pulls the commander in.

const Mark := preload("res://entities/enemy/demon/demon_mark.gd")
const RITE := preload("res://art/materials/demon_warden_rite.tres")
const RIFT := preload("res://art/materials/demon_warden_rift.tres")
const SNARE := preload("res://art/materials/demon_warden_snare.tres")
const SNAP := preload("res://art/materials/demon_warden_snap.tres")
const RITE_REACH := 1.9
const GROUND := 0.06
const HAND_L := Vector3(-0.2, -1.0, 0.5)
const HAND_R := Vector3(0.2, -1.0, 0.5)
const CHEST := Vector3(0.0, 0.6, 0.2)
const HERO_CHEST := Vector3(0.0, 0.9, 0.0)
const THREAD_WIDTH := 0.14
const PULL_WIDTH := 0.42
const SNAP_REACH := 0.9
const SNAP_TIME := 0.3

var _done := false
var _rite: Mark
var _rift: Mark
## The rift of the channel that has just ended.
var _torn: Mark
var _snare: Mark
var _thread: DemonBeam
## The commander on its way in, and game seconds until the thread breaks.
var _reeled: Node3D
var _reel_left := 0.0


## Its portal for the next wave is up, or there is none for it to open.
func has_opened() -> bool:
	return _done


func _may_blow() -> bool:
	return _done and super()


func _run_errand(_delta: float) -> bool:
	if _done:
		return false
	var rules := DemonRules.find(get_tree())
	var lane := _get_lane()
	if rules == null or lane == null or rules.has_portal(lane, spawn_wave + 1):
		_done = true
		return false
	var spot := lane.to_global(lane.curve.sample_baked(lane.curve.get_baked_length() * demon().portal_lane_share))
	if walk_to(spot):
		start_cast()
	return true


func _on_cast_done() -> void:
	_done = true
	var rules := DemonRules.find(get_tree())
	if rules != null:
		var portal := rules.open_portal(_get_lane(), global_position, spawn_wave)
		if portal != null and is_instance_valid(_torn):
			portal.take_over(_torn.light_clock())
			_torn.queue_free()


#region The look of the channel
## Runes under its feet with figures closing in on it, and a rift that widens behind it for as long as it channels.
func start_cast() -> void:
	if is_casting():
		return
	_measure_head()
	super()
	if not is_casting():
		return
	_rite = Mark.lay(self, global_position + Vector3.UP * GROUND, RITE_REACH * model_size(), RITE, look_of_fx(), cast_left) as Mark
	_rite.quicken = 2.0
	# The very gate it will leave behind, still a crack.
	var gate := DemonRules.PORTAL_SCENE.instantiate() as DemonPortal
	var face := gate.face_of(Vector3(global_position.x, 0.0, global_position.z))
	_rift = Mark.stand(self, face.origin, gate.face_size(), RIFT, look_of_fx(), cast_left) as Mark
	_rift.global_basis = face.basis
	gate.free()
	_rift.quicken = 1.8
	charge_on("ArmL", cast_left, 0.7, HAND_L)
	charge_on("ArmR", cast_left, 0.7, HAND_R)


## The stars of a stun hang over the highest mesh under the unit: take its height before the rift is there.
func _measure_head() -> void:
	if _head_height < 0.0:
		_head_height = _head_top()


func _close_cast() -> void:
	super()
	if is_instance_valid(_rite):
		_rite.stop()
	if is_instance_valid(_rift):
		_rift.stop()
	_torn = _rift
	_rite = null
	_rift = null
#endregion


#region The look of the pull
func _physics_process(delta: float) -> void:
	super(delta)
	if _reel_left <= 0.0:
		return
	_reel_left -= delta * TimeManager.arena_scale_for(self)
	if _reel_left > 0.0 or not is_instance_valid(_reeled):
		return
	Mark.lay(get_parent(), _reeled.global_position + Vector3.UP * GROUND, SNAP_REACH, SNAP, look_of_fx(), SNAP_TIME)
	_reeled = null


## Lines on the ground run toward the warden, and a thin thread already ties the place to it.
func _show_windup(seconds: float) -> void:
	_measure_head()
	charge_on("ArmL", seconds, 0.9, HAND_L)
	charge_on("ArmR", seconds, 0.9, HAND_R)
	var way := global_position - _blow_area.origin
	_snare = Mark.lay(self, _blow_area.origin + Vector3.UP * GROUND, _blow_area.reach, SNARE, look_of_fx(), seconds) as Mark
	_snare.global_rotation = Vector3(0.0, atan2(way.x, way.z), 0.0)
	_thread = _tie(_snare, seconds, THREAD_WIDTH)
	_thread.set_lifts(Vector3.ZERO, CHEST * model_size())


func cancel_blow() -> void:
	super()
	_drop_snare()


func _drop_snare() -> void:
	if is_instance_valid(_snare):
		_snare.stop()
	if is_instance_valid(_thread):
		_thread.snap_off()
	_snare = null
	_thread = null


## The thread tightens on a commander it caught and drags it in.
func _after_blow(_hits: Array[Node3D], bled: Node3D) -> void:
	_drop_snare()
	if bled == null:
		return
	_reeled = bled
	_reel_left = PULL_TIME
	var pull := _tie(bled, PULL_TIME, PULL_WIDTH)
	pull.set_lifts(HERO_CHEST, CHEST * model_size())
	ShaderParams.set_param(pull, &"sag", 0.0)
	var way := global_position - bled.global_position
	way.y = 0.0
	DemonSweep.cut(get_parent(), bled.global_position + HERO_CHEST * 0.5, way.normalized(), maxf(way.length(), 1.0), 1.1,
			look_of_fx(), PULL_TIME * 0.5, 3)


func _tie(from: Node3D, seconds: float, width: float) -> DemonBeam:
	var body := part_of_model("Body")
	return DemonBeam.link(self, from, body if body != null else self, look_of_fx(), seconds, width)
#endregion
