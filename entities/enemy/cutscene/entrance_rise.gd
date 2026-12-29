extends "res://entities/enemy/cutscene/campaign_break_fx.gd"
## An entrance out of the ground: the floor splits and shakes, the boss shoots up through it nose to
## the sky, screams there, and comes down flat with a second shock.

const LAND := 0.75
## When it is down on the floor.
const DOWN := 1.42
const DEPTH := 7.0

var _ground: ShaderMaterial
var _lumps: Array[Dictionary] = []
var _is_down := false


static func recipe() -> Dictionary:
	var coiled := Clips.both(Vector3(0.24, 0.3, 0.2), Vector3(1, -0.2, -0.5), Vector3(0.12, 0.98, 0.2))
	coiled.merge({"Torso_Upper": Vector3(-6, 0, 0), "Head": Vector3(-20, 0, 0)})
	var scream := Clips.both(Vector3(0.44, 0.22, 0.02), Vector3(1, -0.3, -0.5), Vector3(0.8, 0.6, 0.0))
	scream.merge({"Torso_Upper": Vector3(8, 0, 0), "Neck": Vector3(14, 0, 0), "Head": Vector3(22, 0, 0), "Jaw": Vector3(42, 0, 0)})
	var struck := Clips.both(Vector3(0.36, -0.2, 0.2), Vector3(1, 0.3, -0.4), Vector3(0.5, -0.5, 0.7))
	struck.merge({"Torso_Upper": Vector3(14, 0, 0), "Head": Vector3(-14, 0, 0), "Jaw": Vector3(26, 0, 0), "lift": Vector3(0, -0.06, 0)})
	return {
		"length": 2.6,
		"parts": [[2.6, &"runtime/idle", 0.0, 1.0]],
		"keys": [[0.0, coiled, Clips.SOFT], [LAND, coiled, Clips.SOFT],
				[0.92, scream, Clips.SNAP],
				[1.02, scream.merged({"Head": Vector3(22, 16, 0), "Torso_Upper": Vector3(8, 6, 0)}, true), Clips.SOFT],
				[1.12, scream.merged({"Head": Vector3(22, -16, 0), "Torso_Upper": Vector3(8, -6, 0)}, true), Clips.SOFT],
				[1.24, scream, Clips.SOFT],
				[DOWN, struck, Clips.SNAP],
				[1.6, struck, Clips.SOFT],
				[2.1, {}, Clips.SOFT], [2.6, {}, Clips.SOFT]],
	}


static func place(t: float) -> Transform3D:
	var out := clampf((t - LAND + 0.13) / 0.3, 0.0, 1.0)
	var up := 1.0 - pow(1.0 - out, 3.0)
	var fall := clampf((t - 1.2) / (DOWN - 1.2), 0.0, 1.0)
	fall *= fall
	var pitch := lerpf(-1.25, -0.95, up) * (1.0 - fall)
	return Transform3D(Basis(Vector3.RIGHT, pitch), Vector3(0.0, -DEPTH * (1.0 - up) + 0.5 * up * (1.0 - fall), 0.0))


func _build() -> void:
	_ground = _floor(15.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	var kit := Pieces.kit(&"golem", _boss, _color)
	var count := 9 if lean else 16
	for i in count:
		var lump := _piece(kit[i % kit.size()], randf_range(0.8, 1.5))
		var turn := TAU * (i + randf() * 0.5) / count
		lump.at = Vector3(cos(turn), 0.0, sin(turn)) * randf_range(1.0, 2.1) * _size
		(lump.node as Node3D).visible = false
		_lumps.append(lump)


func _tick_charge(delta: float) -> void:
	_ground.set_shader_parameter(&"reach", 0.75 * _charge)
	_ground.set_shader_parameter(&"strength", 0.9 * _charge)
	# The floor heaves up into a mound that will not lie still.
	for i in _lumps.size():
		var lump := _lumps[i]
		var node := lump.node as Node3D
		var heave := _charge * _charge * (0.55 + 0.25 * sin(_time * 34.0 + i * 1.7))
		node.visible = _charge > 0.1
		node.scale = Vector3.ONE * lump.size * _size
		node.position = (lump.at as Vector3) + Vector3.UP * (heave - 0.4) * _size
	if _due(delta, 0.1):
		_sparks(Vector3.UP * 0.2, 8, 1.8, 2.0, 5.0 + 4.0 * _charge, 40.0, -8.0)


func _burst() -> void:
	Fx.flash(self, global_position + Vector3.UP * 0.8, _color.lerp(Color.WHITE, 0.5), 5.0 * _size, 0.25)
	Fx.ring(self, global_position, 6.0 * _size, _color, 0.5)
	for lump in _lumps:
		var out := (lump.at as Vector3).normalized()
		_throw(lump, out * randf_range(4.0, 8.0) + Vector3.UP * randf_range(6.0, 12.0))
	_scatter(14, Vector3.UP * 0.3, Vector3(0.24, 0.16, 0.2), Color("6b5f55"), 6.0, 10.0, 0.1)
	_dust(40, 9.0)


func _tick_burst(_delta: float) -> void:
	_light.light_energy *= 0.4
	var wave := _out(0.5)
	_ground.set_shader_parameter(&"reach", 0.75 + 0.25 * wave)
	_ground.set_shader_parameter(&"wave", wave if _since < 0.5 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(2.0 - _since * 0.9, 0.0, 1.0))
	if not _is_down and _since >= DOWN - LAND:
		_is_down = true
		Fx.ring(self, global_position + _ahead() * 1.5 * _size, 8.0 * _size, _color.lerp(Color.WHITE, 0.3), 0.5)
		_dust(44, 12.0)
