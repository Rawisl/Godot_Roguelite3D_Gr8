class_name SoulLanternFx
extends Node3D
## The lantern of Soul Lantern, drawn from a live SoulLanternSkill so the picture can never drift from the
## logic. A paper lantern (a lathe-turned mesh, ribs and ten soul marks drawn by the shader) floats by the
## commander's shoulder, following with a soft lag, dim while it waits and growing from min_size to max_size
## metres with the souls it holds. Each soul the skill gathers is a wisp that flies on a curve from where the
## enemy fell into the lantern in wisp_fly_time seconds (one multimesh of at most SOUL_CAP) and lights the
## next mark; the tenth makes the lantern flare once. In the last ring_lead seconds a thin ring lies on the
## ground with its outer edge on the exact blast radius, following the commander. When the time is up the
## lantern rises over the commander and brightens; the blast (the skill's blast signal) breaks it into paper,
## bursts a bright core and sends a wave out that stops on the radius, and it is the only beat that shakes
## the camera, flashes light and stops the game for a moment. Then as many wisps as souls drift up into the
## sky. The cast opens a thin ring under the feet. Time is game time, so it holds on Pause; flicker 0
## (Reduce flashing) keeps the light still. Frees itself once the skill is gone and every wisp and sprite has
## faded; a skill cut before the blast takes the lantern and its wisps away at once.

const SKILL_ID := &"soul_lantern"
## Sectors the lantern body is turned with: two to each of the marks on it.
const SEGMENTS := 20
const FREE := 0
const FLYING := 1
const INSIDE := 2
const DRIFTING := 3

@export var lantern_material: ShaderMaterial = preload("res://art/materials/skill_soul_lantern.tres")
@export var wisp_material: ShaderMaterial = preload("res://art/materials/skill_soul_wisp.tres")
@export var ring_material: ShaderMaterial = preload("res://art/materials/skill_soul_ring.tres")
@export_group("Lantern")
## The lantern's height in metres with no souls and with every soul.
@export var min_size := 0.4
@export var max_size := 0.8
## Where it floats: metres to the commander's right and above its feet, and how far it bobs.
@export var shoulder_side := 0.6
@export var shoulder_height := 1.55
@export var bob_height := 0.05
@export var bob_time := 1.8
## Seconds the lantern takes to catch up with where it should be (a larger number lags more).
@export var follow_lag := 0.18
## Seconds the lantern takes to grow to the size its souls ask for.
@export var grow_time := 0.25
## At the blast: metres above the commander's feet it has risen to, and how much bigger it has grown.
@export var rise_height := 2.2
@export var rise_growth := 1.25
## Seconds the white flare of the tenth soul lasts, and the small flare of every soul as it lands.
@export var flare_time := 0.45
@export_range(0.0, 1.0) var soul_flare := 0.25
@export_group("Souls")
## Seconds a soul takes to fly into the lantern, how high its path arches and how far it bends aside, in metres.
@export var wisp_fly_time := 0.5
@export var wisp_arch := 0.9
@export var wisp_bend := 0.5
## Height above the ground a soul starts from, and its size in metres.
@export var wisp_start_height := 0.6
@export var wisp_size := 0.4
## Seconds between two trail sparks behind a flying soul, and their size and life.
@export var trail_gap := 0.04
@export var trail_size := 0.14
@export var trail_life := 0.2
## The souls that drift up after the blast: seconds they last, metres they spread from the centre, metres a
## second they rise (least, most) and how far they sway aside.
@export var drift_life := 1.5
@export var drift_spread := 0.8
@export var drift_rise_min := 2.2
@export var drift_rise_max := 3.4
@export var drift_sway := 0.4
@export_group("Ring")
## Seconds before the blast the ground ring shows, and the seconds it takes to fade in.
@export var ring_lead := 1.0
@export var ring_fade_time := 0.25
## The ring's width in metres, the metres its quad reaches past the radius, and its lift off the ground.
@export var ring_width := 0.14
@export var ring_margin := 0.4
@export var ring_lift := 0.06
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## The blast: height of its flash above the ground, the core burst's size in metres and its seconds, and the
## seconds the wave takes to reach the radius.
@export var blast_height := 1.0
@export var core_size := 2.6
@export var core_life := 0.3
@export var wave_life := 0.38
## Paper the lantern breaks into: how many pieces, their size and seconds.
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
var _ring: MeshInstance3D
## The glow colours the sprites take from the materials.
var _glow := Color.WHITE
var _core := Color.WHITE
var _paper := Color.WHITE
## The lantern's place, size, and the share of its flare that is left.
var _lantern_pos := Vector3.ZERO
var _size := 0.4
var _flare := 0.0
var _landed := 0
var _blasted := false
var _ended := false
var _rng := RandomNumberGenerator.new()
## One entry per soul (SOUL_CAP of them): {state, age, life, from, bend, pos, vel, sway}.
var _wisps: Array[Dictionary] = []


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
	ring_material = ring_material.duplicate() as ShaderMaterial
	_glow = lantern_material.get_shader_parameter(&"glow_color")
	_core = lantern_material.get_shader_parameter(&"core_color")
	_paper = lantern_material.get_shader_parameter(&"paper_color")
	for material in [lantern_material, wisp_material, ring_material]:
		(material as ShaderMaterial).set_shader_parameter(&"flicker", flicker)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_lantern()
	_build_wisps()
	_build_ring()
	for i in SoulLanternSkill.SOUL_CAP:
		_wisps.append({"state": FREE, "age": 0.0, "life": 1.0, "from": Vector3.ZERO, "bend": Vector3.ZERO,
				"pos": Vector3.ZERO, "vel": Vector3.ZERO, "sway": 0.0})
	skill.soul_gathered.connect(_on_soul_gathered)
	skill.blast.connect(_on_blast)
	_lantern_pos = _shoulder_spot(skill.caster)
	_size = min_size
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


