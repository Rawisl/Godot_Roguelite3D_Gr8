extends "res://levels/inferno/bosses/breaks/dragon_film.gd"
## The last stone knocks Viêm Long out of the sky: it falls with a wing hanging, ploughs a furrow and lies
## heaving. The crossbows on the gate's towers bolt it where it lies, and it twists round under each
## volley. Its fire goes out in a cloud of steam, from which it gets up crusted over, its wings pinned
## shut: its third shape.

const Camp := preload("res://levels/inferno/inferno_camp.gd")

const STYLE := &"viem_long_fall"
const LENGTH := 12.6
const BURST := 6.7
const SHOT := {"directed": true, "length": LENGTH, "shade": 0.2, "clear": 12.0}
## Seconds in the air, then seconds it slides.
const FALL := 1.6
const SKID := 0.8
## The speed the blow throws it upward, and how much higher than its own place the fly clip held it.
const THROWN_UP := 2.0
const WING_LIFT := 2.4
## Where each bolt of its third shape is stuck (tools/art/boss_drafts.py viem_long): [bone, place and way
## out in that bone's own space].
const BOLTS := [
	["chest", Vector3(26.2, -5.53, 49.68), Vector3(0.364, 0.184, 0.913)],
	["arm_R", Vector3(-17.9, 6.88, -2.1), Vector3(-0.895, 0.341, 0.289)],
	["hips", Vector3(47.78, 8.11, -4.56), Vector3(0.835, 0.465, -0.293)],
	["spine", Vector3(2.08, 47.37, -5.87), Vector3(0.933, 0.332, -0.14)],
]
## [when loosed, which of BOLTS]. It lies with a flank, then its breast, then the other flank to the gate.
const VOLLEYS := [[3.9, [1]], [4.75, [0]], [5.5, [2, 3]]]
const BOLT_FLIGHT := 0.42
const BOLT_DROOP := 0.7
## [from, to, the yaw it has twisted round to].
const TURNS := [[4.45, 5.05, -PI / 2.0], [5.2, 5.7, -PI]]
## Once up it comes round to face the field.
const FACE_FIELD := -PI * 1.5
const QUENCH_AT := 6.3
const RISE_AT := 7.5
const ROAR_AT := 10.3

var _from := Vector3.ZERO
var _land := Vector3.ZERO
var _rest := Vector3.ZERO
var _speed := Vector3.ZERO
var _height := 0.0
var _gravity := 0.0
var _flight_yaw := 0.0
var _smoke: CPUParticles3D
var _furrow: MeshInstance3D
## The gate's crossbows, the one on the lens's side first: it is that one the lens looks over.
var _bows: Array[Node3D] = []
var _bow_z := -1.0
## {bolt, node, loosed, muzzle, stuck}.
var _bolts: Array[Dictionary] = []
var _kick := 0.0
var _smoke_due := 0.0
var _dust_due := 0.0

static var _bolt_mesh: ArrayMesh


func _open() -> void:
	_from = home
	_height = home.y + WING_LIFT
	_gravity = 2.0 * (_height + THROWN_UP * FALL) / (FALL * FALL)
	_rest = MIDDLE
	# Not on top of the commander.
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if hero != null and ((hero.global_position - _rest) * Vector3(1, 0, 1)).length() < 6.0:
		_rest.z += -7.0 if hero.global_position.z > _rest.z else 7.0
	_speed = (_rest - _from) * Vector3(1, 0, 1) / (FALL + SKID * 0.5)
	_land = _from * Vector3(1, 0, 1) + _speed * FALL
	_flight_yaw = atan2(_speed.x, _speed.z) if _speed.length() > 1.0 else dragon.rotation.y
	_pick_take(_lay_camera)
	for node in get_tree().get_nodes_in_group(Camp.BALLISTAE):
		_bows.append(node as Node3D)
	_bows.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.z * _bow_z > b.global_position.z * _bow_z)
	_smoke = InfernoFx.rising(0.5, some(30), InfernoFx.SMOKE, 1.1, 0.6)
	_smoke.local_coords = false
	_smoke.gravity = Vector3.UP * 1.5
	world.add_child(_smoke)
	_furrow = _make_furrow()
	dragon.position = Vector3(_from.x, _height, _from.z)
	clip(&"shot_fall", 0.0)
	cue(0.02, _struck)
	cue(FALL, _crash)
	cue(FALL + SKID, func() -> void: jolt(0.2))
	for volley: Array in VOLLEYS:
		cue(volley[0], _loose.bind(volley[1]))
	for turn: Array in TURNS:
		cue(turn[0], clip.bind(&"downed", 0.2, 2.2))
		cue(turn[1], clip.bind(&"downed", 0.3))
	for i in 7:
		cue(QUENCH_AT + i * 0.11, _steam.bind(i))
	cue(RISE_AT, clip.bind(&"rise", 0.25))
	cue(RISE_AT + 0.95, _stumble)
	cue(RISE_AT + 2.1, func() -> void: InfernoFx.dust(world, _rest, 3.0, some(16)))
	cue(ROAR_AT, clip.bind(&"roar", 0.3))
	cue(ROAR_AT + 1.15, _cry)


