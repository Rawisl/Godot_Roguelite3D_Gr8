class_name ThunderDragonLook
extends SwordFxPart
## What the lightning sword's dragon looks and sounds like; ThunderDragon flies it. The head turns and leans into
## its way, its mane and whiskers are thrown by every turn, the jaw opens as it closes on an enemy and snaps shut as
## it comes through, and it draws a band of lightning behind it. It comes and goes by breaking up into lightning.
## "Reduce flashing" leaves out the white flash of a bite and holds the light still.

const LOW_LIMIT := 500

@export var grow_time := 0.22
## Degrees the jaw stands open: in flight, and at its widest just before a bite.
@export var jaw_rest := 13.0
@export var jaw_wide := 40.0
## Metres before an enemy it starts to open.
@export var open_from := 5.0
## Degrees it leans for each radian a second it turns, and at the most.
@export var lean := 7.0
@export var lean_max := 42.0
## Metres the tips of the mane are thrown for each metre a second of change in its flight, and at the most.
@export var throw_share := 0.045
@export var throw_max := 0.55
@export var light_energy := 1.7
@export_group("Wake")
@export var wake_length := 4.6
## Metres between two places the band is laid through, and metres behind the middle of the head it starts.
@export var wake_step := 0.28
@export var wake_from := 0.75
@export_group("Sounds")
@export var bite_sounds: Array[AudioStream] = []

var _grown := 0.0
var _grow_way := 0.0
var _flash := 0.0
var _face := Vector3.BACK
var _late_flight := Vector3.ZERO
var _blown := Vector3.ZERO
var _roll := 0.0
var _jaw_open := 0.0
var _snap := 0.0
var _flight := Vector3.ZERO
var _want_face := Vector3.BACK
var _gap := INF
var _trail := PackedVector3Array()
var _band := ImmediateMesh.new()
var _last_sound := 0
var _reduce_flash := false
var _sprays: Array[SwordSpray] = []

@onready var _head := $Head as Node3D
@onready var _jaw := $Head/DragonHead/Jaw as Node3D
@onready var _wake := $Wake as MeshInstance3D
@onready var _pool := $Pool as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _light := $Light as OmniLight3D
@onready var _roar := $Roar as AudioStreamPlayer
@onready var _bite_audio := $BiteSound as AudioStreamPlayer
@onready var _skin: Array[GeometryInstance3D] = [$Head/DragonHead/Skull, $Head/DragonHead/Jaw, $Head/DragonHead/Mane,
	$Head/DragonHead/Whiskers, $Head/DragonHead/Eyes]
@onready var _all: Array[GeometryInstance3D] = [$Aura, $Pool, $Wake]


func _ready() -> void:
	super()
	_all.append_array(_skin)
	for mesh in _skin:
		if not _meshes.has(mesh):
			_meshes.append(mesh)
	for child in get_children():
		if child is SwordSpray:
			_sprays.append(child)
	_wake.top_level = true
	_wake.mesh = _band
	_bits.top_level = true
	_bits.global_transform = Transform3D.IDENTITY
	ShaderParams.set_param(_wake, &"wake_length", wake_length)
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduce_flash":
			_reduce_flash = value == true)
	hide()


func appear(way: Vector3) -> void:
	_grown = 0.0
	_grow_way = 1.0 / maxf(grow_time, 0.01)
	_face = way
	_want_face = way
	_flight = Vector3.ZERO
	_late_flight = way * 10.0
	_blown = Vector3.ZERO
	_roll = 0.0
	_snap = 0.0
	_jaw_open = 1.0
	_flash = 0.0
	_gap = INF
	_trail.clear()
	_band.clear_surfaces()
	_thin_out()
	_bits.emitting = ParticleBudget.has_room(get_tree(), roundi(_bits.amount * _bits.amount_ratio), true)
	_wake.global_transform = Transform3D.IDENTITY
	show()
	_play(_roar)
	_pose(0.0)


## Every tick of its flight: the way it goes, how fast, the way it looks and metres to the enemy it goes for.
func fly(way: Vector3, speed: float, look: Vector3, gap: float) -> void:
	_flight = way * speed
	_want_face = look if not look.is_zero_approx() else way
	_gap = gap


## It came through an enemy at that place.
func bite(at: Vector3, way: Vector3) -> void:
	_snap = 1.0
	_flash = 0.0 if _reduce_flash else 1.0
	if not bite_sounds.is_empty():
		_last_sound = (_last_sound + randi_range(1, maxi(bite_sounds.size() - 1, 1))) % bite_sounds.size()
		_bite_audio.stream = bite_sounds[_last_sound]
		_play(_bite_audio)
	if not _sprays.is_empty():
		var next: SwordSpray = _sprays.pop_front()
		_sprays.append(next)
		next.play(at, way)


