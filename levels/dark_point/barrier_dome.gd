class_name BarrierDome
extends MeshInstance3D
## What is seen of the barrier round the crystal: a dome of light. It lights up where it is struck, and shows how much HP
## is left: at each line of `lines` cracks run further over it, and from the second on some of its panes fall out. A repair
## brings them back. The red of a shut gate is RingGate's, on the same material.

const ShardMeshes := preload("res://levels/dark_point/dark_fall/shard_meshes.gd")
const HIT_SOUND := preload("res://audio/sfx/brood_queen/ward_hit.wav")
const MEND_SOUND := preload("res://audio/sfx/brood_queen/ward_up.wav")
const BREAK_SOUNDS: Array[AudioStream] = [
	preload("res://audio/sfx/skills/mirror_crack.ogg"),
	preload("res://audio/sfx/skills/mirror_shatter_1.ogg"),
	preload("res://audio/sfx/skills/mirror_shatter_3.ogg"),
]
## The arrays of the shader have the same sizes.
const MOST_HITS := 6
const WOUNDS := 3
## Game seconds the panes take to fall out or to come back (GONE_AFTER in the shader, and the last to come loose).
const FALL_SECONDS := 1.6
## Metres from one side of the dome to the other, along which a great blow runs.
const HIT_SECONDS := 1.0
const GREAT_SECONDS := 2.2
const SEED := 505

@export var radius: float = 6.5
## Shares of its HP at which it cracks further, and for each how many metres the cracks have run from the first wound and
## which panes are out (hold_of in the shader).
@export var lines: Array[float] = [0.75, 0.5, 0.25]
@export var crack_reach: Array[float] = [4.5, 8.0, 14.0]
@export var holes: Array[float] = [0.0, 0.24, 0.42]
@export var crack_speed: float = 16.0
## Share of its whole HP: a blow that takes so much looks as strong as a common one can, and one from the second on runs
## over the whole dome.
@export_range(0.0, 1.0) var full_blow: float = 0.02
@export_range(0.0, 1.0) var great_blow: float = 0.045
## Blows as near and as soon as this after another are one ring.
@export var join_metres: float = 1.6
@export var join_seconds: float = 0.15
@export_group("Sound")
@export var hit_db: float = -15.0
@export var break_db: float = -4.0
@export var hit_gap: float = 0.22

## How far it is broken: 0 whole, up to lines.size().
var stage := -1
## The blows still seen: the place and strength, and the game seconds since.
var _hits: Array[Vector4] = []
var _ages: Array[float] = []
var _wounds := PackedVector4Array()
var _wound_goals: Array[float] = []
var _hole_from := 0.0
var _hole_to := 0.0
## Seconds the panes between the two have been falling; the clock runs back as they return.
var _fall := 0.0
var _is_mending := false
var _wear := 0.0
var _jolt := 0.0
var _last_place := Vector3.ZERO
var _hit_sound_in := 0.0
var _random := RandomNumberGenerator.new()
var _hit_voice: AudioStreamPlayer3D
var _break_voice: AudioStreamPlayer3D

@onready var _material := material_override as ShaderMaterial


func _ready() -> void:
	_random.seed = SEED
	mesh = ShardMeshes.dome(radius, _random)
	_hit_voice = _new_voice(hit_db)
	_break_voice = _new_voice(break_db)
	_forget_wounds()
	# The material is shared: a run left while it was broken would start broken.
	_show()
	EventBus.fortress_hp_changed.connect(_on_hp_changed)
	var home := owner as Fortress
	if home != null:
		home.jarred.connect(strike)


func _exit_tree() -> void:
	_hits.clear()
	_ages.clear()
	_forget_wounds()
	_hole_from = 0.0
	_hole_to = 0.0
	_wear = 0.0
	_jolt = 0.0
	_show()


func _process(delta: float) -> void:
	_hit_sound_in = maxf(_hit_sound_in - delta, 0.0)
	if not is_moving():
		return
	for i in range(_hits.size() - 1, -1, -1):
		_ages[i] += delta
		if _ages[i] > (GREAT_SECONDS if _hits[i].w > 1.0 else HIT_SECONDS):
			_hits.remove_at(i)
			_ages.remove_at(i)
	_jolt = 0.0 if _jolt < 0.01 else _jolt * exp(-delta * 4.0)
	_wear = move_toward(_wear, _wear_goal(), delta * 1.5)
	for i in WOUNDS:
		_wounds[i].w = move_toward(_wounds[i].w, _wound_goals[i], delta * crack_speed)
	if _hole_from != _hole_to:
		_fall = move_toward(_fall, 0.0 if _is_mending else FALL_SECONDS, delta)
		if _fall == (0.0 if _is_mending else FALL_SECONDS):
			_settle_panes()
	_show()


## Whether anything of it still changes.
func is_moving() -> bool:
	if not _hits.is_empty() or _jolt > 0.0 or _hole_from != _hole_to or _wear != _wear_goal():
		return true
	for i in WOUNDS:
		if _wounds[i].w != _wound_goals[i]:
			return true
	return false


