class_name SwordFx
extends SwordFxPart
## What a sword of an element (fire, ice, lightning) shows in a fight, on top of what always lies on its blade
## (SwordBlade, part of its model, which names this scene). It watches the clip the commander plays, so it keeps
## time with the attack speed, a hit stop and a swing broken off:
## - every swing of the combo lays a cut along the way of the blade (SwordCut) and throws bits off its edge; a last
##   blow that does not cut, as the ice sword's, which is driven into the ground, only sounds and flares up;
## - before the last one something gathers at the raised blade (SwordGlint);
## - as the last one meets the ground the commander says so and a SwordSlam starts there;
## - each enemy a swing hits gets a SwordSpray at the place it was struck, so a miss shows and sounds like a miss.
## Each of them has its own sound, played whether the picture shows or not.
## The skills that slash (Whirlwind, Sword Wave, ...) are cut with the same sword, so they borrow from here: its cuts, its
## bits, its colours and its sounds (see the region For the skills).
## Only looks and sounds; damage stays with the commander. One soft light without shadows shines on the ground and
## the commander while any of it is bright, but on phones and on the lowest particle limit.
## The commander hides it with "Reduce flashing", like the plain slash trail.

## A swing of the combo begins to cut along path (SwordCut).
signal cut_begun(path: Dictionary, is_last: bool)
## A last blow begins to gather its strength (raised_at).
signal blade_raised
## The blade of a last blow that leaps points up at the sky (call_time of its clip).
signal sky_called

const DATA := preload("res://art/vfx/fox_commander/combo7_paths.tres")
const LAST_BLOW := &"Combo7_7"
const LOW_LIMIT := 500
const SKILL_SFX := preload("res://audio/skill_sfx.gd")
## Fewest seconds between two hit sounds of a skill, which may hit many times a second.
const SKILL_HIT_GAP := 0.09
## Seconds the longest of a sword's effects shows on.
const RETIRE_TIME := 3.0

@export_group("Light")
@export var light_color := Color.WHITE
@export var slash_light := 1.1
@export var last_light := 2.4
## Energy the light loses in a second.
@export var light_fade := 5.0
@export_group("Edge bits")
## Share of the blade's speed the bits off its edge keep.
@export_range(0.0, 1.0) var bit_push := 0.35
@export_group("Swings")
## The clips of the swings of a weapon that swings its own way, in order; empty for the plain combo. Each carries the
## way of its blade in a meta, path, as last_clip does, but for those of the plain combo.
@export var swing_clips: Array[StringName] = []
@export_group("Last blow")
## The clip the commander ends the combo with while it holds this sword. Another than the plain one carries the way
## of its blade in a meta, path (see tools/anim/bake_sword_blows.gd).
@export var last_clip := LAST_BLOW
## Clip seconds into the last blow the raised blade flares up.
@export var raised_at := 0.03
## Seconds its cut lasts.
@export var last_cut_life := 0.55
@export_group("Weight")
## How hard a swing that hits and a last blow shake its own cuts and slams, for a heavy sword.
@export var hit_shake := 0.0
@export var slam_shake := 0.0
@export_group("Sounds")
## One of these at random for each swing, never the same twice in a row.
@export var swing_sounds: Array[AudioStream] = []
## One of these for a swing that hits, however many enemies it hits.
@export var hit_sounds: Array[AudioStream] = []
## Whether they stand in for the plain blade on bone or armour, which is much the louder (HitReactionManager).
@export var hits_without_steel := false
@export_group("Skills")
## Its colours, for the parts of a slashing skill that are not cuts: ghosts, trails, sparks, rune circles.
@export var skill_palette: SkillPalette
## Seconds a point of a cut shows where a skill turns the sword right round the commander.
@export var ring_life := 0.42
## Half the width of the blade of its ghosts in Blade Rain, as a part of the guard's width.
@export_range(0.05, 0.4) var ghost_blade_half := 0.14

var player: AnimationPlayer
var fox: Node3D
## The blade of the model in the commander's hand.
var blade: SwordBlade
## The one in the other hand, of a weapon that comes in two.
var off_blade: SwordBlade
## Holds the sword between the swings.
var carry: FoxSwordCarry
## The fox that holds it when that is not the local commander's, null for theirs. Its sword sounds like the rest of
## what another player's fox does: from near, and not while it is away.
var holder: Node3D

var _paths: Dictionary = DATA.get_meta(&"paths")
var _clip := StringName()
var _last_time := 0.0
var _cut: SwordCut
var _left_cut: SwordCut
var _cut_done := false
var _raised_done := false
## Clip seconds the blade is pulled out of the ground, INF for a last blow that does not stick, and whether it is.
var _out_at := INF
var _out_done := false
## Clip seconds its blade points at the sky, INF for a last blow that does not call, and whether it has.
var _call_at := INF
var _call_done := false
var _tint := Color(1, 1, 1, 0)
var _last_edge := Vector3.INF
var _edge_speed := Vector3.ZERO
var _glow := 0.0
var _last_sound := {}
var _hit_frame := -1
var _skill_hit_at := -INF
var _slams: Array[SwordSlam] = []
var _jolt := EffectJolt.new()
var _sprays: Array[SwordSpray] = []

