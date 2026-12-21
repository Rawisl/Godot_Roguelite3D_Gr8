class_name MirrorArrayFx
extends Node3D
## The mirrors and beam of Mirror Array, drawn and heard from a live MirrorArraySkill so neither can drift from
## the logic: the skill's places give where the five mirrors stand (one MultiMesh of upright quads), the way each
## faces, and its elapsed time says what has happened. A rune circle lights under each place one after another, a
## line of light stands up from it and the mirror forms; light gathers at the middle and on the first mirror while
## the path shows faintly. The beam is drawn leg by leg in three layers (a thin ribbon at body height and a band on
## the ground exactly as wide as the beam that hits), thicker and brighter on the way back, each reflection with a
## four pointed star and a ripple on the glass and its own rising ting. Through the way back the mirrors shake and
## crack from the middle out. Each mirror then shatters in turn: a ring as wide as the blast, a burst, big turning
## shards and fine ones; the main beat (flash, camera shake, hit stop) plays at the first only. The circles then
## close to dots. Time is game time, so it holds on Pause; flicker 0 (Reduce flashing) keeps the flashes low. An
## array cut before the end fades out at once. Frees itself once everything has gone.

const SKILL_ID := &"mirror_array"

@export var glass_material: ShaderMaterial = preload("res://art/materials/skill_mirror_array.tres")
@export var beam_material: ShaderMaterial = preload("res://art/materials/skill_mirror_array_beam.tres")
@export var floor_material: ShaderMaterial = preload("res://art/materials/skill_mirror_array_floor.tres")
@export var circle_material: ShaderMaterial = preload("res://art/materials/skill_mirror_array_circle.tres")
@export var shard_material: ShaderMaterial = preload("res://art/materials/skill_mirror_array_shard.tres")
@export_group("Shape")
## The rune circle under a mirror, metres across.
@export var circle_size := 1.4
## Big shards a mirror breaks into, and their size in metres.
@export var big_shards := 7
@export var big_shard_size := 0.42
## A mirror's width and height in metres.
@export var mirror_size := Vector2(1.0, 1.6)
## Height of the beam's ribbon and of its middle above the ground (body height).
@export var beam_height := 0.5
@export var beam_centre := 0.9
## Lift of the ground band off the ground (under the 0.05 of enemy markers).
@export var floor_lift := 0.03
@export_group("Timing")
## Seconds one mirror takes to stand; the others start so that the last one stands at the end of the rise.
@export var rise_each := 0.12
## Seconds a bounce lights the glass, and a shattering mirror takes to whiten and go.
@export var bounce_flash_life := 0.18
@export var break_time := 0.08
## Seconds a spot of the beam takes to fade, and how much brighter the way back is.
@export var trail_life := 0.6
@export var back_gain := 1.5
## Seconds the whole thing takes to go out when the skill is cut.
@export var cut_fade_time := 0.15
@export_group("Sprites")
## The ring under the feet at the cast: width in metres and seconds.
@export var cast_ring_size := 2.6
@export var cast_ring_life := 0.4
## The flash on the glass at a bounce (the way back is a little larger): size in metres and seconds.
@export var bounce_burst_size := 0.9
@export var bounce_burst_life := 0.2
## Where the beam hits an enemy: spark size and life, and the most there are in one 0.1 s.
@export var hit_spark_size := 0.6
@export var hit_spark_life := 0.15
@export var sparks_per_burst := 6
## A shattering mirror: seconds the ground ring and the burst on the glass last, and the burst's size.
@export var shatter_ring_life := 0.35
@export var shatter_burst_size := 1.6
@export var shatter_burst_life := 0.25
@export_range(0.0, 1.0) var reduced_core := 0.7
@export_group("Shards")
## Glass shards a mirror gives (five mirrors, so at most MIRROR_COUNT times this), their size, life, sideways and
## upward speed, and how fast they fall.
@export var shard_count := 12
@export var shard_size := 0.26
@export var shard_life := 0.5
@export var shard_speed := 2.4
@export var shard_lift := 2.2
@export var shard_fall := 9.0

