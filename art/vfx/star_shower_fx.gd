class_name StarShowerFx
extends Node3D
## The stars of Star Shower, drawn from a live StarShowerSkill so the picture can never drift from the logic: its
## star_marked signal puts a mark on the ground and starts a star falling to it, its star_landed signal is the hit.
## Every mark is a thin ring whose outer edge is exactly the radius that star hits; the disc inside it fills from the
## centre out to the ring by the moment the star lands, then glows on for GLOW_HOLD seconds and goes out, in the order
## the marks were made. A thin thread of light joins the marks in order. The nine small stars are one MultiMesh of long
## diamonds with a bright head and a tail, all falling along the same slanted direction and ending with their head
## exactly on the mark; the last star is a mesh of its own, final_scale times as large. A small star lands with a
## flash and a few sparks and no shake. The last star is the main beat (flash, camera shake, hit stop, once): a core
## flash, a wave that stops exactly at its radius and small rubble. Time is game time, so it holds on Pause; flicker 0
## (Reduce flashing) keeps the shimmer still and lowers the core. A cast that is cut leaves the stars it marked
## falling; the effect frees itself once the last mark has gone out, or at once when the skill is removed early.

const SKILL_ID := &"star_shower"
## The reach of a ring sprite is this share of half its size (see skill_sprite.gdshader).
const RING_RUN := 0.95
## Metres two marks must be apart for a thread to join them.
const MIN_SEGMENT := 0.05

@export var star_material: ShaderMaterial = preload("res://art/materials/skill_star_shower.tres")
@export var mark_material: ShaderMaterial = preload("res://art/materials/skill_star_shower_mark.tres")
@export var thread_material: ShaderMaterial = preload("res://art/materials/skill_star_shower_thread.tres")
@export_group("Stars")
## Length of a small star in metres (head to the end of its tail) and its half width.
@export var star_length := 2.8
@export var star_half_width := 0.2
## How many times as large the last star is.
@export var final_scale := 3.0
## The way every star falls (down along this slant, the same for all of them).
@export var fall_direction := Vector3(0.35, -1.0, 0.2)
## Metres up the slant a star starts from, and the same for the last one (it comes from higher).
@export var fall_height := 12.0
@export var final_fall_height := 18.0
## Share of the fall over which a star grows to its length.
@export_range(0.01, 1.0) var grow_share := 0.2
@export_group("Marks")
## Metres past the radius that the mark's quad reaches, so the line has room.
@export var mark_margin := 0.3
## Lift of the marks and of the thread off the ground (under the 0.05 of enemy markers).
@export var mark_lift := 0.03
@export var thread_lift := 0.04
## Half width of the thread in metres, and seconds it takes to draw out from one mark to the next.
@export var thread_half_width := 0.06
@export var thread_draw_time := 0.12
## Seconds a mark takes to show up, and seconds the glow lasts after the landing (the mark goes out after it).
@export var mark_in_time := 0.08
@export var glow_hold := 0.5
@export var glow_out_time := 0.2
@export_group("Impact")
## Small star: the flash (size in metres, seconds) and the sparks (count, size, life, sideways speed, lift, fall).
@export var small_flash_size := 1.3
@export var small_flash_life := 0.18
@export var small_sparks := 3
@export var spark_size := 0.2
@export var spark_life := 0.3
@export var spark_speed := 3.0
@export var spark_lift := 2.4
@export var spark_fall := 9.0
## Last star: the core flash (size in metres, seconds), the wave (seconds) and the rubble (count, size, life, speeds).
@export var final_flash_size := 4.5
@export var final_flash_life := 0.3
@export var wave_life := 0.4
@export var rubble_count := 7
@export var rubble_size := 0.3
@export var rubble_life := 0.5
@export var rubble_speed_min := 2.5
@export var rubble_speed_max := 6.0
@export var rubble_lift := 3.0
@export var rubble_fall := 10.0
@export_range(0.0, 1.0) var reduced_core := 0.7

