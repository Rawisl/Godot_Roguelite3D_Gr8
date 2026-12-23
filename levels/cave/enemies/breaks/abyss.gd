extends "res://levels/cave/enemies/break_fx.gd"
## Chủ Vực: it drinks the world in. A pool of dark spreads under it and a black star swells over its
## head, pulling stones off the floor into itself; at the burst the star shrinks to a point and then
## blows apart.

const DRAWN := 20
const THROWN := 30
## Seconds the star takes to fall in on itself before it blows.
const IMPLODE := 0.14

var _pool: MeshInstance3D
var _pool_material: StandardMaterial3D
var _rim: MeshInstance3D
var _star: MeshInstance3D
var _halo: MeshInstance3D
var _halo_material: ShaderMaterial
var _drawn: Array[Dictionary] = []
var _kit: Array[Dictionary]
var _blown := false
var _shell: MeshInstance3D
var _ground: ShaderMaterial


func _build() -> void:
	_kit = Pieces.kit(&"abyss", _boss, _color)
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 40
	disc.rings = 1
	_pool_material = StandardMaterial3D.new()
	_pool_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pool_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pool_material.albedo_color = Color(0.03, 0.0, 0.07, 0.85)
	_pool = _add(disc, _pool_material)
	_pool.position.y = 0.04
	var lip := TorusMesh.new()
	lip.inner_radius = 0.94
	lip.outer_radius = 1.04
	lip.rings = 48
	lip.ring_segments = 4
	_rim = _add(lip, _glow(_color, false))
	_rim.position.y = 0.08
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.02, 0.0, 0.05)
	_star = _add(ball, black)
	_halo_material = _shader(DOME)
	_halo = _add(ball, _halo_material)
	_star.scale = Vector3.ZERO
	_halo.scale = Vector3.ZERO
	for i in DRAWN:
		var stone := _piece(_kit[i % _kit.size()], randf_range(0.6, 1.2))
		stone.turn = TAU * i / DRAWN + randf_range(-0.2, 0.2)
		stone.radius = randf_range(4.0, 7.5)
		stone.phase = randf()
		(stone.node as Node3D).scale = Vector3.ZERO
		_drawn.append(stone)


## Over its head, where the star hangs.
func _heart() -> Vector3:
	return Vector3.UP * 5.0 * _size


func _tick_charge(_delta: float) -> void:
	var spread := (1.0 + 4.6 * smoothstep(0.0, 1.0, _charge)) * _size
	_pool.scale = Vector3(spread, 1.0, spread)
	_rim.scale = Vector3(spread, 1.0, spread) * (1.0 + 0.03 * sin(_time * 11.0))
	var swell := (0.1 + 0.75 * _charge) * _size * (1.0 + 0.05 * sin(_time * (10.0 + 20.0 * _charge)))
	_star.position = _heart()
	_halo.position = _heart()
	_star.scale = Vector3.ONE * swell
	_halo.scale = Vector3.ONE * swell * 1.45
	for stone in _drawn:
		var node := stone.node as Node3D
		# Round and in, faster as it goes, and gone into the star.
		var u := fposmod(_time * (0.45 + 0.55 * _charge) + stone.phase, 1.0)
		var near := u * u
		var turn: float = stone.turn + u * 2.6
		var floor_at: Vector3 = Vector3(cos(turn), 0.05, sin(turn)) * stone.radius * _size
		node.position = floor_at.lerp(_heart(), near)
		node.rotation = (stone.spin as Vector3) * u * 9.0
		node.scale = Vector3.ONE * stone.size * _size * clampf(u * 5.0, 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, u)) \
				* clampf(_charge * 4.0, 0.0, 1.0)


func _burst() -> void:
	for stone in _drawn:
		(stone.node as Node3D).visible = false


func _blow() -> void:
	_blown = true
	for i in THROWN:
		var stone := _piece(_kit[i % _kit.size()], randf_range(0.5, 1.4))
		(stone.node as Node3D).position = _heart()
		var turn := TAU * i / THROWN + randf_range(-0.2, 0.2)
		_throw(stone, Vector3(cos(turn), randf_range(-0.3, 0.9), sin(turn)).normalized() * randf_range(8.0, 15.0))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 36
	ball.rings = 18
	_shell = _add(ball, _shader(DOME))
	_shell.position = _heart()
	_ground = _floor(20.0)
	_ground.set_shader_parameter(&"strength", 0.0)
	_sparks(_heart(), 110, 0.6, 4.0, 11.0, 180.0, -3.0)


func _tick_burst(_delta: float) -> void:
	if not _blown:
		var fall := clampf(1.0 - _since / IMPLODE, 0.0, 1.0)
		_star.scale = Vector3.ONE * 0.85 * fall * _size
		_halo.scale = Vector3.ONE * 2.2 * fall * _size
		if _since >= IMPLODE:
			_blow()
		return
	var out := _out(0.6, IMPLODE)
	_shell.scale = Vector3.ONE * lerpf(0.5, 8.5, out) * _size
	(_shell.material_override as ShaderMaterial).set_shader_parameter(&"strength",
			clampf(1.0 - (_since - IMPLODE) / 0.65, 0.0, 1.0))
	_ground.set_shader_parameter(&"wave", out if _since < 0.75 else -1.0)
	var drain := 1.0 - smoothstep(0.3, 1.2, _since)
	_pool_material.albedo_color.a = 0.85 * drain
	(_rim.material_override as StandardMaterial3D).albedo_color.a = drain
	var wide := (5.6 + 2.5 * out) * _size
	_rim.scale = Vector3(wide, 1.0, wide)