func _lay_camera() -> void:
	var along := _speed.normalized() if _speed.length() > 1.0 else Vector3.LEFT
	var across := along.cross(Vector3.UP) * side
	# Never behind the gate.
	if (_rest + across * 10.0).x < -12.0:
		across = -across
	# From up high at first, the ground it is falling to behind it.
	var watch := _rest + across * 13.0 * wide + Vector3.UP * 10.0
	_stretch(0.0, watch, watch + along * -1.0 + Vector3.DOWN * 4.0, following(), following(), 42.0, 40.0)
	_stretch(FALL - 0.1, _land + across * 7.5 * wide + along * 3.5 + Vector3.UP * 0.8,
			_rest + across * 7.0 * wide + along * 1.0 + Vector3.UP * 1.1, following(0.3), following(0.3), 44.0, 40.0)
	# Over the shoulder of the first crossbow to loose, from out of the wall's face.
	_bow_z = -side
	var muzzle := Vector3(Camp.WALL_X + Camp.BALLISTA_FORWARD + Camp.BALLISTA_REACH, Camp.BALLISTA_HEIGHT,
			_bow_z * (Camp.GATE_HALF + 0.65))
	var shoulder := muzzle + Vector3(-1.9, 1.0, _bow_z * 1.1)
	_stretch(3.7, shoulder, shoulder + Vector3(0.25, -0.05, 0.0), _rest + Vector3.UP * 0.4, _rest + Vector3.UP * 0.6,
			50.0, 40.0)
	var beside := _rest + Vector3(2.0, 1.7, side * 8.5 * wide)
	_stretch(4.7, beside, beside + Vector3(-1.0, -0.2, -side), _rest + Vector3.UP * 1.2, _rest + Vector3.UP * 1.3, 44.0, 40.0)
	# No lower than the clutter the field is strewn with.
	_stretch(QUENCH_AT - 0.2, _rest + Vector3(8.0 * wide, 2.3, side * 4.0), _rest + Vector3(6.6 * wide, 1.9, side * 2.8),
			_rest + Vector3.UP * 1.0, _rest + Vector3.UP * 1.7, 42.0, 40.0)
	_stretch(ROAR_AT - 0.1, _rest + Vector3(6.4 * wide, 1.8, -side * 2.4), _rest + Vector3(5.2 * wide, 1.5, -side * 1.8),
			_rest + Vector3.UP * 1.9, _rest + Vector3.UP * 2.5, 48.0, 44.0)


func _play(t: float, step: float) -> void:
	_move(t)
	_fly_bolts()
	var chest := body_point()
	_kick = maxf(0.0, _kick - step * 4.0)
	# Its own fire lights it till that goes out; a light from the field's side picks it out as it gets up.
	_light.global_position = chest + Vector3(3.0 * smoothstep(QUENCH_AT, RISE_AT, t), 1.5, 0.0)
	_light.light_energy = 5.0 * clampf(1.0 - (t - QUENCH_AT) / 1.4, 0.0, 1.0) + 4.0 * smoothstep(RISE_AT, ROAR_AT, t)
	_smoke.position = chest
	_smoke.emitting = t < RISE_AT + 1.5
	if t > FALL and t < FALL + SKID:
		_dust_due -= step
		if _dust_due <= 0.0:
			_dust_due = 0.09
			InfernoFx.dust(world, dragon.position, 1.8, some(8))
			InfernoFx.embers(world, dragon.position + Vector3.UP * 0.3, some(8), 6.0)
		_stretch_furrow(dragon.position)


## Where it is and how it is turned.
func _move(t: float) -> void:
	var at := _rest
	var yaw := 0.0
	var pitch := 0.0
	var roll := 0.0
	if t < FALL:
		at = _from * Vector3(1, 0, 1) + _speed * t
		at.y = maxf(0.0, _height + THROWN_UP * t - 0.5 * _gravity * t * t)
		var u := t / FALL
		yaw = _flight_yaw
		roll = 0.85 * sin(PI * u) + 0.14 * sin(TAU * 1.7 * t)
		pitch = -0.4 * sin(PI * u) + 0.3 * u * u
	elif t < FALL + SKID:
		var s := t - FALL
		at = _land + _speed * (s - s * s / (2.0 * SKID))
		var u := s / SKID
		yaw = lerp_angle(_flight_yaw, 0.0, smoothstep(0.0, 1.0, u))
		pitch = 0.3 * pow(1.0 - u, 2.0)
		roll = -0.25 * sin(TAU * u) * (1.0 - u)
	else:
		# The yaw only ever turns one way round.
		for turn: Array in TURNS:
			yaw = lerpf(yaw, turn[2], smoothstep(turn[0], turn[1], t))
		yaw = lerpf(yaw, FACE_FIELD, smoothstep(RISE_AT + 0.9, RISE_AT + 2.6, t))
	# A bolt going home shoves it away from the gate and rolls it.
	dragon.position = at + Vector3(_kick * 0.28, 0.0, 0.0)
	dragon.rotation = Vector3(pitch, yaw, roll + _kick * 0.16 * sin(t * 31.0))


