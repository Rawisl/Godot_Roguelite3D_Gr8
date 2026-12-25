class_name ThunderDragonLook
extends SwordFxPart
## What the lightning sword's dragon looks and sounds like; ThunderDragon flies it. The head goes first, its mane
## and whiskers thrown by every turn, the jaw opening as it closes on an enemy and snapping shut as it comes
## through; the body pours out of the sword after it and runs through every bend the head made (DragonSpine).
## Lightning winds round it and jumps from it to the ground, storm cloud trails off it and it lights up the ground
## below. It comes and goes by breaking up into lightning, at the end from the tail on.
## "Reduce flashing" leaves out the flash of a bite and the bolts to the ground and holds the light still.

const LOW_LIMIT := 500
## Places of the spine the body's shader takes (PLACES there).
const PLACES := 64

@export var grow_time := 0.22
## Metres from the middle of the head back to where the body begins, and how far below the body's middle that lies.
@export var neck := 0.5
@export var neck_drop := 0.14
## Metres the body and its tuft are long.
@export var body_length := 17.2
@export var whole_length := 18.5
## Metres from one patch of light on the ground below it to the next.
@export var pool_every := 3.6
## Degrees the jaw stands open: in flight, and at its widest just before a bite.
@export var jaw_rest := 13.0
@export var jaw_wide := 40.0
## Metres before an enemy it starts to open.
@export var open_from := 5.0
## Metres the tips of the mane are thrown for each metre a second of change in its flight, and at the most.
@export var throw_share := 0.045
@export var throw_max := 0.55
@export var light_energy := 1.7
## Seconds between two flashes of a bite, at the least.
@export var flash_every := 0.45
@export_group("Arcs")
## Seconds a bolt off the body shows, and between two of them, at the least and at the most.
@export var arc_time := 0.16
@export var arc_every := Vector2(0.06, 0.18)
## Metres beside the body it strikes the ground.
@export var arc_side := 1.5
@export_group("Sounds")
@export var bite_sounds: Array[AudioStream] = []

var _grown := 0.0
var _grow_way := 0.0
var _flash := 0.0
var _since_flash := INF
var _late_flight := Vector3.ZERO
var _blown := Vector3.ZERO
var _jaw_open := 0.0
var _snap := 0.0
var _flight := Vector3.ZERO
var _gap := INF
var _next_arc := 0.0
var _band := ImmediateMesh.new()
var _last_sound := 0
var _reduce_flash := false
var _sprays: Array[SwordSpray] = []
var _arcs: Array[Arc] = []

@onready var _spine: DragonSpine = (get_parent() as ThunderDragon).spine
@onready var _head := $Head as Node3D
## The parts of the sculpted head, which its model file holds.
@onready var _parts := $Head.get_child(0) as Node3D
@onready var _jaw := _parts.get_node(^"Jaw") as Node3D
@onready var _body := $Trunk.get_child(0).get_node(^"Body") as MeshInstance3D
@onready var _aura := $Aura as MeshInstance3D
@onready var _wake := $Wake as MeshInstance3D
## The light on the ground under it, one patch every pool_every metres of it, all drawn at once.
@onready var _pools := $Pools as MultiMeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _cloud := $Cloud as GPUParticles3D
@onready var _light := $Light as OmniLight3D
@onready var _roar := $Roar as AudioStreamPlayer
@onready var _bite_audio := $BiteSound as AudioStreamPlayer
@onready var _skin: Array[GeometryInstance3D] = [_parts.get_node(^"Skull"), _parts.get_node(^"Jaw"),
	_parts.get_node(^"Mane"), _parts.get_node(^"Whiskers"), _parts.get_node(^"Eyes")]
@onready var _all: Array[GeometryInstance3D] = [_aura, _wake, _body]


## A bolt that jumps off the body.
class Arc:
	var quad: MeshInstance3D
	var age := INF


func _ready() -> void:
	super()
	_all.append_array(_skin)
	_all.append(_pools)
	for mesh: GeometryInstance3D in _skin + [_body]:
		if not _meshes.has(mesh):
			_meshes.append(mesh)
	var row := MeshRows.new()
	row.quad([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3.ONE], [Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)], Vector2.ZERO)
	var quad := row.done()
	for child in get_children():
		if child is SwordSpray:
			_sprays.append(child)
	for node in $Arcs.get_children():
		var arc := Arc.new()
		arc.quad = node as MeshInstance3D
		arc.quad.mesh = quad
		_arcs.append(arc)
	_wake.mesh = _band
	for part: Node3D in [_head, _body, _wake, _pools, _bits, _cloud, $Arcs]:
		part.top_level = true
		part.global_transform = Transform3D.IDENTITY
	ShaderParams.set_param(_wake, &"wake_length", whole_length)
	ShaderParams.set_param(_body, &"body_length", body_length)
	ShaderParams.set_param(_body, &"gap", _body_gap())
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduce_flash":
			_reduce_flash = value == true)
	hide()


