class_name ThunderDragonLook
extends SwordFxPart
## What the dragon of a swing of the lightning sword looks and sounds like; ThunderDragon flies it. The head goes first,
## its mane thrown by every turn and its jaw wide; the body pours out after it and runs through every bend the head made
## (DragonSpine). Lightning winds round it and jumps from it to the ground. It comes out of lightning and breaks up into it
## again, from the tail on. The model is as long as body_length and is shown size times that big.
## Whoever it holds inside it is seen through it (hold_inside).
## "Reduce flashing" leaves out the bolts to the ground.

## Places of the spine the body's shader takes (PLACES there).
const PLACES := 64
## Seconds its head takes to grow for the bite.
const GAPE_TIME := 0.12
## Pitch of the roar of the second of two.
const SECOND_VOICE := 0.86
## Bolts off the body at once, at the most.
const MOST_ARCS := 2

@export var grow_time := 0.12
## How big the dragon of a plain swing is against its model, and how much stouter its head and its trunk are.
@export var size := 0.32
@export var head_size := 1.35
@export var girth := 1.45
## Metres from the middle of the head back to where the body begins, and how far below the body's middle that lies.
@export var neck := 0.5
@export var neck_drop := 0.14
## Metres the body and its tuft are long. These, like all that follow, are metres of the model.
@export var body_length := 17.2
@export var whole_length := 18.5
## Degrees the jaw stands open, how wide it opens for a bite, and degrees a second it opens and snaps shut.
@export var jaw_open := 34.0
@export var jaw_gape := 62.0
@export var gape_speed := 420.0
@export var bite_speed := 900.0
## How much its head grows while it opens for the bite.
@export var gape_size := 1.3
## Metres the tips of the mane are thrown for each metre a second of change in its flight, and at the most.
@export var throw_share := 0.045
@export var throw_max := 0.55
## Metres round the one inside it that it is seen through.
@export var window := 1.7
@export_group("Arcs")
## Seconds a bolt off the body shows, and between two of them, at the least and at the most.
@export var arc_time := 0.24
@export var arc_every := Vector2(0.12, 0.3)
## Metres beside the body it strikes the ground.
@export var arc_side := 1.5

var _grown := 0.0
var _grow_way := 0.0
var _late_flight := Vector3.ZERO
## The way to its left, a metre long.
var _left := Vector3.RIGHT
var _blown := Vector3.ZERO
var _flight := Vector3.ZERO
## How big it is now against its model.
var _size := 1.0
var _next_arc := 0.0
var _band := ImmediateMesh.new()
var _reduce_flash := false
## Degrees the jaw is open now, where it goes and how fast.
var _jaw_at := 0.0
var _jaw_to := 0.0
var _jaw_speed := 0.0
## How far its head has grown for the bite, 0 to 1, and whether it does.
var _swollen := 0.0
var _gapes := false
var _arcs: Array[Arc] = []

## Who holds the sword the dragon comes of.
var holder: Node3D
@onready var _spine: DragonSpine = (get_parent() as ThunderDragon).spine
## Skull, mane, eyes and jaw in one mesh (tools/thunder_dragon/join_head.gd); the shader opens the jaw.
@onready var _head := $Head as MeshInstance3D
@onready var _body := $Trunk.get_child(0).get_node(^"Body") as MeshInstance3D
@onready var _wake := $Wake as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D
@onready var _roar := $Roar as AudioStreamPlayer
@onready var _sky_roar := $SkyRoar as AudioStreamPlayer
## All of its bolts are one MultiMesh.
@onready var _arc_many := $Arcs as MultiMeshInstance3D
@onready var _all: Array[GeometryInstance3D] = [_wake, _body, _head]


## A bolt that jumps off the body.
class Arc:
	var from := Vector3.ZERO
	var way := Vector3.ZERO
	var age := 0.0