## A blow lands on it. share: of its whole HP. way: the way the blow went, over the ground; zero when nobody knows.
func strike(share: float, way: Vector3) -> void:
	var out := -way * Vector3(1.0, 0.0, 1.0)
	if out.length_squared() < 0.0001:
		out = Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU)
	out = global_basis.inverse() * out.normalized()
	var power := 2.0 if share >= great_blow else lerpf(0.35, 1.0, clampf(share / full_blow, 0.0, 1.0))
	# A light blow lands low and beside its line, so that a crowd does not ring at one place.
	var height := _random.randf_range(0.12, 0.35) + 0.25 * minf(power, 1.0)
	var place := (out.rotated(Vector3.UP, _random.randf_range(-0.08, 0.08)) * cos(height) + Vector3.UP * sin(height)) * radius
	_last_place = place
	if power > 1.0:
		_jolt = maxf(_jolt, 1.0)
	_sound_hit(place, power)
	for i in _hits.size():
		if _ages[i] < join_seconds and _hits[i].w <= 1.0 and power <= 1.0 and Vector3(_hits[i].x, _hits[i].y, _hits[i].z).distance_to(place) < join_metres:
			_hits[i].w = minf(maxf(_hits[i].w, power) + 0.1, 1.0)
			return
	if _hits.size() >= MOST_HITS:
		_hits.remove_at(0)
		_ages.remove_at(0)
	_hits.append(Vector4(place.x, place.y, place.z, power))
	_ages.append(0.0)


func stage_at(share: float) -> int:
	var found := 0
	for line in lines:
		if share <= line:
			found += 1
	return found


func _on_hp_changed(hp: int, max_hp: int, _delta: int) -> void:
	if max_hp <= 0:
		return
	var now := stage_at(float(hp) / max_hp)
	if now == stage:
		return
	var is_first := stage < 0
	var is_worse := now > stage
	stage = now
	if is_first:
		_take_stage()
	elif is_worse:
		_break_further()
	else:
		_mend()


## A run that begins or goes on: as it is, with nothing falling.
func _take_stage() -> void:
	if stage > 0:
		_wound(0)
	for i in WOUNDS:
		_wounds[i].w = _wound_goals[i]
	_hole_from = _holes_now()
	_hole_to = _hole_from
	_wear = _wear_goal()
	_show()


func _break_further() -> void:
	_settle_panes()
	var had_wound := _wound_goals[0] > 0.0
	_wound(0)
	if had_wound:
		_wound(mini(stage - 1, WOUNDS - 1))
	if _holes_now() > _hole_to:
		_hole_to = _holes_now()
		_fall = 0.0
		_is_mending = false
	_jolt = 1.2
	_sound(_break_voice, BREAK_SOUNDS[clampi(stage - 1, 0, BREAK_SOUNDS.size() - 1)], _last_place)


func _mend() -> void:
	_settle_panes()
	if _holes_now() < _hole_from:
		_hole_from = _holes_now()
		_fall = FALL_SECONDS
		_is_mending = true
	_wound_goals[0] = crack_reach[stage - 1] if stage > 0 else 0.0
	for i in range(maxi(stage, 1), WOUNDS):
		_wound_goals[i] = 0.0
	_jolt = 0.8
	_sound(_break_voice, MEND_SOUND, Vector3.UP * radius)


## The cracks of a stage: the first wound where the last blow fell goes on growing, the others are places struck later.
func _wound(index: int) -> void:
	if _wound_goals[index] <= 0.0:
		var at := _last_place
		if at == Vector3.ZERO:
			at = (Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU) + Vector3.UP * 0.5).normalized() * radius
		_wounds[index] = Vector4(at.x, at.y, at.z, 0.0)
	_wound_goals[index] = crack_reach[stage - 1] if index == 0 else crack_reach[0]


func _forget_wounds() -> void:
	_wounds.resize(WOUNDS)
	_wounds.fill(Vector4.ZERO)
	_wound_goals.resize(WOUNDS)
	_wound_goals.fill(0.0)


## What was falling is out, what was on its way back is in.
func _settle_panes() -> void:
	if _is_mending:
		_hole_to = _hole_from
	else:
		_hole_from = _hole_to
	_fall = 0.0


func _holes_now() -> float:
	return holes[stage - 1] if stage > 0 else 0.0


func _wear_goal() -> float:
	return float(maxi(stage, 0)) / lines.size()


func _show() -> void:
	_material.set_shader_parameter(&"hit_count", _hits.size())
	if not _hits.is_empty():
		var places := PackedVector4Array(_hits)
		places.resize(MOST_HITS)
		var ages := PackedFloat32Array(_ages)
		ages.resize(MOST_HITS)
		_material.set_shader_parameter(&"hits", places)
		_material.set_shader_parameter(&"hit_age", ages)
	_material.set_shader_parameter(&"wounds", _wounds)
	_material.set_shader_parameter(&"hole_from", _hole_from)
	_material.set_shader_parameter(&"hole_to", _hole_to)
	_material.set_shader_parameter(&"fall", _fall)
	_material.set_shader_parameter(&"wear", _wear)
	_material.set_shader_parameter(&"jolt", _jolt)


func _sound_hit(place: Vector3, power: float) -> void:
	if _hit_sound_in > 0.0:
		return
	_hit_sound_in = hit_gap
	_hit_voice.volume_db = hit_db + 7.0 * minf(power, 1.5)
	_hit_voice.pitch_scale = _random.randf_range(0.94, 1.08) * (0.7 if power > 1.0 else 1.0)
	_sound(_hit_voice, HIT_SOUND, place)


func _sound(voice: AudioStreamPlayer3D, stream: AudioStream, place: Vector3) -> void:
	voice.stream = stream
	voice.position = place
	voice.play()


## Heard as loud from anywhere on the map, from the side that is struck.
func _new_voice(volume_db: float) -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.bus = &"SFX"
	voice.volume_db = volume_db
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	add_child(voice)
	return voice
