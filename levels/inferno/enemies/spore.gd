extends "res://levels/inferno/enemies/inferno_enemy.gd"
## Spore fiend. It gulps, swells and lobs a gob of spores ahead of a running commander, fast and wide:
## walking does not clear the splash in time, a dodge does. Caught in it, the spores cling: no skill
## for a few seconds. The sword still works.
## An elite's gob bounces: it bursts again further along the way it flew.

const Goo := preload("res://levels/inferno/enemies/spore_goo.gd")
const Cloud := preload("res://levels/inferno/enemies/spore_cloud.gd")
## Its plain blow: it bursts all round and the spores hang there.
const CLOUD := 1.7
const CLOUD_HANGS := 3.0
const SPIT := 1.3
## Seconds into the spit at which the gob leaves.
const RELEASE := 0.8
## Seconds before it leaves at which the spot it will land on stops following.
const LOCK := 0.12
const FLIGHT := 0.42
const RANGE := 9.0
const SPLASH := 2.2
## How much of the commander's run over the gob's time it aims ahead by. Short of all of it, so
## stopping or turning back is not enough either.
const LEAD := 0.6
const SPLASH_MULT := 0.6
## The bounce: metres on, and seconds in the air.
const BOUNCE := 4.0
const BOUNCE_FLIGHT := 0.6
const LOCKS := 4.0
const SPORES := Color(0.92, 0.64, 0.1)
const SAP := Color(1.0, 0.9, 0.48)

var _target := Vector3.ZERO
var _spat := false


func _execute_melee_strike() -> void:
	var at_hero := _is_hero(current_target)
	super()
	if at_hero:
		Cloud.hang(holder(), global_position, CLOUD, CLOUD_HANGS, self)


func _try_skill() -> void:
	_spit_if_near()


func _hold_ground(_delta: float) -> bool:
	return _spit_if_near()


func _spit_if_near() -> bool:
	if skill_cooldown > 0.0 or spawn_grace or not is_after_hero() or hero_within(RANGE) == null:
		return false
	start_skill(&"spit")
	_spat = false
	_target = hero().global_position
	face(_target)
	play_timed(&"spit", SPIT)
	sfx(&"inf_spore_inhale")
	return true


func _tick_skill(_delta: float) -> void:
	var prey := hero()
	if skill_time < RELEASE - LOCK and prey != null:
		_target = prey.global_position
		var moving: Variant = prey.get(&"velocity")
		if moving is Vector3:
			_target += Vector3(moving.x, 0.0, moving.z) * (LOCK + FLIGHT) * LEAD
		face(_target)
	elif _warnings.is_empty() and not _spat:
		warn_circle(&"inf_spit", _target, SPLASH, LOCK + FLIGHT)
	if not _spat and skill_time >= RELEASE:
		_spat = true
		_warnings.clear()
		_launch()
	if skill_time >= SPIT:
		end_skill(7.0)


## The gob carries its own flight, so it lands even if the fiend dies meanwhile.
func _launch() -> void:
	sfx(&"inf_spore_spit")
	_lob(ahead(0.9, 1.15), Vector3(_target.x, global_position.y, _target.z), FLIGHT, has_elite_skill())


func _lob(from: Vector3, goal: Vector3, flight: float, bounces: bool) -> void:
	var gob := Fx.Cave._root(holder(), from)
	for i in 4:
		var lump := SphereMesh.new()
		lump.radius = 0.3 if i == 0 else 0.15
		lump.height = lump.radius * 2.0
		lump.radial_segments = 8
		lump.rings = 4
		var piece := Fx.Cave._mesh(gob, lump, Goo.skin(SPORES if i < 3 else SAP))
		if i > 0:
			piece.position = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 0.45
	var drips := Fx.rising(0.2, 16, SPORES, 0.45, 0.2)
	drips.local_coords = false
	drips.gravity = Vector3.DOWN * 4.0
	gob.add_child(drips)
	# Weakly: the fiend may be gone by the time the gob lands.
	var from_fiend: WeakRef = weakref(self)
	var parent := holder()
	var tween := gob.create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_method(func(u: float) -> void:
		gob.global_position = from.lerp(goal + Vector3.UP * 0.4, u) + Vector3.UP * 1.8 * 4.0 * u * (1.0 - u)
		gob.scale = Vector3.ONE * (1.0 + 0.2 * sin(u * 22.0)), 0.0, 1.0, flight)
	tween.tween_callback(func() -> void:
		_splash(parent, goal)
		gob.queue_free()
		var thrower: Node = from_fiend.get_ref()
		if thrower == null or thrower.is_dead:
			return
		if thrower.strike_hero(goal, SPLASH, SPLASH_MULT, 0.0):
			Goo.cling(thrower.hero(), LOCKS)
		if bounces:
			var on := Vector3(goal.x - from.x, 0.0, goal.z - from.z).normalized()
			var next := goal + on * BOUNCE
			thrower.send_area_warning(&"inf_spit", next, SPLASH, BOUNCE_FLIGHT)
			thrower._lob(goal + Vector3.UP * 0.4, next, BOUNCE_FLIGHT, false))


## A puddle of it where it burst.
static func _splash(parent: Node, at: Vector3) -> void:
	EventBus.sfx_requested.emit(&"inf_spore_splat", at, -1)
	Fx.ring(parent, at, SPLASH, Color(SPORES, 0.85), 0.4, 0.3)
	Fx.embers(parent, at + Vector3.UP * 0.2, 14, 3.5, SPORES, 0.6)
	var puddle := Fx.Cave._root(parent, at + Vector3.UP * 0.05)
	var deep := Goo.skin(SPORES.darkened(0.45))
	var froth := Goo.skin(SAP.darkened(0.15))
	# A dark spread with its arms, and bubbles standing on it.
	for i in 22:
		var bubble := i >= 11
		var drop := SphereMesh.new()
		drop.radius = 0.75 if i == 0 else randf_range(0.06, 0.13) if bubble else randf_range(0.14, 0.36)
		drop.height = drop.radius * 2.0
		drop.radial_segments = 10
		drop.rings = 4
		var blot := Fx.Cave._mesh(puddle, drop, froth if bubble and i % 3 == 0 else deep)
		var turn := randf() * TAU
		if i > 0:
			blot.position = Vector3(cos(turn), 0.0, sin(turn)) * randf_range(0.2, SPLASH - 0.3 if bubble else SPLASH - 0.1)
		blot.scale = Vector3(1.0, 0.55 if bubble else 0.06, 1.0)
	puddle.scale = Vector3(0.3, 1.0, 0.3)
	var tween := puddle.create_tween()
	tween.tween_property(puddle, "scale", Vector3.ONE, 0.14).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.8)
	tween.tween_property(puddle, "scale", Vector3(0.05, 1.0, 0.05), 0.6)
	tween.tween_callback(puddle.queue_free)
