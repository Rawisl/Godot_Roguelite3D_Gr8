class_name DemonMeteor
extends Node3D
## A meteor on its way: the red circle first, then the rock, which comes down over the last of the wait.

## Metres it falls from, and the share of the wait it is in the air for.
@export var drop_height: float = 16.0
@export_range(0.05, 1.0) var fall_share: float = 0.4
## What it throws up where it lands. Empty, it goes off like a bomb.
@export var burst_material: Material

const BURST := preload("res://entities/enemy/demon/demon_burst.tscn")

var _radius := 0.0
var _delay := 0.0
var _age := 0.0
var _strike: DemonStrike

@onready var _rock := $Rock as Node3D


func fall(at: Vector3, radius: float, delay: float, strike: DemonStrike) -> void:
	global_position = at
	_radius = radius
	_delay = maxf(delay, 0.05)
	_strike = strike
	_rock.visible = false
	EventBus.telegraph_started.emit(&"demon_meteor", global_position, radius, _delay)


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	_age += delta * TimeManager.arena_scale_for(self)
	var left := clampf((_delay - _age) / (_delay * fall_share), 0.0, 1.0)
	_rock.visible = left < 1.0
	_rock.position = Vector3(0.35, 1.0, -0.2) * drop_height * left
	_rock.rotation.x = _age * 9.0
	if _age < _delay:
		return
	_strike.land(get_tree(), global_position, _radius)
	_show_landing()
	queue_free()


func _show_landing() -> void:
	if burst_material == null:
		EventBus.enemy_exploded.emit(global_position + Vector3.UP * 0.4, _radius, global_position)
		return
	var burst := BURST.instantiate() as DemonBurst
	get_parent().add_child(burst)
	burst.burst(DemonArea.circle(global_position, _radius), burst_material)
	EventBus.sfx_requested.emit(&"enemy_explode", global_position, -1)
