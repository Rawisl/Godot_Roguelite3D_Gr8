class_name DemonBurst
extends MultiMeshInstance3D
## What a demon's blow throws up: spikes in the demon's own material that shoot out of the ground it covers and
## sink again. Only a picture.

@export var spike_height: float = 1.1
@export var spike_radius: float = 0.2
## Spikes for each square metre, and the most of them.
@export var density: float = 1.6
@export var most: int = 36
## Game seconds a spike takes to come up, and to go down again.
@export var rise_time: float = 0.08
@export var sink_time: float = 0.4

var _spots: Array[Transform3D] = []
var _age := 0.0


func burst(area: DemonArea, material: Material) -> void:
	var ground := area.reach * area.width
	if area.shape == DemonArea.Shape.CIRCLE:
		ground = PI * area.reach * area.reach
	elif area.shape == DemonArea.Shape.CONE:
		ground = PI * area.reach * area.reach * area.arc_deg / 360.0
	var count := clampi(roundi(ground * density), 5, most)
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
	for i in count:
		var spot := area.point_at((i + randf()) / count, randf_range(-1.0, 1.0))
		var lean := Basis.from_euler(Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35)))
		_spots.append(Transform3D(lean.scaled(Vector3.ONE * randf_range(0.6, 1.2)), spot))
	_show(0.0)


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= rise_time + sink_time:
		queue_free()
		return
	_show(_age / rise_time if _age < rise_time else 1.0 - (_age - rise_time) / sink_time)


func _show(up: float) -> void:
	for i in _spots.size():
		var spot := _spots[i]
		spot.origin.y += spike_height * (up - 0.55)
		multimesh.set_instance_transform(i, spot)
