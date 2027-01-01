class_name SwordDropManager
extends Node
## Brings the swords of a run to the commander (EventBus.sword_dropped): a boss that falls in slow motion flings its
## sword out, or it drops from the sky when nobody knows where the boss fell; it stands in the ground until the
## commander walks up to it, and the scene of pulling it out gives it to the run (RunState.take_dropped_weapon).
## Child of the WaveManager.

const COMMANDER := preload("res://entities/commander/commander.gd")
const SWORD := preload("res://systems/reward/planted_sword.tscn")
const DRAW := preload("res://systems/reward/sword_draw_scene.tscn")
const WEAPON_DATA_PATH := "res://data/weapons/%s.tres"
## Its name among the holds of the game speed.
const SLOW_HOLD := &"sword_drop"
## Ways the sword may fly, in degrees from the way to the commander, best first.
const WAYS: Array[float] = [40.0, -40.0, 80.0, -80.0, 0.0, 120.0, -120.0, 160.0, -160.0]

## Metres from the boss it lands, tried in this order, and the least it keeps from the commander.
@export var throw_distances: Array[float] = [4.6, 3.8, 5.6, 2.8]
@export var commander_gap := 3.0
## Metres from the commander a sword from the sky comes down.
@export var sky_distances: Array[float] = [4.0, 5.0, 3.2, 6.5]
## Metres round it kept free of fences, stones and grass, for the sword and the one who pulls it out.
@export var clear_radius := 1.1
## Height of the boss's body the sword comes out of.
@export var from_height := 1.6
## Metres within which the commander takes hold of it.
@export var reach := 1.9
## Game speed while the boss falls and its sword flies, and the picture against the usual one.
@export var slow_speed := 0.38
@export var view_scale := 0.8
@export var view_time := 0.45
## Real seconds the view rests on the sword in the ground, and the boss goes on falling slowly, before both go back.
@export var view_rest := 0.65
## Real seconds the sword waits for the white of the Hazard Trial's end to open.
@export var hazard_wait := 1.2

var _swords: Array[PlantedSword] = []
var _drawing: SwordDrawScene
var _hazard_left_at := -INF
var _views := 0


func _ready() -> void:
	add_to_group(&"sword_drops")
	EventBus.sword_dropped.connect(_on_sword_dropped)
	EventBus.hazard_trial_exited.connect(func(_result: StringName, _kills: int, _gold: int, _xp: float, _mithril: int) -> void:
		_hazard_left_at = TimeManager.real_time)
	EventBus.run_ended.connect(_on_run_ended.unbind(2))


func _exit_tree() -> void:
	TimeManager.release_speed(SLOW_HOLD)


## The swords that fly or stand in the ground.
func swords() -> Array[PlantedSword]:
	return _swords


func is_drawing() -> bool:
	return is_instance_valid(_drawing)


## A sword still flies or has only just landed, or is being pulled out: nothing else should take the screen.
func is_busy() -> bool:
	return is_drawing() or _swords.any(func(sword: PlantedSword) -> bool: return not sword.has_stood(view_rest))


func _process(_delta: float) -> void:
	if _swords.is_empty() or is_drawing():
		return
	var hero := _commander()
	if hero == null or TimeManager.is_paused or ScreenManager.has_dialog() or not hero.can_draw_sword() or _is_win_showing():
		return
	for sword in _swords:
		if sword.has_stood(view_rest + view_time) and _flat(sword.global_position - hero.global_position) <= reach:
			_draw(sword, hero)
			return


## The win comes first: a sword the last boss left stands until its screen is closed.
func _is_win_showing() -> bool:
	var waves := get_parent() as WaveManager
	return waves != null and waves.is_showing_victory()


func _on_sword_dropped(weapon_id: StringName) -> void:
	var hero := _commander()
	var data := load(WEAPON_DATA_PATH % weapon_id) as WeaponData
	var field := get_tree().current_scene
	if hero == null or field == null or data.model == null:
		_run_state().take_dropped_weapon(weapon_id)
		return
	var waves := get_parent() as WaveManager
	var boss_at := waves.boss_fell_at if waves != null else Vector3.INF
	var sword := SWORD.instantiate() as PlantedSword
	field.add_child(sword)
	sword.setup(data, hero.fox_size())
	sword.landed.connect(_on_landed.bind(sword))
	sword.hide()
	_swords.append(sword)
	if not boss_at.is_finite():
		await _until_out_of_town(hero)
		if is_instance_valid(sword) and is_instance_valid(hero):
			sword.show()
			# Beside the commander on the screen, where neither it nor its bars cover the sword.
			var camera := get_viewport().get_camera_3d()
			var beside := (camera.global_basis.x if camera != null else Vector3.RIGHT).rotated(Vector3.UP, deg_to_rad(-WAYS[0]))
			var spot := _landing(hero.global_position, beside, sky_distances, hero, 0.0)
			sword.fall(spot)
			_look_at((hero.global_position + spot) * 0.5, 0.0)
		return
	if TimeManager.real_time - _hazard_left_at < 0.2:
		await TimeManager.wait_pausable_real(hazard_wait)
		if not is_instance_valid(sword) or not is_instance_valid(hero):
			return
	var to := _landing(boss_at, hero.global_position - boss_at, throw_distances, hero, commander_gap)
	sword.show()
	sword.throw(boss_at + Vector3.UP * from_height, to)
	if not hero.is_in_town():
		TimeManager.hold_speed(SLOW_HOLD, slow_speed)
		_look_at((boss_at + to) * 0.5, from_height)


