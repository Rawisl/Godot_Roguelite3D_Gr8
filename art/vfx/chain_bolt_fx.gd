class_name ChainBoltFx
extends Node3D
## The bolt of Chain Bolt, drawn and heard from a live ChainBoltSkill so neither can drift from the logic.
## Charge: sparks are drawn into the left paw and a thin ring turns round the wrist until the first strike.
## Each struck signal adds one leg (skill_chain_bolt.gdshader): the first from the paw, a jump from the enemy
## struck before at chest height, a repeat strike or a bolt that finds none coming down on its spot. Every leg is
## thicker, brighter and more branched than the one before (a repeat one clearly smaller), with a ring drawing in
## and short arcs over the body, and its own rising zap. The end of a chain that hit is the main beat: one heavy
## bolt on the last enemy, a ring opening, flash light, shake and hit stop, then small arcs crawling on the floor.
## The legs then go out one by one from the last back to the first. Time is game time, so it holds on Pause;
## flicker 0 (Reduce flashing) keeps the bolt still, lowers the core and drops half the arcs. Frees itself once
## the chain is over and everything has gone.

const SKILL_ID := &"chain_bolt"
const SFX := "res://audio/sfx/skills/"
## Most pieces of bolt at once: the legs, the heavy last bolt and the floor arcs.
const PIECES := 24
## Sound players: the strikes overlap each other and the tail.
const VOICES := 5

@export var bolt_material: ShaderMaterial = preload("res://art/materials/skill_chain_bolt.tres")
@export_group("Shape")
## Width of the first and of the last leg in metres; the legs in between grow in equal steps.
@export var first_width := 0.65
@export var last_width := 1.5
## Brightness of the first and of the last leg.
@export var first_gain := 0.75
@export var last_gain := 1.35
## A repeat strike's width and brightness against a jump's.
@export_range(0.1, 1.0) var repeat_share := 0.5
## Height of the chest an enemy is struck at.
@export var chest_height := 1.0
## Where the left paw is: height, metres to the left of the commander and metres ahead of it.
@export var paw_height := 1.2
@export var paw_side := 0.35
@export var paw_ahead := 0.25
## Height a repeat bolt comes down from, and how far it leans to the side.
@export var drop_height := 3.0
@export var drop_lean := 0.8
@export_group("Sprites")
## The flash at a strike: size of the first and of the last, and seconds.
@export var flash_first_size := 0.7
@export var flash_last_size := 1.6
@export var flash_life := 0.18
@export_range(0.0, 1.0) var reduced_core := 0.6
## The ring drawn in at a strike: its sparks, radius and seconds.
@export var draw_sparks := 9
@export var draw_radius := 0.65
@export var draw_life := 0.14
@export var spark_size := 0.2
@export_group("End")
## The heavy bolt of the last strike: height, width and seconds.
@export var heavy_height := 3.6
@export var heavy_width := 2.0
@export var heavy_life := 0.22
## The ring that opens round the last enemy, in metres across.
@export var end_ring_size := 2.6
## Small arcs crawling on the floor after it: how many, seconds, length and width in metres.
@export var arc_count := 7
@export var arc_life := 0.3
@export var arc_length := 0.9
@export var arc_width := 0.34
## The legs going out: seconds they all hold after the end, between one and the next, and each takes.
@export var hold_time := 0.1
@export var out_gap := 0.05
@export var out_time := 0.1
@export_group("Sound")
@export var zap_volume_db := -10.0
@export var final_volume_db := -3.0
@export var tail_volume_db := -12.0

var _skill: ChainBoltSkill
var _feel: SkillFeelFx
var _tier := 0
var _flicker := 1.0
var _time := 0.0
var _over := false
## Fx second the chain ended at.
var _over_at := 0.0
var _sprites: SkillSprites
var _legs_node: MultiMeshInstance3D
## One entry per leg: from, to (world), the fx second it struck, its index, whether it is a small repeat.
var _legs: Array[Dictionary] = []
## Short pieces that fade by themselves (the heavy bolt and the floor arcs): from, to, at, life, width, level.
var _extras: Array[Dictionary] = []
var _light := Color.WHITE
var _core := Color.WHITE
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _rng := RandomNumberGenerator.new()


