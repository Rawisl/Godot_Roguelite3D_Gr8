class_name SoulLanternFx
extends Node3D
## The lantern and its souls, drawn from a live SoulLanternSkill so the picture can never drift from the
## logic. A paper lantern (a lathe-turned mesh, ribs and ten soul marks drawn by the shader) floats by the
## model's shoulder, following with a soft lag, dim while it waits and growing from min_size to max_size
## metres with the souls it holds. Each soul the skill gathers is a wisp that flies in from where the enemy
## fell and lights the next mark; every soul is one multimesh quad (at most SOUL_CAP) placed where the skill
## flies it: circling the lantern while it rests, a short trail behind it when it dashes through an enemy. A
## hit is a small burst on the enemy. When the time is up the lantern breaks into paper and the souls drift
## up into the sky. The cast opens a thin ring under the feet. Time is game time, so it holds on Pause;
## flicker 0 (Reduce flashing) keeps the light still. Frees itself once the skill is gone and every wisp and
## sprite has faded; a skill cut early takes the lantern and its wisps away at once.

const SKILL_ID := &"soul_lantern"
## Sectors the lantern body is turned with: two to each of the marks on it.
const SEGMENTS := 20

@export var lantern_material: ShaderMaterial = preload("res://art/materials/skill_soul_lantern.tres")
@export var wisp_material: ShaderMaterial = preload("res://art/materials/skill_soul_wisp.tres")
@export_group("Lantern")
## The lantern's height in metres with no souls and with every soul.
@export var min_size := 0.4
@export var max_size := 0.8
## How far it bobs, and the seconds a bob takes.
@export var bob_height := 0.05
@export var bob_time := 1.8
## Seconds the lantern takes to catch up with where it should be (a larger number lags more).
@export var follow_lag := 0.18
## Seconds the lantern takes to grow to the size its souls ask for.
@export var grow_time := 0.25
## Seconds the white flare of a gathered soul lasts, and its strength.
@export var flare_time := 0.45
@export_range(0.0, 1.0) var soul_flare := 0.25
@export_group("Souls")
## A soul's size in metres at rest and while it dashes.
@export var wisp_size := 0.4
@export var dash_size := 0.55
## Seconds between two trail sparks behind a dashing soul, and their size and life.
@export var trail_gap := 0.03
@export var trail_size := 0.2
@export var trail_life := 0.18
## A hit: size of its burst and its seconds.
@export var hit_burst_size := 0.9
@export var hit_burst_life := 0.2
## The souls that drift up at the end: seconds they last, metres they spread from the lantern, metres a
## second they rise (least, most) and how far they sway aside.
@export var drift_life := 1.5
@export var drift_spread := 0.5
@export var drift_rise_min := 2.2
@export var drift_rise_max := 3.4
@export var drift_sway := 0.4
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## Paper the lantern breaks into at the end: how many pieces, their size and seconds.
@export var shards := 8
@export var shard_size := 0.16
@export var shard_life := 0.7

var _skill: SoulLanternSkill
var _feel: SkillFeelFx
var _tier := 0
var _time := 0.0
var _trail_left := 0.0
var _sprites: SkillSprites
var _lantern: MeshInstance3D
var _wisp_mm: MultiMesh
var _wisp_node: MultiMeshInstance3D
## The glow colours the sprites take from the materials.
var _glow := Color.WHITE
var _core := Color.WHITE
var _paper := Color.WHITE
## The lantern's place, size, and the share of its flare that is left.
var _lantern_pos := Vector3.ZERO
var _size := 0.4
var _flare := 0.0
var _seen_souls := 0
var _ended := false
var _rng := RandomNumberGenerator.new()
## The souls' places while the skill lives, kept for the drift at the end.
var _last_souls: Array[Dictionary] = []
## Souls drifting up after the end: {pos, vel, age, life, sway}.
var _drifting: Array[Dictionary] = []