var _skill: StarShowerSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _origin := Vector3.ZERO
var _time := 0.0
## Per star, once marked: {point, radius, final, marked_at, landed_at}; landed_at is -1 until it lands.
var _stars: Array[Dictionary] = []
var _early_end := false
var _sprites: SkillSprites
var _small: MultiMeshInstance3D
var _big: MeshInstance3D
var _marks: MultiMeshInstance3D
var _thread: MeshInstance3D
var _thread_mesh: ImmediateMesh
var _light := Color.WHITE
var _core := Color.WHITE
var _rng := RandomNumberGenerator.new()


## skill is the live StarShowerSkill; feel plays the main beat; flicker is 1, or 0 to keep the shimmer still.
func setup(skill: StarShowerSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_origin = skill.global_position
	_rng.randomize()
	star_material = star_material.duplicate() as ShaderMaterial
	mark_material = mark_material.duplicate() as ShaderMaterial
	thread_material = thread_material.duplicate() as ShaderMaterial
	_light = mark_material.get_shader_parameter(&"line_color")
	_core = mark_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	for material: ShaderMaterial in [star_material, mark_material, thread_material]:
		material.set_shader_parameter(&"flicker", flicker)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_marks()
	_build_thread()
	_build_stars()
	skill.star_marked.connect(_on_star_marked)
	skill.star_landed.connect(_on_star_landed)
	_update()


## The marks: one MultiMesh of unit quads on the ground, one per star, hidden until its star is marked.
func _build_marks() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	var multi := _multi(quad, StarShowerSkill.STAR_COUNT, true)
	_marks = _multi_node("Marks", multi, mark_material)


## The thread: an immediate mesh rebuilt each frame from the marks made so far.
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


## The stars: nine small ones in a MultiMesh and the last one on its own, all of the same mesh.
func _build_stars() -> void:
	var mesh := _star_mesh()
	var multi := _multi(mesh, StarShowerSkill.STAR_COUNT - 1, false)
	_small = _multi_node("Stars", multi, star_material)
	_big = MeshInstance3D.new()
	_big.name = "FinalStar"
	_big.mesh = mesh
	_big.material_override = star_material
	_big.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_big.top_level = true
	_big.custom_aabb = _world_box()
	_big.visible = false
	add_child(_big)
	_big.global_transform = Transform3D.IDENTITY


## A box round the whole field the skill can reach (marks within cast_range of the commander, stars coming from above).
func _world_box() -> AABB:
	var reach := _skill.value(&"cast_range") + _skill.value(&"radius") * StarShowerSkill.FINAL_SHARE + 8.0
	var centre := _skill.caster.global_position if _skill.caster != null else _origin
	return AABB(centre + Vector3(-reach, -2.0, -reach), Vector3(reach * 2.0, final_fall_height * 2.0 + 4.0, reach * 2.0))


func _multi(mesh: Mesh, count: int, with_custom: bool) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_custom_data = with_custom
	multi.mesh = mesh
	multi.instance_count = count
	multi.custom_aabb = _world_box()
	for i in count:
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _origin))
	return multi


