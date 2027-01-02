class_name DarknessRule
extends Node3D
## The dark of a map. A level that holds this node hides every enemy outside the light of the
## commander, the towers and the home zone (DarkVeil). Towers shoot into the dark as well. Terrain stays readable: the dark laid over the picture is only a look, drawn from the same
## lights by art/shaders/darkness.gdshader, before every transparent effect, so telegraphs, fire and
## eyes keep their full colour.
##
## Units and towers report here themselves when they enter the tree; levels without the node are not
## touched by any of it.

const GROUP := &"darkness"
## Lights the shader can take; the array in darkness.gdshader has the same size.
const MAX_LIGHTS := 20

@export var data: DarknessData
## Metres around this node that are always lit (the barrier zone).
@export var home_light: float = 10.0
@export var eyes_mesh: Mesh
@export var silhouette: Material
## The smoke round a demon in its dark shell.
@export var shell_material: ShaderMaterial
## The full-screen mesh the dark is drawn on.
@export var overlay: MeshInstance3D
## Real seconds the dark takes to lift when the whole map lights up.
@export var lift_seconds: float = 2.0
## Metres a second the commander's light shrinks and grows back at.
@export var dim_speed: float = 12.0

var _lit := false
var _zones: Array[LightZone] = []
var _veils: Array[DarkVeil] = []
## Light of each commander, by its instance id; in a co-op run the other players carry one too.
var _hero_lights: Dictionary[int, LightZone] = {}
var _strength := 1.0
var _room_zone: LightZone
## The commander's light is held to _dim_to metres for _dim_left game seconds (dim_commander).
var _dim_left := 0.0
var _dim_to := 0.0
## Share of the dark a staged shot has lifted from the picture.
var _lifted := 0.0
## Unit -> the light it is shown by in a staged shot.
var _shot_lights: Dictionary[Node3D, LightZone] = {}


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	# WAVE ??? is fought with the whole map in sight.
	EventBus.hidden_wave_started.connect(light_map.unbind(1))
	EventBus.hazard_trial_entered.connect(_light_hazard_room.unbind(2))
	EventBus.hazard_trial_exited.connect(_darken_hazard_room.unbind(5))
	_add_light(self, home_light)


static func find(tree: SceneTree) -> DarknessRule:
	return tree.get_first_node_in_group(GROUP) as DarknessRule if tree != null else null


## Metres a tower of this type and level shoots: the map's own number where it has one (DarknessData.tower_ranges), also
## once the whole map is lit.
static func tower_range(tree: SceneTree, tower: TowerData, level: int) -> float:
	var rule := find(tree)
	var own := rule.data.tower_ranges.get(tower.id, PackedFloat32Array()) as PackedFloat32Array if rule != null else PackedFloat32Array()
	return own[level - 1] if level <= own.size() else tower.levels[level - 1].attack_range


func is_lit() -> bool:
	return _lit


## Gives an enemy its veil. Called by the enemy itself. One that always shows (a Living Altar) gets none.
func watch(unit: Node3D) -> void:
	if _lit or unit.is_in_group(DarkVeil.SHOWN_GROUP):
		return
	var veil := DarkVeil.new()
	veil.setup(unit, self)
	_veils.append(veil)
	veil.tree_exiting.connect(func() -> void: _veils.erase(veil))
	unit.add_child(veil)


## Lights the ground round a tower. Called by the tower itself. Null once the whole map is lit.
func light_tower(tower: Node3D) -> LightZone:
	return _add_light(tower, data.tower_light)


## Lights the ground round a soul lamp, which sets how far and whether it burns shells. Called by the lamp itself. Null
## once the whole map is lit.
func light_lamp(lamp: Node3D) -> LightZone:
	return _add_light(lamp, data.lamp_rest)


## Holds the commander's light down to a radius for some game seconds. Nothing on a map that is lit.
func dim_commander(light_radius: float, seconds: float) -> void:
	_dim_to = light_radius
	_dim_left = maxf(_dim_left, seconds)


