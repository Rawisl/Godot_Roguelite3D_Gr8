class_name SkillHitFx
extends Node3D
## Draws the hit of a skill on the enemy it strikes, in the look of that skill: steel for the blade skills, fire, ice and
## lightning, and the skill's own colour for the rest. A blade skill cut with a sword of an element is given that sword's
## colours instead, and leaves the bits to the sword (SwordSpray). HitFxManager plays it instead of the white slash of a
## plain swing. Every bit is a sprite of one SkillSprites pool, so a crowd struck at once costs one draw
## call; past full_hits in one physics frame the rest are drawn thinner, past most_hits not at all. Game time, like them.

const STEEL := preload("res://art/vfx/styles/skill_hit_steel.tres")
const CRUSH := preload("res://art/vfx/styles/skill_hit_crush.tres")
const FIRE := preload("res://art/vfx/styles/skill_hit_fire.tres")
const ICE := preload("res://art/vfx/styles/skill_hit_ice.tres")
const THUNDER := preload("res://art/vfx/styles/skill_hit_thunder.tres")
const MAGIC := preload("res://art/vfx/styles/skill_hit_magic.tres")
## What bursts out of an enemy the commander strikes down; its colours are those of the blow.
const KILL := preload("res://art/vfx/styles/kill_burst.tres")
## Height of a star's middle over the floor, against its size, that keeps its lower edge clear of it (it faces the camera,
## which looks down at about 45 degrees).
const STAR_CLEARANCE := 0.38
## Enemies remembered before the ones struck long ago are dropped.
const STARRED_MAX := 64

## Skill id -> its look; a skill that is not here has the plain one.
@export var styles: Dictionary[StringName, SkillHitStyle] = {
	&"whirlwind": STEEL,
	&"sword_wave": STEEL,
	&"sky_blade": STEEL,
	&"triple_dash": STEEL,
	&"blade_tempest": STEEL,
	&"blade_rain": STEEL,
	&"ground_pound": CRUSH,
	&"firebomb": FIRE,
	&"fox_fire": FIRE,
	&"nine_tails": FIRE,
	&"ice_lotus": ICE,
	&"lightning_strike": THUNDER,
	&"chain_bolt": THUNDER,
}
@export var plain: SkillHitStyle = MAGIC
## The skills' own colours, the ones of their light flash.
@export var colors: SkillFeelConfig = preload("res://data/config/skill_feel.tres")
## Hits of one physics frame drawn whole, the share of the bits the next ones keep, and the most drawn at all.
@export var full_hits := 4
@export_range(0.0, 1.0) var thin_share := 0.4
@export var most_hits := 14
## Share of its own streaks a hit in a sword's colours keeps beside the bits of the sword.
@export_range(0.0, 1.0) var beside_sword := 0.5
## Size of a heavy hit (DamageInfo.heavy_number) against an ordinary one.
@export var heavy_scale := 1.3
## Kills of one physics frame that burst whole, and the most that burst at all; past the first their bits keep thin_share.
@export var full_kills := 3
@export var most_kills := 9

var _sprites: SkillSprites
var _rng := RandomNumberGenerator.new()
var _frame := -1
var _hits_this_frame := 0
var _kill_frame := -1
var _kills_this_frame := 0
var _clock := 0.0
## Enemy instance id -> this node's clock at its last star.
var _starred: Dictionary[int, float] = {}
## The cuts of STEEL in the colours of each sword: SkillPalette -> Array[SwordHitStyle].
var _sword_cuts: Dictionary[SkillPalette, Array] = {}


func _ready() -> void:
	_rng.randomize()
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	add_child(_sprites)
	_set_reduce_flash(GameState.get_setting(&"reduce_flash", false) == true)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.run_started.connect(clear)


func style_of(skill_id: StringName) -> SkillHitStyle:
	return styles.get(skill_id, plain)


## Live sprites.
func active_sprites() -> int:
	return _sprites.active_particles()


func clear() -> void:
	_sprites.clear()
	_starred.clear()