## skill is the live ChainBoltSkill; feel plays the main beat; flicker is 1, or 0 to keep the bolt still.
func setup(skill: ChainBoltSkill, feel: SkillFeelFx, tier: int, flicker: float) -> void:
	_skill = skill
	_feel = feel
	_tier = tier
	_flicker = flicker
	_rng.randomize()
	bolt_material = bolt_material.duplicate() as ShaderMaterial
	bolt_material.set_shader_parameter(&"flicker", flicker)
	_light = bolt_material.get_shader_parameter(&"light_color")
	_core = bolt_material.get_shader_parameter(&"core_color")
	if flicker <= 0.0:
		_core = _core * reduced_core
		_core.a = 1.0
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	_sprites.flicker = flicker
	add_child(_sprites)
	_build_pieces()
	for i in VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = &"SFX"
		add_child(voice)
		_voices.append(voice)
	skill.struck.connect(_on_struck)
	skill.finished.connect(_on_finished)
	_charge()


## One MultiMesh of unit quads, none showing until a strike adds one.
func _build_pieces() -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multi.mesh = quad
	multi.instance_count = PIECES
	multi.visible_instance_count = 0
	multi.custom_aabb = AABB(Vector3(-300.0, -20.0, -300.0), Vector3(600.0, 60.0, 600.0))
	_legs_node = MultiMeshInstance3D.new()
	_legs_node.name = "Legs"
	_legs_node.multimesh = multi
	_legs_node.material_override = bolt_material
	_legs_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_legs_node.top_level = true
	add_child(_legs_node)
	_legs_node.global_transform = Transform3D.IDENTITY


## Until the first strike: sparks pulled into the paw and a thin ring turning round the wrist.
func _charge() -> void:
	var caster := _skill.caster
	if caster == null or not is_instance_valid(caster):
		return
	var life := ChainBoltSkill.FIRST_DELAY
	var paw := _paw_point(caster.global_position) - caster.global_position
	_sprites.spawn(SkillSprites.KIND_GLOW, caster.global_position + paw, Vector3.ZERO, 0.6, life * 1.4, _light)
	for i in 14:
		var radius := _rng.randf_range(0.25, 0.55)
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, paw, caster, radius, _rng.randf() * TAU,
				_rng.randf_range(-14.0, 14.0), -radius / life, 0.0, _rng.randf_range(-0.3, 0.3), 0.0,
				spark_size * 0.7, life, _core if i % 3 == 0 else _light)
	for i in 10:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, paw, caster, 0.2, TAU * float(i) / 10.0, 30.0, 0.0, 0.0,
				-0.08, 0.0, spark_size * 0.55, life, _core)


func _process(delta: float) -> void:
	_time += delta
	_sprites.advance(delta)
	if not _over and (_skill == null or not is_instance_valid(_skill)):
		_end_chain()
	_update_pieces()
	if _over and not _sprites.busy() and _pieces_gone() and not _sounding():
		queue_free()


func _end_chain() -> void:
	_over = true
	_over_at = _time


## When the leg in place order starts going out: the last one first.
func _out_start(order: int) -> float:
	return _over_at + hold_time + out_gap * float(_legs.size() - 1 - order)


func _pieces_gone() -> bool:
	if not _extras.is_empty():
		return false
	return _legs.is_empty() or _time >= _out_start(0) + out_time


func _sounding() -> bool:
	return _voices.any(func(voice: AudioStreamPlayer) -> bool: return voice.playing)


func _play(file: String, volume_db: float) -> void:
	var stream := load(SFX + file + ".ogg") as AudioStream
	if stream == null or not is_inside_tree():
		return
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = _rng.randf_range(0.97, 1.03)
	voice.play()