## The body of the lantern: a lathe of unit height with its middle at the origin, UV.x round it and UV.y up it.
static func lantern_mesh() -> ArrayMesh:
	var profile: Array[Vector2] = [Vector2(0.17, -0.5), Vector2(0.31, -0.43), Vector2(0.41, -0.24), Vector2(0.45, 0.0),
			Vector2(0.41, 0.24), Vector2(0.31, 0.43), Vector2(0.17, 0.5)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := profile.size()
	for row in rows - 1:
		for i in SEGMENTS:
			var a := _lathe_vertex(profile, row, i)
			var b := _lathe_vertex(profile, row, i + 1)
			var c := _lathe_vertex(profile, row + 1, i)
			var d := _lathe_vertex(profile, row + 1, i + 1)
			_add_vertex(tool, a)
			_add_vertex(tool, b)
			_add_vertex(tool, c)
			_add_vertex(tool, b)
			_add_vertex(tool, d)
			_add_vertex(tool, c)
	# The two lids: a fan of the end ring round its middle.
	for i in SEGMENTS:
		var top_mid := {"pos": Vector3(0.0, profile[rows - 1].y, 0.0), "uv": Vector2((float(i) + 0.5) / SEGMENTS, 1.0)}
		_add_vertex(tool, top_mid)
		_add_vertex(tool, _lathe_vertex(profile, rows - 1, i))
		_add_vertex(tool, _lathe_vertex(profile, rows - 1, i + 1))
		var bottom_mid := {"pos": Vector3(0.0, profile[0].y, 0.0), "uv": Vector2((float(i) + 0.5) / SEGMENTS, 0.0)}
		_add_vertex(tool, bottom_mid)
		_add_vertex(tool, _lathe_vertex(profile, 0, i + 1))
		_add_vertex(tool, _lathe_vertex(profile, 0, i))
	tool.generate_normals()
	return tool.commit()


static func _lathe_vertex(profile: Array[Vector2], row: int, sector: int) -> Dictionary:
	var angle := float(sector) / float(SEGMENTS) * TAU
	var ring := profile[row]
	return {"pos": Vector3(cos(angle) * ring.x, ring.y, sin(angle) * ring.x),
			"uv": Vector2(float(sector) / float(SEGMENTS), ring.y + 0.5)}


static func _add_vertex(tool: SurfaceTool, vertex: Dictionary) -> void:
	tool.set_uv(vertex.uv)
	tool.add_vertex(vertex.pos)


## skill is the live SoulLanternSkill; feel plays the main beat; flicker is 1, or 0 to keep the light still.
func setup(skill: SoulLanternSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_rng.randomize()
	lantern_material = lantern_material.duplicate() as ShaderMaterial
	wisp_material = wisp_material.duplicate() as ShaderMaterial
	_glow = lantern_material.get_shader_parameter(&"glow_color")
	_core = lantern_material.get_shader_parameter(&"core_color")
	_paper = lantern_material.get_shader_parameter(&"paper_color")
	for material in [lantern_material, wisp_material]:
		(material as ShaderMaterial).set_shader_parameter(&"flicker", flicker)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_lantern()
	_build_wisps()
	skill.soul_gathered.connect(_on_soul_gathered)
	skill.soul_hit.connect(_on_soul_hit)
	_lantern_pos = skill.lantern_spot()
	_size = min_size
	_seen_souls = skill.soul_count()
	InstantCastRing.play(_sprites, skill.caster.global_position, cast_ring_size, cast_ring_life, _glow)
	_update(0.0)


func _build_lantern() -> void:
	_lantern = MeshInstance3D.new()
	_lantern.name = "Lantern"
	_lantern.mesh = lantern_mesh()
	_lantern.material_override = lantern_material
	_lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern.top_level = true
	add_child(_lantern)


func _build_wisps() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_wisp_mm = MultiMesh.new()
	_wisp_mm.transform_format = MultiMesh.TRANSFORM_3D
	_wisp_mm.use_colors = true
	_wisp_mm.use_custom_data = true
	_wisp_mm.mesh = quad
	_wisp_mm.instance_count = SoulLanternSkill.SOUL_CAP
	_wisp_mm.visible_instance_count = 0
	_wisp_mm.custom_aabb = AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0))
	_wisp_node = MultiMeshInstance3D.new()
	_wisp_node.name = "Wisps"
	_wisp_node.multimesh = _wisp_mm
	_wisp_node.material_override = wisp_material
	_wisp_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wisp_node.top_level = true
	add_child(_wisp_node)
	_wisp_node.global_transform = Transform3D.IDENTITY


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not _ended and _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion():
		_update(delta)
		_shed_trail(delta)
		return
	_finish(delta)


## The skill is gone. The lantern breaks into paper and the souls drift up until they fade.
func _finish(delta: float) -> void:
	if not _ended:
		_ended = true
		_lantern.visible = false
		_break_lantern()
		_release_souls()
	_step_drifting(delta)
	_write_drifting()
	if not _sprites.busy() and _drifting.is_empty():
		queue_free()