## The hit of skill_id at point on enemy (its instance id), which stands at floor height ground_y, struck along dir. Returns
## the cuts to draw over it (HitFxManager has their pool): none past full_hits or on an enemy that has just had some.
## With the colours of a sword it is a cut of that sword.
func play(skill_id: StringName, enemy: int, point: Vector3, dir: Vector3, ground_y: float, heavy := false,
		sword: SkillPalette = null) -> Array[SwordHitStyle]:
	var none: Array[SwordHitStyle] = []
	var nth := _count_hit()
	if nth > most_hits:
		return none
	var style := STEEL if sword != null else style_of(skill_id)
	var again: bool = not heavy and _clock - _starred.get(enemy, -INF) < style.star_gap
	var whole := heavy or (nth <= full_hits and not again)
	var share := 1.0 if whole else thin_share
	var size := heavy_scale if heavy else 1.0
	var tint := _tints(style, skill_id)
	if sword != null:
		tint = [sword.core, sword.shard, sword.band]
	if not again:
		_starred[enemy] = _clock
		var wide := style.star_size * size
		# High enough for the floor not to cut it.
		var star_at := Vector3(point.x, maxf(point.y, ground_y + wide * STAR_CLEARANCE), point.z)
		_sprites.spawn(SkillSprites.KIND_BURST, star_at, Vector3.ZERO, wide, style.star_time, tint[1])
		if whole:
			_sprites.spawn(SkillSprites.KIND_GLOW, star_at, Vector3.ZERO, wide * 0.8, style.star_time * 0.7, tint[0])
	# One ring for a crowd struck at once: theirs would lie over each other.
	if heavy and nth == 1 and style.ring_size > 0.0:
		_sprites.spawn(SkillSprites.KIND_RING, Vector3(point.x, ground_y + 0.08, point.z), Vector3.ZERO,
				style.ring_size * size, style.ring_time, tint[2])
	_throw_streaks(style, point, dir, share * (beside_sword if sword != null else 1.0), size, tint)
	if sword == null:
		_throw_shards(style, point, dir, share, size, tint)
	_raise_embers(style, point, share, tint)
	if not whole:
		return none
	return style.cuts if sword == null else _cuts_of(sword)


## The burst of an enemy struck down at point, over floor height ground_y, by a blow that went along dir: a star, a ring over
## the floor and a fan of bits after the body. In the colours of sword when it is given, of skill_id when that is, else
## of steel.
func play_kill(skill_id: StringName, point: Vector3, dir: Vector3, ground_y: float, sword: SkillPalette = null) -> void:
	var frame := Engine.get_physics_frames()
	if frame != _kill_frame:
		_kill_frame = frame
		_kills_this_frame = 0
	_kills_this_frame += 1
	if _kills_this_frame > most_kills:
		return
	var tint: Array[Color] = [STEEL.core, STEEL.glow, STEEL.deep]
	if sword != null:
		tint = [sword.core, sword.shard, sword.band]
	elif skill_id != &"":
		tint = _tints(style_of(skill_id), skill_id)
	var whole := _kills_this_frame <= full_kills
	var share := 1.0 if whole else thin_share
	var at := Vector3(point.x, maxf(point.y, ground_y + KILL.star_size * STAR_CLEARANCE), point.z)
	_sprites.spawn(SkillSprites.KIND_BURST, at, Vector3.ZERO, KILL.star_size, KILL.star_time, tint[1])
	if whole:
		_sprites.spawn(SkillSprites.KIND_GLOW, at, Vector3.ZERO, KILL.star_size * 1.1, KILL.star_time * 0.7, tint[0])
	# One ring for all that fall at once: theirs would lie over each other.
	if _kills_this_frame == 1:
		_sprites.spawn(SkillSprites.KIND_RING, Vector3(point.x, ground_y + 0.08, point.z), Vector3.ZERO, KILL.ring_size, KILL.ring_time, tint[2])
	_throw_streaks(KILL, point, dir, share, 1.0, tint)
	_throw_shards(KILL, point, dir, share, 1.0, tint)
	_raise_embers(KILL, point, share, tint)


## A tick of a skill's damage over time: its embers, no blow.
func play_tick(skill_id: StringName, point: Vector3) -> void:
	if _count_hit() > most_hits:
		return
	var style := style_of(skill_id)
	var tint := _tints(style, skill_id)
	_sprites.spawn(SkillSprites.KIND_GLOW, point, Vector3.UP * 0.5, style.star_size * 0.45, style.star_time * 1.5, tint[2])
	_raise_embers(style, point, 1.0, tint)