func _struck() -> void:
	var chest := body_point()
	InfernoFx.flash(world, chest, Color(1.0, 0.86, 0.3), 5.0, 0.25)
	InfernoFx.rocks(world, chest, some(14), 3.0, 0.28, 0.0)
	InfernoFx.embers(world, chest, some(24), 8.0)
	jolt(0.45)


func _crash() -> void:
	var at := _land
	InfernoFx.blast(world, at, 3.6)
	InfernoFx.dust(world, at, 4.5, some(40))
	InfernoFx.cracks(world, at, 5.5, 8.0)
	InfernoFx.rocks(world, at + Vector3.UP * 0.5, some(24), 5.0, 0.36, 0.0)
	InfernoFx.ring(world, at + Vector3.UP * 0.1, 10.0, InfernoFx.ASH, 0.7, 0.7)
	clip(&"downed", 0.18, 1.6)
	cue(FALL + SKID, clip.bind(&"downed", 0.3))
	jolt(0.75)


# ---------------------------------------------------------------- the bolts

## The crossbows loose these of BOLTS, one each.
func _loose(which: Array) -> void:
	for i: int in which:
		var bow: Node3D = _bows[_bolts.size() % _bows.size()] if not _bows.is_empty() else null
		var muzzle := Vector3(Camp.WALL_X + 2.0, Camp.BALLISTA_HEIGHT, 0.0)
		if bow != null:
			muzzle = bow.global_position + Vector3(Camp.BALLISTA_REACH, 0.0, 0.0)
			(bow.get_node(^"Loaded") as Node3D).hide()
			var rest := bow.position
			var recoil := create_tween()
			recoil.tween_property(bow, "position", rest + Vector3(-0.28, 0.0, 0.0), 0.05)
			recoil.tween_property(bow, "position", rest, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		var node := _add(_bolt(), null, world)
		var streak := _add(_rod_streak(), _streak_paint(), node)
		streak.name = "Streak"
		streak.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, 0.0, 2.35))
		_bolts.append({"bolt": i, "node": node, "loosed": now, "muzzle": muzzle, "stuck": false})
		InfernoFx.dust(world, muzzle, 0.7, some(6), InfernoFx.ASH)
		InfernoFx.flash(world, muzzle, InfernoFx.GOLD, 1.2, 0.1)


func _fly_bolts() -> void:
	for bolt in _bolts:
		var node := bolt.node as Node3D
		if not is_instance_valid(node):
			continue
		var stuck: Array = BOLTS[bolt.bolt]
		var hold := bone_frame(stuck[0])
		var target := hold * (stuck[1] as Vector3)
		var way := (hold.basis * (stuck[2] as Vector3)).normalized()
		var u := (now - float(bolt.loosed)) / BOLT_FLIGHT
		if u >= 1.0:
			if not bolt.stuck:
				bolt.stuck = true
				(node.get_node(^"Streak") as Node3D).hide()
				_pierced(target, way)
			_lay_bolt(node, target, way)
			continue
		var muzzle: Vector3 = bolt.muzzle
		var at := muzzle.lerp(target, u) + Vector3.UP * sin(PI * u) * BOLT_DROOP
		var tail := -(target - muzzle + Vector3.UP * cos(PI * u) * PI * BOLT_DROOP).normalized()
		_lay_bolt(node, at, tail.slerp(way, smoothstep(0.75, 1.0, u)))


func _pierced(at: Vector3, way: Vector3) -> void:
	InfernoFx.flash(world, at + way * 0.2, InfernoFx.GOLD, 2.2, 0.14)
	InfernoFx.embers(world, at, some(16), 6.0)
	_kick = 1.0
	jolt(0.32)


## The line of light a bolt draws behind it while it flies.
func _rod_streak() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.09
	mesh.height = 2.6
	mesh.radial_segments = 5
	mesh.rings = 0
	return mesh


## Laid behind the fletching, thinning away from it.
func _streak_paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.albedo_color = Color(1.0, 0.72, 0.35, 0.5)
	return paint