func _ready() -> void:
	super()
	if not _meshes.has(_body):
		_meshes.append(_body)
	var row := MeshRows.new()
	row.quad([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3.ONE], [Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)], Vector2.ZERO)
	_arc_many.multimesh = many(row.done())
	_arc_many.multimesh.use_custom_data = true
	_arc_many.multimesh.instance_count = MOST_ARCS
	_show_arcs()
	_wake.mesh = _band
	for part: Node3D in [_head, _body, _wake, _bits, _arc_many]:
		part.top_level = true
		part.global_transform = Transform3D.IDENTITY
	ShaderParams.set_param(_wake, &"wake_length", whole_length)
	ShaderParams.set_param(_body, &"body_length", body_length)
	ShaderParams.set_param(_body, &"girth", girth)
	ShaderParams.set_param(_body, &"gap", _body_gap())
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduce_flash":
			_reduce_flash = value == true)
	hide()


## share: how big it is against the one of a plain swing. Only a loud one roars. One that comes down round somebody lays no
## trail of light behind its head, which would hide them.
func appear(share: float, loud: bool, lays_trail := true) -> void:
	_size = size * share
	_grown = 0.0
	_grow_way = 1.0 / maxf(grow_time, 0.01)
	_flight = Vector3.ZERO
	_late_flight = Vector3.ZERO
	_blown = Vector3.ZERO
	_next_arc = 0.0
	_jaw_at = jaw_open
	_swollen = 0.0
	_gapes = false
	_jaw_to = jaw_open
	_arcs.clear()
	_show_arcs()
	# The band is as wide as the camera sees it, whatever its own size.
	var wide := _size * girth
	ShaderParams.set_param(_wake, &"half_width", 1.1 * wide)
	ShaderParams.set_param(_wake, &"winds", Vector2(0.56, 0.24) * wide)
	_hold(Vector4.ZERO)
	_wake.visible = lays_trail
	_thin_out()
	_bits.emitting = ParticleBudget.has_room(get_tree(), roundi(_bits.amount * _bits.amount_ratio), true)
	_pose(0.0)
	_lay_body()
	show()
	if loud:
		_play(_roar)


## The one it comes down round is at that place of the world.
func hold_inside(at: Vector3) -> void:
	_hold(Vector4(at.x, at.y, at.z, window))


func _hold(rider: Vector4) -> void:
	ShaderParams.set_param(_head, &"rider", rider)
	ShaderParams.set_param(_body, &"rider", rider)


## Every tick of its flight: the way it goes, in metres a second.
func fly(flight: Vector3) -> void:
	_flight = flight


## The great roar of one that falls out of the sky, its jaws wide open; the second of two has a deeper throat.
func roar(is_second: bool) -> void:
	gape()
	_sky_roar.set_meta(&"pitch", SECOND_VOICE if is_second else 1.0)
	_play(_sky_roar)


## The jaw opens as wide as it can.
func gape() -> void:
	_gapes = true
	_jaw_to = jaw_gape
	_jaw_speed = gape_speed


## The jaw snaps shut.
func bite() -> void:
	_jaw_to = 0.0
	_jaw_speed = bite_speed


func leave(time: float) -> void:
	_grow_way = -1.0 / maxf(time, 0.01)
	_bits.emitting = false


func vanish() -> void:
	hide()
	_bits.emitting = false
	_arcs.clear()
	_show_arcs()


func _process(delta: float) -> void:
	super(delta)
	if not visible or delta <= 0.0:
		return
	_grown = clampf(_grown + _grow_way * delta, 0.0, 1.0)
	_pose(delta)
	_lay_body()
	_throw_arcs(delta)
	for mesh in _all:
		ShaderParams.set_param(mesh, &"grown", _grown)


## The head at the front end of the spine, looking along it.
func _pose(delta: float) -> void:
	_jaw_at = move_toward(_jaw_at, _jaw_to, _jaw_speed * delta)
	ShaderParams.set_param(_head, &"jaw", deg_to_rad(_jaw_at))
	if _gapes:
		_swollen = minf(_swollen + delta / GAPE_TIME, 1.0)
	var swell := lerpf(1.0, gape_size, _swollen)
	var here := _spine.place(0.0)
	var at := _flat_part(here)
	var ahead := (at - _flat_part(_spine.place(neck * _size))).normalized()
	if ahead.is_zero_approx():
		ahead = _late_flight.normalized()
	var left := Vector3.UP.cross(ahead)
	# Straight up or down there is no left: it keeps the one it had.
	if left.length() < 0.05:
		left = _left
	left = (left - ahead * left.dot(ahead)).normalized()
	_left = left
	var stands := Basis(left, ahead.cross(left), ahead) * Basis(Vector3.BACK, here.w)
	_head.global_transform = Transform3D(stands * Basis.from_scale(Vector3.ONE * lerpf(0.45, 1.0, ease(_grown, 0.4)) * head_size * swell * _size), at)
	_late_flight = _late_flight.lerp(_flight, 1.0 - exp(-6.0 * delta))
	# What hangs loose keeps going the way the head just left.
	var thrown := ((_late_flight - _flight) * throw_share).limit_length(throw_max)
	_blown = _blown.lerp(stands.inverse() * thrown, 1.0 - exp(-14.0 * delta))
	ShaderParams.set_param(_head, &"blown", _blown)