## Moves everything on to the skill's state this frame.
func _update(delta: float) -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	_flare = maxf(_flare - delta / maxf(flare_time, 0.001), 0.0)
	_update_lantern(delta)
	_write_souls()
	ShaderParams.set_param(_wisp_node, &"game_time", _time)


func _update_lantern(delta: float) -> void:
	var target := _skill.lantern_spot()
	target.y += sin(_time * TAU / maxf(bob_time, 0.001)) * bob_height
	_lantern_pos = _lantern_pos.lerp(target, 1.0 - exp(-delta / maxf(follow_lag, 0.001)))
	var count := _skill.soul_count()
	if count > _seen_souls:
		_flare = maxf(_flare, soul_flare)
		_seen_souls = count
	var full := float(count) / float(SoulLanternSkill.SOUL_CAP)
	_size = lerpf(_size, lerpf(min_size, max_size, full), 1.0 - exp(-delta / maxf(grow_time, 0.001)))
	_lantern.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _size), _lantern_pos)
	ShaderParams.set_param(_lantern, &"souls", float(count))
	ShaderParams.set_param(_lantern, &"brightness", 0.0)
	ShaderParams.set_param(_lantern, &"flare", _flare)
	ShaderParams.set_param(_lantern, &"game_time", _time)


## Writes every soul into the multimesh where the skill has it.
func _write_souls() -> void:
	_last_souls = _skill.soul_states()
	var count := 0
	for soul in _last_souls:
		var dashing: bool = soul.state == SoulLanternSkill.DASHING
		var size := dash_size if dashing else wisp_size
		_wisp_mm.set_instance_transform(count, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), soul.pos))
		_wisp_mm.set_instance_color(count, Color(1.0, 1.0, 1.0, 1.0))
		_wisp_mm.set_instance_custom_data(count, Color(0.5, float(count) * 0.37, 0.0, 0.0))
		count += 1
	_wisp_mm.visible_instance_count = count


## A small spark behind every soul that dashes, every trail_gap seconds.
func _shed_trail(delta: float) -> void:
	_trail_left -= delta
	if _trail_left > 0.0:
		return
	_trail_left = trail_gap
	for soul in _last_souls:
		if soul.state == SoulLanternSkill.DASHING:
			_sprites.spawn(SkillSprites.KIND_SPARK, soul.pos, Vector3.ZERO, trail_size, trail_life, _glow)


## A new soul: a small burst where the enemy fell.
func _on_soul_gathered(_index: int, point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_GLOW, point + Vector3.UP * 0.6, Vector3.ZERO, wisp_size, 0.3, _glow)


func _on_soul_hit(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, hit_burst_size, hit_burst_life, _core)


## The lantern breaks into paper.
func _break_lantern() -> void:
	for i in shards:
		var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.5, 1.5), _rng.randf_range(-1.0, 1.0)) * 2.0
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, _lantern_pos, kick, shard_size * _rng.randf_range(0.8, 1.4),
				shard_life * _rng.randf_range(0.7, 1.0), _paper if _rng.randf() < 0.6 else _glow, 2.5, 3.0)


## Every soul rises from where it was.
func _release_souls() -> void:
	_wisp_mm.visible_instance_count = 0
	for soul in _last_souls:
		var spread := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, drift_spread)
		_drifting.append({"pos": (soul.pos as Vector3) + Vector3(spread.x, 0.0, spread.y), "age": 0.0,
				"life": drift_life * _rng.randf_range(0.8, 1.0), "sway": _rng.randf() * TAU,
				"vel": Vector3.UP * _rng.randf_range(drift_rise_min, drift_rise_max)})


func _step_drifting(delta: float) -> void:
	for soul in _drifting:
		soul.age += delta
		soul.sway += delta * 2.0
		soul.pos = (soul.pos as Vector3) + ((soul.vel as Vector3) + Vector3(cos(float(soul.sway)), 0.0, sin(float(soul.sway))) * drift_sway) * delta
	_drifting = _drifting.filter(func(soul: Dictionary) -> bool: return float(soul.age) < float(soul.life))


func _write_drifting() -> void:
	var count := 0
	for soul in _drifting:
		var k := clampf(float(soul.age) / float(soul.life), 0.0, 1.0)
		_wisp_mm.set_instance_transform(count, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * wisp_size), soul.pos))
		_wisp_mm.set_instance_color(count, Color(1.0, 1.0, 1.0, 1.0))
		_wisp_mm.set_instance_custom_data(count, Color(k, fposmod(float(soul.sway), 1.0), 1.0, 0.0))
		count += 1
	_wisp_mm.visible_instance_count = count
