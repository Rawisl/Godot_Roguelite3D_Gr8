class_name DemonMeteor
extends Node3D
## A meteor on its way: the red circle first, then the rock, which comes down over the last of the wait.

## Metres it falls from, and the share of the wait it is in the air for.
@export var drop_height: float = 16.0
@export_range(0.05, 1.0) var fall_share: float = 0.4
## What it throws up where it lands. Empty, it goes off like a bomb.
@export var burst_material: Material
@export_group("Look")
## Colours of its impact, and of the light that falls ahead of it and behind it. Empty: neither light, and the impact
## takes its colours from burst_material.
@export var fx_look: DemonFxLook
## Spot that darkens on the ground under it while it is on its way. Empty for none.
@export var omen_material: Material
## Above 1 it falls and turns slowly at first and faster toward the ground.
@export var fall_power: float = 1.0
@export var impact_strength: float = 1.0

const BURST := preload("res://entities/enemy/demon/demon_burst.tscn")
const Mark := preload("res://entities/enemy/demon/demon_mark.gd")
const Footing := preload("res://entities/enemy/demon/demon_footing.gd")
## The way it comes from, for each metre of drop_height.
const FALL_WAY := Vector3(0.35, 1.0, -0.2)
const GROUND := 0.08
## What the kinds of its two circles begin with, on the ground and on top of a pedestal. A number of its own follows, so
## one called off leaves those of the others that fall on the same spot.
const MARK := "demon_meteor"
const TOP_MARK := "demon_meteor_top"
const OMEN_WIDTH := 0.18
const TAIL_LENGTH := 3.4
const TAIL_WIDTH := 1.1

var _radius := 0.0
var _delay := 0.0
var _age := 0.0
var _strike: DemonStrike
var _tail: DemonBeam
var _mark_kind := StringName("%s_%d" % [MARK, get_instance_id()])
var _top_kind := StringName("%s_%d" % [TOP_MARK, get_instance_id()])

@onready var _rock := $Rock as Node3D


func fall(at: Vector3, radius: float, delay: float, strike: DemonStrike) -> void:
	CoopMode.repeat(self, &"fall", [at, radius, delay, strike])
	global_position = _landing_of(at)
	_radius = radius
	_delay = maxf(delay, 0.05)
	_strike = strike
	_strike.is_ranged = true
	_rock.visible = false
	# The circle that hurts lies on the ground; on a pedestal its top wears one of its own, no wider than it is.
	# One that falls for the commander warns nobody.
	if not strike.for_ally:
		EventBus.telegraph_started.emit(_mark_kind, _circle_spot(), radius, _delay)
	var shown := radius
	if Footing.is_raised(global_position):
		shown = Footing.room_on_top(get_world_3d(), global_position, radius)
		if not strike.for_ally:
			EventBus.telegraph_started.emit(_top_kind, global_position, shown, _delay)
	_show_omen(shown)


func _circle_spot() -> Vector3:
	return global_position * Vector3(1.0, 0.0, 1.0)


## Whoever called it was cut short: it does not come, and its circles go.
func call_off() -> void:
	CoopMode.repeat(self, &"call_off", [])
	EventBus.telegraph_cancelled.emit(_mark_kind, _circle_spot())
	EventBus.telegraph_cancelled.emit(_top_kind, global_position)
	queue_free()


## The surface under the point it is called on: one called beside a pedestal comes down to the ground.
func _landing_of(at: Vector3) -> Vector3:
	if not Footing.is_raised(at):
		return at
	var height := Footing.height_at(get_world_3d(), at, at.y)
	return Vector3(at.x, 0.0 if is_nan(height) else height, at.z)


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	var left := clampf((_delay - _age) / (_delay * fall_share), 0.0, 1.0)
	_rock.visible = left < 1.0
	_rock.position = FALL_WAY * drop_height * (1.0 - pow(1.0 - left, fall_power))
	_rock.rotation.x += delta * 9.0 * fall_power * pow(1.0 - left, fall_power - 1.0)
	if _rock.visible and _tail == null and fx_look != null:
		_tail = DemonBeam.link(self, _rock, _rock, fx_look, _delay, TAIL_WIDTH)
		_tail.set_lifts(FALL_WAY.normalized() * TAIL_LENGTH, Vector3.ZERO)
	if _age < _delay:
		return
	_strike.land(get_tree(), global_position, _radius)
	_show_landing()
	queue_free()


## While it is still out of sight: a spot that darkens where it will land, and a thread of light down to it.
func _show_omen(reach: float) -> void:
	if omen_material != null:
		Mark.lay(self, global_position + Vector3.UP * GROUND, reach, omen_material, fx_look, _delay)
	if fx_look != null:
		var light := DemonBeam.link(self, self, self, fx_look, _delay, OMEN_WIDTH)
		light.set_lifts(FALL_WAY * drop_height, Vector3.UP * GROUND)


func _show_landing() -> void:
	if burst_material == null:
		EventBus.enemy_exploded.emit(global_position + Vector3.UP * 0.4, _radius, global_position)
		return
	var burst := BURST.instantiate() as DemonBurst
	get_parent().add_child(burst)
	burst.burst(DemonArea.circle(global_position, _radius), burst_material, fx_look, impact_strength)
	EventBus.sfx_requested.emit(&"enemy_explode", global_position, -1)