## The commander is in the fortress quarter: the sword waits until it is out on the field, to fall in front of it.
func _until_out_of_town(hero: COMMANDER) -> void:
	while is_inside_tree() and is_instance_valid(hero) and hero.is_in_town():
		await get_tree().physics_frame


func _on_landed(sword: PlantedSword) -> void:
	EventBus.sword_landed.emit(sword.weapon.id, sword.global_position)
	EventBus.alert_requested.emit(int(Enums.AlertTier.T3), &"alert.sword_landed", {"name": tr(sword.weapon.name_key)})
	await TimeManager.wait_pausable_real(view_rest)
	TimeManager.release_speed(SLOW_HOLD)
	_look_back()


func _draw(sword: PlantedSword, hero: COMMANDER) -> void:
	_swords.erase(sword)
	_drawing = DRAW.instantiate() as SwordDrawScene
	add_child(_drawing)
	_drawing.gripped.connect(_run_state().take_dropped_weapon.bind(sword.weapon.id))
	_drawing.finished.connect(_on_drawn.bind(sword.weapon.id))
	_drawing.play(hero, sword)


func _on_drawn(weapon_id: StringName) -> void:
	_drawing.queue_free()
	_drawing = null
	EventBus.sword_drawn.emit(weapon_id)


## The run is over: what still stands in the ground stays behind.
func _on_run_ended() -> void:
	TimeManager.release_speed(SLOW_HOLD)
	for sword in _swords:
		if is_instance_valid(sword):
			sword.queue_free()
	_swords.clear()


#region The view
## The top-down view goes in on the falling boss and its sword. Behind the commander's back it stays where it is, and
## so it does with motion reduced.
func _look_at(point: Vector3, height: float) -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig == null or rig.reduced_motion or rig.is_third_person() or rig.is_in_hazard_trial():
		return
	_views += 1
	rig.show_wall_spot(point + Vector3.UP * height, view_time, view_scale)


func _look_back() -> void:
	if _views <= 0:
		return
	_views -= 1
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	if rig != null:
		rig.release_spot(view_time)
#endregion


#region Where it lands
## Open ground round a point, at its height: walkable, out of the enemies' gates, gap metres off the commander, and with
## no fence or grass on it if there is such a place.
func _landing(from: Vector3, toward: Vector3, distances: Array[float], hero: Node3D, gap: float) -> Vector3:
	var way := Vector3(toward.x, 0.0, toward.z).normalized()
	if way.is_zero_approx():
		way = Vector3.BACK
	var scenery := SightLines.new(get_tree().current_scene, from, distances.max() + clear_radius, [hero])
	var second_best := Vector3.INF
	for distance in distances:
		for turn in WAYS:
			var wanted := from + way.rotated(Vector3.UP, deg_to_rad(turn)) * distance
			var point := _on_navmesh(wanted)
			if _flat(point - wanted) > 0.4 or _flat(point - hero.global_position) < gap or _in_a_gate(point):
				continue
			if not scenery.is_crowded(point, clear_radius):
				return point
			if not second_best.is_finite():
				second_best = point
	return second_best if second_best.is_finite() else _on_navmesh(hero.global_position)


## The nearest walkable place, at the point's own height: the navmesh hangs over the ground.
func _on_navmesh(point: Vector3) -> Vector3:
	var map := get_tree().root.world_3d.navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return point
	var nearest := NavigationServer3D.map_get_closest_point(map, point)
	return Vector3(nearest.x, point.y, nearest.z)


## The commander cannot walk into the gates the enemies come out of.
func _in_a_gate(point: Vector3) -> bool:
	for node in get_tree().get_nodes_in_group(&"spawn_zone"):
		if not node.get_meta(&"commander_may_enter", false) and WaveManager.is_in_zone(node as Area3D, point):
			return true
	return false


static func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()
#endregion


func _commander() -> COMMANDER:
	return get_tree().get_first_node_in_group(&"commander") as COMMANDER


func _run_state() -> RunState:
	return get_tree().get_first_node_in_group(&"run_state") as RunState
