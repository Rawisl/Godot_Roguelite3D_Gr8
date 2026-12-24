extends "res://entities/enemy/cutscene/campaign_break_fx.gd"
## Thiết Bích: he braces behind the gate while light splits it from inside, crack after crack; then
## he throws it off his arm and it bursts toward the lens.

const STYLE := &"iron_wall"
const BURST := 1.6
const CRACKS := 7
## Each crack's bends, and how far it reaches from the middle of the gate, metres.
const BENDS := 3
const REACH := 1.5

var _cracks: Array[Node3D] = []
## Each crack's path on the face of the gate: points in (across, up) metres from its middle.
var _paths: Array[PackedVector2Array] = []


static func recipe() -> Dictionary:
	return {
		"parts": [
			[0.3, &"melee/Melee_Blocking", 0.0, 0.1],
			[1.42, &"melee/Melee_Blocking", 0.1, 1.0],
			[1.62, &"melee/Melee_Block_Attack", 0.0, 0.45],
			[2.1, &"melee/Melee_Block_Attack", 0.45, 0.6],
			[2.5, &"general/Idle_A", 0.0, 0.4],
		],
		"keys": [[0.0, {}, Clips.SOFT],
				[0.3, {"chest": Vector3(16, 0, 0), "head": Vector3(10, 0, 0), "lift": Vector3(0, -0.2, 0)}, Clips.SOFT]]
				+ Clips.shake(0.45, 1.35, 12,
						{"chest": Vector3(19, 2, 0), "head": Vector3(12, 0, 0), "lift": Vector3(0.02, -0.25, 0)},
						{"chest": Vector3(15, -2, 0), "head": Vector3(8, 0, 0), "lift": Vector3(-0.02, -0.22, 0)})
				+ [[1.44, {"chest": Vector3(26, 0, 0), "head": Vector3(16, 0, 0), "lift": Vector3(0, -0.34, 0)}, Clips.SOFT],
					[1.6, {"chest": Vector3(-24, 0, 0), "head": Vector3(-18, 0, 0), "upperarm.l": Vector3(0, 25, 30),
							"upperarm.r": Vector3(0, -20, -35)}, Clips.SNAP],
					[2.0, {"chest": Vector3(-20, 0, 0), "head": Vector3(-24, 0, 0), "upperarm.l": Vector3(0, 15, 24),
							"upperarm.r": Vector3(0, -12, -28)}, Clips.SOFT],
					[2.22, {"chest": Vector3(6, 0, 0), "head": Vector3(8, 14, 0)}, Clips.SOFT],
					[2.36, {"chest": Vector3(6, 0, 0), "head": Vector3(8, -14, 0)}, Clips.SOFT],
					[2.5, {}, Clips.SOFT]],
	}


func _build() -> void:
	var light := _glow(_color.lerp(Color.WHITE, 0.35))
	for i in CRACKS:
		var turn := TAU * (i + randf_range(-0.25, 0.25)) / CRACKS
		var path := PackedVector2Array([Vector2.ZERO])
		for bend in BENDS:
			var share := float(bend + 1) / BENDS
			var at := turn + randf_range(-0.45, 0.45)
			path.append(Vector2(cos(at) * 0.75, sin(at)) * REACH * share)
		_paths.append(path)
		for bend in BENDS:
			var beam := _add(_beam_mesh(), light)
			beam.visible = false
			_cracks.append(beam)


## The middle of the gate's face, from this node.
func _gate() -> Vector3:
	return _bone("handslot.l", Vector3(0.4, 1.9, 1.4)) + _ahead() * 0.45 * _size


func _tick_charge(delta: float) -> void:
	var middle := _gate()
	var across := _left() * _size
	for i in CRACKS:
		# Each crack starts after the one before and runs out from the middle.
		var run := clampf((_charge - 0.08 - 0.1 * i) / 0.22, 0.0, 1.0) * BENDS
		for bend in BENDS:
			var share := clampf(run - bend, 0.0, 1.0)
			var a := _paths[i][bend]
			var b := a.lerp(_paths[i][bend + 1], share)
			var from := middle + across * a.x + Vector3.UP * a.y * _size
			var to := middle + across * b.x + Vector3.UP * b.y * _size
			var width := (0.1 + 0.08 * _charge + 0.02 * sin(_time * 30.0 + i)) * (1.0 - 0.25 * bend) * _size
			_lay(_cracks[i * BENDS + bend], from, to, width if share > 0.0 else 0.0)
	if _charge > 0.45 and _due(delta, 0.14):
		_sparks(middle, 5, 0.8, 1.0, 3.5, 80.0, -6.0)


func _burst() -> void:
	for beam in _cracks:
		beam.visible = false
	var at := _gate()
	var ahead := _ahead()
	Fx.flash(self, global_position + at, _color.lerp(Color.WHITE, 0.6), 4.5 * _size, 0.22)
	Fx.ring(self, global_position, 6.0 * _size, _color, 0.45)
	Fx.arc(self, global_position + at, atan2(ahead.x, ahead.z), 2.6 * _size, _color, 200.0, 0.0, 0.5, 0.3)
	# Iron straps and planks, mostly toward whoever is looking.
	for i in 14:
		var iron := i % 3 == 0
		var piece := _chunk(Vector3(0.6, 0.09, 0.09) if iron else Vector3(0.14, 0.5, 0.09),
				Color("8d93a0") if iron else Color("7a5a3a"), 0.8 if iron else 0.0)
		(piece.node as Node3D).position = at
		_throw(piece, ahead * randf_range(3.0, 9.0) + _left() * randf_range(-6.0, 6.0) + Vector3.UP * randf_range(1.0, 7.0))
	_sparks(at, 30, 0.4, 5.0, 12.0, 120.0, -12.0)
	_dust(34, 10.0)