func _body_gap() -> float:
	return whole_length / (PLACES - 1)


static func _flat_part(place: Vector4) -> Vector3:
	return Vector3(place.x, place.y, place.z)


## The body along the spine, the band of lightning that winds round it, and what comes off it.
func _lay_body() -> void:
	var from := _head.global_position
	var places := _spine.places(neck * _size, _body_gap() * _size, PLACES, from)
	for i in places.size():
		places[i].y += neck_drop * _size * (1.0 - smoothstep(0.0, 5.0, float(i)))
		places[i] = Vector4(places[i].x / _size, places[i].y / _size, places[i].z / _size, places[i].w)
	_body.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * _size), from)
	ShaderParams.set_param(_body, &"spine", places)
	ShaderParams.set_param(_body, &"flown", _out())
	_draw_wake(places, from)
	var some := randi_range(0, clampi(floori(_out() / _body_gap()), 1, PLACES - 2))
	_set_motion(_bits, &"from_point", from + _flat_part(places[some]) * _size)
	_set_motion(_bits, &"to_point", from + _flat_part(places[some + 1]) * _size)
	_set_motion(_bits, &"push", _flight * 0.1)


## Metres of the model that are out behind the head.
func _out() -> float:
	return _spine.flown / _size - neck


func _draw_wake(places: PackedVector4Array, from: Vector3) -> void:
	_band.clear_surfaces()
	_wake.global_transform = _body.global_transform
	_band.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var out := _out()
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
		arc.age += delta
	_arcs = _arcs.filter(func(arc: Arc) -> bool: return arc.age < arc_time)
	_show_arcs()
	_next_arc -= delta
	if _next_arc > 0.0 or _reduce_flash or _grow_way < 0.0:
		return
	_next_arc = randf_range(arc_every.x, arc_every.y)
	var from := _flat_part(_spine.place(randf_range(neck, clampf(_out(), neck, body_length)) * _size))
	var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * arc_side
	_strike(from, Vector3(way.x, (get_parent() as ThunderDragon).ground_y() - from.y, way.z) * randf_range(0.7, 1.0))


func _strike(from: Vector3, way: Vector3) -> void:
	if _arcs.size() >= MOST_ARCS:
		_arcs.pop_front()
	var arc := Arc.new()
	arc.from = from
	arc.way = way
	_arcs.append(arc)
	_show_arcs()


## The shader reads the way and the age of each from its custom data (thunder_sword_chain.gdshaderinc).
func _show_arcs() -> void:
	_arc_many.visible = not _arcs.is_empty()
	_arc_many.multimesh.visible_instance_count = _arcs.size()
	if _arcs.is_empty():
		return
	var box := AABB(_arcs[0].from, Vector3.ZERO)
	for i in _arcs.size():
		var arc := _arcs[i]
		_arc_many.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, arc.from))
		_arc_many.multimesh.set_instance_custom_data(i, Color(arc.way.x, arc.way.y, arc.way.z, arc.age / arc_time))
		box = box.expand(arc.from).expand(arc.from + arc.way)
	_arc_many.custom_aabb = box.grow(1.0)


func _play(audio: AudioStreamPlayer) -> void:
	if not SkillActor.is_heard(holder):
		return
	var base: float = audio.get_meta(&"pitch", 1.0)
	audio.pitch_scale = base * randf_range(1.0 - SwordFx.SKILL_SFX.PITCH_JITTER, 1.0 + SwordFx.SKILL_SFX.PITCH_JITTER)
	audio.play()
