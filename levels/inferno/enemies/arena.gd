extends Node3D
## The champion's ring of fire. The commander and the champion are kept inside it, every other demon
## outside, until the champion dies or the time runs out. Black fangs of rock burst out round a molten
## line, fire stands between them, and the line cools as the time goes.
## An elite's ring closes in while it burns.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const FLAMES := preload("res://levels/inferno/enemies/fx/fire_wall.gdshader")
const FLOOR := preload("res://levels/inferno/enemies/fx/arena_floor.gdshader")
const Pin := preload("res://levels/inferno/enemies/pin.gd")
const RADIUS := 5.5
const LASTS := 9.0
const WALL := 1.5
const FANGS := 14
## What an elite's ring has closed in to at the end.
const CLOSED_TO := 3.8

var champion: Node3D
var centre := Vector3.ZERO
var radius := RADIUS
var closes_in := false

var _material := ShaderMaterial.new()
var _floor := ShaderMaterial.new()
var _fangs: Array[Node3D] = []
var _age := 0.0
var _pin: Node
var _closed := false
var _struck := 0.0

static var _fang: ArrayMesh


func _ready() -> void:
	add_to_group(&"inferno_arena")
	global_position = centre
	_floor.shader = FLOOR
	_floor.set_shader_parameter(&"edge", 0.9)
	_floor.set_shader_parameter(&"open", 0.05)
	_floor.set_shader_parameter(&"fade", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (RADIUS * 2.0 / 0.9)
	var ground := Fx.Cave._mesh(self, plane, _floor)
	ground.position.y = 0.07
	create_tween().tween_property(_floor, "shader_parameter/open", 1.0, 0.25).set_ease(Tween.EASE_OUT)
	_material.shader = FLAMES
	_material.set_shader_parameter(&"tongues", 90.0)
	_material.set_shader_parameter(&"fade", 1.0)
	_material.set_shader_parameter(&"foot_v", 0.5)
	var tube := CylinderMesh.new()
	tube.top_radius = RADIUS
	tube.bottom_radius = RADIUS
	tube.height = WALL
	tube.cap_top = false
	tube.cap_bottom = false
	tube.radial_segments = 48
	tube.rings = 1
	var wall := Fx.Cave._mesh(self, tube, _material)
	wall.position.y = WALL * 0.5
	wall.scale = Vector3(1.0, 0.05, 1.0)
	wall.create_tween().tween_property(wall, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_raise_fangs()
	var sparks := Fx.rising(0.2, 48, Fx.FIRE, 1.3, 0.14)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_axis = Vector3.UP
	sparks.emission_ring_radius = RADIUS
	sparks.emission_ring_inner_radius = RADIUS - 0.2
	sparks.emission_ring_height = 0.1
	add_child(sparks)
	Fx.ring(get_parent(), centre, RADIUS, Fx.GOLD, 0.45, 0.4)
	var hero: Node3D = champion.hero()
	if hero != null:
		_pin = Pin.new()
		_pin.centre = centre
		_pin.radius = RADIUS - 0.6
		hero.add_child(_pin)
	EventBus.sfx_requested.emit(&"inf_ring", centre, -1)


## Black rock with the fire still in its root, leaning out.
func _raise_fangs() -> void:
	if _fang == null:
		_fang = _fang_mesh()
	var stone := StandardMaterial3D.new()
	stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stone.vertex_color_use_as_albedo = true
	for i in FANGS:
		var turn := TAU * (i + 0.5) / FANGS
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var fang := Fx.Cave._mesh(self, _fang, stone)
		var size := 1.45 if i % 2 == 0 else 1.0
		fang.position = out * (RADIUS + 0.08)
		var lean := Basis(out.cross(Vector3.UP).normalized(), -0.22)
		fang.basis = (lean * Basis(Vector3.UP, randf() * TAU)).scaled(Vector3.ONE * size)
		var full := fang.scale
		fang.scale = full * Vector3(1.0, 0.02, 1.0)
		var tween := fang.create_tween()
		tween.tween_interval(0.02 * i)
		tween.tween_property(fang, "scale", full, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_fangs.append(fang)
		if i % 3 == 0:
			Fx.dust(get_parent(), centre + out * RADIUS, 0.7, 6)
			Fx.rocks(get_parent(), centre + out * RADIUS + Vector3.UP * 0.2, 3, 1.0, 0.2, centre.y)


## A crooked five-sided spike, hot at the foot and dark to the tip, shaded face by face.
static func _fang_mesh() -> ArrayMesh:
	var rings := [[0.0, 0.42, Vector2.ZERO], [0.5, 0.3, Vector2(0.06, -0.02)], [1.15, 0.17, Vector2(-0.02, 0.08)]]
	var tip := Vector3(0.1, 1.9, 0.02)
	var shades := [Color(1.0, 0.55, 0.05), Color(0.62, 0.13, 0.03), Color(0.13, 0.06, 0.065), Color(0.34, 0.18, 0.15)]
	var at := func(ring: int, k: int) -> Vector3:
		var turn := TAU * k / 5.0 + ring * 0.35
		var row: Array = rings[ring]
		return Vector3(cos(turn) * row[1] + row[2].x, row[0], sin(turn) * row[1] + row[2].y)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		# Lit from one side: each face a step lighter or darker than the next.
		var light := 0.72 + 0.5 * absf(2.5 - k) / 2.5
		for ring in 2:
			var low: Color = shades[ring] * (light if ring > 0 else 1.0)
			var high: Color = shades[ring + 1] * light
			for corner: Array in [[ring, k, low], [ring + 1, k, high], [ring + 1, k + 1, high],
					[ring, k, low], [ring + 1, k + 1, high], [ring, k + 1, low]]:
				tool.set_color(Color(corner[2], 1.0))
				tool.add_vertex(at.call(corner[0], corner[1]))
		for corner: Array in [[at.call(2, k), shades[2]], [tip, shades[3]], [at.call(2, k + 1), shades[2]]]:
			tool.set_color(Color(corner[1] * light, 1.0))
			tool.add_vertex(corner[0])
	return tool.commit()


func _physics_process(delta: float) -> void:
	if _closed:
		return
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	if not is_instance_valid(champion) or champion.is_dead or _age >= LASTS or champion.hero() == null:
		close()
		return
	_floor.set_shader_parameter(&"left", 1.0 - _age / LASTS)
	if closes_in:
		radius = lerpf(RADIUS, CLOSED_TO, _age / LASTS)
		scale = Vector3(radius / RADIUS, 1.0, radius / RADIUS)
		if is_instance_valid(_pin):
			_pin.radius = radius - 0.6
	_keep(champion, radius - champion.data.agent_radius - 0.2, false)
	for node in get_tree().get_nodes_in_group(&"enemy"):
		if node != champion and node is Enemy and node.data.move_speed > 0.0 and not node.is_in_group(&"siege_wagon"):
			_keep(node, radius + node.data.agent_radius + 0.2, true)
	_rebuff(delta)


## The fire flares where the commander pushes against it.
func _rebuff(delta: float) -> void:
	_struck -= delta
	var hero: Node3D = champion.hero()
	if _struck > 0.0 or hero == null:
		return
	var out := Vector3(hero.global_position.x - centre.x, 0.0, hero.global_position.z - centre.z)
	if out.length() < radius - 0.75:
		return
	_struck = 0.3
	var spot := centre + out.normalized() * radius + Vector3.UP * 0.8
	Fx.flash(get_parent(), spot, Fx.GOLD, 1.6, 0.18)
	Fx.embers(get_parent(), spot, 10, 3.0)
	EventBus.sfx_requested.emit(&"inf_ring_touch", spot, -1)


func _keep(unit: Node3D, limit: float, outside: bool) -> void:
	var out := Vector2(unit.global_position.x - centre.x, unit.global_position.z - centre.z)
	if (outside and out.length() >= limit) or (not outside and out.length() <= limit):
		return
	out = (out.normalized() if out.length_squared() > 0.001 else Vector2.RIGHT) * limit
	unit.global_position = Vector3(centre.x + out.x, unit.global_position.y, centre.z + out.y)


func close() -> void:
	if _closed:
		return
	_closed = true
	remove_from_group(&"inferno_arena")
	if _pin != null and is_instance_valid(_pin):
		_pin.queue_free()
	if not is_inside_tree():
		queue_free()
		return
	var tween := create_tween()
	tween.tween_property(_material, "shader_parameter/fade", 0.0, 0.5)
	tween.parallel().tween_property(_floor, "shader_parameter/fade", 0.0, 0.6)
	for fang in _fangs:
		tween.parallel().tween_property(fang, "scale", fang.scale * Vector3(1.0, 0.01, 1.0), 0.55)
	tween.tween_callback(queue_free)


func _exit_tree() -> void:
	if _pin != null and is_instance_valid(_pin):
		_pin.queue_free()