func appear(way: Vector3) -> void:
	_grown = 0.0
	_grow_way = 1.0 / maxf(grow_time, 0.01)
	_flight = Vector3.ZERO
	_late_flight = way * 10.0
	_blown = Vector3.ZERO
	_snap = 0.0
	_jaw_open = 1.0
	_flash = 0.0
	_gap = INF
	_next_arc = 0.0
	_thin_out()
	_bits.emitting = ParticleBudget.has_room(get_tree(), roundi(_bits.amount * _bits.amount_ratio), true)
	_cloud.emitting = ParticleBudget.has_room(get_tree(), roundi(_cloud.amount * _cloud.amount_ratio), true)
	_pose(0.0)
	_lay_body()
	show()
	_play(_roar)


## Every tick of its flight: the way it goes, in metres a second, and metres to the enemy it goes for.
func fly(flight: Vector3, gap: float) -> void:
	_flight = flight
	_gap = gap


## The head came through an enemy at that place.
func bite(at: Vector3, way: Vector3) -> void:
	_snap = 1.0
	# One after another in a crowd it does not stay lit.
	if not _reduce_flash and _since_flash >= flash_every:
		_flash = 1.0
		_since_flash = 0.0
	_sound_one_of(_bite_audio)
	_spray(at, way)


func leave(time: float) -> void:
	_grow_way = -1.0 / maxf(time, 0.01)
	_gap = INF
	_bits.emitting = false
	_cloud.emitting = false


func vanish() -> void:
	hide()
	_bits.emitting = false
	_cloud.emitting = false
	_light.hide()
	for arc in _arcs:
		arc.age = INF
		arc.quad.hide()


func _process(delta: float) -> void:
	super(delta)
	if not visible or delta <= 0.0:
		return
	_grown = clampf(_grown + _grow_way * delta, 0.0, 1.0)
	_flash = move_toward(_flash, 0.0, delta * 7.0)
	_since_flash += delta
	_pose(delta)
	_lay_body()
	_throw_arcs(delta)
	for mesh in _all:
		ShaderParams.set_param(mesh, &"grown", _grown)
		ShaderParams.set_param(mesh, &"flash", _flash)
	_shine()


## The head at the front end of the spine, looking along it.
func _pose(delta: float) -> void:
	var here := _spine.place(0.0)
	var at := _flat_part(here)
	var ahead := (at - _flat_part(_spine.place(neck))).normalized()
	if ahead.is_zero_approx():
		ahead = _late_flight.normalized()
	var left := Vector3.UP.cross(ahead).normalized()
	var stands := Basis(left, ahead.cross(left), ahead) * Basis(Vector3.BACK, here.w)
	_head.global_transform = Transform3D(stands * Basis.from_scale(Vector3.ONE * lerpf(0.45, 1.0, ease(_grown, 0.4)) * _size()), at)
	_late_flight = _late_flight.lerp(_flight, 1.0 - exp(-6.0 * delta))
	# What hangs loose keeps going the way the head just left.
	var thrown := ((_late_flight - _flight) * throw_share).limit_length(throw_max)
	_blown = _blown.lerp(stands.inverse() * thrown, 1.0 - exp(-14.0 * delta))
	for mesh in _skin:
		ShaderParams.set_param(mesh, &"blown", _blown)
	_aura.global_position = at
	_pools.multimesh.visible_instance_count = clampi(ceili(_spine.flown / pool_every), 1, _pools.multimesh.instance_count)
	for i in _pools.multimesh.visible_instance_count:
		var under := _flat_part(_spine.place(i * pool_every))
		_pools.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(under.x, global_position.y - _over_ground(), under.z)))
	_snap = move_toward(_snap, 0.0, delta * 4.5)
	var want := clampf(1.0 - _gap / open_from, 0.0, 1.0) if _gap < INF else 0.0
	_jaw_open = lerpf(_jaw_open, want, 1.0 - exp(-12.0 * delta))
	var open := lerpf(jaw_rest + sin(clock * 7.0) * 2.5, jaw_wide, _jaw_open)
	_jaw.rotation.x = deg_to_rad(lerpf(open, 2.0, smoothstep(0.35, 1.0, _snap)))


