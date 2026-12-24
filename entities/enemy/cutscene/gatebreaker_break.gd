extends "res://entities/enemy/cutscene/campaign_break_fx.gd"
## Phá Thành: he hoists the maul over his head, holds it shaking, and drives it into the ground; a
## seam of stone bursts up out of the floor ahead of him. He leans on the blow a moment, then drags the
## maul out, holds it high over him and bellows, and brings it down to stand.

const STYLE := &"gatebreaker"
const BURST := 1.55
## The seam: stones, metres between them, and seconds from one to the next.
const STONES := 9
const SPACING := 0.85
const RUN := 0.035
## Metres ahead of the boss that the maul comes down.
const BLOW := 3.0

var _ground: ShaderMaterial
var _seam: Array[Dictionary] = []
var _pebbles: Array[Dictionary] = []
var _blow := Vector3.ZERO
var _hit: Vector3


static func recipe() -> Dictionary:
	var pressed := {"chest": Vector3(12, 0, 0), "head": Vector3(8, 0, 0)}
	# The maul high in the right fist, the left clenched back by his hip.
	var aloft := {"chest": Vector3(-20, 8, 0), "head": Vector3(-28, 0, 0),
			"hand.r": Vector3(-0.3, 1.05, 0.25), "elbow.r": Vector3(-1, 0.1, -0.2), "point.r": Vector3(0.1, 0.95, -0.3),
			"hand.l": Vector3(0.3, -0.85, -0.3), "elbow.l": Vector3(1, 0, -1)}
	# Dragged out of the floor, and let down again: the head of it stays in sight both ways.
	var drag := {"chest": Vector3(6, 10, 0), "head": Vector3(2, 0, 0),
			"hand.r": Vector3(-0.35, -0.3, 1.0), "elbow.r": Vector3(-1, -0.2, -0.3), "point.r": Vector3(-0.25, 0.2, 1)}
	var lower := {"chest": Vector3(-6, 4, 0), "head": Vector3(-8, 0, 0),
			"hand.r": Vector3(-0.45, 0.05, 0.75), "elbow.r": Vector3(-1, -0.2, -0.3), "point.r": Vector3(0, 0.75, 0.65),
			"hand.l": Vector3(0.3, -0.9, -0.1), "elbow.l": Vector3(1, 0, -1)}
	return {
		# Lasts until the camera has gone back, so he is never left standing on its last frame.
		"length": 2.9,
		"parts": [
			[0.35, &"melee/Melee_2H_Idle", 0.0, 0.3],
			[1.05, &"melee/Melee_2H_Slam", 0.05, 0.6],
			[1.38, &"melee/Melee_2H_Slam", 0.6, 0.66],
			[1.55, &"melee/Melee_2H_Slam", 0.7, 1.0],
			[1.82, &"melee/Melee_2H_Slam", 1.0, 1.5],
			[2.3, &"melee/Melee_2H_Slam", 1.9, 2.5],
			[2.9, &"general/Idle_A", 0.0, 0.6],
		],
		"keys": [[0.0, {}, Clips.SOFT],
				[0.35, {"chest": Vector3(14, 0, 0), "head": Vector3(10, 0, 0), "lift": Vector3(0, -0.14, 0)}, Clips.SOFT]]
				+ Clips.shake(1.05, 1.38, 6,
						{"chest": Vector3(-14, 3, 0), "head": Vector3(-10, 0, 0)},
						{"chest": Vector3(-10, -3, 0), "head": Vector3(-13, 0, 0)})
				+ [[1.55, pressed, Clips.SNAP],
					[1.68, {"chest": Vector3(19, 0, 0), "head": Vector3(14, 0, 0), "lift": Vector3(0, -0.06, 0)}, Clips.SETTLE],
					[1.82, pressed, Clips.SOFT],
					[2.02, drag, Clips.SOFT],
					[2.3, aloft, Clips.SOFT],
					[2.4, aloft.merged({"chest": Vector3(-23, 11, 0), "head": Vector3(-31, 7, 0),
							"hand.r": Vector3(-0.32, 1.1, 0.22)}, true), Clips.SOFT],
					[2.5, aloft.merged({"chest": Vector3(-21, 5, 0), "head": Vector3(-29, -7, 0)}, true), Clips.SOFT],
					[2.7, lower, Clips.SOFT],
					[2.9, {}, Clips.SOFT]],
	}