var _skill: MirrorArraySkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _blast_radius := 2.0
var _places: Array[Vector3] = []
var _facings: Array[Vector3] = []
var _origin := Vector3.ZERO
var _clock := 0.0
var _sprites: SkillSprites
var _mirrors: MultiMeshInstance3D
var _ribbon: MultiMeshInstance3D
var _band: MultiMeshInstance3D
var _silver := Color.WHITE
var _light := Color.WHITE
var _core := Color.WHITE
## Per mirror: the fx second its glass last flashed and the second it began to break (-1 when it has not).
var _flash_at: Array[float] = []
var _broken_at: Array[float] = []
var _lengths: Array[float] = []
## Where each leg's ground band lies, kept so the picture can be checked without reading the render buffer.
var _band_transforms: Array[Transform3D] = []
var _sparks := 0
var _spark_clock := 0.0
var _beat_played := false
var _done := false
var _cut := false
var _cut_clock := 0.0
var _rng := RandomNumberGenerator.new()
var _circles: Array[MeshInstance3D] = []
var _big: MultiMesh
## Big shards in the air: {pos, velocity, axis, spin, age, stretch}.
var _flying: Array[Dictionary] = []
var _legs_heard := 0
var _cracking := false
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0


## skill is the live MirrorArraySkill; feel plays the main beat; flicker is 1, or 0 to keep the flashes low.
func setup(skill: MirrorArraySkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_blast_radius = skill.value(&"radius")
	_places = skill.places()
	_origin = skill.origin()
	_facings = MirrorArraySkill.mirror_facings(_origin, _places)
	_rng.randomize()
	glass_material = glass_material.duplicate() as ShaderMaterial
	beam_material = beam_material.duplicate() as ShaderMaterial
	floor_material = floor_material.duplicate() as ShaderMaterial
	_silver = glass_material.get_shader_parameter(&"frame_color")
	_light = beam_material.get_shader_parameter(&"light_color")
	_core = glass_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	glass_material.set_shader_parameter(&"size_m", mirror_size)
	glass_material.set_shader_parameter(&"flicker", flicker)
	for material: ShaderMaterial in [beam_material, floor_material]:
		material.set_shader_parameter(&"leg_time", MirrorArraySkill.LEG_TIME)
		material.set_shader_parameter(&"trail_life", trail_life)
		material.set_shader_parameter(&"flicker", flicker)
	for i in MirrorArraySkill.MIRROR_COUNT:
		_flash_at.append(-100.0)
		_broken_at.append(-1.0)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_mirrors()
	_build_beam()
	_build_extras()
	skill.bounced.connect(_on_bounced)
	skill.beam_hit.connect(_on_beam_hit)
	skill.shattered.connect(_on_shattered)
	skill.ended.connect(_on_ended)
	InstantCastRing.play(_sprites, _origin, cast_ring_size, cast_ring_life, _light)
	_update()


## The five mirrors: one upright quad drawn five times, standing on the ground, each turned to the bisector of the beam.
func _build_mirrors() -> void:
	var quad := QuadMesh.new()
	quad.size = mirror_size
	quad.center_offset = Vector3(0.0, mirror_size.y * 0.5, 0.0)
	var multi := _new_multi(quad, MirrorArraySkill.MIRROR_COUNT, true)
	for i in MirrorArraySkill.MIRROR_COUNT:
		var face := _facings[i]
		multi.set_instance_transform(i, Transform3D(Basis(Vector3.UP.cross(face), Vector3.UP, face), _places[i]))
	_mirrors = _multi_node("Mirrors", multi, glass_material)


## The nine legs of the beam: a thin ribbon at body height and a band on the ground, both stretched along the leg;
## the band is exactly as wide as the beam that hits.
func _build_beam() -> void:
	var ribbon_quad := QuadMesh.new()
	ribbon_quad.size = Vector2.ONE
	var band_quad := QuadMesh.new()
	band_quad.size = Vector2.ONE
	band_quad.orientation = PlaneMesh.FACE_Y
	var ribbon_multi := _new_multi(ribbon_quad, MirrorArraySkill.LEG_COUNT)
	var band_multi := _new_multi(band_quad, MirrorArraySkill.LEG_COUNT)
	var width := _skill.value(&"width")
	for leg in MirrorArraySkill.LEG_COUNT:
		var ends := MirrorArraySkill.leg_ends(leg, _origin, _places)
		var way := ends[1] - ends[0]
		way.y = 0.0
		var length := maxf(way.length(), 0.01)
		_lengths.append(length)
		var dir := way / length
		var side := dir.cross(Vector3.UP)
		var middle := (ends[0] + ends[1]) * 0.5
		ribbon_multi.set_instance_transform(leg, Transform3D(Basis(dir * length, Vector3.UP * beam_height, side), middle + Vector3.UP * beam_centre))
		_band_transforms.append(Transform3D(Basis(dir * length, Vector3.UP, side * width), middle + Vector3.UP * floor_lift))
		band_multi.set_instance_transform(leg, _band_transforms[leg])
	_band = _multi_node("Band", band_multi, floor_material)
	_ribbon = _multi_node("Ribbon", ribbon_multi, beam_material)


## The rune circles under the places, the big shards and the sound players.
func _build_extras() -> void:
	for i in MirrorArraySkill.MIRROR_COUNT:
		var quad := QuadMesh.new()
		quad.size = Vector2(circle_size, circle_size)
		quad.orientation = PlaneMesh.FACE_Y
		var circle := MeshInstance3D.new()
		circle.name = "Circle%d" % i
		circle.mesh = quad
		circle.material_override = circle_material.duplicate() as ShaderMaterial
		circle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		circle.top_level = true
		add_child(circle)
		circle.global_position = _places[i] + Vector3.UP * (floor_lift + 0.01)
		_circles.append(circle)
	var half := big_shard_size * 0.5
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-half, -half * 0.6, 0.0), Vector3(half, -half * 0.3, 0.0), Vector3(-half * 0.2, half, 0.0)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, 0.0)])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_big = _new_multi(mesh, MirrorArraySkill.MIRROR_COUNT * big_shards)
	_big.visible_instance_count = 0
	_multi_node("BigShards", _big, shard_material)
	for i in 6:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)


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