## A strike fell: adds its leg, the ring drawn in, the arcs over the body and its zap.
func _on_struck(index: int, from_point: Vector3, to_point: Vector3, _damage_value: float, kind: ChainBoltSkill.Kind) -> void:
	if _legs.size() >= ChainBoltSkill.STRIKES:
		return
	var to := to_point + Vector3.UP * (chest_height if kind != ChainBoltSkill.Kind.GROUND else 0.05)
	var from := _leg_start(from_point, to, index, kind)
	var small := kind == ChainBoltSkill.Kind.REPEAT
	_legs.append({"from": from, "to": to, "at": _time, "index": index, "small": small, "seed": _rng.randf() * 90.0})
	var share := float(index) / float(maxi(ChainBoltSkill.STRIKES - 1, 1))
	var scale := repeat_share if small else 1.0
	_sprites.spawn(SkillSprites.KIND_BURST, to, Vector3.ZERO, lerpf(flash_first_size, flash_last_size, share) * scale,
			flash_life, _core)
	if small:
		_play("chain_repeat", zap_volume_db)
	else:
		_draw_in(to, share)
		_body_arcs(to, share)
		_play("chain_zap_%d" % (index + 1), zap_volume_db + 4.0 * share)
	_update_pieces()


## A ring of sparks closing on the strike.
func _draw_in(at: Vector3, share: float) -> void:
	var radius := draw_radius * lerpf(0.8, 1.2, share)
	for i in draw_sparks:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, at, null, radius, TAU * float(i) / float(draw_sparks), 6.0,
				-radius / draw_life, 0.0, 0.0, 0.0, spark_size, draw_life, _light)


## Quick sparks over the struck body, more the later the strike.
func _body_arcs(at: Vector3, share: float) -> void:
	var count := 2 + int(share * 5.0)
	if _flicker <= 0.0:
		count = int(count * 0.5)
	for i in count:
		_sprites.spawn_spiral(SkillSprites.KIND_SPARK, at, null, _rng.randf_range(0.2, 0.4), _rng.randf() * TAU,
				_rng.randf_range(10.0, 18.0) * (1.0 if i % 2 == 0 else -1.0), 0.0, 0.0, _rng.randf_range(-0.6, 0.6),
				_rng.randf_range(-1.5, 1.5), spark_size * 0.8, 0.16, _core if i % 2 == 0 else _light)


## Where a leg starts: the left paw for the first one, the enemy struck before for a jump, above the target for the
## bolts that come down.
func _leg_start(from_point: Vector3, to: Vector3, index: int, kind: ChainBoltSkill.Kind) -> Vector3:
	if index == 0:
		return _paw_point(from_point)
	if kind == ChainBoltSkill.Kind.JUMP:
		return from_point + Vector3.UP * chest_height
	var lean := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0)).normalized() * drop_lean
	return to + Vector3.UP * drop_height + lean


## The commander's left paw at point (the commander's feet): to its left and a little ahead of where it aims.
func _paw_point(point: Vector3) -> Vector3:
	var aim: Variant = _skill.caster.get(&"aim_dir") if _skill != null and is_instance_valid(_skill.caster) else null
	var ahead := Vector3(aim.x, 0.0, aim.z) if aim is Vector3 else Vector3.FORWARD
	ahead = ahead.normalized() if not ahead.is_zero_approx() else Vector3.FORWARD
	var left := Vector3.UP.cross(ahead)
	return point + Vector3.UP * paw_height + left * paw_side + ahead * paw_ahead


