class_name LightZone
extends Area3D
## One source of light on a dark map: a round zone that reports the veils walking in and out of it,
## so nothing measures distances each frame. As tall as a tower's range area, so a flying unit is lit
## by the same circle on the ground as a walking one. Follows its parent.

## Physics layer only the veils stand on; no body of the game uses it.
const PROBE_LAYER := 1 << 9
const HEIGHT := 40.0

var radius := 0.0
## Its light burns the dark shells off (a soul lamp).
var burns_shells := false
## Veils inside now, by the instance id of their unit.
var _held: Dictionary[int, DarkVeil] = {}


static func create(light_radius: float) -> LightZone:
	var zone := LightZone.new()
	zone.name = "LightZone"
	zone.radius = light_radius
	zone.collision_layer = 0
	zone.collision_mask = PROBE_LAYER
	zone.monitorable = false
	var cylinder := CylinderShape3D.new()
	cylinder.radius = light_radius
	cylinder.height = HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = cylinder
	zone.add_child(shape)
	return zone


func _ready() -> void:
	area_entered.connect(_on_area_entered)
	area_exited.connect(_on_area_exited)


func _exit_tree() -> void:
	put_out()


## True while the unit stands in this light.
func holds(unit: Node) -> bool:
	return _held.has(unit.get_instance_id())


## The living enemies that stand in this light.
func enemies() -> Array[Enemy]:
	var found: Array[Enemy] = []
	for veil: DarkVeil in _held.values():
		var enemy := veil.unit as Enemy if is_instance_valid(veil) and is_instance_valid(veil.unit) else null
		if enemy != null and not enemy.is_dead:
			found.append(enemy)
	return found


## Its light burns shells from here on, also of those already in it.
func start_burning() -> void:
	burns_shells = true
	for veil: DarkVeil in _held.values():
		if is_instance_valid(veil):
			veil.add_light(self)


## Makes the light wider or narrower: units it no longer reaches are let go.
func resize(light_radius: float) -> void:
	radius = light_radius
	((get_child(0) as CollisionShape3D).shape as CylinderShape3D).radius = light_radius


## Ends the light at once: every unit in it is let go.
func put_out() -> void:
	set_deferred(&"monitoring", false)
	radius = 0.0
	for veil: DarkVeil in _held.values():
		if is_instance_valid(veil):
			veil.remove_light(self)
	_held.clear()


func _on_area_entered(area: Area3D) -> void:
	var veil := area as DarkVeil
	if veil == null or radius <= 0.0:
		return
	_held[veil.unit.get_instance_id()] = veil
	veil.add_light(self)


func _on_area_exited(area: Area3D) -> void:
	var veil := area as DarkVeil
	if veil == null or not is_instance_valid(veil.unit):
		return
	_held.erase(veil.unit.get_instance_id())
	veil.remove_light(self)