func _new_multi(mesh: Mesh, count: int, colors := false) -> MultiMesh:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = colors
	multi.use_custom_data = true
	multi.mesh = mesh
	multi.instance_count = count
	multi.custom_aabb = AABB(Vector3(-400.0, -10.0, -400.0), Vector3(800.0, 20.0, 800.0))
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


func _process(delta: float) -> void:
	_sprites.advance(delta)
	_spark_clock += delta
	if _spark_clock >= 0.1:
		_spark_clock = 0.0
		_sparks = 0
	var alive := _skill != null and is_instance_valid(_skill) and not _skill.is_queued_for_deletion()
	if alive:
		_clock = _skill.elapsed
	elif _done:
		_clock += delta
	elif not _cut:
		_cut = true
	if _cut:
		_cut_clock += delta
	_update()
	_step_shards(delta)
	if _is_gone() and not _sprites.busy() and _flying.is_empty() and not _voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.playing):
		queue_free()


## True once nothing of the array is left to show.
func _is_gone() -> bool:
	if _cut:
		return _cut_clock >= cut_fade_time
	return _done and _clock >= MirrorArraySkill.total_time() + trail_life


## Puts the mirrors and the beam where the skill is now.
func _update() -> void:
	var fade := 1.0 - clampf(_cut_clock / maxf(cut_fade_time, 0.001), 0.0, 1.0) if _cut else 1.0
	var stagger := (MirrorArraySkill.RISE_TIME - rise_each) / float(MirrorArraySkill.MIRROR_COUNT - 1)
	var multi := _mirrors.multimesh
	for i in MirrorArraySkill.MIRROR_COUNT:
		var rise := clampf((_clock - stagger * float(i)) / maxf(rise_each, 0.001), 0.0, 1.0)
		var flash := clampf(1.0 - (_clock - _flash_at[i]) / maxf(bounce_flash_life, 0.001), 0.0, 1.0)
		var broken := 0.0
		if _broken_at[i] >= 0.0:
			broken = clampf((_clock - _broken_at[i]) / maxf(break_time, 0.001), 0.0, 1.0)
		var face := _facings[i]
		var basis := Basis(Vector3.UP.cross(face), Vector3.UP, face)
		if broken >= 1.0:
			basis = basis.scaled(Vector3.ZERO)
		var charging := clampf(_clock / MirrorArraySkill.RISE_TIME, 0.0, 1.0)
		var crack_from := MirrorArraySkill.leg_start(MirrorArraySkill.BACK_FROM)
		var crack := clampf((_clock - crack_from) / maxf(MirrorArraySkill.shatter_time(i) - crack_from, 0.001), 0.0, 1.0)
		var charge := maxf(charging if i == MirrorArraySkill.PATH[0] else charging * 0.35, crack)
		var shake := Vector3(sin(_clock * 90.0 + float(i) * 2.0), 0.0, cos(_clock * 77.0 + float(i))) * 0.025 * crack * _flicker
		multi.set_instance_transform(i, Transform3D(basis, _places[i] + shake))
		multi.set_instance_color(i, Color(crack, charge, 0.0, 1.0))
		_update_circle(i, stagger * float(i), fade)
		multi.set_instance_custom_data(i, Color(rise, flash, broken, float(i) / float(MirrorArraySkill.MIRROR_COUNT)))
	ShaderParams.set_param(_mirrors, &"fade", fade)
	ShaderParams.set_param(_mirrors, &"game_time", _clock)
	var guide := 0.3 * clampf(_clock / MirrorArraySkill.RISE_TIME, 0.0, 1.0)
	for leg in MirrorArraySkill.LEG_COUNT:
		var gain := back_gain if leg >= MirrorArraySkill.BACK_FROM else 1.0
		var data := Color(_clock - MirrorArraySkill.leg_start(leg), gain, _lengths[leg], guide)
		_ribbon.multimesh.set_instance_custom_data(leg, data)
		_band.multimesh.set_instance_custom_data(leg, data)
	ShaderParams.set_param(_ribbon, &"fade", fade)
	ShaderParams.set_param(_band, &"fade", fade)


