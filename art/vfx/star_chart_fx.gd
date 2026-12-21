class_name StarChartFx
extends Node3D
## One cast of Star Chart, drawn from a live StarChartSkill so the picture can never drift from the logic. The area
## is one flat mesh built from the skill's own outline: a thin band along it whose bright edge ends exactly on the
## outline that hits, and a fan inside. At the press thin lines run from the commander through each star used and back
## in line_time seconds, a small light opening on each star as the line reaches it; spokes also shoot from the
## commander straight to each star one after another (with no star, a six pointed figure inside the circle), and a
## mark opens on every corner. At the burst a wave of light runs along the lines. Then the area lights up with a
## faint pattern of stars, and in the last of the wait the light runs in from the outline, the corners first, to
## the middle. When the skill bursts (its burst signal) the whole area flashes, a core light and a few sparks go off,
## star dust rises, and the lines break up piece by piece. A six pointed mark turns under every enemy it stunned (never
## a boss) and breaks into sparks when the stun ends; that is the only beat that shakes the camera, flashes light
## and stops the game for a moment. A small spark marks each enemy it touched. The ground mesh sits below the floor
## markers of enemy attacks and is drawn before them (its material's render priority), and its fill stays faint, so
## those stay readable. The cast opens a thin ring under the feet. Time is game time, so it holds on Pause; flicker 0
## (Reduce flashing) keeps the stars still and lowers the core. A skill cut before its burst takes the picture
## away at once. Frees itself once the area, the marks and the sprites have gone.

const SKILL_ID := &"star_chart"
## Most marks at once: the corners and the stunned enemies.
const SIGILS := 48

@export var area_material: ShaderMaterial = preload("res://art/materials/skill_star_chart.tres")
@export var thread_material: ShaderMaterial = preload("res://art/materials/skill_star_chart_thread.tres")
@export var sigil_material: ShaderMaterial = preload("res://art/materials/skill_star_chart_sigil.tres")
## Seconds between two spokes and each takes to reach its end.
@export var spoke_gap := 0.07
@export var spoke_time := 0.14
## Metres across of the mark on a corner and under a stunned enemy.
@export var corner_sigil := 1.7
@export var stun_sigil := 1.4
## Metres a second the wave of light runs along the lines after the burst.
@export var wave_speed := 40.0
@export_group("Ground")
## Lift of the area and of the lines off the ground (under the 0.05 of enemy markers).
@export var ground_lift := 0.03
@export var thread_lift := 0.04
## Metres of the bright edge along the outline, measured inwards from it.
@export var edge_band := 0.12
## Metres from a corner within which the light of the area leads the rest on its way in.
@export var corner_reach := 3.0
## Half width of a line in metres.
@export var thread_half_width := 0.07
@export_group("Timing")
## Seconds the lines take to run out through the stars and back.
@export var line_time := 0.4
## Seconds into the wait when the fill and the pattern start to show, and the seconds they take to come in.
@export var charge_start := 0.1
@export var charge_time := 0.3
## Seconds into the wait when the light starts to run in from the outline.
@export var converge_start := 0.3
## How far the light has run in when it is done: above 1 so the middle is lit too.
@export var converge_end := 1.3
## Seconds the burst's flash lasts, the lines take to break up and the area takes to go out afterwards.
@export var flash_time := 0.4
@export var break_time := 0.6
@export var fade_out_time := 0.3
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## The light that opens on a star when its line reaches it: height above the ground, size and seconds.
@export var node_height := 0.3
@export var node_size := 1.1
@export var node_life := 0.5
## The burst: height of the core light, its smallest and largest size in metres and its life, how much dimmer it
## is when flashing is reduced, and the light that flares on every corner.
@export var burst_height := 0.9
@export var core_min := 3.0
@export var core_max := 7.0
@export var core_life := 0.3
@export_range(0.0, 1.0) var reduced_core := 0.7
@export var corner_size := 2.0
@export var corner_life := 0.35
## Star dust that rises from the area after the burst: how many, size, life, the speed it rises at and how far it drifts.
@export var dust_count := 22
@export var dust_size := 0.2
@export var dust_life := 0.9
@export var dust_rise_min := 1.2
@export var dust_rise_max := 2.8
@export var dust_drift := 0.5
## The spark on an enemy the burst touched: height, size, life and the most there are.
@export var hit_height := 0.9
@export var hit_size := 0.7
@export var hit_life := 0.18
@export var hit_sparks_max := 10