@onready var _slashes: Array[SwordCut] = [$Slash1, $Slash2, $Slash3]
@onready var _last_slash := $LastSlash as SwordCut
## The cut of the other hand's blade in a last blow with two of them (path_left of its clip).
@onready var _last_slash_left := get_node_or_null(^"LastSlashLeft") as SwordCut
@onready var _glint := $Glint as SwordGlint
@onready var _edge_bits := $EdgeBits as GPUParticles3D
@onready var _light := $Light as OmniLight3D
@onready var _swing_audio := $SwingSound as AudioStreamPlayer
@onready var _raise_audio := $RaiseSound as AudioStreamPlayer
@onready var _slam_audio := $SlamSound as AudioStreamPlayer
@onready var _hit_audio := get_node_or_null(^"HitSound") as AudioStreamPlayer


func _ready() -> void:
	super()
	# After the commander's clip has moved on.
	process_priority = 10
	for child in get_children():
		if child is SwordSlam:
			_slams.append(child)
		elif child is SwordSpray:
			_sprays.append(child)
	_edge_bits.top_level = true
	_edge_bits.global_transform = Transform3D.IDENTITY
	_light.top_level = true
	_light.light_color = light_color
	_light.hide()


## The sword was taken in hand; other is the blade of the other hand, if it has one.
func take_up(held: SwordBlade, other: SwordBlade = null) -> void:
	blade = held
	off_blade = other
	_paths = _paths.duplicate()
	for clip in swing_clips:
		if player != null and player.has_animation(clip) and player.get_animation(clip).has_meta(&"path"):
			_paths[clip] = player.get_animation(clip).get_meta(&"path")
	if last_clip != LAST_BLOW and player != null and player.has_animation(last_clip):
		_out_at = player.get_animation(last_clip).get_meta(&"out_time", INF)
		_call_at = player.get_animation(last_clip).get_meta(&"call_time", INF)
		_paths[last_clip] = player.get_animation(last_clip).get_meta(&"path", {"t0": DATA.get_meta(&"sweep_start")})
	_flare(1.0)
	_shine(slash_light, held.middle())


## Its owner holds another sword now: what still shows plays out, then it is gone.
func retire() -> void:
	_break_off()
	player = null
	get_tree().create_timer(RETIRE_TIME, false).timeout.connect(queue_free)


## The sword turned into this one in the hand: lightning runs into it, or what else it raises its blade with.
func turn_up() -> void:
	if is_instance_valid(blade):
		_glint.play(blade.tip(), 1.0, blade)
	_sound(_raise_audio)
	_flare(1.0)
	_glow = maxf(_glow, last_light)


## The clip of combo hit hit_index, or an empty name for the plain one.
func clip_of(hit_index: int) -> StringName:
	return swing_clips[hit_index - 1] if hit_index >= 1 and hit_index <= swing_clips.size() else &""


func _flare(share: float) -> void:
	for each in _blades():
		each.flare(share)


## The blades still in the commander's hands: one may be gone a frame before this effect is.
func _blades() -> Array[SwordBlade]:
	var held: Array[SwordBlade] = []
	if is_instance_valid(blade):
		held.append(blade)
	if is_instance_valid(off_blade):
		held.append(off_blade)
	return held


## Colours the swing being played for a passive card; Color(1, 1, 1, 0) for the sword's own colours.
func tint_swing(color: Color) -> void:
	_tint = color
	for cut: SwordCut in [_cut, _left_cut]:
		if is_instance_valid(cut) and cut.is_cutting() and color.a > 0.0:
			cut.tint(color)


func _process(delta: float) -> void:
	super(delta)
	_fade_light(delta)
	_tremble()
	if player == null or fox == null:
		return
	for each in _blades():
		each.floor_y = fox.global_position.y
	var clip := StringName(player.current_animation)
	var at := player.current_animation_position if clip != &"" else 0.0
	if clip != _clip or at < _last_time - 0.02:
		_break_off()
		_clip = clip
		_cut_done = false
		_raised_done = false
		_out_done = false
		_call_done = false
	_last_time = at
	if not _paths.has(clip):
		return
	var stands := fox.global_transform
	if clip == last_clip and not _raised_done and at >= raised_at:
		_raised_done = true
		_raise_sword(stands)
	if clip == last_clip and not _out_done and at >= _out_at:
		_out_done = true
		_tear_out(stands)
	if clip == last_clip and not _call_done and at >= _call_at:
		_call_done = true
		_flare(1.0)
		sky_called.emit()
	var path: Dictionary = _paths[clip]
	if not _cut_done and at >= float(path.t0):
		_cut_done = true
		_begin_cut(path, stands, clip == last_clip)
	if _left_cut != null and _left_cut.is_cutting():
		_left_cut.advance(at, stands)
	if _cut != null and _cut.is_cutting():
		_cut.advance(at, stands)
		_throw_bits(delta)
	else:
		_edge_bits.emitting = false
		_last_edge = Vector3.INF