## A circle gathers its light as its mirror comes, and closes to a dot once that mirror has broken.
func _update_circle(i: int, comes_at: float, fade: float) -> void:
	var circle := _circles[i]
	var gather := clampf((_clock - comes_at) / maxf(rise_each, 0.001), 0.0, 1.0)
	var closing := 0.0
	if _broken_at[i] >= 0.0:
		closing = clampf((_clock - _broken_at[i]) / 0.35, 0.0, 1.0)
	circle.scale = Vector3.ONE * maxf(1.0 - closing, 0.001)
	circle.visible = closing < 1.0 and gather > 0.0
	ShaderParams.set_param(circle, &"gather", gather)
	ShaderParams.set_param(circle, &"fade", fade)
	ShaderParams.set_param(circle, &"game_time", _clock)


## The shards turn about their own axis as they fly, fall and fade.
func _step_shards(delta: float) -> void:
	var i := 0
	while i < _flying.size():
		var shard := _flying[i]
		shard.age += delta
		if float(shard.age) >= shard_life * 1.3:
			_flying.remove_at(i)
			continue
		var velocity: Vector3 = shard.velocity
		velocity.y -= shard_fall * 0.7 * delta
		shard.velocity = velocity
		shard.pos = (shard.pos as Vector3) + velocity * delta
		var basis := Basis(shard.axis as Vector3, float(shard.spin) * float(shard.age)) * Basis.from_scale(shard.stretch)
		_big.set_instance_transform(i, Transform3D(basis, shard.pos))
		_big.set_instance_custom_data(i, Color(float(shard.age) / (shard_life * 1.3), 0.0, 0.0, 0.0))
		i += 1
	_big.visible_instance_count = _flying.size()