func _size() -> float:
	return float(_head.get_meta(&"size", 1.0))


## Metres its middle flies above the ground.
func _over_ground() -> float:
	return (get_parent() as ThunderDragon).above_ground() - 0.06


func _body_gap() -> float:
	return whole_length / (PLACES - 1)


static func _flat_part(place: Vector4) -> Vector3:
	return Vector3(place.x, place.y, place.z)


## The body along the spine, the band of lightning that winds round it, and what comes off it.
func _lay_body() -> void:
	var from := _head.global_position
	var places := _spine.places(neck, _body_gap(), PLACES, from)
	for i in places.size():
		places[i].y += neck_drop * _size() * (1.0 - smoothstep(0.0, 5.0, float(i)))
	_body.global_position = from
	ShaderParams.set_param(_body, &"spine", places)
	ShaderParams.set_param(_body, &"flown", _spine.flown - neck)
	_draw_wake(places, from)
	var some := randi_range(0, clampi(floori((_spine.flown - neck) / _body_gap()), 1, PLACES - 2))
	for emitter: GPUParticles3D in [_bits, _cloud]:
		_set_motion(emitter, &"from_point", from + _flat_part(places[some]))
		_set_motion(emitter, &"to_point", from + _flat_part(places[some + 1]))
		_set_motion(emitter, &"push", _flight * 0.15)


func _draw_wake(places: PackedVector4Array, from: Vector3) -> void:
	_band.clear_surfaces()
	_wake.global_position = from
	_band.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var out := _spine.flown - neck
	for i in places.size():
		var behind := i * _body_gap()
		if i > 1 and behind > out:
			break
		var at := _flat_part(places[i])
		var along := _flat_part(places[maxi(i - 1, 0)]) - _flat_part(places[mini(i + 1, places.size() - 1)])
		for side: float in [-1.0, 1.0]:
			_band.surface_set_normal(along.normalized())
			_band.surface_set_uv(Vector2(behind, side))
			_band.surface_add_vertex(at)
	_band.surface_end()


## Now and then a bolt jumps off the body to the ground beside it.
func _throw_arcs(delta: float) -> void:
	for arc in _arcs:
		if arc.age >= arc_time:
			continue
		arc.age += delta
		arc.quad.visible = arc.age < arc_time
		ShaderParams.set_param(arc.quad, &"age", clampf(arc.age / arc_time, 0.0, 1.0))
	_next_arc -= delta
	if _next_arc > 0.0 or _reduce_flash or _grow_way < 0.0:
		return
	_next_arc = randf_range(arc_every.x, arc_every.y)
	var from := _flat_part(_spine.place(randf_range(neck, minf(body_length, _spine.flown))))
	var turn := randf() * TAU
	_strike(from, Vector3(cos(turn) * arc_side, global_position.y - _over_ground() - from.y, sin(turn) * arc_side) * randf_range(0.7, 1.0))


func _strike(from: Vector3, way: Vector3) -> void:
	var arc: Arc = _arcs.pop_front()
	_arcs.append(arc)
	arc.age = 0.0
	arc.quad.global_position = from
	arc.quad.show()
	ShaderParams.set_param(arc.quad, &"way", way)
	ShaderParams.set_param(arc.quad, &"seed", randf())
	ShaderParams.set_param(arc.quad, &"age", 0.0)


func _spray(at: Vector3, way: Vector3) -> void:
	if _sprays.is_empty():
		return
	var next: SwordSpray = _sprays.pop_front()
	_sprays.append(next)
	next.play(at, way)


func _shine() -> void:
	_light.visible = not PhoneInput.enabled and ParticleBudget.limit > LOW_LIMIT
	_light.global_position = _head.global_position
	var beat := 0.0 if _reduce_flash else sin(clock * 31.0) * 0.14 + _flash * 0.8
	_light.light_energy = light_energy * _grown * (1.0 + beat)


func _sound_one_of(audio: AudioStreamPlayer) -> void:
	if bite_sounds.is_empty():
		return
	_last_sound = (_last_sound + randi_range(1, maxi(bite_sounds.size() - 1, 1))) % bite_sounds.size()
	audio.stream = bite_sounds[_last_sound]
	_play(audio)


func _play(audio: AudioStreamPlayer) -> void:
	var base: float = audio.get_meta(&"pitch", 1.0)
	audio.pitch_scale = base * randf_range(1.0 - SwordFx.SKILL_SFX.PITCH_JITTER, 1.0 + SwordFx.SKILL_SFX.PITCH_JITTER)
	audio.play()
