class_name PlantedSword
extends Node3D
## A sword on its way to the commander: it is flung out of a falling boss or drops from the sky, tumbles end over
## end and bites into the ground point first, and stands there until it is pulled out (SwordDrawScene). All the while a
## column of light in its colour stands on the spot, from the sky down. It is the sword's own model, standing the way the fox takes hold of it in the clip that pulls it
## out, so it goes from the ground into the hands without a jump. A pair of blades comes down crosswise.

signal landed

enum Phase { WAITING, FLYING, PLANTED, TAKEN }

const CLIPS: AnimationLibrary = preload("res://contents/assets/characters/fox_commander/animations/fox_combo.res")
const ONE := &"Sword_Draw"
const TWO := &"Twin_Draw"
## A sword with a clip of its own, by its weapon id.
const OWN := "Draw_%s"
const PALETTE := "res://art/materials/palettes/skill_palette_%s.tres"

## Real seconds of the throw, how high it goes over the line to its landing, and how often it turns over.
@export var throw_time := 1.35
@export var throw_height := 3.0
@export var throw_turns := 3
## The same for a fall from the sky, which starts so high up and so far to the side.
@export var sky_time := 1.5
@export var sky_height := 17.0
@export var sky_side := 0.3
@export var sky_turns := 4
## How many times its size it is at the start of its way, so the eye finds it; it comes down to its own size on the way.
@export var far_scale := 2.2
## Degrees the grip leans back to where it came from.
@export var lean_degrees := 9.0
## The quiver after it bites: degrees, how fast it swings and how fast it settles.
@export var quiver_degrees := 9.0
@export var quiver_pace := 42.0
@export var quiver_drag := 5.5
## The column of light: how strong and how wide it is while the sword comes, and once it stands in the ground, where the
## commander has to see the sword and what goes on round it.
@export var beam_strength := 1.0
@export var beam_rest_strength := 0.7
@export var beam_rest_width := 0.6
## Real seconds the light takes to come down from the sky, and to draw in after the landing.
@export var beam_drop_time := 0.3
@export var beam_settle_time := 0.8
## How hard the landing shakes the picture.
@export var shake := 0.4
## Seconds between two flares of a blade that waits.
@export var flare_gap := 1.3
## How long the cracks and the beam take to go once the sword is out.
@export var fade_time := 0.7
## Real seconds the light stands on the spot before a sword falls down it.
@export var sky_warning := 0.5

var weapon: WeaponData
var phase := Phase.WAITING
## The clip that pulls it out.
var clip: Animation
var clip_name := &""
## The colour of its light.
var color := Color.WHITE
## Metres of the world to one of the fox's own space.
var size := 1.0

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _height := 0.0
var _time := 1.0
var _turns := 0
var _falls := false
var _clock := 0.0
## Real seconds since the light came on.
var _beam_clock := 0.0
var _stood := 0.0
var _middle := Vector3.ZERO
## The place in the fox's own space where the blade goes into the ground.
var _ground_point := Vector3.ZERO
var _spin_axis := Vector3.RIGHT
var _leaning := Basis.IDENTITY
var _next_flare := 0.0
var _gone := -1.0
var _held := false
var _blades: Array[SwordBlade] = []

@onready var _pivot := %Pivot as Node3D
@onready var _beam := %Beam as MeshInstance3D
@onready var _cracks := %Cracks as MeshInstance3D
@onready var _dust := %Dust as CPUParticles3D
@onready var _thud := %Thud as CPUParticles3D
@onready var _sparks := %Sparks as CPUParticles3D
@onready var _fly_sound := %FlySound as AudioStreamPlayer
@onready var _land_sound := %LandSound as AudioStreamPlayer