## The beam reached a mirror: a flash on its glass, larger on the way back.
func _on_bounced(index: int, point: Vector3, back: bool) -> void:
	_flash_at[index] = _clock
	_legs_heard += 1
	_play("mirror_ting_back" if back else "mirror_ting", -9.0 if back else -12.0, 1.0 + 0.04 * float(_legs_heard))
	_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * beam_centre, Vector3.ZERO, bounce_burst_size * (1.5 if back else 1.1),
			bounce_burst_life, _core)
	if back and not _cracking:
		_cracking = true
		_play("mirror_crack", -12.0)
	var size := bounce_burst_size * (1.3 if back else 1.0)
	_sprites.spawn(SkillSprites.KIND_BURST, point + Vector3.UP * mirror_size.y * 0.5, Vector3.ZERO, size, bounce_burst_life, _core if back else _light)


## The beam hit an enemy: a small spark where it stands, at most sparks_per_burst in 0.1 s.
func _on_beam_hit(point: Vector3, _back: bool) -> void:
	if _sparks >= sparks_per_burst:
		return
	_sparks += 1
	_sprites.spawn(SkillSprites.KIND_SPARK, point + Vector3.UP * beam_centre, Vector3.ZERO, hit_spark_size, hit_spark_life, _core)


## A mirror shatters: the ring of the blast on the ground, a burst on the glass, the shards; the first one is the main beat.
func _on_shattered(index: int, point: Vector3) -> void:
	_broken_at[index] = _clock
	var middle := point + Vector3.UP * mirror_size.y * 0.5
	# The ring sprite runs out to 0.95 of its half size, so it is sized for the blast's edge to land on the radius.
	InstantCastRing.play(_sprites, point, _blast_radius * 2.0 / 0.95, shatter_ring_life, _light)
	_sprites.spawn(SkillSprites.KIND_BURST, middle, Vector3.ZERO, shatter_burst_size, shatter_burst_life, _core)
	_throw_shards(middle)
	_play("mirror_shatter_%d" % (1 + index % 3), -7.0, _rng.randf_range(0.94, 1.06))
	for i in big_shards:
		if _flying.size() >= _big.instance_count:
			break
		var angle := TAU * (float(i) + _rng.randf()) / float(big_shards)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		_flying.append({"pos": point + Vector3.UP * _rng.randf_range(0.2, 1.4) + out * 0.2,
				"velocity": out * shard_speed * _rng.randf_range(0.6, 1.2) + Vector3.UP * shard_lift * _rng.randf_range(0.3, 1.1),
				"axis": Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)).normalized(),
				"spin": _rng.randf_range(-12.0, 12.0), "age": 0.0,
				"stretch": Vector3(_rng.randf_range(0.6, 1.2), _rng.randf_range(0.7, 1.4), 1.0)})
	if _beat_played or _feel == null:
		return
	_beat_played = true
	_feel.play_flash(SKILL_ID, middle, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## Glass shards fly out of a broken mirror, fall and fade in shard_life seconds.
func _throw_shards(from: Vector3) -> void:
	for i in shard_count:
		var angle := _rng.randf() * TAU
		var speed := shard_speed * _rng.randf_range(0.4, 1.0)
		var vel := Vector3(cos(angle) * speed, shard_lift * _rng.randf_range(0.2, 1.0), sin(angle) * speed)
		var at := from + Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.05, 0.05))
		var color := _silver if i % 2 == 0 else _light
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, at, vel, shard_size * _rng.randf_range(0.7, 1.3), shard_life, color, 1.0, shard_fall)


## The last mirror shattered: the fading zigzag and the shards still show for a moment.
func _on_ended() -> void:
	_done = true
	_clock = MirrorArraySkill.total_time()
	_play("mirror_tail", -12.0)
