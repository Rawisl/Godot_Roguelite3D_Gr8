class_name SoulLanternFx
extends Node3D
## The lantern and its souls, drawn and heard from a live SoulLanternSkill so neither can drift from the logic.
## A paper lantern (a lathe-turned mesh, ribs and eight soul marks drawn by the shader) grows out of a point by
## the model's shoulder, a ring opening when it is whole, and the souls it starts with light round it one by
## one. It follows with a soft lag in a halo of motes, growing from min_size to max_size with the souls it
## holds and lighting one mark each; a new soul streams in from where the enemy fell, the lantern flares and
## every soul jumps; full, a band of light climbs it. Every soul is one multimesh quad (at most SOUL_CAP,
## skill_soul_wisp.gdshader) placed where the skill flies it: round and calm while it rests, a ring drawing
## tight round it just before it goes, a white-blue comet while it dashes, dim on the way back. A hit is a
## small burst on the enemy. In its last seconds the lantern dims; at the end it shrinks away and the souls
## drift up, with no blast. Time is game time, so it holds on Pause; flicker 0 (Reduce flashing) keeps the
## light still. Frees itself once the skill is gone and everything has faded.

const SKILL_ID := &"soul_lantern"
## Metres past the orbit within which a soul still follows the lantern that is seen.
const LAG_REACH := 2.0
## Sectors the lantern body is turned with: two to each of the marks on it.
const SEGMENTS := 20

@export var lantern_material: ShaderMaterial = preload("res://art/materials/skill_soul_lantern.tres")
@export var wisp_material: ShaderMaterial = preload("res://art/materials/skill_soul_wisp.tres")
@export var hum_sound: AudioStream = preload("res://audio/sfx/skills/soul_hum.ogg")
## The hum's loudness with no souls and with every soul.
@export var hum_quiet_db := -22.0
@export var hum_full_db := -14.0
@export_group("Lantern")
## Seconds the lantern takes to form, and before the first soul lights and between two of them.
@export var form_time := 0.45
@export var soul_show_gap := 0.14
## Seconds before the end in which it dims, and seconds it takes to shrink away.
@export var dim_time := 2.0
@export var shrink_time := 0.7
## The lantern's height in metres with no souls and with every soul.
@export var min_size := 0.45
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
## A soul's width in metres at rest and while it dashes, the length of its tail at rest and dashing, and the
## seconds before it goes in which the ring draws tight.
@export var wisp_size := 0.24
@export var dash_size := 0.34
@export var rest_tail := 0.18
@export var dash_tail := 1.1
@export var ready_time := 0.3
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
## Motes the lantern leaves as it goes, their size and seconds.
@export var shards := 14
@export var shard_size := 0.14
@export var shard_life := 0.9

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
## The lantern's shape shrinking away after the end.
var _husk: MeshInstance3D
var _end_age := 0.0
var _initial_souls := 0
var _shown_souls := 0
var _pulse := 0.0
var _mote_left := 0.0
var _states: Array[int] = []
var _hum: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0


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
	_initial_souls = _seen_souls
	InstantCastRing.play(_sprites, skill.caster.global_position, cast_ring_size, cast_ring_life, _glow)
	_start_sounds()
	_play("soul_appear", -6.0)
	_update(0.0)


func _build_lantern() -> void:
	_lantern = MeshInstance3D.new()
	_lantern.name = "Lantern"
	_lantern.mesh = lantern_mesh()
	_lantern.material_override = lantern_material
	_lantern.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern.top_level = true
	add_child(_lantern)


func _start_sounds() -> void:
	for i in 4:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)
	var stream := hum_sound.duplicate() as AudioStreamOggVorbis
	if stream == null:
		return
	stream.loop = true
	_hum = AudioStreamPlayer.new()
	_hum.stream = stream
	_hum.bus = &"SFX"
	_hum.volume_db = hum_quiet_db
	_hum.autoplay = true
	add_child(_hum)


func _play(file: String, volume_db: float, pitch := 1.0) -> void:
	var stream := load("res://audio/sfx/skills/%s.ogg" % file) as AudioStream
	if stream == null or _voices.is_empty() or not is_inside_tree():
		return
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = pitch
	voice.play()


func _build_wisps() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_wisp_mm = SkillMultiMesh.make(quad, SoulLanternSkill.SOUL_CAP, AABB(Vector3(-300.0, -60.0, -300.0), Vector3(600.0, 120.0, 600.0)), true, true)
	_wisp_mm.visible_instance_count = 0
	_wisp_node = SkillMultiMesh.attach(self, "Wisps", _wisp_mm, wisp_material)


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not _ended and _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion():
		_update(delta)
		_shed_trail(delta)
		return
	_finish(delta)


