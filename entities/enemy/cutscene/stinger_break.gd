extends "res://entities/enemy/cutscene/campaign_break_fx.gd"
## Độc Vĩ braces itself low and wide on its blades, lifts its tail high over itself and drives the
## sting into its own back; venom splits the shell, and it rears up and sprays it from its jaws to
## one side and then the other.

const STYLE := &"stinger"
const BURST := 1.5
## The share of the gathering after which the drawn-back tail drives in.
const STRIKE_AT := 0.84
## Seconds after the burst that the sting stays in, and that the tail is home.
const HELD := 0.28
const HOME := 0.55
const POOLS := 6
## Clip seconds it sprays.
const SPRAY := Vector2(1.82, 2.3)

var _pools: Array[Dictionary] = []
var _resting := false


static func recipe() -> Dictionary:
	# Low and wide on its blades, elbows up like a spider's knees, the tail free to work overhead.
	var braced := Clips.both(Vector3(0.4, -0.13, 0.08), Vector3(0.2, 1, -0.3), Vector3(0.68, -0.72, 0.1))
	braced.merge({"Torso_Lower": Vector3(28, 0, 0), "Torso_Upper": Vector3(14, 0, 0), "Head": Vector3(-30, 0, 0),
			"Jaw": Vector3(8, 0, 0), "lift": Vector3(0, -0.09, 0)})
	var struck := Clips.both(Vector3(0.43, -0.02, 0.14), Vector3(0.2, 1, -0.3), Vector3(0.85, -0.52, 0.1))
	struck.merge({"Torso_Lower": Vector3(46, 0, 0), "Torso_Upper": Vector3(28, 0, 0), "Head": Vector3(20, 0, 0),
			"lift": Vector3(0, -0.13, 0)})
	# Full of its own venom: up off the floor, spraying it to one side and then the other.
	var surge := Clips.both(Vector3(0.38, -0.34, 0.14), Vector3(0.6, 0.8, -0.4), Vector3(0.4, -0.9, 0.1))
	surge.merge({"Torso_Lower": Vector3(-16, 0, 0), "Torso_Upper": Vector3(-20, 30, 0), "Neck": Vector3(-8, 10, 0),
			"Head": Vector3(-12, 30, 0), "Jaw": Vector3(46, 0, 0)})
	var other := surge.merged({"Torso_Upper": Vector3(-20, -30, 0), "Neck": Vector3(-8, -10, 0),
			"Head": Vector3(-12, -30, 0)}, true)
	return {
		"length": Clips.BREATHED,
		"parts": [
			[Clips.BREATHED, &"runtime/idle", 0.0, 1.0],
		],
		"keys": [[0.0, {}, Clips.SOFT], [0.42, braced, Clips.SOFT]]
				+ Clips.shake(0.58, 1.3, 6,
						braced.merged({"Torso_Lower": Vector3(20, 0, 0), "Torso_Upper": Vector3(4, 7, 0),
								"Head": Vector3(-36, 12, 0), "Jaw": Vector3(22, 0, 0), "lift": Vector3(0, -0.05, 0)}, true),
						braced.merged({"Torso_Lower": Vector3(34, 0, 0), "Torso_Upper": Vector3(20, -7, 0),
								"Head": Vector3(-22, -12, 0), "lift": Vector3(0, -0.12, 0)}, true))
				+ [[1.52, struck, Clips.SNAP],
					[1.66, struck.merged({"Torso_Upper": Vector3(36, 0, 0)}, true), Clips.SOFT],
					[1.86, surge, Clips.SNAP],
					[2.18, other, Clips.SOFT],
					[2.26, surge.merged({"Torso_Upper": Vector3(-18, 8, 0), "Head": Vector3(-20, 0, 0)}, true), Clips.SOFT],
					[2.5, {}, Clips.SOFT]] + Clips.breaths({}),
	}


