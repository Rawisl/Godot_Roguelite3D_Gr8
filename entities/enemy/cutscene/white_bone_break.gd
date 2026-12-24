extends "res://entities/enemy/cutscene/campaign_break_fx.gd"
## Bạch Cốt comes to pieces and puts itself back: it folds into a heap on the floor with bones shed all
## round it, lies there clattering, then drags them back into itself and stands up taller than before,
## blades to the sky, and throws them off.

const STYLE := &"white_bone"
const BURST := 1.55
const BONES := 18
## Shares of the way to the burst: the bones come off, the heap hits the floor, they start back.
const SHED := 0.24
const DOWN := 0.4
const BACK := 0.72

var _bones: Array[Dictionary] = []
var _clatter := 0.0
var _landed := false


static func recipe() -> Dictionary:
	var jolt := Clips.both(Vector3(0.34, 0.08, 0.06), Vector3(1, -0.4, -0.5), Vector3(0.8, 0.5, 0.2))
	jolt.merge({"Torso_Upper": Vector3(-16, 0, 8), "Head": Vector3(-18, 16, 0), "Jaw": Vector3(24, 0, 0)})
	var sag := Clips.both(Vector3(0.36, -0.14, 0.1), Vector3(1, 0.2, -0.5), Vector3(0.8, -0.4, 0.3))
	sag.merge({"Torso_Upper": Vector3(14, 0, -10), "Head": Vector3(8, -18, 0), "Jaw": Vector3(14, 0, 0)})
	# Come to pieces: the trunk folded to the floor, the blades fallen out flat to either side.
	var heap := Clips.both(Vector3(0.4, -0.22, 0.1), Vector3(0.4, 1, -0.2), Vector3(0.94, -0.16, 0.3))
	heap.merge({"Torso_Lower": Vector3(46, 0, 0), "Torso_Upper": Vector3(40, 0, 0), "Neck": Vector3(24, 0, 0),
			"Head": Vector3(10, 0, 14), "Jaw": Vector3(30, 0, 0), "lift": Vector3(0, -0.13, 0)})
	var twitch := heap.merged({"Head": Vector3(0, 10, -10), "Torso_Upper": Vector3(32, 0, 6),
			"hand.l": Vector3(0.36, -0.14, 0.16), "Jaw": Vector3(10, 0, 0)}, true)
	var gather := Clips.both(Vector3(0.3, -0.34, 0.16), Vector3(1, 0.5, -0.3), Vector3(0.5, -0.82, 0.3))
	gather.merge({"Torso_Lower": Vector3(28, 0, 0), "Torso_Upper": Vector3(30, 0, 0), "Neck": Vector3(10, 0, 0),
			"Head": Vector3(24, 0, 0), "lift": Vector3(0, -0.09, 0)})
	# Whole again and taller than it was: blades straight up.
	var reared := Clips.both(Vector3(0.2, 0.38, 0.02), Vector3(1, -0.2, -0.5), Vector3(0.34, 0.94, 0.0))
	reared.merge({"Torso_Lower": Vector3(-28, 0, 0), "Torso_Upper": Vector3(-22, 0, 0), "Neck": Vector3(-10, 0, 0),
			"Head": Vector3(-14, 0, 0), "Jaw": Vector3(40, 0, 0), "lift": Vector3(0, 0.07, 0)})
	return {
		"length": Clips.BREATHED,
		"parts": [
			[Clips.BREATHED, &"runtime/idle", 0.0, 1.0],
		],
		"keys": [[0.0, {}, Clips.SOFT],
				[0.16, jolt, Clips.SNAP],
				[0.36, sag, Clips.SOFT],
				[0.62, heap, Clips.SNAP]]
				+ Clips.shake(0.72, 1.1, 5, heap, twitch)
				+ [[1.34, gather, Clips.SOFT],
					[1.58, reared, Clips.SNAP],
					[1.86, reared.merged({"Head": Vector3(-20, 18, 0), "Torso_Upper": Vector3(-24, 8, 0)}, true), Clips.SOFT],
					[2.04, reared.merged({"Head": Vector3(-20, -18, 0), "Torso_Upper": Vector3(-24, -8, 0)}, true), Clips.SOFT],
					[2.18, reared, Clips.SOFT],
					[2.5, {}, Clips.SOFT]] + Clips.breaths({}),
	}