## The skill is gone. The lantern shrinks away into motes and the souls drift up until they fade.
func _finish(delta: float) -> void:
	if not _ended:
		_ended = true
		if _hum != null:
			_hum.stop()
		_play("soul_end", -8.0)
		_start_husk()
		_lantern.visible = false
		_break_lantern()
		_release_souls()
	_end_age += delta
	_shrink_husk()
	_step_drifting(delta)
	_write_drifting()
	if not _sprites.busy() and _drifting.is_empty() and _end_age >= shrink_time:
		queue_free()


func _start_husk() -> void:
	_husk = MeshInstance3D.new()
	_husk.name = "Husk"
	_husk.mesh = _lantern.mesh
	_husk.material_override = lantern_material
	_husk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_husk.top_level = true
	add_child(_husk)


func _shrink_husk() -> void:
	var left := 1.0 - clampf(_end_age / maxf(shrink_time, 0.001), 0.0, 1.0)
	_husk.visible = left > 0.0
	_husk.global_transform = Transform3D(Basis(Vector3.UP, _end_age * 3.0) * Basis.from_scale(Vector3.ONE * maxf(_size * left, 0.001)),
			_lantern_pos + Vector3.UP * (1.0 - left) * 0.4)
	ShaderParams.set_param(_husk, &"power", left * 0.6)


## Moves everything on to the skill's state this frame.
func _update(delta: float) -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	_flare = maxf(_flare - delta / maxf(flare_time, 0.001), 0.0)
	_pulse = maxf(_pulse - delta / 0.3, 0.0)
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
	var formed := clampf(_time / maxf(form_time, 0.001), 0.0, 1.0)
	formed = 1.0 - pow(1.0 - formed, 3.0)
	var shown := _size * maxf(formed, 0.05) * (1.0 + _pulse * 0.12)
	_lantern.global_transform = Transform3D(Basis(Vector3.UP, sin(_time * 0.9) * 0.3) * Basis.from_scale(Vector3.ONE * shown), _lantern_pos)
	var power := clampf(_skill.time_left() / maxf(dim_time, 0.001), 0.25, 1.0)
	ShaderParams.set_param(_lantern, &"souls", float(count))
	ShaderParams.set_param(_lantern, &"brightness", _pulse * 0.6 + (0.4 if count >= SoulLanternSkill.SOUL_CAP else 0.0))
	ShaderParams.set_param(_lantern, &"flare", _flare)
	ShaderParams.set_param(_lantern, &"full", 1.0 if count >= SoulLanternSkill.SOUL_CAP else 0.0)
	ShaderParams.set_param(_lantern, &"power", power)
	ShaderParams.set_param(_lantern, &"game_time", _time)
	if _hum != null:
		_hum.volume_db = lerpf(hum_quiet_db, hum_full_db, full) - (1.0 - power) * 10.0
	_shed_motes(delta, count, power)


## The soft light round the lantern and motes rising off it, more the fuller it is.
func _shed_motes(delta: float, count: int, power: float) -> void:
	_mote_left -= delta
	if _mote_left > 0.0:
		return
	_mote_left = 0.12
	var full := float(count) / float(SoulLanternSkill.SOUL_CAP)
	var halo := _glow
	halo.a = (0.25 + 0.35 * full) * power
	_sprites.spawn(SkillSprites.KIND_GLOW, _lantern_pos, Vector3.ZERO, _size * (1.6 + full), 0.3, halo)
	if _rng.randf() < 0.4 + 0.6 * full:
		var at := _lantern_pos + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.2), _rng.randf_range(-0.3, 0.3))
		_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3.UP * 0.4, trail_size * 0.45, 0.6, _glow, 0.5)


## Writes every soul into the multimesh where the skill has it, shaped by what it is doing.
func _write_souls() -> void:
	_last_souls = _skill.soul_states()
	var count := 0
	for soul in _last_souls:
		var state: int = soul.state
		var dashing := state == SoulLanternSkill.DASHING
		var width := dash_size if dashing else wisp_size
		var long := dash_tail if dashing else rest_tail
		var way: Vector3 = Vector3.UP
		var ready := 0.0
		var alpha := 1.0
		if dashing:
			way = soul.dir
		elif state == SoulLanternSkill.RESTING:
			way = Vector3.UP
			ready = clampf(1.0 - float(soul.rest) / maxf(ready_time, 0.001), 0.0, 1.0)
		else:
			var to := _lantern_pos - (soul.pos as Vector3)
			way = to.normalized() if not to.is_zero_approx() else Vector3.UP
			long = dash_tail * 0.5 if state == SoulLanternSkill.ARRIVING else rest_tail * 2.0
			alpha = 1.0 if state == SoulLanternSkill.ARRIVING else 0.55
		# The souls the lantern starts with light one by one.
		if count < _initial_souls:
			var lit := clampf((_time - form_time * 0.6 - soul_show_gap * float(count)) / 0.2, 0.0, 1.0)
			width *= lit
			long *= lit
			if lit > 0.0 and count >= _shown_souls:
				_shown_souls = count + 1
				_play("soul_ting", -12.0, 1.0 + 0.12 * float(count))
		if count >= _states.size():
			_states.append(state)
		if dashing and _states[count] != state:
			_play("soul_dash", -14.0, _rng.randf_range(0.9, 1.15))
		_states[count] = state
		width *= 1.0 + _pulse * 0.45
		_wisp_mm.set_instance_transform(count, _soul_transform(_seen_at(soul.pos), way, long, width))
		_wisp_mm.set_instance_color(count, Color(1.0 if dashing else 0.0, 1.0, 1.0, alpha))
		_wisp_mm.set_instance_custom_data(count, Color(0.0, float(count) * 0.37, 0.0, ready))
		count += 1
	_wisp_mm.visible_instance_count = count


