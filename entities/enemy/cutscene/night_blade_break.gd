extends "res://entities/enemy/cutscene/campaign_break_fx.gd"
## Dạ Đao: night closes in round it as it winds itself up to one side, one blade over its head and one
## trailing; then it goes round with both out flat, twice, cutting its own armour off and the night
## with it, and stops dead with one blade levelled at the lens.

const STYLE := &"night_blade"
const BURST := 1.7
## How black it gets beyond the dome, and the dome's radius in metres.
const DARK := 0.9
const DOME_RADIUS := 6.5
## Seconds after the burst: the second cut, and from when to when the day comes back.
const SECOND := 0.18
const DAWN := Vector2(0.45, 1.5)
## Clip seconds it spins.
const SPIN := Vector2(1.18, 2.1)

var _night: StandardMaterial3D
var _glints: Array[MeshInstance3D] = []
var _cut_again := false


static func recipe() -> Dictionary:
	# Wound up to its right: one blade arched over its head, the other trailing low behind.
	var coil := {"Root": Vector3(0, -55, 0), "Torso_Upper": Vector3(10, -24, 0), "Head": Vector3(8, 46, 0),
			"lift": Vector3(0, -0.1, 0),
			"hand.l": Vector3(-0.04, 0.34, 0.12), "elbow.l": Vector3(0.6, 0.7, 0.3), "point.l": Vector3(-0.88, 0.46, -0.1),
			"hand.r": Vector3(-0.4, -0.08, -0.12), "elbow.r": Vector3(-0.5, 0.2, -1), "point.r": Vector3(-0.82, -0.3, -0.5)}
	var tight := coil.merged({"Root": Vector3(0, -82, 0), "Head": Vector3(8, 62, 0), "lift": Vector3(0, -0.13, 0)}, true)
	# Both out flat as it goes round: seven metres of blade.
	var open := Clips.both(Vector3(0.43, 0.02, 0.0), Vector3(0, -0.4, -1), Vector3(1, 0, 0.04))
	open.merge({"Root": Vector3(0, 0, 0), "Head": Vector3(-6, 0, 0), "lift": Vector3(0, -0.03, 0)})
	# Stopped dead, one blade levelled at whoever is watching.
	var level := {"Root": Vector3(0, 720, 0), "Torso_Lower": Vector3(16, 0, 0), "Torso_Upper": Vector3(10, -12, 0),
			"Head": Vector3(-14, 8, 0), "lift": Vector3(0, -0.11, 0),
			"hand.r": Vector3(-0.02, -0.1, 0.42), "elbow.r": Vector3(-1, 0.1, -0.3), "point.r": Vector3(0.05, -0.08, 1.0),
			"hand.l": Vector3(0.38, 0.14, -0.2), "elbow.l": Vector3(0.5, -0.3, -1), "point.l": Vector3(0.6, 0.56, -0.56)}
	return {
		"length": Clips.BREATHED,
		"parts": [
			[Clips.BREATHED, &"runtime/idle", 0.0, 1.0],
		],
		"keys": [[0.0, {}, Clips.SOFT],
				[0.5, coil, Clips.SOFT]]
				+ Clips.shake(0.66, 1.06, 5, coil.merged({"Root": Vector3(0, -68, 0)}, true), tight)
				+ [[1.18, tight, Clips.SOFT],
					[1.36, open.merged({"Root": Vector3(0, -10, 0)}, true), Clips.SNAP],
					[1.72, open.merged({"Root": Vector3(0, 390, 0)}, true), Clips.LINEAR],
					[1.92, open.merged({"Root": Vector3(0, 610, 0)}, true), Clips.LINEAR],
					[2.1, level, Clips.SETTLE],
					[2.34, level.merged({"Head": Vector3(-22, -8, 0), "Torso_Upper": Vector3(2, -16, 0),
						"lift": Vector3(0, -0.07, 0), "hand.r": Vector3(-0.02, -0.04, 0.44)}, true), Clips.SOFT],
					[2.5, {"Root": Vector3(0, 720, 0)}, Clips.SOFT]] + Clips.breaths({"Root": Vector3(0, 720, 0)}),
	}


