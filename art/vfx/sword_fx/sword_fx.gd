class_name SwordFx
extends SwordFxPart
## What a sword of an element (fire, ice, lightning) shows in a fight, on top of what always lies on its blade
## (SwordBlade, part of its model, which names this scene). It watches the clip the commander plays, so it keeps
## time with the attack speed, a hit stop and a swing broken off:
## - every swing of the combo lays a cut along the way of the blade (SwordCut) and throws bits off its edge;
## - before the last one something gathers at the raised blade (SwordGlint);
## - as the last one meets the ground the commander says so and a SwordSlam starts there;
## - each enemy a swing hits gets a SwordSpray at the place it was struck, so a miss shows and sounds like a miss.
## Each of them has its own sound, played whether the picture shows or not.
## Only looks and sounds; damage stays with the commander. One soft light without shadows shines on the ground and
## the commander while any of it is bright, but on phones and on the lowest particle limit.
## The commander hides it with "Reduce flashing", like the plain slash trail.

const DATA := preload("res://art/vfx/fox_commander/combo7_paths.tres")
const LAST_BLOW := &"Combo7_7"
const LOW_LIMIT := 500
const SKILL_SFX := preload("res://audio/skill_sfx.gd")

@export_group("Light")
@export var light_color := Color.WHITE
@export var slash_light := 1.1
@export var last_light := 2.4
## Energy the light loses in a second.
@export var light_fade := 5.0
@export_group("Edge bits")
## Share of the blade's speed the bits off its edge keep.
@export_range(0.0, 1.0) var bit_push := 0.35
@export_group("Last blow")
## Clip seconds into the last blow the raised blade flares up.
@export var raised_at := 0.03
## Seconds its cut lasts.
@export var last_cut_life := 0.55
@export_group("Sounds")
## One of these at random for each swing, never the same twice in a row.
@export var swing_sounds: Array[AudioStream] = []
## One of these for a swing that hits, however many enemies it hits.
@export var hit_sounds: Array[AudioStream] = []

var player: AnimationPlayer
var fox: Node3D
## The blade of the model in the commander's hand.
var blade: SwordBlade

var _paths: Dictionary = DATA.get_meta(&"paths")
var _clip := StringName()
var _last_time := 0.0
var _cut: SwordCut
var _cut_done := false
var _raised_done := false
var _tint := Color(1, 1, 1, 0)
var _last_edge := Vector3.INF
var _edge_speed := Vector3.ZERO
var _glow := 0.0
var _last_sound := {}
var _hit_frame := -1
var _slams: Array[SwordSlam] = []
var _sprays: Array[SwordSpray] = []

@onready var _slashes: Array[SwordCut] = [$Slash1, $Slash2, $Slash3]
@onready var _last_slash := $LastSlash as SwordCut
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


## The sword was taken in hand.
func take_up(held: SwordBlade) -> void:
	blade = held
	held.flare()
	_shine(slash_light, held.middle())


## Colours the swing being played for a passive card; Color(1, 1, 1, 0) for the sword's own colours.
func tint_swing(color: Color) -> void:
	_tint = color
	if is_instance_valid(_cut) and _cut.is_cutting() and color.a > 0.0:
		_cut.tint(color)


func _process(delta: float) -> void:
	super(delta)
	_fade_light(delta)
	if player == null or fox == null:
		return
	if is_instance_valid(blade):
		blade.floor_y = fox.global_position.y
	var clip := StringName(player.current_animation)
	var at := player.current_animation_position if clip != &"" else 0.0
	if clip != _clip or at < _last_time - 0.02:
		_break_off()
		_clip = clip
		_cut_done = false
		_raised_done = false
	_last_time = at
	if not _paths.has(clip):
		return
	var stands := fox.global_transform
	if clip == LAST_BLOW and not _raised_done and at >= raised_at:
		_raised_done = true
		_raise_sword(stands)
	var path: Dictionary = _paths[clip]
	if not _cut_done and at >= float(path.t0):
		_cut_done = true
		_begin_cut(path, stands, clip == LAST_BLOW)
	if _cut != null and _cut.is_cutting():
		_cut.advance(at, stands)
		_throw_bits(delta)
	else:
		_edge_bits.emitting = false
		_last_edge = Vector3.INF


func _begin_cut(path: Dictionary, stands: Transform3D, last: bool) -> void:
	_cut = _last_slash if last else _free_slash()
	_cut.begin(path, stands, last_cut_life if last else -1.0)
	if _tint.a > 0.0:
		_cut.tint(_tint)
	_sound_one_of(_swing_audio, swing_sounds)
	if is_instance_valid(blade):
		blade.flare(1.0 if last else 0.5)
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
	if is_instance_valid(blade):
		blade.flare()
	_shine(slash_light, stands.origin)


## The blade of the last blow meets the ground at from, struck along way. rate is the attack speed against the
## plain one; distance is how far the effect reaches where the weapon's data sets it, else 0, and places where it
## strikes, for a sword that strikes at more than one.
func slam(from: Vector3, way: Vector3, rate: float, distance := 0.0, places := PackedVector3Array()) -> void:
	_sound(_slam_audio)
	if _slams.is_empty():
		return
	var next: SwordSlam = _slams.pop_front()
	_slams.append(next)
	next.places = places
	next.launch(from, way, distance, rate)


## The swing hit an enemy at that place; across is the way the blade crosses it.
func struck(at: Vector3, across: Vector3) -> void:
	var frame := Engine.get_physics_frames()
	if frame != _hit_frame:
		_hit_frame = frame
		if _hit_audio != null:
			_sound_one_of(_hit_audio, hit_sounds)
	if _sprays.is_empty():
		return
	var next: SwordSpray = _sprays.pop_front()
	_sprays.append(next)
	# The way the blade is really going, where it is known.
	var way := _edge_speed.normalized() if _cut != null and _cut.is_cutting() and not _edge_speed.is_zero_approx() else across
	next.play(at, way)


## Attack speed against the plain one, read off the clip: the last blow winds up at 0.6 and falls at 1.45.
func _attack_rate() -> float:
	var speed := absf(player.get_playing_speed())
	if is_zero_approx(speed):
		return 1.0
	var plain := 0.6 if player.current_animation_position < float((_paths[LAST_BLOW] as Dictionary).t0) else 1.45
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
	if _cut != null:
		_cut.end()
	_edge_bits.emitting = false
	_last_edge = Vector3.INF
	_edge_speed = Vector3.ZERO


## Plays it with the small change of pitch every sword sound has, so repeats differ.
func _sound(audio: AudioStreamPlayer) -> void:
	audio.pitch_scale = randf_range(1.0 - SKILL_SFX.PITCH_JITTER, 1.0 + SKILL_SFX.PITCH_JITTER)
	audio.play()


func _sound_one_of(audio: AudioStreamPlayer, sounds: Array[AudioStream]) -> void:
	if sounds.is_empty():
		return
	var pick: int = (_last_sound.get(audio, 0) + randi_range(1, maxi(sounds.size() - 1, 1))) % sounds.size()
	_last_sound[audio] = pick
	audio.stream = sounds[pick]
	_sound(audio)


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