func leave(time: float) -> void:
	_grow_way = -1.0 / maxf(time, 0.01)
	_gap = INF
	_bits.emitting = false


func vanish() -> void:
	hide()
	_bits.emitting = false
	_light.hide()


func _process(delta: float) -> void:
	super(delta)
	if not visible or delta <= 0.0:
		return
	_grown = clampf(_grown + _grow_way * delta, 0.0, 1.0)
	_flash = move_toward(_flash, 0.0, delta * 7.0)
	_pose(delta)
	_draw_wake()
	for mesh in _all:
		ShaderParams.set_param(mesh, &"grown", _grown)
		ShaderParams.set_param(mesh, &"flash", _flash)
	_shine()


func _pose(delta: float) -> void:
	var turn := _face.signed_angle_to(_want_face, Vector3.UP)
	var step := turn * (1.0 - exp(-13.0 * delta))
	_face = _face.rotated(Vector3.UP, step).normalized()
	if delta > 0.0:
		_roll = lerpf(_roll, clampf(-step / delta * lean, -lean_max, lean_max), 1.0 - exp(-9.0 * delta))
	_late_flight = _late_flight.lerp(_flight, 1.0 - exp(-6.0 * delta))
	var bob := sin(clock * 5.0) * 0.08
	var stands := Basis(Vector3.UP.cross(_face), Vector3.UP, _face)
	_head.basis = stands * Basis.from_euler(Vector3(sin(clock * 5.0 + 0.9) * 0.05, 0.0, deg_to_rad(_roll))) \
			* Basis.from_scale(Vector3.ONE * lerpf(0.45, 1.0, ease(_grown, 0.4)) * _size())
	_head.position = Vector3.UP * bob
	_pool.global_position = Vector3(global_position.x, global_position.y - _over_ground(), global_position.z)
	# What hangs loose keeps going the way the head just left.
	var thrown := ((_late_flight - _flight) * throw_share).limit_length(throw_max)
	_blown = _blown.lerp(stands.inverse() * thrown, 1.0 - exp(-14.0 * delta))
	for mesh in _skin:
		ShaderParams.set_param(mesh, &"blown", _blown)
	_snap = move_toward(_snap, 0.0, delta * 4.5)
	var want := clampf(1.0 - _gap / open_from, 0.0, 1.0) if _gap < INF else 0.0
	_jaw_open = lerpf(_jaw_open, want, 1.0 - exp(-12.0 * delta))
	var open := lerpf(jaw_rest + sin(clock * 7.0) * 2.5, jaw_wide, _jaw_open)
	_jaw.rotation.x = deg_to_rad(lerpf(open, 2.0, smoothstep(0.35, 1.0, _snap)))


func _size() -> float:
	return float(_head.get_meta(&"size", 1.0))


## Metres its middle flies above the ground.
func _over_ground() -> float:
	return (get_parent() as ThunderDragon).hover - 0.06 if get_parent() is ThunderDragon else 1.2


## The band of lightning along the last metres of its way, from inside the neck backwards.
func _draw_wake() -> void:
	var neck := _head.global_position - _face * wake_from
	if _trail.is_empty() or _trail[0].distance_to(neck) >= wake_step:
		_trail.insert(0, neck)
		var most := ceili(wake_length / wake_step) + 2
		if _trail.size() > most:
			_trail.resize(most)
	_band.clear_surfaces()
	if _trail.size() < 2:
		return
	var places := PackedVector3Array([neck])
	places.append_array(_trail)
	_band.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var behind := 0.0
	for i in places.size():
		if i > 0:
			behind += places[i].distance_to(places[i - 1])
		var along := places[maxi(i - 1, 0)] - places[mini(i + 1, places.size() - 1)]
		if along.is_zero_approx():
			along = _face
		for side: float in [-1.0, 1.0]:
			_band.surface_set_normal(along.normalized())
			_band.surface_set_uv(Vector2(behind, side))
			_band.surface_add_vertex(places[i])
	_band.surface_end()
	_set_motion(_bits, &"from_point", neck)
	_set_motion(_bits, &"to_point", _head.global_position + _face * 0.9)
	_set_motion(_bits, &"push", _flight * 0.25)


func _shine() -> void:
	_light.visible = not PhoneInput.enabled and ParticleBudget.limit > LOW_LIMIT
	var beat := 0.0 if _reduce_flash else sin(clock * 31.0) * 0.14 + _flash * 0.8
	_light.light_energy = light_energy * _grown * (1.0 + beat)


func _play(audio: AudioStreamPlayer) -> void:
	var base: float = audio.get_meta(&"pitch", 1.0)
	audio.pitch_scale = base * randf_range(1.0 - SwordFx.SKILL_SFX.PITCH_JITTER, 1.0 + SwordFx.SKILL_SFX.PITCH_JITTER)
	audio.play()