## The ring on the ground: a flat quad two units wide, scaled to the radius each frame.
func _build_ring() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	_ring = MeshInstance3D.new()
	_ring.name = "BlastRing"
	_ring.mesh = quad
	_ring.material_override = ring_material
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not _ended and _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion():
		_update(delta)
		_shed_trail(delta)
		return
	_finish(delta)


## The skill is gone. Without a blast the lantern and its wisps go at once; after one the wisps drift on until they fade.
func _finish(delta: float) -> void:
	if not _ended:
		_ended = true
		_lantern.visible = false
		_ring.visible = false
		if not _blasted:
			_clear_wisps()
	_drift(delta)
	_write_wisps()
	if not _sprites.busy() and _wisps.all(func(wisp: Dictionary) -> bool: return wisp.state == FREE):
		queue_free()


func _clear_wisps() -> void:
	for wisp in _wisps:
		wisp.state = FREE
	_wisp_mm.visible_instance_count = 0


## Moves everything on to the skill's state this frame.
func _update(delta: float) -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	_flare = maxf(_flare - delta / maxf(flare_time, 0.001), 0.0)
	_update_lantern(caster, delta)
	_update_ring(caster)
	_fly_wisps(delta)
	_write_wisps()
	ShaderParams.set_param(_wisp_node, &"game_time", _time)


## Where the lantern floats: to the right of the way the commander looks, at shoulder height.
func _shoulder_spot(caster: Node3D) -> Vector3:
	var aim: Variant = caster.get(&"aim_dir")
	var facing := aim as Vector3 if aim is Vector3 and not (aim as Vector3).is_zero_approx() else Vector3.FORWARD
	var side := facing.cross(Vector3.UP).normalized()
	return caster.global_position + side * shoulder_side + Vector3.UP * shoulder_height


func _update_lantern(caster: Node3D, delta: float) -> void:
	var rise := _skill.rise_progress()
	var eased := rise * rise * (3.0 - 2.0 * rise)
	var target := _shoulder_spot(caster).lerp(caster.global_position + Vector3.UP * rise_height, eased)
	target.y += sin(_time * TAU / maxf(bob_time, 0.001)) * bob_height * (1.0 - eased)
	_lantern_pos = _lantern_pos.lerp(target, 1.0 - exp(-delta / maxf(follow_lag, 0.001)))
	var full := float(_landed) / float(SoulLanternSkill.SOUL_CAP)
	_size = lerpf(_size, lerpf(min_size, max_size, full), 1.0 - exp(-delta / maxf(grow_time, 0.001)))
	var height := _size * lerpf(1.0, rise_growth, eased)
	_lantern.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * height), _lantern_pos)
	ShaderParams.set_param(_lantern, &"souls", float(_landed))
	ShaderParams.set_param(_lantern, &"brightness", eased)
	ShaderParams.set_param(_lantern, &"flare", _flare)
	ShaderParams.set_param(_lantern, &"game_time", _time)


## The ring on the ground, with its outer edge on the radius the blast would have now.
func _update_ring(caster: Node3D) -> void:
	var left := _skill.time_left()
	_ring.visible = left <= ring_lead and not _skill.has_blasted()
	if not _ring.visible:
		return
	var radius := _skill.blast_radius()
	var half := radius + ring_margin
	_ring.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(half, 1.0, half)),
			Vector3(caster.global_position.x, caster.global_position.y + ring_lift, caster.global_position.z))
	ShaderParams.set_param(_ring, &"outer", radius / half)
	ShaderParams.set_param(_ring, &"inner", maxf(radius - ring_width, 0.0) / half)
	ShaderParams.set_param(_ring, &"fade", clampf((ring_lead - left) / maxf(ring_fade_time, 0.001), 0.0, 1.0))
	ShaderParams.set_param(_ring, &"game_time", _time)