func _build() -> void:
	# Only the far side of the dome is drawn: the boss stands lit before a wall of night.
	var sphere := SphereMesh.new()
	sphere.radius = DOME_RADIUS * _size
	sphere.height = DOME_RADIUS * 2.0 * _size
	sphere.radial_segments = 24
	sphere.rings = 12
	_night = StandardMaterial3D.new()
	_night.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_night.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_night.cull_mode = BaseMaterial3D.CULL_FRONT
	_night.albedo_color = Color(0.015, 0.008, 0.035, 0.0)
	_night.render_priority = -1
	_add(sphere, _night)
	var edge := SphereMesh.new()
	edge.radius = 0.5
	edge.height = 1.0
	edge.radial_segments = 8
	edge.rings = 4
	var light := _glow(_color.lerp(Color.WHITE, 0.4), false)
	for i in 2:
		var glint := _add(edge, light)
		glint.visible = false
		_glints.append(glint)


func _tick_charge(delta: float) -> void:
	_night.albedo_color.a = DARK * smoothstep(0.02, 0.4, _charge)
	# A glint runs along each blade, brighter as they cross.
	for i in 2:
		var tip := _tip("L" if i == 0 else "R")
		var flare := (0.12 + 0.3 * _charge * _charge) * (0.8 + 0.2 * sin(_time * 24.0 + i * 2.0)) * _size
		_glints[i].visible = _charge > 0.25
		_glints[i].position = tip
		_glints[i].scale = Vector3(flare, flare * 0.35, flare)
	_trail(delta)


## Where a blade ends.
func _tip(side: String) -> Vector3:
	var index := _skeleton.find_bone("Scythe." + side) \
			if is_instance_valid(_skeleton) and _skeleton.is_inside_tree() else -1
	if index < 0:
		return Vector3(2.5 if side == "L" else -2.5, 2.0, 1.0) * _size
	return _skeleton.global_transform * (_skeleton.get_bone_global_pose(index) * Vector3(0.0, 0.58, 0.0)) \
			- global_position


## Sparks off both tips as it goes round; before that, a few dragged off the floor by the low one.
func _trail(delta: float) -> void:
	var at := _clip_time()
	if at > SPIN.x and at < SPIN.y:
		if _due(delta, 0.03):
			for side: String in ["L", "R"]:
				_sparks(_tip(side), 7, 0.12, 0.2, 1.5, 180.0, -2.0)
	elif _charge > 0.3 and at <= SPIN.x and _due(delta, 0.12):
		_sparks(_tip("R"), 5, 0.1, 1.0, 3.0, 60.0, -7.0)


## One of the two cuts: a long crescent across the air in front of it.
func _cut(lean: float) -> void:
	var ahead := _ahead()
	var at := global_position + Vector3.UP * 2.1 * _size + ahead * 0.8 * _size
	Fx.arc(self, at, atan2(ahead.x, ahead.z), 4.2 * _size, _color.lerp(Color.WHITE, 0.3), 190.0, lean, 0.2, 0.36)
	_sparks(at - global_position, 22, 0.4, 5.0, 12.0, 100.0, -9.0)


func _burst() -> void:
	for glint in _glints:
		glint.visible = false
	_cut(0.55)
	Fx.flash(self, global_position + Vector3.UP * 2.2 * _size, _color.lerp(Color.WHITE, 0.6), 3.5 * _size, 0.18)
	var left := _left()
	# The armour goes off in two halves, each way.
	for i in 14:
		var side := 1.0 if i % 2 == 0 else -1.0
		var plate := _chunk(Vector3(0.45, 0.12, 0.34), Color("2b2238"), 0.8)
		(plate.node as Node3D).position = _place(0.0, side * 0.6, 1.0 + 0.2 * float(i % 5))
		_throw(plate, left * side * randf_range(5.0, 9.0) + _ahead() * randf_range(-2.0, 3.0)
				+ Vector3.UP * randf_range(2.0, 6.0))
	_dust(26, 9.0)


func _tick_burst(delta: float) -> void:
	_trail(delta)
	if not _cut_again and _since >= SECOND:
		_cut_again = true
		_cut(-0.55)
		Fx.ring(self, global_position, 6.0 * _size, _color, 0.5)
	_night.albedo_color.a = DARK * (1.0 - smoothstep(DAWN.x, DAWN.y, _since))