## Shows one unit whatever light it stands in, for a staged shot: the battle stands still then, and no light would reach
## it. false gives it back to the dark.
func show_in_shot(unit: Node3D, shown: bool) -> void:
	if shown == _shot_lights.has(unit):
		return
	var light: LightZone = LightZone.new() if shown else _shot_lights[unit]
	for veil in _veils:
		if veil.unit == unit and shown:
			veil.add_light(light)
		elif veil.unit == unit:
			veil.remove_light(light)
	if shown:
		_shot_lights[unit] = light
	else:
		_shot_lights.erase(unit)
		light.free()


## Takes a share of the dark off the picture of a staged shot; 0 puts all of it back.
func lift_for_shot(share: float) -> void:
	_lifted = share
	_draw_dark()


func _exit_tree() -> void:
	for light: LightZone in _shot_lights.values():
		light.free()
	_shot_lights.clear()


func _tick_dim(delta: float) -> void:
	if _lit:
		return
	_dim_left = maxf(0.0, _dim_left - delta)
	var wanted := minf(_dim_to, data.commander_light) if _dim_left > 0.0 else data.commander_light
	for zone: LightZone in _hero_lights.values():
		if not is_equal_approx(zone.radius, wanted):
			zone.resize(move_toward(zone.radius, wanted, dim_speed * delta))


func _light_heroes() -> void:
	for id: int in _hero_lights.keys():
		if not is_instance_id_valid(id) or not is_instance_valid(_hero_lights[id]):
			_hero_lights.erase(id)
	if _lit:
		return
	for hero: Node3D in Heroes.all(get_tree()) + get_tree().get_nodes_in_group(SkillActor.SHOWN):
		if not _hero_lights.has(hero.get_instance_id()):
			_hero_lights[hero.get_instance_id()] = _add_light(hero, data.commander_light)


## Lifts the dark for good: every unit shows, and nothing is checked from here on.
func light_map() -> void:
	if _lit:
		return
	_lit = true
	for zone in _zones.duplicate():
		zone.queue_free()
	for veil in _veils.duplicate():
		veil.burn_shell()
		veil.refresh()
		veil.queue_free()


## The Hazard Trial room is off the map and has no towers: it is lit whole while the fight is in it.
func _light_hazard_room() -> void:
	var room := get_tree().get_first_node_in_group(&"hazard_room") as HazardRoom
	if room != null and not is_instance_valid(_room_zone):
		_room_zone = _add_light(room.get_commander_spawn(), HazardRoom.CONTAINS_RADIUS)


func _darken_hazard_room() -> void:
	if is_instance_valid(_room_zone):
		_room_zone.queue_free()
	_room_zone = null


func _add_light(source: Node3D, light_radius: float) -> LightZone:
	if _lit:
		return null
	var zone := LightZone.create(light_radius)
	_zones.append(zone)
	zone.tree_exiting.connect(func() -> void: _zones.erase(zone))
	source.add_child(zone)
	return zone


func _process(delta: float) -> void:
	_light_heroes()
	_tick_dim(delta)
	if _lit:
		_strength = move_toward(_strength, 0.0, delta / maxf(lift_seconds, 0.01))
	_draw_dark()


## The four side planes of what the camera sees; empty without a camera.
func _sides_of_view() -> Array[Plane]:
	var camera := get_viewport().get_camera_3d()
	return camera.get_frustum().slice(2) if camera != null else ([] as Array[Plane])


## A light wholly outside the picture is not worth a look at every pixel.
func _in_view(zone: LightZone, sides: Array[Plane]) -> bool:
	var middle := zone.global_position * Vector3(1.0, 0.0, 1.0)
	for side in sides:
		if side.distance_to(middle) > zone.radius:
			return false
	return true


func _draw_dark() -> void:
	if overlay == null:
		return
	var strength := _strength * (1.0 - _lifted)
	overlay.visible = strength > 0.0
	var material := overlay.material_override as ShaderMaterial
	if not overlay.visible or material == null:
		return
	var lights := PackedVector4Array()
	var sides := _sides_of_view()
	for zone in _zones:
		if zone.radius > 0.0 and lights.size() < MAX_LIGHTS and _in_view(zone, sides):
			lights.append(Vector4(zone.global_position.x, zone.global_position.z, zone.radius, 0.0))
	var count := lights.size()
	lights.resize(MAX_LIGHTS)
	material.set_shader_parameter(&"lights", lights)
	material.set_shader_parameter(&"light_count", count)
	material.set_shader_parameter(&"strength", strength)