## Where a soul at point is drawn. The skill circles the souls round the lantern's place, but the lantern seen
## trails behind it and bobs, so a soul near it is carried along; the pull is gone LAG_REACH metres out.
func _seen_at(point: Vector3) -> Vector3:
	var spot := _skill.lantern_spot()
	var away := maxf(point.distance_to(spot) - SoulLanternSkill.ORBIT_RADIUS, 0.0)
	return point + (_lantern_pos - spot) * clampf(1.0 - away / LAG_REACH, 0.0, 1.0)


## The transform of a soul's quad: its X axis the way it moves, as long as its tail, its Y as wide as it is.
func _soul_transform(at: Vector3, way: Vector3, long: float, width: float) -> Transform3D:
	var dir := way.normalized() if not way.is_zero_approx() else Vector3.UP
	var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.BACK).normalized()
	return Transform3D(Basis(dir * maxf(long, 0.001), side * maxf(width, 0.001), dir.cross(side)), at)


## Sparks behind every soul that dashes or streams in, every trail_gap seconds.
func _shed_trail(delta: float) -> void:
	_trail_left -= delta
	if _trail_left > 0.0:
		return
	_trail_left = trail_gap
	for soul in _last_souls:
		if soul.state == SoulLanternSkill.DASHING or soul.state == SoulLanternSkill.ARRIVING:
			var drift := Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.1, 0.5), _rng.randf_range(-0.4, 0.4))
			_sprites.spawn(SkillSprites.KIND_SPARK, soul.pos, Vector3.ZERO, trail_size, trail_life, _glow)
			_sprites.spawn(SkillSprites.KIND_SPARK, soul.pos, drift, trail_size * 0.4, trail_life * 2.0, _core, 2.0)


## A new soul: its light lifts where the enemy fell, the lantern and the souls answer it.
func _on_soul_gathered(index: int, point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_GLOW, point + Vector3.UP * 0.6, Vector3.ZERO, 1.0, 0.35, _glow)
	_sprites.spawn(SkillSprites.KIND_RING, point + Vector3.UP * 0.06, Vector3.ZERO, 1.4, 0.35, _glow)
	_pulse = 1.0
	_play("soul_in", -9.0, 1.0 + 0.06 * float(index))
	if index == SoulLanternSkill.SOUL_CAP - 1:
		_sprites.spawn(SkillSprites.KIND_BURST, _lantern_pos, Vector3.ZERO, 1.6, 0.4, _core)
		_sprites.spawn(SkillSprites.KIND_RING, _lantern_pos, Vector3.ZERO, 2.2, 0.5, _glow)


func _on_soul_hit(point: Vector3) -> void:
	_sprites.spawn(SkillSprites.KIND_BURST, point, Vector3.ZERO, hit_burst_size, hit_burst_life, _core)
	for i in 3:
		var kick := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.2, 1.0), _rng.randf_range(-1.0, 1.0)) * 1.6
		_sprites.spawn(SkillSprites.KIND_SPARK, point, kick, trail_size * 0.7, 0.3, _glow, 3.0)


## The lantern goes to motes that rise gently.
func _break_lantern() -> void:
	for i in shards:
		var drift := Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.4, 1.4), _rng.randf_range(-0.5, 0.5))
		_sprites.spawn(SkillSprites.KIND_SPARK, _lantern_pos, drift, shard_size * _rng.randf_range(0.8, 1.4),
				shard_life * _rng.randf_range(0.7, 1.0), _paper if _rng.randf() < 0.5 else _glow, 1.2)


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
		_wisp_mm.set_instance_transform(count, _soul_transform(soul.pos, Vector3.UP, rest_tail * 2.0, wisp_size * (1.0 - 0.5 * k)))
		_wisp_mm.set_instance_color(count, Color(0.0, 1.0, 1.0, 1.0))
		_wisp_mm.set_instance_custom_data(count, Color(k, fposmod(float(soul.sway), 1.0), 1.0, 0.0))
		count += 1
	_wisp_mm.visible_instance_count = count