func _begin_cut(path: Dictionary, stands: Transform3D, last: bool) -> void:
	if path.has("tip"):
		_cut = _last_slash if last else _free_slash()
		_cut.begin(path, stands, last_cut_life if last else -1.0)
		cut_begun.emit(path, last)
		if _tint.a > 0.0:
			_cut.tint(_tint)
	if last and _last_slash_left != null and player.get_animation(last_clip).has_meta(&"path_left"):
		_left_cut = _last_slash_left
		_left_cut.begin(player.get_animation(last_clip).get_meta(&"path_left"), stands, last_cut_life)
		if _tint.a > 0.0:
			_left_cut.tint(_tint)
	_sound_one_of(_swing_audio, swing_sounds)
	_flare(1.0 if last else 0.5)
	_shine(last_light if last else slash_light, stands.origin)


## A cut that is not on screen, else the one that has shown the longest.
func _free_slash() -> SwordCut:
	for slash in _slashes:
		if slash.is_free():
			return slash
	var oldest: SwordCut = _slashes.pop_front()
	_slashes.append(oldest)
	return oldest


func _raise_sword(stands: Transform3D) -> void:
	_glint.play(blade.tip() if is_instance_valid(blade) else stands * Vector3(0.0, 2.2, 0.0), _attack_rate(), blade)
	_sound(_raise_audio)
	_flare(1.0)
	_shine(slash_light, stands.origin)
	blade_raised.emit()


## The blade comes out of the ground it was driven into, and the ground flies up after it.
func _tear_out(stands: Transform3D) -> void:
	var hole: Vector3 = player.get_animation(last_clip).get_meta(&"floor_point")
	if not _sprays.is_empty():
		_sprays[0].play(stands * (hole + Vector3.UP * 0.15), Vector3.UP)
	_sound_one_of(_swing_audio, swing_sounds)
	_flare(0.6)
	_shine(slash_light, stands.origin)
	_shake(hit_shake)


## The blade of the last blow meets the ground at from, struck along way. rate is the attack speed against the
## plain one; distance is how far the effect reaches where the weapon's data sets it, else 0, and stays how many seconds
## it lies there.
func slam(from: Vector3, way: Vector3, rate: float, distance := 0.0, stays := 0.0) -> void:
	_sound(_slam_audio)
	_shake(slam_shake)
	if _slams.is_empty():
		return
	var next: SwordSlam = _slams.pop_front()
	_slams.append(next)
	next.stays = stays
	next.shift(Vector3.ZERO)
	next.launch(from, way, distance, rate)


## The swing hit an enemy at that place; across is the way the blade crosses it. A skill's hit (by_skill) shows and
## sounds the same, but does not shake them.
func struck(at: Vector3, across: Vector3, by_skill := false) -> void:
	var frame := Engine.get_physics_frames()
	var first := frame != _hit_frame
	if first:
		_hit_frame = frame
		if _hit_audio != null and (not by_skill or clock - _skill_hit_at >= SKILL_HIT_GAP):
			_skill_hit_at = clock
			_sound_one_of(_hit_audio, hit_sounds)
		if not by_skill:
			_shake(hit_shake)
	if _sprays.is_empty():
		return
	if not first:
		_sprays[-1].also_at(at)
		return
	var next: SwordSpray = _sprays.pop_front()
	_sprays.append(next)
	# The way the blade is really going, where it is known.
	var known := not by_skill and _cut != null and _cut.is_cutting() and not _edge_speed.is_zero_approx()
	var way := _edge_speed.normalized() if known else across
	next.play(at, way)


#region For the skills
## The effects of the sword whoever holds, null for a plain sword or for one who holds none.
static func held_by(who: Node) -> SwordFx:
	return who.call(&"sword_effects") as SwordFx if is_instance_valid(who) and who.has_method(&"sword_effects") else null


## A cut of this sword that is nobody's yet; the skill places it and frees it.
func new_cut() -> SwordCut:
	return (load(_slashes[0].scene_file_path) as PackedScene).instantiate() as SwordCut


## The look of its cuts.
func cut_material() -> ShaderMaterial:
	return _slashes[0].look()