func _cuts_of(sword: SkillPalette) -> Array[SwordHitStyle]:
	if not _sword_cuts.has(sword):
		var cuts: Array[SwordHitStyle] = []
		for cut in STEEL.cuts:
			var own := cut.duplicate() as SwordHitStyle
			own.slash_color = sword.core if cuts.is_empty() else sword.rim
			cuts.append(own)
		_sword_cuts[sword] = cuts
	return _sword_cuts[sword]


func _process(delta: float) -> void:
	_clock += delta
	_sprites.advance(delta)
	if _starred.size() > STARRED_MAX:
		for enemy: int in _starred.keys():
			if _clock - _starred[enemy] > 1.0:
				_starred.erase(enemy)


## Sparks one behind the other on the same way, the first the hottest and largest, so they read as one streak.
func _throw_streaks(style: SkillHitStyle, point: Vector3, dir: Vector3, share: float, size: float, tint: Array[Color]) -> void:
	for i in _part(style.streaks, share):
		var way := _way(dir, style.spread)
		var speed := style.streak_speed * _rng.randf_range(0.55, 1.2)
		var time := style.streak_time * _rng.randf_range(0.7, 1.15)
		for k in style.streak_length:
			var behind := float(k) / float(style.streak_length)
			var wide := style.streak_size * size * (1.0 - 0.55 * behind)
			_sprites.spawn(SkillSprites.KIND_SPARK, point - way * wide * 0.45 * k, way * speed * (1.0 - 0.18 * behind), wide,
					time * (1.0 - 0.3 * behind), tint[mini(k, 2)], 2.5, style.streak_fall)


func _throw_shards(style: SkillHitStyle, point: Vector3, dir: Vector3, share: float, size: float, tint: Array[Color]) -> void:
	for i in _part(style.shards, share):
		_sprites.spawn(SkillSprites.KIND_FRAGMENT, point, _way(dir, style.spread) * style.shard_speed * _rng.randf_range(0.5, 1.2),
				style.shard_size * size * _rng.randf_range(0.7, 1.3), style.shard_time * _rng.randf_range(0.7, 1.2),
				tint[1] if _rng.randf() < 0.6 else tint[2], 1.0, style.shard_fall)


func _raise_embers(style: SkillHitStyle, point: Vector3, share: float, tint: Array[Color]) -> void:
	for i in _part(style.embers, share):
		var side := Vector3(_rng.randf_range(-1.0, 1.0), 0.0, _rng.randf_range(-1.0, 1.0))
		_sprites.spawn(SkillSprites.KIND_SPARK, point + side * 0.4 + Vector3.UP * _rng.randf_range(-0.5, 0.3),
				side * 0.7 + Vector3.UP * style.ember_rise * _rng.randf_range(0.5, 1.3), style.ember_size * _rng.randf_range(0.6, 1.3),
				style.ember_time * _rng.randf_range(0.6, 1.2), tint[1] if _rng.randf() < 0.5 else tint[2], 0.8)


## A random way within spread of dir, always a little up so the bits clear the floor.
func _way(dir: Vector3, spread: float) -> Vector3:
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.RIGHT.rotated(Vector3.UP, _rng.randf() * TAU)
	var any := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.0, 1.0), _rng.randf_range(-1.0, 1.0))
	return (flat * (1.0 - spread) + any * spread + Vector3.UP * 0.2).normalized()


## share of count bits, never none of a bit the style has.
func _part(count: int, share: float) -> int:
	return maxi(ceili(count * share), 1) if count > 0 else 0


## The hottest, the middle and the outermost colour of skill_id's hit.
func _tints(style: SkillHitStyle, skill_id: StringName) -> Array[Color]:
	if not style.own_color or colors == null:
		return [style.core, style.glow, style.deep]
	var own := colors.color_of(skill_id)
	return [own.lerp(Color.WHITE, 0.6), own, Color.from_hsv(own.h, minf(own.s * 1.6, 1.0), own.v * 0.85)]


## Which hit of this physics frame this one is, from 1.
func _count_hit() -> int:
	var frame := Engine.get_physics_frames()
	if frame != _frame:
		_frame = frame
		_hits_this_frame = 0
	_hits_this_frame += 1
	return _hits_this_frame


func _set_reduce_flash(on: bool) -> void:
	_sprites.flicker = 0.0 if on else 1.0


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_set_reduce_flash(value == true)