## Which sword it is, and how big the fox is that will hold it. Call it in the tree, before throw or fall.
func setup(data: WeaponData, fox_size: float) -> void:
	weapon = data
	size = fox_size
	var model := data.model.instantiate() as Node3D
	var other := model.get_node_or_null(^"OffHand") as Node3D
	var own := StringName(OWN % data.id)
	clip_name = own if CLIPS.has_animation(own) else TWO if other != null else ONE
	clip = CLIPS.get_animation(clip_name)
	var held: Array[Transform3D] = [clip.get_meta(&"held")]
	if other != null:
		held.append(clip.get_meta(&"held_left"))
	_ground_point = Vector3.ZERO
	for stands in held:
		_ground_point += _goes_in(stands) / held.size()
	_middle = Vector3(0.0, held[0].origin.y * 0.4, 0.0) * size
	_pivot.add_child(model)
	model.transform = _planted(held[0])
	if other != null:
		other.reparent(_pivot, false)
		other.transform = _planted(held[1])
	for blade in _pivot.find_children("*", "SwordBlade", true, false):
		_blades.append(blade as SwordBlade)
	var palette := load(PALETTE % data.id) as SkillPalette
	color = palette.band if palette != null else color
	ShaderParams.set_param(_beam, &"beam_color", color)
	ShaderParams.set_param(_beam, &"reach", 0.0)
	if GameState.get_setting(&"reduced_motion", false) == true:
		ShaderParams.set_param(_beam, &"thread_speed", 0.0)
	ShaderParams.set_param(_cracks, &"crack_color", color)
	ShaderParams.set_param(_cracks, &"fade", 0.0)
	_sparks.color = color.lerp(Color.WHITE, 0.15)


## Flings it from a place in the air to a spot on the ground.
func throw(from: Vector3, to: Vector3) -> void:
	_start(from, to, throw_time, throw_height, throw_turns, false)


## Lets it drop from the sky onto a spot on the ground.
func fall(to: Vector3) -> void:
	var side := Vector3.RIGHT.rotated(Vector3.UP, hash([weapon.id, "side"]) % 360) * sky_side
	_start(to + Vector3.UP * sky_height + side, to, sky_time, 0.0, sky_turns, true)


func is_planted() -> bool:
	return phase == Phase.PLANTED


## It has stood in the ground so many real seconds.
func has_stood(seconds: float) -> bool:
	return is_planted() and _stood >= seconds


## Where the fox has to stand to pull it out looking along way, and how high its feet are there.
func stand_point(way: Vector3) -> Vector3:
	var ahead := Vector3(way.x, 0.0, way.z).normalized()
	var side := Vector3.UP.cross(ahead)
	return global_position - (side * _ground_point.x + ahead * _ground_point.z) * size


## The commander goes for it: from now on it moves as it is told, though the battle stands still.
func take_hold() -> void:
	phase = Phase.TAKEN
	_held = true
	process_mode = Node.PROCESS_MODE_ALWAYS


## The scene is over: what is left of it goes away by itself.
func let_go() -> void:
	_held = false
	process_mode = Node.PROCESS_MODE_INHERIT


## Metres of the world a second the fox walks up to it before it draws it; 0 if it is at it at once.
func walk_speed() -> float:
	return float(clip.get_meta(&"walk_speed", 0.0)) * size


## Straightens it and turns it to the fox that takes hold of it, share of the way there. The beam gives way to the view.
func turn_to(way: Vector3, share: float) -> void:
	ShaderParams.set_param(_beam, &"strength", beam_rest_strength * (1.0 - share))
	_pivot.basis = (_leaning.get_rotation_quaternion().slerp(Quaternion.IDENTITY, share) \
			* Quaternion(Vector3.UP, atan2(way.x, way.z) * share)).normalized()
	_pivot.position = _pivot.basis * _middle


## The pull at it: the ground gives way, 0 to 1.
func strain(share: float) -> void:
	ShaderParams.set_param(_cracks, &"fade", lerpf(0.55, 1.8, share))


## The fox has it in its hands: what stood in the ground is gone.
func hand_over() -> void:
	_pivot.hide()


## The first of two blades is out: a few sparks where it stood.
func pluck() -> void:
	_sparks.restart()


## The fox sits down hard at a place in the world.
func thud(at: Vector3) -> void:
	_thud.global_position = at + Vector3.UP * 0.12
	_thud.restart()


## It is out: the ground bursts once more, then the light goes and the rest of it with it.
func burst() -> void:
	ShaderParams.set_param(_cracks, &"fade", 2.4)
	_beam.hide()
	_dust.restart()
	_sparks.restart()
	_gone = 0.0


func _process(delta: float) -> void:
	match phase:
		Phase.FLYING:
			_fly(TimeManager.real_seconds(delta))
		Phase.PLANTED:
			_stand(delta)
	if _gone >= 0.0:
		_gone += TimeManager.real_seconds(delta)
		var left := 1.0 - clampf(_gone / fade_time, 0.0, 1.0)
		ShaderParams.set_param(_cracks, &"fade", 2.4 * left * left)
		if not _held and _gone > fade_time + _dust.lifetime:
			queue_free()