## An emitter of the bits off its edge, for an edge of a skill. It has a motion of its own.
func new_bits() -> GPUParticles3D:
	var bits := _edge_bits.duplicate() as GPUParticles3D
	bits.process_material = _edge_bits.process_material.duplicate()
	bits.emitting = false
	bits.top_level = true
	bits.transform = Transform3D.IDENTITY
	bits.amount_ratio = _edge_bits.amount_ratio
	return bits


## Its bits fly up where a skill's cut goes into the ground.
func splash(at: Vector3) -> void:
	if visible and not _sprays.is_empty():
		var next: SwordSpray = _sprays.pop_front()
		_sprays.append(next)
		next.play(at, Vector3.UP)


## The sound of a swing for a skill's cut, and how loud its own swings are.
func swing_sound() -> AudioStream:
	return _pick(_swing_audio, swing_sounds)


func swing_volume() -> float:
	return _swing_audio.volume_db
#endregion


## Attack speed against the plain one, read off the clip: the last blow winds up at 0.6 and falls at 1.45, but one that
## leaps runs at its own.
func _attack_rate() -> float:
	var speed := absf(player.get_playing_speed())
	if is_zero_approx(speed):
		return 1.0
	if player.has_animation(last_clip) and player.get_animation(last_clip).has_meta(&"take_off"):
		return clampf(speed, 0.5, 2.5)
	var plain := 0.6 if player.current_animation_position < float((_paths[last_clip] as Dictionary).t0) else 1.45
	return clampf(speed / plain, 0.5, 2.5)


func _throw_bits(delta: float) -> void:
	var edge := _cut.edge_now()
	if _last_edge != Vector3.INF and delta > 0.0:
		_edge_speed = (edge - _last_edge) / delta
		_set_motion(_edge_bits, &"from_point", _last_edge)
		_set_motion(_edge_bits, &"to_point", edge)
		_set_motion(_edge_bits, &"push", _edge_speed * bit_push)
		_edge_bits.emitting = ParticleBudget.has_room(get_tree(), 0, true)
	_last_edge = edge


## The swing was cut short or another began: what the blade laid down so far goes out where it lies.
func _break_off() -> void:
	for cut: SwordCut in [_cut, _left_cut]:
		if cut != null:
			cut.end()
	if _glint.is_playing():
		_glint.stop()
	_edge_bits.emitting = false
	_last_edge = Vector3.INF
	_edge_speed = Vector3.ZERO


## Plays it with the small change of pitch every sword sound has, so repeats differ.
func _sound(audio: AudioStreamPlayer) -> void:
	if holder != null and not (holder.is_visible_in_tree() and SkillActor.is_heard(holder)):
		return
	audio.pitch_scale = randf_range(1.0 - SKILL_SFX.PITCH_JITTER, 1.0 + SKILL_SFX.PITCH_JITTER)
	audio.play()


func _sound_one_of(audio: AudioStreamPlayer, sounds: Array[AudioStream]) -> void:
	if sounds.is_empty():
		return
	audio.stream = _pick(audio, sounds)
	_sound(audio)


## Another of sounds than the last one audio played; null when there are none.
func _pick(audio: AudioStreamPlayer, sounds: Array[AudioStream]) -> AudioStream:
	if sounds.is_empty():
		return null
	var pick: int = (_last_sound.get(audio, 0) + randi_range(1, maxi(sounds.size() - 1, 1))) % sounds.size()
	_last_sound[audio] = pick
	return sounds[pick]


func _shake(strength: float) -> void:
	if strength > 0.0:
		_jolt.hit(strength)


## Shakes and shoves its cuts and slams where they lie; the screen stays still.
func jolt(strength: float, push := Vector3.ZERO) -> void:
	_shake(strength)
	if push != Vector3.ZERO:
		_jolt.shove(push)


func _tremble() -> void:
	var by := _jolt.offset()
	for cut in _slashes:
		cut.shift(by)
	_last_slash.shift(by)
	if _last_slash_left != null:
		_last_slash_left.shift(by)
	for each in _slams:
		if each.is_playing():
			each.shift(by)


func _shine(energy: float, at: Vector3) -> void:
	if PhoneInput.enabled or ParticleBudget.limit <= LOW_LIMIT:
		return
	_glow = maxf(_glow, energy)
	_light.global_position = at + Vector3.UP * 1.2


## Where the light should go while a slam plays; Vector3.INF to leave it where it is.
func _light_goal() -> Vector3:
	for each in _slams:
		if each.is_playing():
			return each.front()
	return Vector3.INF


func _fade_light(delta: float) -> void:
	var goal := _light_goal()
	if goal != Vector3.INF:
		_light.global_position = _light.global_position.lerp(goal + Vector3.UP * 0.8, 1.0 - exp(-14.0 * delta))
	_glow = move_toward(_glow, 0.0, light_fade * delta)
	_light.light_energy = _glow
	_light.visible = _glow > 0.0


## For tests.
func cut_now() -> SwordCut:
	return _cut
