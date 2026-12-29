class_name CorpsePile
extends DemonEnemy
## Turns aside for the black spots dead demons leave and takes them in. With DemonData.spots_needed of
## them it stops and raises one big demon, then starts gathering again.
## Its blow is thrown gore: a circle where the target stands, which stays foul and slows the commander.

const GROUND_SIGN := preload("res://entities/enemy/demon/demon_ground_sign.gd")
const VEINS := preload("res://art/materials/demon_corpse_pile_vein.tres")
const RIFT := preload("res://art/materials/demon_corpse_pile_rift.tres")
const RIFT_RADIUS := 2.8
const TAKE_SECONDS := 0.45
## The belly, from the body's own joint.
const BELLY_OFFSET := Vector3(0.0, 0.45, 0.6)

## What it raises.
@export var raised_scene: PackedScene
## Colours of the smoke a black spot gives up.
@export var spot_look: DemonFxLook

const PIECE := "res://entities/enemy/demon/elite/corpse_piece.tscn"
## Nearest a piece lands, and the share of piece_reach the others get on top of it.
const PIECE_NEAR := 4.0

var spots_held := 0
## An elite that has come apart once does not do it again.
var _came_apart := false
var _pieces: Array[CorpsePiece] = []
var _layers := Vector2i.ZERO
var _spot: Node3D


func _run_errand(_delta: float) -> bool:
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return false
	if spots_held >= demon().spots_needed:
		start_cast()
		return is_casting()
	if not is_instance_valid(_spot) or _spot.is_queued_for_deletion():
		_spot = rules.nearest_spot(global_position, demon().spot_sense)
	if _spot == null:
		return false
	if walk_to(_spot.global_position, demon().spot_reach) and rules.take_spot(_spot):
		_show_taken(_spot)
		_spot = null
		_hold(spots_held + 1)
	return true


## The ground tears open under it for as long as the channel runs.
func start_cast() -> void:
	if is_casting():
		return
	super()
	if not is_casting():
		return
	charge_on("Body", cast_left, 2.0, BELLY_OFFSET)
	var rift := GROUND_SIGN.new()
	get_parent().add_child(rift)
	rift.lay(DemonArea.circle(global_position, RIFT_RADIUS), RIFT, look_of_fx(), cast_left)
	rift.hold_while(_is_raising)


func _is_raising() -> bool:
	return is_casting() and not is_dead


func _on_cast_done() -> void:
	_hold(0)
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return
	var raised := rules.raise_unit(raised_scene, self)
	if raised == null:
		return
	DemonImpact.play(get_parent(), DemonArea.circle(global_position, RIFT_RADIUS), look_of_fx(), blow_strength)
	if raised.has_method(&"climb_out"):
		raised.call(&"climb_out")


## The smoke of a spot runs into its belly, which glows for a moment.
func _show_taken(spot: Node3D) -> void:
	var smoke := DemonBeam.link(get_parent(), spot, self, spot_look if spot_look != null else look_of_fx(), TAKE_SECONDS)
	smoke.set_lifts(Vector3.UP * 0.1, Vector3.UP * 0.6 * model_size())
	charge_on("Body", TAKE_SECONDS, 1.5, BELLY_OFFSET)


## Veins close in on the spot the gore will come down on.
func _show_windup(seconds: float) -> void:
	charge_on("Body", seconds, 1.4, BELLY_OFFSET)
	var veins := GROUND_SIGN.new()
	get_parent().add_child(veins)
	veins.lay(_blow_area, VEINS, look_of_fx(), seconds)
	veins.hold_while(is_blowing)


#region Coming apart
func _will_revive() -> bool:
	return (is_elite and not is_ally and not _came_apart and demon().piece_count > 0 and DemonRules.find(get_tree()) != null) or super()