var _skill: StarChartSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _time := 0.0
## Seconds since the burst; -1 before it.
var _burst_time := -1.0
var _outline := PackedVector2Array()
var _corners: Array[Vector3] = []
var _path: Array[Vector3] = []
## Metres along the path at which each point of it is reached, and the path's length.
var _reach_at: PackedFloat32Array = PackedFloat32Array()
var _path_length := 0.0
var _glowed: Array[bool] = []
var _ground_y := 0.0
var _centre := Vector3.ZERO
var _cut := false
var _cut_time := 0.0
var _sprites: SkillSprites
var _ground: MeshInstance3D
var _thread: MeshInstance3D
var _thread_mesh: ImmediateMesh
var _star := Color.WHITE
var _core := Color.WHITE
var _rng := RandomNumberGenerator.new()
## The spokes: [from, to] pairs.
var _spokes: Array = []
var _sigils: MultiMesh
## Enemies stunned by the burst, and where the burst touched, looked at one frame later.
var _stunned: Array = []
var _touched := PackedVector3Array()
var _voice: AudioStreamPlayer


## Seconds the burst stuns for, kept because the skill has gone while the marks still turn.
var _skill_stun := 3.0


## skill is the live StarChartSkill; feel plays the main beat; flicker is 1, or 0 to keep the stars still.
func setup(skill: StarChartSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_skill_stun = skill.value(&"stun")
	_rng.randomize()
	area_material = area_material.duplicate() as ShaderMaterial
	thread_material = thread_material.duplicate() as ShaderMaterial
	_star = area_material.get_shader_parameter(&"star_color")
	_core = area_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	area_material.set_shader_parameter(&"flicker", flicker)
	thread_material.set_shader_parameter(&"flicker", flicker)
	_outline = skill.area_outline()
	_corners = skill.corners()
	_ground_y = _corners[0].y + ground_lift
	_centre = _middle_of(_outline, _ground_y)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_make_path()
	_build_ground()
	_build_thread()
	_make_spokes()
	_build_sigils()
	_play("chart_cast", -6.0)
	skill.burst.connect(_on_burst)
	InstantCastRing.play(_sprites, _corners[0], cast_ring_size, cast_ring_life, _star)
	_update()


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if _burst_time >= 0.0:
		_burst_time += delta
	elif not _skill_alive():
		_cut = true
	if _cut:
		_cut_time += delta
	_update()
	_find_stunned()
	_update_sigils()
	if _is_done() and not _sprites.busy() and _stunned.is_empty() and not _voice.playing:
		queue_free()


func _skill_alive() -> bool:
	return _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()


## True once the area has gone out after the burst, or at once for a skill cut before it.
func _is_done() -> bool:
	if _cut:
		return _cut_time >= 0.1
	return _burst_time >= flash_time + fade_out_time and _burst_time >= break_time


## The lines: from the commander round the stars used and back to the commander, the points reached one after the other.
func _make_path() -> void:
	_path = StarChartSkill.path_order(_corners)
	if _path.size() >= 2:
		_path.append(_path[0])
	_reach_at = PackedFloat32Array([0.0])
	_path_length = 0.0
	for i in range(1, _path.size()):
		_path_length += _flat_length(_path[i - 1], _path[i])
		_reach_at.append(_path_length)
	_glowed.clear()
	for i in _path.size():
		_glowed.append(false)


## The area mesh: a band along the outline and a fan inside it, in world space.
func _build_ground() -> void:
	var mesh := ImmediateMesh.new()
	var count := _outline.size()
	if count >= 3:
		var inner := _inset(_outline, edge_band)
		var middle := Vector2(_centre.x, _centre.z)
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in count:
			var j := (i + 1) % count
			var lead_i := _corner_lead(_outline[i])
			var lead_j := _corner_lead(_outline[j])
			_ground_vertex(mesh, _outline[i], 0.0, 1.0, lead_i)
			_ground_vertex(mesh, _outline[j], 0.0, 1.0, lead_j)
			_ground_vertex(mesh, inner[j], 0.0, 0.0, lead_j)
			_ground_vertex(mesh, _outline[i], 0.0, 1.0, lead_i)
			_ground_vertex(mesh, inner[j], 0.0, 0.0, lead_j)
			_ground_vertex(mesh, inner[i], 0.0, 0.0, lead_i)
			_ground_vertex(mesh, middle, 1.0, 0.0, 0.5)
			_ground_vertex(mesh, inner[i], 0.0, 0.0, lead_i)
			_ground_vertex(mesh, inner[j], 0.0, 0.0, lead_j)
		mesh.surface_end()
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.mesh = mesh
	_ground.material_override = area_material
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground.top_level = true
	_ground.custom_aabb = _world_box()
	add_child(_ground)
	_ground.global_transform = Transform3D.IDENTITY


## The lines: an immediate mesh rebuilt each frame from the path drawn so far.
func _build_thread() -> void:
	_thread_mesh = ImmediateMesh.new()
	_thread = MeshInstance3D.new()
	_thread.name = "Thread"
	_thread.mesh = _thread_mesh
	_thread.material_override = thread_material
	_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thread.top_level = true
	_thread.custom_aabb = _world_box()
	add_child(_thread)
	_thread.global_transform = Transform3D.IDENTITY


## A box round the whole area, with room above for nothing: both meshes lie flat on the ground.
func _world_box() -> AABB:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point in _outline:
		low = low.min(point)
		high = high.max(point)
	if not low.is_finite():
		return AABB(_centre - Vector3.ONE, Vector3.ONE * 2.0)
	return AABB(Vector3(low.x - 1.0, _ground_y - 1.0, low.y - 1.0), Vector3(high.x - low.x + 2.0, 2.0, high.y - low.y + 2.0))


func _ground_vertex(mesh: ImmediateMesh, point: Vector2, inward: float, edge: float, lead: float) -> void:
	mesh.surface_set_uv(Vector2(inward, edge))
	mesh.surface_set_color(Color(lead, 0.0, 0.0, 1.0))
	mesh.surface_add_vertex(Vector3(point.x, _ground_y, point.y))


## 1 on a corner of the area (a star or the commander), falling to 0 corner_reach metres away from the nearest one.
func _corner_lead(point: Vector2) -> float:
	var nearest := INF
	for corner in _corners:
		nearest = minf(nearest, point.distance_to(Vector2(corner.x, corner.z)))
	return 1.0 - clampf(nearest / maxf(corner_reach, 0.001), 0.0, 1.0)


## Puts the area, the lines and their light where the skill has them now.
func _update() -> void:
	var clock := _time if _burst_time < 0.0 else StarChartSkill.BURST_DELAY + _burst_time
	var charge := clampf((clock - charge_start) / maxf(charge_time, 0.001), 0.0, 1.0)
	var converge := 0.0
	if clock > converge_start:
		converge = clampf((clock - converge_start) / maxf(StarChartSkill.BURST_DELAY - converge_start, 0.001), 0.0, 1.0) * converge_end
	var flash := 0.0
	var fade := 1.0
	var breaking := 0.0
	if _burst_time >= 0.0:
		flash = 1.0 - clampf(_burst_time / maxf(flash_time, 0.001), 0.0, 1.0)
		fade = 1.0 - clampf((_burst_time - flash_time) / maxf(fade_out_time, 0.001), 0.0, 1.0)
		breaking = clampf(_burst_time / maxf(break_time, 0.001), 0.0, 1.0)
	if _cut:
		fade = 1.0 - clampf(_cut_time / 0.1, 0.0, 1.0)
	area_material.set_shader_parameter(&"charge", charge)
	area_material.set_shader_parameter(&"converge", converge)
	area_material.set_shader_parameter(&"flash", flash)
	area_material.set_shader_parameter(&"fade", fade)
	area_material.set_shader_parameter(&"game_time", _time)
	thread_material.set_shader_parameter(&"break_t", breaking)
	thread_material.set_shader_parameter(&"fade", fade)
	thread_material.set_shader_parameter(&"game_time", _time)
	thread_material.set_shader_parameter(&"wave_m", _burst_time * wave_speed if _burst_time >= 0.0 else -10.0)
	_ground.visible = not _is_done()
	_thread.visible = not _is_done()
	_update_thread(clampf(_time / maxf(line_time, 0.001), 0.0, 1.0))


## The lines up to the share of the path that has been drawn, as flat ribbons; a light opens on each star as it is reached.
func _update_thread(share: float) -> void:
	_thread_mesh.clear_surfaces()
	if _path.size() < 2 or _path_length <= 0.0:
		return
	var drawn := _path_length * share
	if drawn <= 0.0:
		return
	_thread_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_spokes()
	for i in range(1, _path.size()):
		var from_at := _reach_at[i - 1]
		if drawn <= from_at:
			break
		var segment := _path[i] - _path[i - 1]
		segment.y = 0.0
		var length := segment.length()
		if length < 0.001:
			continue
		var run := minf((drawn - from_at) / length, 1.0)
		_add_ribbon(_path[i - 1], segment, run, from_at, length)
	_thread_mesh.surface_end()
	for i in range(1, _path.size() - 1):
		if not _glowed[i] and drawn >= _reach_at[i]:
			_glowed[i] = true
			_sprites.spawn(SkillSprites.KIND_GLOW, Vector3(_path[i].x, _path[i].y + node_height, _path[i].z), Vector3.ZERO,
					node_size, node_life, _star)


func _add_ribbon(from_point: Vector3, segment: Vector3, run: float, from_at: float, length: float) -> void:
	var side := segment.normalized().cross(Vector3.UP) * thread_half_width
	var lift := Vector3(0.0, _ground_y - from_point.y + (thread_lift - ground_lift), 0.0)
	var start := from_point + lift
	var end := start + segment * run
	var corners: Array[Vector3] = [start - side, start + side, end + side, end - side]
	var uvs: Array[Vector2] = [Vector2(0.0, from_at), Vector2(1.0, from_at), Vector2(1.0, from_at + length * run), Vector2(0.0, from_at + length * run)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		_thread_mesh.surface_set_uv(uvs[k])
		_thread_mesh.surface_add_vertex(corners[k])


## The burst: the core light, a flare on every corner, a spark on each enemy touched, star dust, and the main beat.
func _on_burst(_point: Vector3, hit_points: PackedVector3Array) -> void:
	_burst_time = 0.0
	_touched = hit_points
	_play("chart_burst", 0.0)
	var at := _centre + Vector3.UP * burst_height
	var span := _span()
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, clampf(span * 0.6, core_min, core_max), core_life, _core)
	for corner in _corners:
		_sprites.spawn(SkillSprites.KIND_GLOW, Vector3(corner.x, corner.y + node_height, corner.z), Vector3.ZERO,
				corner_size, corner_life, _core)
	var sparks := 0
	for point in hit_points:
		if sparks >= hit_sparks_max:
			break
		sparks += 1
		_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * hit_height, Vector3.ZERO, hit_size, hit_life, _core)
	_dust()
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## Star dust: small sparks that start on the area and rise, drifting a little.
func _dust() -> void:
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for point in _outline:
		low = low.min(point)
		high = high.max(point)
	if not low.is_finite():
		return
	var made := 0
	var tries := 0
	while made < dust_count and tries < dust_count * 6:
		tries += 1
		var point := Vector2(_rng.randf_range(low.x, high.x), _rng.randf_range(low.y, high.y))
		if not _inside(point):
			continue
		made += 1
		var vel := Vector3(_rng.randf_range(-1.0, 1.0) * dust_drift, _rng.randf_range(dust_rise_min, dust_rise_max),
				_rng.randf_range(-1.0, 1.0) * dust_drift)
		_sprites.spawn(SkillSprites.KIND_SPARK, Vector3(point.x, _ground_y + 0.1, point.y), vel, dust_size * _rng.randf_range(0.8, 1.3),
				dust_life * _rng.randf_range(0.7, 1.0), _star if _rng.randf() < 0.7 else _core, 0.6)