## A soul fell: its wisp starts at the corpse and bends towards the lantern.
func _on_soul_gathered(index: int, point: Vector3) -> void:
	if index < 0 or index >= _wisps.size():
		return
	var side := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
	var wisp := _wisps[index]
	wisp.state = FLYING
	wisp.age = 0.0
	wisp.life = wisp_fly_time
	wisp.from = point + Vector3.UP * wisp_start_height
	wisp.bend = side.normalized() * wisp_bend + Vector3.UP * wisp_arch
	wisp.pos = wisp.from
	wisp.sway = _rng.randf() * TAU


## Flies each soul on a curve that ends in the lantern wherever it floats now.
func _fly_wisps(delta: float) -> void:
	for wisp in _wisps:
		match wisp.state:
			FLYING:
				_step_flying(wisp, delta)
			DRIFTING:
				_step_drifting(wisp, delta)


func _step_flying(wisp: Dictionary, delta: float) -> void:
	wisp.age += delta
	var t := clampf(float(wisp.age) / float(wisp.life), 0.0, 1.0)
	var from: Vector3 = wisp.from
	var bend: Vector3 = wisp.bend
	var control := (from + _lantern_pos) * 0.5 + bend
	var eased := t * t * (3.0 - 2.0 * t)
	wisp.pos = from.lerp(control, eased).lerp(control.lerp(_lantern_pos, eased), eased)
	if t < 1.0:
		return
	wisp.state = INSIDE
	_landed += 1
	_flare = maxf(_flare, 1.0 if _landed >= SoulLanternSkill.SOUL_CAP else soul_flare)


func _step_drifting(wisp: Dictionary, delta: float) -> void:
	wisp.age += delta
	if float(wisp.age) >= float(wisp.life):
		wisp.state = FREE
		return
	var vel: Vector3 = wisp.vel
	wisp.sway += delta * 2.0
	wisp.pos = (wisp.pos as Vector3) + (vel + Vector3(cos(float(wisp.sway)), 0.0, sin(float(wisp.sway))) * drift_sway) * delta


## After the skill is gone only the drifting wisps still move.
func _drift(delta: float) -> void:
	for wisp in _wisps:
		if wisp.state == DRIFTING:
			_step_drifting(wisp, delta)


## Writes the flying and the drifting wisps into the multimesh.
func _write_wisps() -> void:
	var count := 0
	for wisp in _wisps:
		if wisp.state != FLYING and wisp.state != DRIFTING:
			continue
		var k := clampf(float(wisp.age) / float(wisp.life), 0.0, 1.0)
		var drifting := 1.0 if wisp.state == DRIFTING else 0.0
		var size := wisp_size * (1.0 - 0.35 * k * (1.0 - drifting))
		_wisp_mm.set_instance_transform(count, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), wisp.pos))
		_wisp_mm.set_instance_color(count, Color(1.0, 1.0, 1.0, 1.0))
		_wisp_mm.set_instance_custom_data(count, Color(k, fposmod(float(wisp.sway), 1.0), drifting, 0.0))
		count += 1
	_wisp_mm.visible_instance_count = count


## A small spark behind every wisp in flight, every trail_gap seconds.
func _shed_trail(delta: float) -> void:
	_trail_left -= delta
	if _trail_left > 0.0:
		return
	_trail_left = trail_gap
	for wisp in _wisps:
		if wisp.state == FLYING:
			_sprites.spawn(SkillSprites.KIND_SPARK, wisp.pos, Vector3.ZERO, trail_size, trail_life, _glow)


## The blast: the lantern breaks into paper, a core bursts and a wave runs out to the radius; the souls drift up.
func _on_blast(point: Vector3, radius: float, souls: int) -> void:
	_blasted = true
	_lantern.visible = false
	_ring.visible = false
	var at := point + Vector3.UP * blast_height
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, core_size, core_life, _core)
	# The wave stops on the radius: the ring sprite runs out to 0.95 of the quad's half width.
	_sprites.spawn(SkillSprites.KIND_RING, Vector3(point.x, point.y + ring_lift, point.z), Vector3.ZERO,
			radius * 2.0 / 0.95, wave_life, _glow)
	for i in shards:
		var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.5, 1.5), _rng.randf_range(-1.0, 1.0)) * 2.0
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, _lantern_pos, kick, shard_size * _rng.randf_range(0.8, 1.4),
				shard_life * _rng.randf_range(0.7, 1.0), _paper if _rng.randf() < 0.6 else _glow, 2.5, 3.0)
	_release_wisps(point, souls)
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## As many wisps as souls rise from around the blast. A wisp still flying joins them where it is.
func _release_wisps(point: Vector3, souls: int) -> void:
	var released := 0
	for wisp in _wisps:
		if released >= souls:
			wisp.state = FREE
			continue
		var spread := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.0, drift_spread)
		wisp.state = DRIFTING
		wisp.age = 0.0
		wisp.life = drift_life * _rng.randf_range(0.8, 1.0)
		wisp.pos = point + Vector3(spread.x, blast_height, spread.y)
		wisp.vel = Vector3.UP * _rng.randf_range(drift_rise_min, drift_rise_max)
		wisp.sway = _rng.randf() * TAU
		released += 1