## It lies in pieces: hidden, out of reach, still a unit of its wave. The pieces decide what becomes of it.
func _start_revive() -> void:
	if not is_elite or is_ally or _came_apart:
		super()
		return
	_came_apart = true
	is_reviving = true
	cancel_cast()
	cancel_blow()
	_cancel_swing_mark()
	_release_melee_slot()
	current_target = null
	has_target_position = false
	is_attacking_active = false
	velocity = Vector3.ZERO
	_nudge_timer = 0.0
	_pulled = false
	_hold(0)
	_show_whole(false)
	DemonImpact.play(get_parent(), DemonArea.circle(global_position, 2.4), look_of_fx(), 1.2)
	var sign_time := demon().piece_time + 1.0
	var rift := GROUND_SIGN.new()
	get_parent().add_child(rift)
	rift.lay(DemonArea.circle(global_position, RIFT_RADIUS), RIFT, look_of_fx(), sign_time)
	rift.hold_while(func() -> bool: return is_reviving and not is_dead)
	_throw_pieces()


func _throw_pieces() -> void:
	var rules := DemonRules.find(get_tree())
	var scene := load(PIECE) as PackedScene
	var count := demon().piece_count
	var turn := hero_rng.randf() * TAU
	for i in count:
		var piece := rules.raise_unit(scene, self) as CorpsePiece
		piece.health.set_max_hp(maxi(1, roundi(health.max_hp * demon().piece_hp)))
		piece.health.hp = piece.health.max_hp
		_pieces.append(piece)
		var far := lerpf(PIECE_NEAR, demon().piece_reach, float(i) / maxf(count - 1, 1.0))
		piece.fly_out(self, _landing(turn + TAU * i / count, far), demon().piece_time)


## Open ground that way, nothing between it and here.
func _landing(angle: float, far: float) -> Vector3:
	var way := Vector3.BACK.rotated(Vector3.UP, angle)
	var eye := global_position + Vector3.UP
	var ray := PhysicsRayQueryParameters3D.create(eye, eye + way * (far + 0.6), 1 | Tower.SHOT_BLOCKER_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		far = maxf(eye.distance_to(hit.position) - 0.6, 1.0)
	var at := global_position + way * far
	return Vector3(at.x, global_position.y, at.z)


func _tick_revive(delta: float) -> void:
	if not _came_apart:
		super(delta)
		return
	_pieces = _pieces.filter(func(piece: Variant) -> bool: return is_instance_valid(piece) and not piece.is_dead)
	if not _pieces.is_empty():
		return
	# None is left to come back.
	is_reviving = false
	_on_died()


## A piece is back: the first one raises it, each of the others adds to it.
func take_back(piece: CorpsePiece) -> void:
	_pieces.erase(piece)
	piece.cull(&"REJOINED")
	var part := maxi(1, roundi(health.max_hp * demon().piece_heal))
	DemonImpact.play(get_parent(), DemonArea.circle(global_position, 1.6), look_of_fx(), 0.7)
	if not is_reviving:
		health.heal(part)
		return
	is_reviving = false
	health.hp = part
	health.dot_remainder = 0.0
	health.hp_changed.emit(health.hp, health.max_hp)
	_show_whole(true)
	_reset_stuck_tracking()
	_retarget_now()


func lose_piece(piece: CorpsePiece) -> void:
	_pieces.erase(piece)


func _show_whole(on: bool) -> void:
	for part: NodePath in [^"Model", ^"UnitMarkers"]:
		var node := get_node_or_null(part) as Node3D
		if node != null:
			node.visible = on
	if on:
		collision_layer = _layers.x
		collision_mask = _layers.y
	else:
		_layers = Vector2i(collision_layer, collision_mask)
		collision_layer = 0
		collision_mask = 0


func _on_died() -> void:
	super()
	if not is_dead:
		return
	for piece: Variant in _pieces.duplicate():
		if is_instance_valid(piece):
			piece.cull(&"OWNER_GONE")
#endregion


## Swells with what it holds.
func _hold(count: int) -> void:
	spots_held = count
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.scale = Vector3.ONE * (1.0 + 0.4 * float(count) / float(maxi(1, demon().spots_needed)))