func _build() -> void:
	_ground = _floor(13.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	var kit := Pieces.kit(&"golem", _boss, _color)
	for i in 14:
		var pebble := _piece(kit[kit.size() - 1 - i % 2], randf_range(0.25, 0.55))
		var turn := randf() * TAU
		pebble.at = Vector3(cos(turn), 0.0, sin(turn)) * randf_range(1.2, 3.6) * _size
		(pebble.node as Node3D).visible = false
		_pebbles.append(pebble)
	for i in STONES:
		var stone := _piece(kit[i % mini(4, kit.size())], 1.0, Vector3(0.9, randf_range(1.6, 2.6), 0.9))
		(stone.node as Node3D).visible = false
		_seam.append(stone)


func _tick_charge(delta: float) -> void:
	_ground.set_shader_parameter(&"reach", 0.35 * _charge)
	_ground.set_shader_parameter(&"strength", 0.6 * _charge)
	# The ground shivers under the raised maul: pebbles hop higher and higher.
	for i in _pebbles.size():
		var pebble := _pebbles[i]
		var node := pebble.node as Node3D
		var hop := absf(sin(_time * (8.0 + i % 4) + i)) * 0.8 * _charge * _charge
		node.visible = _charge > 0.15
		node.scale = Vector3.ONE * pebble.size * _size
		node.position = (pebble.at as Vector3) + Vector3.UP * (0.1 + hop) * _size
	if _charge > 0.55 and _due(delta, 0.16):
		_sparks(_bone("handslot.r", Vector3(0.0, 4.2, 0.2)), 6, 0.3, 0.5, 2.0, 60.0, -3.0)


func _burst() -> void:
	_hit = _ahead()
	_blow = _hit * BLOW * _size
	Fx.flash(self, global_position + _blow + Vector3.UP * 0.5, _color.lerp(Color.WHITE, 0.5), 4.0 * _size, 0.25)
	Fx.ring(self, global_position + _blow, 5.5 * _size, _color, 0.5)
	for pebble in _pebbles:
		_throw(pebble, (pebble.at as Vector3).normalized() * randf_range(3.0, 7.0) + Vector3.UP * randf_range(4.0, 9.0))
	_scatter(10, _blow + Vector3.UP * 0.3, Vector3(0.45, 0.3, 0.4), Color("6b5f55"), 7.0, 8.0, 0.1)
	_dust(44, 11.0)


func _tick_burst(_delta: float) -> void:
	var wave := _out(0.5)
	_ground.set_shader_parameter(&"reach", 0.35 + 0.65 * wave)
	_ground.set_shader_parameter(&"wave", wave if _since < 0.5 else -1.0)
	_ground.set_shader_parameter(&"strength", clampf(1.8 - _since * 0.9, 0.0, 1.0))
	# The seam runs out ahead from the blow, one stone after another, then sinks.
	for i in _seam.size():
		var stone := _seam[i]
		var since := _since - RUN * i
		if since < 0.0:
			continue
		var node := stone.node as Node3D
		var up := _pop(since / 0.12) - smoothstep(0.9, 1.6, since)
		node.visible = up > 0.01
		node.scale = (stone.shape as Vector3) * _size * (1.0 - 0.05 * i)
		var side := _left() * (0.22 if i % 2 == 0 else -0.22)
		node.position = _blow + (_hit * SPACING * i + side) * _size + Vector3.UP * (up - 1.0) * 1.3 * _size
		node.rotation = Vector3(0.0, float(i) * 1.9, 0.18 if i % 2 == 0 else -0.18)