## True when point lies inside the outline (a convex polygon in counter-clockwise order).
func _inside(point: Vector2) -> bool:
	var count := _outline.size()
	for i in count:
		var a := _outline[i]
		var b := _outline[(i + 1) % count]
		if (b - a).cross(point - a) < 0.0:
			return false
	return true


## Metres across the area at its widest, from the middle to the farthest outline point and back.
func _span() -> float:
	var widest := 0.0
	for point in _outline:
		widest = maxf(widest, point.distance_to(Vector2(_centre.x, _centre.z)))
	return widest * 2.0


static func _flat_length(a: Vector3, b: Vector3) -> float:
	return Vector2(b.x - a.x, b.z - a.z).length()


static func _middle_of(outline: PackedVector2Array, y: float) -> Vector3:
	var sum := Vector2.ZERO
	for point in outline:
		sum += point
	if outline.is_empty():
		return Vector3(0.0, y, 0.0)
	sum /= float(outline.size())
	return Vector3(sum.x, y, sum.y)


## The outline moved inwards by metres: each point goes along the bisector of its two edges. A convex outline.
static func _inset(outline: PackedVector2Array, metres: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	var count := outline.size()
	for i in count:
		var before := (outline[i] - outline[(i - 1 + count) % count]).normalized()
		var after := (outline[(i + 1) % count] - outline[i]).normalized()
		var normal_before := Vector2(before.y, -before.x)
		var normal_after := Vector2(after.y, -after.x)
		var shrink := maxf(1.0 + normal_before.dot(normal_after), 0.2)
		result.append(outline[i] - (normal_before + normal_after) * metres / shrink)
	return result


func _play(file: String, volume_db: float) -> void:
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		_voice.bus = &"SFX"
		add_child(_voice)
	_voice.stream = load("res://audio/sfx/skills/%s.ogg" % file) as AudioStream
	_voice.volume_db = volume_db
	if _voice.is_inside_tree():
		_voice.play()


## Straight lines from the commander to each star; with no star, two triangles inside the circle.
func _make_spokes() -> void:
	for i in range(1, _corners.size()):
		_spokes.append([_corners[0], _corners[i]])
	if _corners.size() > 1:
		return
	var radius := _skill.value(&"radius") - edge_band
	var at: Array[Vector3] = []
	for i in 6:
		var angle := TAU * float(i) / 6.0 - PI * 0.5
		at.append(_corners[0] + Vector3(cos(angle), 0.0, sin(angle)) * radius)
	for i in 6:
		_spokes.append([at[i], at[(i + 2) % 6]])


## The spokes as far as they have run, inside the thread mesh being built.
func _add_spokes() -> void:
	for i in _spokes.size():
		var run := clampf((_time - spoke_gap * float(i)) / maxf(spoke_time, 0.001), 0.0, 1.0)
		var from: Vector3 = _spokes[i][0]
		var segment: Vector3 = (_spokes[i][1] as Vector3) - from
		segment.y = 0.0
		if run <= 0.0 or segment.length() < 0.001:
			continue
		_add_ribbon(from, segment, run, 0.0, segment.length())


func _build_sigils() -> void:
	sigil_material = sigil_material.duplicate() as ShaderMaterial
	sigil_material.set_shader_parameter(&"flicker", _flicker)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	_sigils = MultiMesh.new()
	_sigils.transform_format = MultiMesh.TRANSFORM_3D
	_sigils.use_custom_data = true
	_sigils.mesh = quad
	_sigils.instance_count = SIGILS
	_sigils.visible_instance_count = 0
	_sigils.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	var node := MultiMeshInstance3D.new()
	node.name = "Sigils"
	node.multimesh = _sigils
	node.material_override = sigil_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	node.global_transform = Transform3D.IDENTITY


## A frame after the burst the stuns are on: the enemies standing where it touched that are stunned are marked.
func _find_stunned() -> void:
	if _touched.is_empty() or _burst_time <= 0.0 or not is_inside_tree():
		return
	for node: Node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead or enemy.is_boss() or enemy._stun_halo_left <= 0.0:
			continue
		for point in _touched:
			if Vector2(enemy.global_position.x - point.x, enemy.global_position.z - point.z).length() < 0.6:
				_stunned.append({"enemy": enemy, "left": _skill_stun})
				break
	_touched = PackedVector3Array()


## The marks: on the corners while the lines stand, then under the stunned until their stun is over.
func _update_sigils() -> void:
	var count := 0
	var delta := get_process_delta_time()
	if not _is_done():
		var out := 1.0 - clampf(_burst_time / maxf(flash_time, 0.001), 0.0, 1.0) if _burst_time >= 0.0 else 1.0
		for i in _corners.size():
			var opened := clampf((_time - spoke_gap * float(maxi(i - 1, 0)) - spoke_time * 0.5) / 0.15, 0.0, 1.0)
			_put_sigil(count, _corners[i], corner_sigil * (1.0 + (0.4 if _burst_time >= 0.0 else 0.0)), out, opened, 0.0, float(i) * 0.13)
			count += 1
	for i in range(_stunned.size() - 1, -1, -1):
		var entry: Dictionary = _stunned[i]
		var enemy: Variant = entry.enemy
		entry.left = float(entry.left) - delta
		if not is_instance_valid(enemy) or enemy.is_dead:
			_stunned.remove_at(i)
			continue
		if float(entry.left) <= 0.0:
			_break_mark((enemy as Node3D).global_position)
			_stunned.remove_at(i)
			continue
		if count < SIGILS:
			_put_sigil(count, (enemy as Node3D).global_position, stun_sigil, 0.9, 1.0, 1.0, float(i) * 0.21)
			count += 1
	_sigils.visible_instance_count = count
	sigil_material.set_shader_parameter(&"game_time", _time)


func _put_sigil(slot: int, at: Vector3, size: float, show: float, opened: float, mode: float, phase: float) -> void:
	_sigils.set_instance_transform(slot, Transform3D(Basis.from_scale(Vector3(size, 1.0, size)), Vector3(at.x, at.y + thread_lift, at.z)))
	_sigils.set_instance_custom_data(slot, Color(show, phase, opened, mode))


func _break_mark(at: Vector3) -> void:
	for i in 6:
		var angle := TAU * float(i) / 6.0
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, at + out * 0.5 + Vector3.UP * 0.1, out * 1.6 + Vector3.UP * 1.2, 0.18,
				0.4, _star, 1.5, 4.0)
	_play("chart_stun_end", -14.0)