## The chain is over: the main beat when it struck an enemy.
func _on_finished(point: Vector3, strikes: int) -> void:
	_end_chain()
	if strikes <= 0:
		_play("chain_tail", tail_volume_db)
		return
	var at := point + Vector3.UP * chest_height
	var lean := Vector3(_rng.randf_range(-0.6, 0.6), 0.0, _rng.randf_range(-0.6, 0.6))
	_extras.append({"from": at + Vector3.UP * heavy_height + lean, "to": at, "at": _time, "life": heavy_life,
			"width": heavy_width, "level": 1.0, "seed": _rng.randf() * 90.0})
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, flash_last_size * 1.3, flash_life * 1.2, _core)
	_sprites.spawn(SkillSprites.KIND_RING, point + Vector3.UP * 0.08, Vector3.ZERO, end_ring_size, 0.3, _light)
	_floor_arcs(point + Vector3.UP * 0.12)
	_play("chain_final", final_volume_db)
	_play("chain_tail", tail_volume_db)
	_update_pieces()
	if _feel == null:
		return
	_feel.play_flash(SKILL_ID, at, _tier)
	_feel.play_shake(SKILL_ID, _tier)
	_feel.play_hit_stop(_tier)


## Short arcs scattered round the last enemy on the floor, each running outwards.
func _floor_arcs(at: Vector3) -> void:
	var count := arc_count if _flicker > 0.0 else int(arc_count * 0.5)
	for i in count:
		var angle := TAU * (float(i) + _rng.randf() * 0.6) / float(maxi(count, 1))
		var way := Vector3(cos(angle), 0.0, sin(angle))
		var from := at + way * _rng.randf_range(0.2, 0.6)
		_extras.append({"from": from, "to": from + way * arc_length * _rng.randf_range(0.6, 1.2), "at": _time,
				"life": arc_life * _rng.randf_range(0.7, 1.0), "width": arc_width, "level": 0.3, "seed": _rng.randf() * 90.0})


## Writes every piece to the multimesh.
func _update_pieces() -> void:
	var multi := _legs_node.multimesh
	_extras = _extras.filter(func(extra: Dictionary) -> bool: return _time - float(extra.at) < float(extra.life))
	var count := 0
	for order in _legs.size():
		var leg := _legs[order]
		var share := float(leg.index) / float(maxi(ChainBoltSkill.STRIKES - 1, 1))
		var scale := repeat_share if leg.small else 1.0
		var out := clampf((_time - _out_start(order)) / maxf(out_time, 0.001), 0.0, 1.0) if _over else 0.0
		if out >= 1.0:
			if not leg.get("gone", false):
				leg.gone = true
				_crumbs(leg.from, leg.to)
			continue
		# Older legs sink a little, so the newest strike stands out.
		var opacity := 1.0 - 0.35 * float(order < _legs.size() - 1) - out * 0.4
		_put(count, leg.from, leg.to, lerpf(first_width, last_width, share) * scale,
				lerpf(first_gain, last_gain, share) * scale, share * scale, opacity, out, _time - float(leg.at), leg.seed)
		count += 1
	for extra in _extras:
		if count >= PIECES:
			break
		var age := _time - float(extra.at)
		var left := 1.0 - age / float(extra.life)
		_put(count, extra.from, extra.to, float(extra.width), 1.2, float(extra.level), left, 0.0, age, extra.seed)
		count += 1
	multi.visible_instance_count = count


func _put(slot: int, from: Vector3, to: Vector3, width: float, gain: float, level: float, opacity: float,
		drawn_back: float, age: float, shape: float) -> void:
	var axis := to - from
	var across := axis.cross(Vector3.UP)
	across = across.normalized() if across.length() > 0.001 else Vector3.RIGHT
	var basis := Basis(axis, across * width, axis.cross(across).normalized())
	_legs_node.multimesh.set_instance_transform(slot, Transform3D(basis, (from + to) * 0.5))
	_legs_node.multimesh.set_instance_color(slot, Color(level, opacity, drawn_back, 1.0))
	_legs_node.multimesh.set_instance_custom_data(slot, Color(age, gain, shape, 0.0))


## What is left of a leg that went out: a few dots along it.
func _crumbs(from: Vector3, to: Vector3) -> void:
	for i in 4:
		var at := from.lerp(to, (float(i) + _rng.randf()) / 4.0)
		_sprites.spawn(SkillSprites.KIND_SPARK, at, Vector3.ZERO, spark_size * 0.8, 0.14, _light)
