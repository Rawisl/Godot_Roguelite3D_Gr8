extends "res://levels/inferno/bosses/breaks/dragon_film.gd"
## Viêm Long's armour is gone and it takes to the air: it flinches as its crust breaks off, throws its
## head back and roars until the ground splits, crouches and springs straight up, catches fire at the top
## of the leap and comes out of it in its second shape, roaring on the wing before it climbs away.

const Camp := preload("res://levels/inferno/inferno_camp.gd")

const STYLE := &"viem_long_rise"
const LENGTH := 4.2
const BURST := 2.5
const SHOT := {"directed": true, "length": LENGTH, "shade": 0.2, "clear": 11.0}
## Degrees off the way it faces that the lens is laid about, tried in turn until one sees clear, and
## those behind it, tried only when it faces the wall from closer than WALLED metres: there is no lens
## before it then. Behind it anywhere else the picture shows the side of things never meant to be seen.
const AXES: Array[float] = [0.0, 30.0, -30.0]
const BEHIND: Array[float] = [180.0, 150.0, -150.0]
const WALLED := 11.0
## Seconds in: the great roar's clip begins, its feet leave the ground, the roar on the wing, and away.
## The roar's clip is taken up ROAR_FROM seconds in and runs at ROAR_PACE; it leaves the ground at 4.15 of its own.
const ROAR_AT := 0.2
const ROAR_FROM := 0.6
const ROAR_PACE := 1.9
const LEAP_AT := ROAR_AT + (4.15 - ROAR_FROM) / ROAR_PACE
const WING_ROAR_AT := 2.55
const WING_PACE := 1.7
const AWAY_AT := 3.4
## Metres the leap carries it above what the clip itself lifts it, how much higher the clips on the wing
## hold it than that clip left it, and where it is as the fight takes it back.
const CARRIED := 4.5
const WING_LIFT := 3.05
const UP_THERE := 22.0

## The way the lens is laid about: the dragon's own facing, unless something walls that side off.
var _forward := Vector3.RIGHT
var _ground: ShaderMaterial
var _trail: CPUParticles3D
var _burst_at := Vector3.ZERO
var _rung := 0.0


