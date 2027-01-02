class_name DemonBurst
extends MultiMeshInstance3D
## What a demon's blow throws up: spikes in the demon's own material that shoot out of the ground it covers and
## sink again, the near ones first, with the impact on the ground (DemonImpact) under them.
## On a pedestal they stand on its top or on the ground beside it, never in the air past its edge. Only a picture.

@export var spike_height: float = 1.1
@export var spike_radius: float = 0.2
## Spikes for each square metre, and the most of them.
@export var density: float = 1.6
@export var most: int = 36
## Game seconds a spike takes to come up, and to go down again.
@export var rise_time: float = 0.08
@export var sink_time: float = 0.4
## Game seconds they stand still at their height, and from the first spike to the last.
@export var hold_time: float = 0.06
@export var spread_time: float = 0.16

const Footing := preload("res://entities/enemy/demon/demon_footing.gd")

var _spots: Array[Transform3D] = []
var _age := 0.0


## look colours the impact, drawn from the material when there is none. strength is DemonImpact's.
func burst(area: DemonArea, material: Material, look: DemonFxLook = null, strength: float = 1.0) -> void:
	CoopMode.tell(["burst", area.pack(), material.resource_path if material != null else "", strength])
	var colours := look if look != null else DemonFxLook.of_material(material)
	var raised := Footing.is_raised(area.origin)
	if not raised:
		DemonImpact.play(get_parent(), area, colours, strength)
	var ground := area.reach * area.width
	if area.shape == DemonArea.Shape.CIRCLE:
		ground = PI * area.reach * area.reach
	elif area.shape == DemonArea.Shape.CONE:
		ground = PI * area.reach * area.reach * area.arc_deg / 360.0
	var count := clampi(roundi(ground * density), 5, most)
	_grow(material, count)
	for i in count:
		var spot := area.point_at((i + randf()) / count, randf_range(-1.0, 1.0))
		var lean := Basis.from_euler(Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35)))
		_spots.append(Transform3D(lean.scaled(Vector3.ONE * randf_range(0.6, 1.2)), spot))
	if raised:
		_stand_on_top(area, colours, strength)
	_show(0.0)


## One spike of that material as a burst draws it, for the shader warm-up.
static func sample(material: Material) -> DemonBurst:
	var burst := DemonBurst.new()
	burst._grow(material, 1)
	return burst


func _grow(material: Material, count: int) -> void:
	var spike := CylinderMesh.new()
	spike.top_radius = 0.0
	spike.bottom_radius = spike_radius
	spike.height = spike_height
	spike.radial_segments = 5
	spike.rings = 1
	spike.material = material
	var spikes := MultiMesh.new()
	spikes.transform_format = MultiMesh.TRANSFORM_3D
	spikes.mesh = spike
	spikes.instance_count = count
	multimesh = spikes


## Puts every spike on what is under it, drops those over rock, and lays the impact on the top alone, with another on
## the ground beside it where that is open.
func _stand_on_top(area: DemonArea, look: DemonFxLook, strength: float) -> void:
	var world := get_world_3d()
	var stood: Array[Transform3D] = []
	var on_ground := false
	for spot in _spots:
		spot.origin.y = Footing.height_at(world, spot.origin, area.origin.y)
		if is_nan(spot.origin.y):
			continue
		on_ground = on_ground or not Footing.is_raised(spot.origin)
		stood.append(spot)
	_spots = stood
	multimesh.visible_instance_count = _spots.size()
	var room := Footing.room_on_top(world, area.origin, area.reach)
	if room > 0.0:
		DemonImpact.play(get_parent(), DemonArea.circle(area.origin, room), look, strength)
	if on_ground:
		DemonImpact.play(get_parent(), DemonArea.circle(area.origin * Vector3(1.0, 0.0, 1.0), area.reach), look, strength)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= spread_time + rise_time + hold_time + sink_time:
		queue_free()
		return
	_show(_age)


func _show(age: float) -> void:
	for i in _spots.size():
		var spot := _spots[i]
		spot.origin.y += spike_height * (_height_at(age - spread_time * i / _spots.size()) - 0.55)
		multimesh.set_instance_transform(i, spot)


## How far up a spike is, 0 to 1, that many seconds after its own start.
func _height_at(age: float) -> float:
	if age < rise_time:
		return clampf(age / rise_time, 0.0, 1.0)
	return 1.0 - clampf((age - rise_time - hold_time) / sink_time, 0.0, 1.0)
