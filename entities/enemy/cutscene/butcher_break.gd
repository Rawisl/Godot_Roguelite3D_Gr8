extends "res://entities/enemy/cutscene/campaign_break_fx.gd"
## Đồ Tể, in three things done one after another: it swings the axe back and hurls it away, where it
## stands in the ground as it will for the rest of the fight; takes its straps in both fists and
## tears the armour off itself; and drops its head like a bull.

const STYLE := &"butcher"
const BURST := 1.72
## Clip seconds: when the axe leaves its hand, and when both fists have the straps.
const THROW := 0.74
const GRIP := 1.34
## Seconds after the throw: the view goes to the axe, and comes back.
const AWAY := Vector2(0.02, 0.28)
const BACK := Vector2(0.85, 1.15)
## How much of the way to the axe the view goes.
const FOLLOW := 0.8
## When the thrown axe is in the floor (BulwarkGear.THROW_TIME).
const LANDS := 0.7

var _plates: Array[Dictionary] = []
## When the axe was let go, on this effect's clock; below zero, not yet.
var _thrown := -1.0
var _landed := false


static func recipe() -> Dictionary:
	# The axe arm back and high, the free arm pointing the way it will go.
	var wound := {"chest": Vector3(-10, -48, 0), "head": Vector3(0, 26, 0), "lift": Vector3(0, -0.08, 0),
			"hand.r": Vector3(-0.45, 0.9, -0.75), "elbow.r": Vector3(-1, 0.2, -0.2), "point.r": Vector3(-0.2, 0.55, -0.8),
			"hand.l": Vector3(0.15, 0.05, 1.2), "elbow.l": Vector3(1, -0.5, 0)}
	# Across the body and let go.
	var thrown := {"chest": Vector3(18, 38, 0), "head": Vector3(-4, 4, 0), "lift": Vector3(0, -0.12, 0),
			"hand.r": Vector3(0.75, 0.2, 1.1), "elbow.r": Vector3(-0.3, 0.7, 0.2), "point.r": Vector3(0.75, 0.0, 0.65),
			"hand.l": Vector3(0.6, -0.5, -0.8), "elbow.l": Vector3(1, 0, -0.5)}
	var after := {"chest": Vector3(24, 46, 0), "head": Vector3(-8, 12, 0), "lift": Vector3(0, -0.12, 0),
			"hand.r": Vector3(1.1, -0.55, 0.7), "elbow.r": Vector3(-0.3, 0.5, 0.6), "point.r": Vector3(0.9, -0.4, 0.2),
			"hand.l": Vector3(0.55, -0.55, -0.85), "elbow.l": Vector3(1, 0, -0.5)}
	# Both fists in the straps across his chest.
	var grip := Clips.both(Vector3(-0.66, -0.52, 0.66), Vector3(1, -0.2, -0.2))
	grip.merge({"chest": Vector3(22, 0, 0), "head": Vector3(18, 0, 0), "lift": Vector3(0, -0.1, 0)})
	var pull := Clips.both(Vector3(-0.56, -0.56, 0.74), Vector3(1, -0.1, -0.1))
	pull.merge({"chest": Vector3(28, 7, 0), "head": Vector3(10, 0, 0), "lift": Vector3(0.03, -0.13, 0)})
	var drag := Clips.both(Vector3(-0.62, -0.5, 0.7), Vector3(1, -0.3, -0.3))
	drag.merge({"chest": Vector3(20, -7, 0), "head": Vector3(14, 0, 0), "lift": Vector3(-0.03, -0.11, 0)})
	# And tears them apart.
	var torn := Clips.both(Vector3(1.28, 0.18, 0.12), Vector3(0.2, -1, -0.4))
	torn.merge({"chest": Vector3(-28, 0, 0), "head": Vector3(-30, 0, 0), "lift": Vector3(0, 0.06, 0)})
	var roar := Clips.both(Vector3(0.95, -0.55, 0.5), Vector3(1, 0, -0.6))
	roar.merge({"chest": Vector3(-20, 0, 0), "head": Vector3(-30, 16, 0)})
	# Head down, fists back: a bull about to go.
	var bull := Clips.both(Vector3(0.55, -0.92, -0.4), Vector3(1, 0.2, -1))
	bull.merge({"spine": Vector3(10, 0, 0), "chest": Vector3(34, 0, 0), "head": Vector3(-20, 0, 0),
			"lift": Vector3(0, -0.18, 0)})
	return {
		"parts": [
			[0.76, &"melee/Melee_2H_Idle", 0.0, 0.4],
			[2.5, &"general/Idle_A", 0.0, 0.98],
		],
		"keys": [[0.0, {}, Clips.SOFT],
				[0.46, wound, Clips.SOFT],
				[0.62, wound.merged({"chest": Vector3(-12, -56, 0)}, true), Clips.SOFT],
				[0.76, thrown, Clips.SNAP],
				[0.94, after, Clips.SOFT],
				[1.14, after.merged({"chest": Vector3(14, 38, 0), "head": Vector3(-18, 20, 0),
						"lift": Vector3(0, -0.07, 0)}, true), Clips.SOFT],
				[1.34, grip, Clips.SOFT]]
				+ Clips.shake(1.42, 1.62, 6, pull, drag)
				+ [[1.72, torn, Clips.SNAP],
					[1.92, roar, Clips.SOFT],
					[2.1, roar.merged({"head": Vector3(-30, -16, 0)}, true), Clips.SOFT],
					[2.34, bull, Clips.SOFT],
					[2.5, {}, Clips.SOFT]],
	}


