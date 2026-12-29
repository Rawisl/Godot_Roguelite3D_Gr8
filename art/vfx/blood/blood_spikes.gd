class_name BloodSpikes
extends MultiMeshInstance3D
## Blood that sets hard as it leaves the ground: beads gather, are drawn up into thorns, stand dark and sharp for a
## moment and sink back into a puddle. All thorns of a blow are one mesh, moved in the shader. Runs on arena time.

const LOOK := preload("res://art/materials/blood_spike.tres")
const Footing := preload("res://entities/enemy/demon/demon_footing.gd")
const MOST := 40
## Game seconds from the first bead to the last thorn gone, after the last one has begun.
const LIFE := 0.9

var _age := 0.0
var _seconds := LIFE


## Over the ground of a blow, from the near end to the far one. tall is the height of the biggest in metres.
static func over(parent: Node, area: DemonArea, look: DemonFxLook, tall: float = 1.2, density: float = 1.5, spread_time: float = 0.12) -> BloodSpikes:
	CoopMode.echo(&"blood_spikes", &"over", [parent, area, look, tall, density, spread_time])
	var ground := PI * area.reach * area.reach
	if area.shape == DemonArea.Shape.CONE:
		ground *= area.arc_deg / 360.0
	elif area.shape == DemonArea.Shape.LINE:
		ground = area.reach * area.width
	var count := clampi(roundi(ground * density), 6, MOST)
	var places: Array[Transform3D] = []
	var waits := PackedFloat32Array()
	for i in count:
		var at := area.point_at((i + randf()) / count, randf_range(-1.0, 1.0))
		var away := (at - area.origin) * Vector3(1.0, 0.0, 1.0)
		places.append(_thorn(at, away, 0.3, tall * randf_range(0.5, 1.0)))
		waits.append(spread_time * i / count)
	return _raise(parent, places, waits, look)


## A crown of thorns flung open round a point: what an orb of blood turns to as it bursts.
static func crown(parent: Node, at: Vector3, metres: float, look: DemonFxLook, tall: float = 1.2, count: int = 13) -> BloodSpikes:
	CoopMode.echo(&"blood_spikes", &"crown", [parent, at, metres, look, tall, count])
	var places: Array[Transform3D] = []
	var waits := PackedFloat32Array()
	for i in count:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + randf_range(-0.3, 0.3)) / count)
		var inner := i % 3 == 0
		places.append(_thorn(at + out * metres * (0.12 if inner else 0.34), out, 0.25 if inner else 0.85, tall * randf_range(0.75, 1.0) * (1.15 if inner else 0.85)))
		waits.append(0.0 if inner else 0.03)
	return _raise(parent, places, waits, look)


static func _thorn(at: Vector3, away: Vector3, lean: float, tall: float) -> Transform3D:
	var out := away.normalized() if away.length_squared() > 0.001 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var up := (Vector3.UP + out * lean * randf_range(0.5, 1.2)).normalized()
	var side := up.cross(out).normalized()
	var body := Basis(side.cross(up), up, -side)
	return Transform3D(body.orthonormalized() * Basis.from_scale(Vector3(0.75 + tall * 0.35, tall, 0.75 + tall * 0.35)), at)


static func _raise(parent: Node, places: Array[Transform3D], waits: PackedFloat32Array, look: DemonFxLook) -> BloodSpikes:
	var spikes := BloodSpikes.new()
	spikes.name = "BloodSpikes"
	spikes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spikes.material_override = LOOK
	spikes.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	parent.add_child(spikes)
	spikes._plant(places, waits)
	look.paint(spikes)
	ShaderParams.set_param(spikes, &"age", 0.0)
	return spikes


## Each stands on what is under it; one over rock is left out.
func _plant(places: Array[Transform3D], waits: PackedFloat32Array) -> void:
	var stood: Array[Transform3D] = []
	var starts := PackedFloat32Array()
	for i in places.size():
		var place := places[i]
		if Footing.is_raised(place.origin):
			place.origin.y = Footing.height_at(get_world_3d(), place.origin, place.origin.y)
			if is_nan(place.origin.y):
				continue
		stood.append(place)
		starts.append(waits[i])
	multimesh = BloodShapes.many(BloodShapes.thorn(), stood.size())
	var last := 0.0
	for i in stood.size():
		multimesh.set_instance_transform(i, stood[i])
		multimesh.set_instance_custom_data(i, Color(starts[i], randf_range(0.4, 1.0), randf(), 0.0))
		last = maxf(last, starts[i])
	_seconds = last + LIFE


func _process(delta: float) -> void:
	_age += delta * TimeManager.arena_scale_for(self)
	if _age >= _seconds:
		queue_free()
		return
	ShaderParams.set_param(self, &"age", _age)
