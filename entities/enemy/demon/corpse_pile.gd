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

var spots_held := 0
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
	smoke.set_lifts(Vector3.UP * 0.1, Vector3.UP * 0.8)
	charge_on("Body", TAKE_SECONDS, 1.5, BELLY_OFFSET)


## Veins close in on the spot the gore will come down on.
func _show_windup(seconds: float) -> void:
	charge_on("Body", seconds, 1.4, BELLY_OFFSET)
	var veins := GROUND_SIGN.new()
	get_parent().add_child(veins)
	veins.lay(_blow_area, VEINS, look_of_fx(), seconds)
	veins.hold_while(is_blowing)


## Swells with what it holds.
func _hold(count: int) -> void:
	spots_held = count
	var model := get_node_or_null(^"Model") as Node3D
	if model != null:
		model.scale = Vector3.ONE * (1.0 + 0.4 * float(count) / float(maxi(1, demon().spots_needed)))