func _multi_node(node_name: String, multi: MultiMesh, material: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.top_level = true
	add_child(node)
	node.global_transform = Transform3D.IDENTITY
	return node


## The star: a long flat-faced diamond one unit long with its head at the origin and its tail along +Y, widest just
## behind the head (at 0.14 of the length), a unit half width at the belly.
func _star_mesh() -> ArrayMesh:
	var belly := 0.14
	var head := Vector3.ZERO
	var tail := Vector3(0.0, 1.0, 0.0)
	var ring: Array[Vector3] = [Vector3(1, belly, 0), Vector3(0, belly, 1), Vector3(-1, belly, 0), Vector3(0, belly, -1)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for k in ring.size():
		var a := ring[k]
		var b := ring[(k + 1) % ring.size()]
		for corner: Vector3 in [head, a, b, tail, b, a]:
			surface.add_vertex(corner)
	surface.generate_normals()
	return surface.commit()


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not _skill_running() and not _stars_all_landed():
		_early_end = true
	_update()
	if _is_gone() and not _sprites.busy():
		queue_free()


## True while the skill is still there to land stars.
func _skill_running() -> bool:
	return _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()


func _stars_all_landed() -> bool:
	for star in _stars:
		if float(star.landed_at) < 0.0:
			return false
	return true


## True once nothing is left to show: every mark has gone out and no more come, or the skill went early.
func _is_gone() -> bool:
	if _early_end:
		return true
	if _skill_running() and not _skill.marking_over():
		return false
	for star in _stars:
		if float(star.landed_at) < 0.0 or _time - float(star.landed_at) < glow_hold + glow_out_time:
			return false
	return true


## Puts the stars, the marks and the thread where the skill has them now.
func _update() -> void:
	var shown := not _early_end
	_small.visible = shown
	_marks.visible = shown
	_thread.visible = shown
	if not shown:
		_big.visible = false
		return
	for material: ShaderMaterial in [star_material, mark_material, thread_material]:
		material.set_shader_parameter(&"game_time", _time)
	_update_marks()
	_update_stars()
	_update_thread()


## Progress 0 to 1 of the fall of a star (0 at the mark, 1 at the landing).
func _fall_of(star: Dictionary) -> float:
	if float(star.landed_at) >= 0.0:
		return 1.0
	return clampf((_time - float(star.marked_at)) / StarShowerSkill.FALL_TIME, 0.0, 1.0)


## How lit a mark is: showing up over mark_in_time, full until glow_hold after the landing, then going out.
func _glow_of(star: Dictionary) -> float:
	var shown := clampf((_time - float(star.marked_at)) / maxf(mark_in_time, 0.001), 0.0, 1.0)
	if float(star.landed_at) < 0.0:
		return shown
	var over := _time - float(star.landed_at) - glow_hold
	return shown * (1.0 - clampf(over / maxf(glow_out_time, 0.001), 0.0, 1.0))


func _update_marks() -> void:
	var multi := _marks.multimesh
	for i in StarShowerSkill.STAR_COUNT:
		if i >= _stars.size():
			multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _origin))
			continue
		var star := _stars[i]
		var radius: float = star.radius
		var half := radius + mark_margin
		var at: Vector3 = star.point
		multi.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(half * 2.0, 1.0, half * 2.0)), at + Vector3.UP * mark_lift))
		multi.set_instance_custom_data(i, Color(_fall_of(star), _glow_of(star), half, radius))


func _update_stars() -> void:
	var small := _small.multimesh
	var tail := -fall_direction.normalized()
	_big.visible = false
	for i in StarShowerSkill.STAR_COUNT:
		var star: Dictionary = _stars[i] if i < _stars.size() else {}
		var hidden := star.is_empty() or float(star.landed_at) >= 0.0
		var is_final := i == StarShowerSkill.STAR_COUNT - 1
		var placed := Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), _origin)
		if not hidden:
			placed = _star_transform(star, tail, is_final)
		if is_final:
			_big.visible = not hidden
			_big.global_transform = placed
		else:
			small.set_instance_transform(i, placed)


## Where a falling star is: its head runs down the shared slant and ends exactly on its mark; the tail trails up it.
func _star_transform(star: Dictionary, tail: Vector3, is_final: bool) -> Transform3D:
	var u := _fall_of(star)
	var height := final_fall_height if is_final else fall_height
	var size_mult := final_scale if is_final else 1.0
	var grow := clampf(u / grow_share, 0.0, 1.0)
	var y_axis := tail
	var x_axis := y_axis.cross(Vector3.RIGHT).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	var basis := Basis(x_axis * star_half_width * size_mult, y_axis * star_length * size_mult * grow, z_axis * star_half_width * size_mult)
	var head: Vector3 = star.point + tail * height * (1.0 - u * u)
	return Transform3D(basis, head)