func _build() -> void:
	var bone := Pieces._scene_entry(Pieces.BONE, 0.75)
	var skull := Pieces._scene_entry(Pieces.SKULL, 0.55)
	for i in BONES:
		var entry := skull if i % 6 == 0 and not skull.is_empty() else bone
		var piece := _piece(entry, randf_range(0.75, 1.15)) if not entry.is_empty() \
				else _chunk(Vector3(0.12, 0.6, 0.12), Color("d9d2c0"), 0.0)
		(piece.node as Node3D).visible = false
		# Where it comes to lie.
		var turn := TAU * (i + randf() * 0.6) / BONES
		piece.spot = Vector3(cos(turn), 0.0, sin(turn)) * (1.9 + 0.6 * float(i % 4)) + Vector3.UP * 0.12
		piece.from = Vector3.INF
		_bones.append(piece)


func _exit_tree() -> void:
	if is_instance_valid(_boss):
		_boss.call(&"close_ribs", 0.0)


func _chest_bone() -> Vector3:
	return _bone("Torso_Upper", Vector3(0.0, 1.6, 0.8))


func _tick_charge(delta: float) -> void:
	var chest := _chest_bone()
	for i in _bones.size():
		var piece := _bones[i]
		var node := piece.node as Node3D
		var spot: Vector3 = (piece.spot as Vector3) * _size
		var off := clampf((_charge - SHED - 0.006 * i) / (DOWN - SHED), 0.0, 1.0)
		var home := smoothstep(0.0, 1.0, clampf((_charge - BACK - 0.008 * i) / (0.97 - BACK - 0.008 * BONES), 0.0, 1.0))
		node.visible = off > 0.0
		if off <= 0.0:
			continue
		if not (piece.from as Vector3).is_finite():
			piece.from = chest
		var at: Vector3 = (piece.from as Vector3).lerp(spot, off) + Vector3.UP * sin(off * PI) * 1.2 * _size
		# Lying there they rattle harder the nearer the call.
		var rattle := clampf((_charge - DOWN) / (BACK - DOWN), 0.0, 1.0)
		if off >= 1.0 and home <= 0.0:
			at.y += absf(sin(_time * (17.0 + float(i % 5) * 3.0) + i)) * 0.3 * rattle * rattle * _size
		at = at.lerp(chest, home) + Vector3.UP * sin(home * PI) * (1.0 + 0.3 * float(i % 4)) * _size
		node.position = at
		var turning := off * 3.0 + home * 6.0 + rattle * sin(_time * 21.0 + i) * 0.25
		node.rotation = (piece.spin as Vector3) * turning
		node.scale = Vector3.ONE * piece.size * _size
	if not _landed and _charge >= DOWN:
		_landed = true
		_dust(26, 7.0)
		Fx.ring(self, global_position, 4.0 * _size, _color, 0.4)
	_clatter += delta * (7.0 + 30.0 * _charge)
	var shut := sin(_clatter) > 0.2 and _charge > DOWN
	_boss.call(&"close_ribs", 1.0 if shut else 0.0)
	if _charge > BACK and _due(delta, 0.1):
		_sparks(chest, 8, 0.3, 1.0, 3.5, 180.0, -5.0)


func _burst() -> void:
	_boss.call(&"close_ribs", 0.0)
	var chest := _chest_bone()
	for piece in _bones:
		var turn := atan2((piece.spot as Vector3).z, (piece.spot as Vector3).x)
		(piece.node as Node3D).position = chest
		_throw(piece, Vector3(cos(turn), 0.0, sin(turn)) * randf_range(7.0, 11.0) + Vector3.UP * randf_range(2.0, 8.0))
	Fx.flash(self, global_position + chest, _color.lerp(Color.WHITE, 0.35), 4.5 * _size, 0.3)
	Fx.ring(self, global_position, 6.0 * _size, _color, 0.5)
	_sparks(chest, 40, 0.5, 4.0, 11.0, 160.0, -7.0)
	_dust(34, 10.0)
