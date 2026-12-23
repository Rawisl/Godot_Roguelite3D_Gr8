extends "res://levels/cave/enemies/break_fx.gd"
## Khiên Mộ: it raises a wall and breaks it. Pieces of shield lift off the floor into a ring that
## spins round it and closes in; at the burst two great hoops of gold ring out at the lens, one for
## each clap of its shields, and the wall flies apart like thrown blades.

const WALL := 14
## Seconds between its first clap and its second, as the break clip has them.
const SECOND_CLAP := 0.34

var _wall: Array[Dictionary] = []
var _hoops: Array[Dictionary] = []
var _spin := 0.0
var _ground: ShaderMaterial
var _second := false


func _build() -> void:
	var kit := Pieces.kit(&"shield", _boss, _color)
	for i in WALL:
		var plate := _piece(kit[i % mini(kit.size(), 5)], 1.0, Vector3.ONE * 1.35)
		plate.turn = TAU * i / WALL
		plate.late = 0.02 + 0.5 * i / WALL
		(plate.node as Node3D).scale = Vector3.ZERO
		_wall.append(plate)
	_ground = _floor(11.0)
	_ground.set_shader_parameter(&"reach", 0.0)


func _tick_charge(delta: float) -> void:
	_spin += delta * (0.5 + 5.0 * _charge * _charge)
	var radius := lerpf(3.8, 2.3, smoothstep(0.3, 1.0, _charge)) * _size
	for i in _wall.size():
		var plate := _wall[i]
		var node := plate.node as Node3D
		var up: float = _pop((_charge - plate.late) / 0.2)
		var turn: float = plate.turn + _spin
		var height := (1.15 + 0.2 * sin(_time * 4.0 + i)) * _size
		node.position = Vector3(cos(turn) * radius, height * maxf(up, 0.0), sin(turn) * radius)
		# Its face outward, as a wall's.
		node.rotation = Vector3(0.0, PI * 0.5 - turn, 0.0)
		node.scale = (plate.shape as Vector3) * _size * maxf(up, 0.0)
	# The circle it stands in, drawn by a ring held still.
	_ground.set_shader_parameter(&"wave", 0.5 if _charge > 0.05 else -1.0)


## A hoop standing up and facing the lens, from the boss's heart.
func _hoop() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.88
	ring.outer_radius = 1.0
	ring.rings = 56
	ring.ring_segments = 4
	var node := _add(ring, _glow(_color.lerp(Color.WHITE, 0.25), false))
	node.position = _chest()
	var camera := get_viewport().get_camera_3d()
	var toward := Vector3.BACK
	if camera != null:
		toward = (camera.global_position - node.global_position).normalized()
	var side := toward.cross(Vector3.UP if absf(toward.y) < 0.99 else Vector3.RIGHT).normalized()
	# A torus lies flat about its own up, so that is pointed at the lens.
	_hoops.append({"node": node, "basis": Basis(side, toward, side.cross(toward)), "when": _since})
	Fx.flash(self, global_position + _chest() + toward * 1.2 * _size, _color.lerp(Color.WHITE, 0.5), 7.0 * _size, 0.22)


func _burst() -> void:
	for plate in _wall:
		var turn: float = plate.turn + _spin
		var out := Vector3(cos(turn), 0.0, sin(turn))
		plate.gravity = 7.0
		# Spinning flat, as a thrown blade.
		plate.spin = Vector3(0.0, 2.6, 0.0)
		_throw(plate, out * randf_range(11.0, 15.0) + out.cross(Vector3.UP) * 4.0 + Vector3.UP * randf_range(0.5, 3.0))
	_hoop()
	_dust(40, 11.0)


func _tick_burst(_delta: float) -> void:
	if not _second and _since >= SECOND_CLAP:
		_second = true
		_hoop()
		_sparks(_chest(), 60, 0.4, 3.0, 8.0, 180.0, -6.0)
	for hoop in _hoops:
		var age: float = _since - hoop.when
		var out := _out(0.5, hoop.when)
		var node := hoop.node as Node3D
		node.basis = (hoop.basis as Basis) * Basis.from_scale(Vector3.ONE * lerpf(0.4, 6.5, out) * _size)
		(node.material_override as StandardMaterial3D).albedo_color.a = clampf(1.0 - age / 0.55, 0.0, 1.0)
	_ground.set_shader_parameter(&"wave", 0.5 + 0.5 * _out(0.4) if _since < 0.4 else -1.0)
