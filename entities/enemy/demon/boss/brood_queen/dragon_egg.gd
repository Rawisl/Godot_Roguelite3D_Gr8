class_name DragonEgg
extends DemonProp
## A dragon's egg: broken in time it is gone, else a whelp comes out of it when its life is up and fights for the
## wave. It lies still at first, wakes, and in the last of its time cracks open bit by bit.

signal hatched(whelp: Enemy)
## It woke, or its shell began to break.
signal ripened(critical: bool)

const LOOK := preload("res://art/vfx/demon/looks/brood.tres")

## Game seconds before its time an egg that waits is held at.
const HELD := 0.25
const POP_TIME := 0.25
## Shares of its life after which it wakes and rocks, and after which its shell breaks; how far it rocks.
const ROCK_FROM := 0.35
const BREAK_FROM := 0.74
const ROCK_DEG := 16.0
## How wide its cracks stand from the start, and how much wider the ring under it is when it breaks.
const FIRST_LIGHT := 0.14
const RING_GROWTH := 0.35
## Game seconds between two chips that spring off it.
const CHIP_PAUSE := 0.42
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
## Game seconds until its nest lights up, below 0 for not.
var _kindles_in := -1.0
var _stage := 0
var _next_chip := 0.0
var _embers: AbyssSparks

@onready var _model := get_node(^"Model") as Node3D
@onready var _shell := find_child("Shell", true, false) as GeometryInstance3D
@onready var _glow := %Glow as Node3D


func _ready() -> void:
	super()
	expired.connect(_hatch)


## Its nest burns for so many game seconds: the shell glows. Only a picture.
func scorch(seconds: float) -> void:
	_burning = maxf(_burning, seconds)


## The fire in it wakes so many game seconds from now, before its nest burns. Only a picture.
func kindle(wait: float) -> void:
	CoopMode.act_out(self, &"kindle", [wait])
	_kindles_in = maxf(wait, 0.0)


## Co-op: how old the server's egg is, for the players' copies to ripen with it.
func pack() -> Array:
	return [snappedf(age, 0.5), haste, waits]


func follow(state: Array) -> void:
	# The server rounds it: a copy that is that close keeps its own, or its shell would step back at each word.
	if absf(state[0] - age) > 0.3:
		age = state[0]
	haste = state[1]
	waits = state[2]


## A copy ages but never hatches: that comes from the server's physics, which it does not run.
func roll_along(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	age += delta
	_tick_prop(delta)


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
	if _kindles_in >= 0.0:
		_kindles_in -= delta
		if _kindles_in < 0.0:
			_burning = maxf(_burning, 1.5)
			# On a co-op player's machine these sparks, and the chips below, come from the server.
			if not CoopMode.is_client():
				AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, global_position + Vector3.UP * 1.2, Vector3.UP, 6, LOOK, 4.0, 40.0, 0.3)
	ShaderParams.set_param(_shell, &"heat", minf(_burning / HEAT_FADE, 1.0))
	var share := clampf(age / life, 0.0, 1.0) if life > 0.0 else 0.0
	var ripe := clampf((share - ROCK_FROM) / (1.0 - ROCK_FROM), 0.0, 1.0)
	_ripen(share)
	var broken := smoothstep(BREAK_FROM, 1.0, share)
	# It rocks in fits while it wakes, without a rest once it breaks.
	var fit := lerpf(maxf(0.0, sin(_shown * 2.6)), 1.0, broken)
	_model.rotation.z = deg_to_rad(ROCK_DEG) * ripe * fit * sin(_shown * lerpf(8.0, 30.0, ripe))
	ShaderParams.set_param(_shell, &"ripe", maxf(ripe, FIRST_LIGHT))
	var width := maxf(pop, 0.02) * (1.0 + RING_GROWTH * broken + 0.04 * sin(_shown * lerpf(2.0, 14.0, ripe)))
	_glow.scale = Vector3(width, 1.0, width)
	if _stage < 2:
		return
	_next_chip -= delta
	if _next_chip <= 0.0:
		_next_chip = CHIP_PAUSE * lerpf(1.0, 0.45, broken)
		if not CoopMode.is_client():
			AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, global_position + Vector3.UP, Vector3.UP, 3, LOOK, 4.5, 60.0, 0.35)


func _ripen(share: float) -> void:
	var now := 2 if share >= BREAK_FROM else (1 if share >= ROCK_FROM else 0)
	if now == _stage:
		return
	_stage = now
	if now > 0:
		ripened.emit(now == 2)
	if _embers == null:
		_embers = AbyssSparks.stream(self, AbyssSparks.Kind.MOTE, 6, LOOK)
		_embers.position = Vector3.UP * 0.5
		_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_embers.emission_sphere_radius = 0.7
		_embers.direction = Vector3.UP
		_embers.initial_velocity_max = 1.2
	_embers.flow(now > 0)


func _hatch() -> void:
	if not is_instance_valid(layer) or layer.is_dead:
		return
	_burst_open()
	hatched.emit(layer.raise(whelp, global_position))


## The shell flies to pieces, a jet of fire goes up out of it, and smoke hangs over what is left.
func _burst_open() -> void:
	var at := global_position * Vector3(1.0, 0.0, 1.0)
	DemonImpact.play(get_parent(), DemonArea.circle(at, 0.9), LOOK, 0.6)
	BroodFire.rise(get_parent(), at, 2.0, 0.4, LOOK, 0.5)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, at + Vector3.UP * 0.8, Vector3.UP, 10, LOOK, 6.0, 50.0, 0.3)
	EggShards.fly(get_parent(), at + Vector3.UP * 0.8)


func _play_death_anim() -> void:
	_glow.visible = false
	super()