func _build() -> void:
	for i in POOLS:
		var disc := CylinderMesh.new()
		disc.top_radius = 1.0
		disc.bottom_radius = 1.0
		disc.height = 0.02
		disc.radial_segments = 18
		disc.rings = 0
		var material := _glow(Color(_color, 0.0), false)
		var node := _add(disc, material)
		var turn := TAU * i / POOLS + randf_range(-0.3, 0.3)
		node.position = Vector3(cos(turn), 0.0, sin(turn)) * randf_range(1.6, 3.4) * _size + Vector3.UP * 0.05
		_pools.append({"node": node, "material": material, "radius": randf_range(0.5, 1.1), "late": 0.05 * i})


func _exit_tree() -> void:
	_rest()


func _flair() -> CentipedeFlair:
	return _boss.get(&"flair") if is_instance_valid(_boss) else null


## Where the sting goes in: its own back, just behind the neck.
func _wound() -> Vector3:
	return _bone("Torso_Lower", Vector3(0.0, 1.1, 0.9)) - _ahead() * 0.25 * _size + Vector3.UP * 0.3 * _size


func _rest() -> void:
	var flair := _flair()
	if flair != null and not _resting:
		_resting = true
		flair.sting_rest()


func _tick_charge(delta: float) -> void:
	var flair := _flair()
	if flair == null:
		return
	var out := -smoothstep(0.1, 0.55, _charge) if _charge < STRIKE_AT \
			else lerpf(-1.0, 1.0, (_charge - STRIKE_AT) / (1.0 - STRIKE_AT))
	flair.sting(global_position + _wound(), out)
	if _charge > 0.3 and _due(delta, 0.13):
		# Venom drips off the raised sting.
		_sparks(_wound() + Vector3.UP * 1.9 * _size, 5, 0.25, 0.2, 1.0, 180.0, -9.0)


func _burst() -> void:
	var wound := _wound()
	var flair := _flair()
	if flair != null:
		flair.sting(global_position + wound, 1.0)
	Fx.flash(self, global_position + wound, _color.lerp(Color.WHITE, 0.4), 4.0 * _size, 0.28)
	Fx.ring(self, global_position, 5.5 * _size, _color, 0.5)
	# A gush straight up that falls back, and a spray all round.
	_sparks(wound, 50, 0.2, 6.0, 12.0, 24.0, -14.0)
	_sparks(wound, 30, 0.3, 3.0, 8.0, 120.0, -12.0)
	_dust(24, 8.0)


func _tick_burst(delta: float) -> void:
	for pool in _pools:
		var since: float = _since - pool.late
		var grown := 1.0 - pow(1.0 - clampf(since / 0.4, 0.0, 1.0), 3.0)
		(pool.node as Node3D).scale = Vector3.ONE * maxf(0.01, grown * pool.radius * _size)
		(pool.material as StandardMaterial3D).albedo_color.a = 0.55 * grown * clampf((AFTER - _since) / 0.9, 0.0, 1.0)
	_spray(delta)
	var flair := _flair()
	if flair == null or _resting:
		return
	if _since < HELD:
		flair.sting(global_position + _wound(), 1.0)
		if _due(delta, 0.09):
			_sparks(_wound(), 9, 0.2, 3.0, 7.0, 60.0, -12.0)
	elif _since < HOME:
		flair.sting(global_position + _wound(), lerpf(1.0, -0.4, (_since - HELD) / (HOME - HELD)))
	else:
		_rest()


## The jet from its jaws, swinging with its head (the recipe's surge, clip seconds SPRAY).
func _spray(delta: float) -> void:
	var at := _clip_time()
	if at < SPRAY.x or at > SPRAY.y or not _due(delta, 0.04):
		return
	var sweep := lerpf(0.75, -0.75, clampf((at - SPRAY.x - 0.08) / (SPRAY.y - SPRAY.x - 0.2), 0.0, 1.0))
	var way := _ahead().rotated(Vector3.UP, sweep)
	var mouth := _bone("Head", Vector3(0.0, 2.6, 1.2)) + way * 0.5 * _size
	_jet(mouth, (way + Vector3.UP * 0.2).normalized(), 16, 8.0, 14.0, 11.0)