func look(at: Vector3, _since_burst: float) -> Vector3:
	if _thrown < 0.0 or not is_instance_valid(_boss):
		return at
	var axe: Vector3 = _boss.call(&"thrown_axe_at")
	if not axe.is_finite():
		return at
	var gone := _time - _thrown
	var share := smoothstep(AWAY.x, AWAY.y, gone) * (1.0 - smoothstep(BACK.x, BACK.y, gone))
	return at.lerp(axe, FOLLOW * share)


func _build() -> void:
	for i in 12:
		var plate := _chunk(Vector3(0.46, 0.34, 0.1), Color("7b4a42"), 0.7)
		var turn := TAU * i / 12.0
		plate.at = Vector3(cos(turn) * 0.82, 1.0 + 0.3 * float(i % 3), sin(turn) * 0.82)
		_plates.append(plate)


func _tick_charge(delta: float) -> void:
	if _thrown < 0.0 and _charge >= THROW / BURST:
		_thrown = _time
		_boss.call(&"throw_axe_now")
		_sparks(_bone("hand.r", Vector3(0.0, 2.1, 1.2)), 16, 0.2, 3.0, 9.0, 100.0, -9.0)
	_land()
	# With its fists in the straps the plates start off it, further at every heave.
	var grip := clampf((_charge - GRIP / BURST) / (1.0 - GRIP / BURST), 0.0, 1.0)
	for i in _plates.size():
		var plate := _plates[i]
		var node := plate.node as Node3D
		var loose := clampf(grip * 2.2 - 0.09 * i, 0.0, 1.0)
		var shake := Vector3(sin(_time * 43.0 + i), sin(_time * 37.0 + i * 2.0), sin(_time * 51.0 + i * 3.0)) * 0.06 * grip
		node.visible = loose > 0.0
		node.position = (plate.at as Vector3) * _size * Vector3(1.0 + 0.3 * grip, 1.0, 1.0 + 0.3 * grip) + shake
		node.rotation = Vector3(shake.y * 3.0, -atan2(plate.at.z, plate.at.x) + PI * 0.5, shake.x * 3.0)
		node.scale = Vector3.ONE * _size * loose
	if grip > 0.0 and _due(delta, 0.11):
		_sparks(_bone("chest", Vector3(0.0, 1.5, 0.3)), 7, 0.6, 1.5, 4.5, 180.0, -6.0)


## The axe comes down where it will stay.
func _land() -> void:
	if _landed or _thrown < 0.0 or _time - _thrown < LANDS or not is_instance_valid(_boss):
		return
	_landed = true
	var axe: Vector3 = _boss.call(&"thrown_axe_at")
	if axe.is_finite():
		var foot := Vector3(axe.x, global_position.y, axe.z)
		Fx.ring(self, foot, 3.0 * _size, _color, 0.4)
		_sparks(foot - global_position + Vector3.UP * 0.3, 26, 0.4, 3.0, 9.0, 80.0, -12.0)


func _burst() -> void:
	var left := _left()
	# Torn open down the middle: each half goes the way its fist pulled.
	for i in _plates.size():
		var plate := _plates[i]
		var side := signf((plate.node as Node3D).position.dot(left) + 0.001)
		_throw(plate, left * side * randf_range(7.0, 11.0) + _ahead() * randf_range(-1.0, 3.0)
				+ Vector3.UP * randf_range(1.0, 6.0))
	_scatter(10, _chest(), Vector3(0.2, 0.12, 0.1), Color("4c4a52"), 8.0, 7.0)
	Fx.flash(self, global_position + _chest(), _color.lerp(Color.WHITE, 0.5), 3.6 * _size, 0.2)
	Fx.ring(self, global_position, 5.5 * _size, _color, 0.45)
	_sparks(_chest(), 34, 0.5, 4.0, 11.0, 150.0, -10.0)
	_dust(34, 10.0)


func _tick_burst(_delta: float) -> void:
	_land()