## The thread: a ribbon along the ground from each mark to the next, drawn out as the next one is made. Marks that
## lie on the same spot (a still cursor) have no thread between them.
func _update_thread() -> void:
	_thread_mesh.clear_surfaces()
	var segments: Array[int] = []
	for i in range(1, _stars.size()):
		if _segment_flat(_stars[i - 1], _stars[i]).length() >= MIN_SEGMENT:
			segments.append(i)
	if segments.is_empty():
		return
	_thread_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		_add_segment(_stars[i - 1], _stars[i])
	_thread_mesh.surface_end()


func _segment_flat(from_star: Dictionary, to_star: Dictionary) -> Vector3:
	var a: Vector3 = from_star.point
	var b: Vector3 = to_star.point
	return Vector3(b.x - a.x, 0.0, b.z - a.z)


func _add_segment(from_star: Dictionary, to_star: Dictionary) -> void:
	var a: Vector3 = from_star.point
	var flat := _segment_flat(from_star, to_star)
	var drawn := clampf((_time - float(to_star.marked_at)) / maxf(thread_draw_time, 0.001), 0.0, 1.0)
	var end := a + flat * drawn
	var side := flat.normalized().cross(Vector3.UP) * thread_half_width
	var lift := Vector3.UP * thread_lift
	var shade := Color(1.0, 1.0, 1.0, _glow_of(to_star))
	var corners: Array[Vector3] = [a - side, a + side, end + side, end - side]
	var uvs: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
	for k: int in [0, 1, 2, 0, 2, 3]:
		_thread_mesh.surface_set_color(shade)
		_thread_mesh.surface_set_uv(uvs[k])
		_thread_mesh.surface_add_vertex(corners[k] + lift)


## A star was marked: its mark shows and its star starts down.
func _on_star_marked(_index: int, point: Vector3, radius: float, is_final: bool) -> void:
	_stars.append({"point": point, "radius": radius, "final": is_final, "marked_at": _time, "landed_at": -1.0})


## A star landed: the flash and sparks of a small one, the main beat of the last.
func _on_star_landed(index: int, point: Vector3, radius: float, is_final: bool) -> void:
	if index < _stars.size():
		_stars[index].landed_at = _time
	if is_final:
		_land_final(point, radius)
		return
	_sprites.spawn(SkillSprites.KIND_BURST, point + Vector3.UP * 0.3, Vector3.ZERO, small_flash_size, small_flash_life, _core)
	for i in small_sparks:
		var angle := _rng.randf() * TAU
		var vel := Vector3(sin(angle), 0.0, cos(angle)) * _rng.randf_range(spark_speed * 0.5, spark_speed) + Vector3.UP * spark_lift * _rng.randf_range(0.6, 1.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * 0.2, vel, spark_size * _rng.randf_range(0.8, 1.2),
				spark_life * _rng.randf_range(0.7, 1.0), _light, 0.0, spark_fall)


## The last star: the core flash, the wave to exactly its radius, rubble, and the one shake, flash and hit stop.
func _land_final(point: Vector3, radius: float) -> void:
	_sprites.spawn(SkillSprites.KIND_RING, point + Vector3.UP * 0.06, Vector3.ZERO, radius * 2.0 / RING_RUN, wave_life, _light)
	_sprites.spawn(SkillSprites.KIND_BURST, point + Vector3.UP * 0.5, Vector3.ZERO, final_flash_size, final_flash_life, _core)
	for i in rubble_count:
		var angle := TAU * (float(i) + _rng.randf()) / float(rubble_count)
		var vel := Vector3(sin(angle), 0.0, cos(angle)) * _rng.randf_range(rubble_speed_min, rubble_speed_max) \
				+ Vector3.UP * rubble_lift * _rng.randf_range(0.6, 1.0)
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, point + Vector3.UP * 0.2, vel, rubble_size * _rng.randf_range(0.7, 1.3),
				rubble_life * _rng.randf_range(0.7, 1.0), _light if _rng.randf() < 0.6 else _core, 0.0, rubble_fall)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, point + Vector3.UP * 0.5, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)