func _open() -> void:
	# It stays as it stood in the fight, and the lens comes round to it.
	var faced := Vector3(sin(dragon.rotation.y), 0.0, cos(dragon.rotation.y))
	var hidden := 1
	var walled := (home + faced * WALLED).x < Camp.WALL_X
	for turn in (AXES + BEHIND if walled else AXES):
		_forward = faced.rotated(Vector3.UP, deg_to_rad(turn))
		hidden = _pick_take(_lay_camera)
		if hidden == 0:
			break
	if hidden > 0:
		_forward = faced
		_pick_take(_lay_camera)
		_lift_blocked()
	_ground = _floor(16.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_trail = InfernoFx.rising(0.8, some(40), InfernoFx.FIRE, 0.9, 0.2)
	_trail.direction = Vector3.DOWN
	_trail.local_coords = false
	_trail.emitting = false
	world.add_child(_trail)
	clip(&"hit", 0.1)
	cue(0.04, _shed)
	cue(ROAR_AT, clip.bind(&"roar_rise", 0.15, ROAR_PACE, ROAR_FROM))
	cue(ROAR_AT + (1.25 - ROAR_FROM) / ROAR_PACE, _roar)
	for i in 8:
		cue(ROAR_AT + (1.35 - ROAR_FROM + i * 0.22) / ROAR_PACE, _ripple.bind(i))
	cue(ROAR_AT + (3.5 - ROAR_FROM) / ROAR_PACE, func() -> void: InfernoFx.dust(world, home, 3.0, some(14)))
	cue(LEAP_AT, _spring)
	cue(WING_ROAR_AT, _wing_roar)
	cue(WING_ROAR_AT + 0.55 / WING_PACE, _cry)
	cue(AWAY_AT, clip.bind(&"hover", 0.3, 1.5))


func _lay_camera() -> void:
	var right := _forward.cross(Vector3.UP) * side
	var near := home + right * 5.0 * wide + _forward * 8.0 * wide
	_stretch(0.0, near + Vector3.UP * 1.6, near * 0.9 + home * 0.1 + Vector3.UP * 1.1,
			home + Vector3.UP * 2.0, home + Vector3.UP * 3.2, 40.0, 50.0)
	# Low under it as it goes up.
	var under := home + right * 3.4 * wide + _forward * 7.0 * wide + Vector3.UP * 1.1
	_stretch(LEAP_AT - 0.2, under, under, home + Vector3.UP * 2.2, following(), 50.0, 60.0)
	var high := home + Vector3.UP * 11.0
	_stretch(WING_ROAR_AT, high + _forward * 9.0 * wide + right * 4.5 * wide + Vector3.DOWN * 1.2,
			high + _forward * 8.0 * wide + right * 3.4 * wide + Vector3.UP * 0.6, following(0.3), following(1.0), 42.0, 46.0)


func _play(t: float, step: float) -> void:
	var chest := body_point()
	_light.global_position = chest + _forward * 1.5
	if t < LEAP_AT:
		_light.light_energy = 4.0 * smoothstep(ROAR_AT, LEAP_AT, t)
	elif t < BURST:
		var u := (t - LEAP_AT) / (BURST - LEAP_AT)
		dragon.position.y = home.y + CARRIED * u * u
		_trail.position = chest + Vector3.DOWN * 1.2
		_light.light_energy = 4.0 + 8.0 * u
	elif t < AWAY_AT:
		# It hangs on its wings, still rising a little.
		dragon.position.y += 0.35 * step
		_trail.position = chest + Vector3.DOWN
		_light.light_energy = maxf(3.0, 14.0 - _since * 12.0)
	else:
		dragon.position.y += (2.0 + 14.0 * (t - AWAY_AT)) * step
		_trail.position = chest + Vector3.DOWN
	_ground.set_shader_parameter(&"reach", clampf((t - ROAR_AT - 0.3) * 1.4, 0.0, 0.8))
	_ground.set_shader_parameter(&"strength",
			clampf((t - ROAR_AT - 0.3) / 0.2, 0.0, 1.0) * clampf(1.0 - (t - LEAP_AT) / 1.6, 0.0, 1.0))


## Its crust breaks off it.
func _shed() -> void:
	var chest := body_point()
	InfernoFx.flash(world, chest, InfernoFx.GOLD, 3.5, 0.2)
	InfernoFx.rocks(world, chest, some(20), 3.2, 0.22, home.y)
	InfernoFx.embers(world, chest, some(24), 7.0)
	jolt(0.3)


func _roar() -> void:
	InfernoFx.flash(world, bone("head") + _forward, InfernoFx.GOLD, 4.0, 0.3)
	InfernoFx.cracks(world, home, 6.5, 4.0)
	InfernoFx.fire_floor(world, home, 4.5, LEAP_AT - ROAR_AT)
	jolt(0.35)


## One ring of the roar going out.
func _ripple(i: int) -> void:
	InfernoFx.ring(world, home + Vector3.UP * 0.1, 7.0 + i, InfernoFx.FIRE, 0.6, 0.45)
	InfernoFx.ring(world, bone("head"), 2.6 + i * 0.3, InfernoFx.GOLD, 0.4, 0.25)
	if i % 2 == 0:
		InfernoFx.dust(world, home, 3.5, some(8))
	jolt(0.14)


func _spring() -> void:
	InfernoFx.blast(world, home, 3.4)
	InfernoFx.dust(world, home, 4.0, some(30))
	InfernoFx.ring(world, home + Vector3.UP * 0.1, 11.0, InfernoFx.FIRE, 0.8, 0.8)
	InfernoFx.rocks(world, home + Vector3.UP * 0.4, some(16), 4.0, 0.3, home.y)
	_trail.emitting = true
	jolt(0.55)


## The fire it caught opens, and it is in its second shape.
func _swap() -> void:
	_burst_at = body_point()
	for i in some(5):
		var ball := InfernoFx.orb(world,
				_burst_at + Vector3(randf_range(-1.6, 1.6), randf_range(-1.0, 1.0), randf_range(-1.6, 1.6)),
				randf_range(1.6, 2.6), InfernoFx.FIRE)
		var fade := ball.create_tween()
		fade.tween_property(ball, "scale", Vector3.ONE * 1.4, 0.12)
		fade.tween_property(ball, "scale", Vector3.ONE * 0.02, randf_range(0.25, 0.5))
		fade.tween_callback(ball.queue_free)
	InfernoFx.flash(world, _burst_at, InfernoFx.GOLD, 10.0, 0.35)
	InfernoFx.ring(world, _burst_at, 8.0, InfernoFx.FIRE, 0.5, 0.7)
	InfernoFx.embers(world, _burst_at, some(60), 12.0, InfernoFx.FIRE, 1.1)
	dragon.wear(1)
	dragon.position.y += WING_LIFT
	clip(&"hover", 0.0)


func _wing_roar() -> void:
	clip(&"air_roar", 0.2, WING_PACE)


func _cry() -> void:
	var head := bone("head")
	InfernoFx.flash(world, head, InfernoFx.GOLD, 3.0, 0.3)
	for i in 3:
		InfernoFx.ring(world, head, 4.0 + i * 1.8, InfernoFx.GOLD, 0.5 + i * 0.15, 0.25)
	jolt(0.4)


func _shut() -> void:
	_trail.emitting = false
	leave(dragon, {})


static func leave(body: Node3D, _plan: Dictionary) -> void:
	if body.shape != 1:
		body.wear(1)
	body.position = Vector3(MIDDLE.x, UP_THERE, MIDDLE.z)
	body.anim_player.speed_scale = 1.0
	body.anim_player.play(&"hover", 0.0)