## A bolt with its head at at, its shaft standing out along way.
func _lay_bolt(node: Node3D, at: Vector3, way: Vector3) -> void:
	var up := Vector3.UP if absf(way.y) < 0.98 else Vector3.RIGHT
	node.global_transform = Transform3D(Basis.looking_at(-way, up), at)


## The dwarves' bolt, its head at the origin and its shaft along +Z: as the model of its third shape has it.
static func _bolt() -> ArrayMesh:
	if _bolt_mesh != null:
		return _bolt_mesh
	var mesh := ArrayMesh.new()
	var wood := _rod_mesh(0.056, -0.12, 1.05)
	var band := _rod_mesh(0.074, 0.04, 0.15)
	_add_surface(mesh, wood, Color(0.3, 0.18, 0.1))
	_add_surface(mesh, band, Color(0.17, 0.16, 0.19))
	var fletch := SurfaceTool.new()
	fletch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var out := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 3.0)
		var corners := [Vector3(0, 0, 1.05), Vector3(0, 0, 0.73), out * 0.19 + Vector3(0, 0, 0.66), out * 0.17 + Vector3(0, 0, 0.94)]
		for corner: int in [0, 1, 2, 0, 2, 3]:
			fletch.set_normal(out.cross(Vector3.BACK))
			fletch.add_vertex(corners[corner])
	var paint := Color(0.55, 0.12, 0.08)
	_add_surface(mesh, fletch.commit_to_arrays(), paint)
	_bolt_mesh = mesh
	return mesh


static func _rod_mesh(radius: float, from: float, to: float) -> Array:
	var rod := CylinderMesh.new()
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.height = to - from
	rod.radial_segments = 7
	rod.rings = 0
	var arrays := rod.get_mesh_arrays()
	var turn := Basis(Vector3.RIGHT, PI / 2.0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in points.size():
		points[i] = turn * points[i] + Vector3(0, 0, (from + to) * 0.5)
		normals[i] = turn * normals[i]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	return arrays


static func _add_surface(mesh: ArrayMesh, arrays: Array, color: Color) -> void:
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


# ---------------------------------------------------------------- the furrow, the steam, the rising

## The scorched strip it ploughs, grown as it slides.
func _make_furrow() -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.0, 1.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.05, 0.03, 0.03, 0.75)
	material.albedo_texture = InfernoFx.dot()
	var furrow := _add(plane, material, world)
	furrow.visible = false
	return furrow


func _stretch_furrow(to: Vector3) -> void:
	var way := (to - _land) * Vector3(1, 0, 1)
	if way.length() < 0.3:
		return
	_furrow.visible = true
	_furrow.global_transform = Transform3D(
			Basis(Vector3.UP, atan2(way.x, way.z)) * Basis.from_scale(Vector3(3.4, 1.0, way.length() + 3.0)),
			_land + way * 0.5 + Vector3.UP * 0.05)


func _steam(i: int) -> void:
	var chest := body_point()
	var about := Vector3(randf_range(-1.6, 1.6), randf_range(-0.6, 0.8), randf_range(-1.6, 1.6))
	InfernoFx.dust(world, chest + about, 1.6 + 0.15 * i, some(16), Color(0.82, 0.8, 0.78))
	InfernoFx.embers(world, chest + about, some(8), 4.0, InfernoFx.ASH, 1.0)


## Its fire is out, and it is crusted over.
func _swap() -> void:
	InfernoFx.flash(world, body_point(), Color(1.0, 0.95, 0.9), 6.0, 0.3)
	dragon.wear(2)
	clip(&"downed", 0.0)
	# The third shape has the four bolts as part of it.
	for bolt in _bolts:
		if is_instance_valid(bolt.node):
			(bolt.node as Node).queue_free()
	_bolts.clear()


func _stumble() -> void:
	InfernoFx.dust(world, _rest, 2.6, some(14))
	jolt(0.25)


func _cry() -> void:
	var head := bone("head")
	InfernoFx.flash(world, head, InfernoFx.RED, 3.0, 0.3)
	for i in 3:
		InfernoFx.ring(world, _rest + Vector3.UP * 0.1, 6.0 + i * 3.0, InfernoFx.FIRE, 0.6 + i * 0.2, 0.5)
	InfernoFx.cracks(world, _rest, 6.0, 3.0)
	InfernoFx.dust(world, _rest, 4.0, some(24))
	jolt(0.6)


func _shut() -> void:
	for bow in _bows:
		(bow.get_node(^"Loaded") as Node3D).show()
	_smoke.emitting = false
	_furrow.visible = false
	dragon.position = _rest
	dragon.rotation = Vector3(0.0, FACE_FIELD, 0.0)
	clip(&"idle", 0.3)