func _start(from: Vector3, to: Vector3, time: float, height: float, turns: int, falls: bool) -> void:
	phase = Phase.FLYING
	_clock = 0.0
	_from = from
	global_position = to
	_time = maxf(time, 0.05)
	_height = height
	_turns = turns
	_falls = falls
	var back := Vector3(from.x - to.x, 0.0, from.z - to.z).normalized()
	if back.is_zero_approx():
		back = Vector3.RIGHT
	_spin_axis = Vector3.UP.cross(back).normalized()
	_leaning = Basis(_spin_axis, deg_to_rad(lean_degrees))
	_to = to + _leaning * _middle
	for blade in _blades:
		blade.floor_y = to.y
	_beam_clock = 0.0
	_beam.show()
	_cracks.hide()
	_place(0.0)
	if falls:
		_clock = -sky_warning
	else:
		_fly_sound.play()


func _fly(real_delta: float) -> void:
	var waited := _clock < 0.0
	_clock += real_delta
	if waited and _clock >= 0.0:
		_fly_sound.play()
	_beam_clock += real_delta
	ShaderParams.set_param(_beam, &"reach", ease(clampf(_beam_clock / beam_drop_time, 0.0, 1.0), 0.6) * 1.1)
	ShaderParams.set_param(_beam, &"strength", beam_strength)
	var done := clampf(_clock / _time, 0.0, 1.0)
	_place(done)
	if done >= 1.0:
		_land()


func _place(done: float) -> void:
	var along := pow(done, 1.2) if _falls else done
	var at := _from.lerp(_to, along) + Vector3.UP * _height * 4.0 * done * (1.0 - done)
	var bigger := lerpf(far_scale, 1.0, done * done)
	_pivot.global_transform = Transform3D((Basis(_spin_axis, (1.0 - done) * _turns * TAU) * _leaning).scaled(Vector3.ONE * bigger), at)
	if _falls:
		ShaderParams.set_param(_beam, &"sword_at", 1.0 - (at.y - global_position.y) / (_beam.mesh as QuadMesh).size.y if done < 1.0 else 2.0)


func _land() -> void:
	phase = Phase.PLANTED
	_clock = 0.0
	_next_flare = flare_gap
	_cracks.show()
	_dust.restart()
	_sparks.restart()
	_land_sound.play()
	for blade in _blades:
		blade.flare()
	EventBus.screen_shake_requested.emit(shake * lerpf(0.5, 1.0, float(clip.get_meta(&"weight", 1.0))), &"sword_landed")
	landed.emit()


func _stand(delta: float) -> void:
	_clock += delta
	_stood += TimeManager.real_seconds(delta)
	var quiver := deg_to_rad(quiver_degrees) * exp(-_clock * quiver_drag) * sin(_clock * quiver_pace)
	_pivot.basis = Basis(_spin_axis, quiver) * _leaning
	_pivot.position = _pivot.basis * _middle
	var rise := clampf(_clock / 0.35, 0.0, 1.0)
	var settled := smoothstep(0.0, 1.0, _stood / beam_settle_time)
	ShaderParams.set_param(_beam, &"reach", 1.1)
	ShaderParams.set_param(_beam, &"strength", lerpf(beam_strength, beam_rest_strength, settled))
	ShaderParams.set_param(_beam, &"width", lerpf(1.0, beam_rest_width, settled))
	ShaderParams.set_param(_cracks, &"reveal", rise)
	ShaderParams.set_param(_cracks, &"fade", 0.55 + 1.6 * exp(-_clock * 4.0))
	if _clock >= _next_flare:
		_next_flare = _clock + flare_gap
		for blade in _blades:
			blade.flare(0.7)


## Where a blade held like that goes into the ground, in the fox's own space.
static func _goes_in(held: Transform3D) -> Vector3:
	var way := held.basis.y.normalized()
	return held.origin - way * (held.origin.y / way.y)


## How a blade held like that stands, from the middle the sword turns round.
func _planted(held: Transform3D) -> Transform3D:
	return Transform3D(held.basis.scaled(Vector3.ONE * size), (held.origin - _ground_point) * size - _middle)
