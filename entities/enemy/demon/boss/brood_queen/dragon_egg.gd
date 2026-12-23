class_name DragonEgg
extends DemonProp
## A dragon's egg: broken in time it is gone, else a whelp comes out of it when its life is up and fights for the
## wave. It rocks more and more as the time comes.

signal hatched(whelp: Enemy)

## Game seconds before its time an egg that waits is held at.
const HELD := 0.25
const POP_TIME := 0.25
## Share of its life after which it rocks, and how far.
const ROCK_FROM := 0.4
const ROCK_DEG := 16.0
## Game seconds the glow of a burning nest takes to fade.
const HEAT_FADE := 0.8

@export var whelp: PackedScene

## The boss that laid it; set before it is placed.
var layer: DemonBoss
## How many times faster than its life says it hatches.
var haste := 1.0
## Due or not, it does not hatch while this is on.
var waits := false

var _shown := 0.0
## Game seconds its nest still burns, and lit from inside by it.
var _burning := 0.0

@onready var _model := get_node(^"Model") as Node3D
@onready var _shell := find_child("Shell", true, false) as GeometryInstance3D
@onready var _glow := %Glow as Node3D


func _ready() -> void:
	super()
	expired.connect(_hatch)


## Its nest burns for so many game seconds: the shell glows. Only a picture.
func scorch(seconds: float) -> void:
	_burning = maxf(_burning, seconds)


func _tick_prop(delta: float) -> void:
	age += delta * (haste - 1.0)
	if waits and life > 0.0:
		age = minf(age, life - HELD)


func _process(delta: float) -> void:
	if is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	_shown += delta
	_burning = maxf(0.0, _burning - delta)
	var pop := minf(_shown / POP_TIME, 1.0)
	_model.scale = Vector3(pop, pop * (1.0 + 0.35 * sin(pop * PI)), pop).max(Vector3.ONE * 0.02)
	_glow.scale = Vector3(maxf(pop, 0.02), 1.0, maxf(pop, 0.02))
	ShaderParams.set_param(_shell, &"heat", minf(_burning / HEAT_FADE, 1.0))
	if life <= 0.0:
		return
	var ripe := clampf((age / life - ROCK_FROM) / (1.0 - ROCK_FROM), 0.0, 1.0)
	_model.rotation.z = deg_to_rad(ROCK_DEG) * ripe * sin(_shown * lerpf(6.0, 26.0, ripe))
	ShaderParams.set_param(_shell, &"ripe", ripe)


func _hatch() -> void:
	if not is_instance_valid(layer) or layer.is_dead:
		return
	layer.burst(DemonArea.circle(global_position * Vector3(1.0, 0.0, 1.0), 0.8))
	hatched.emit(layer.raise(whelp, global_position))


func _play_death_anim() -> void:
	_glow.visible = false
	super()
