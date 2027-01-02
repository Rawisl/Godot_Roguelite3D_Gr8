class_name DemonRules
extends Node3D
## The sacrifice rules of the dark point, shared by its demons and, later, its bosses:
## - Dark Seals: every sacrifice at an altar adds one. Each time the count reaches a multiple of
##   DemonRulesData.seals_per_surge the running wave surges: more HP and speed for all its units, those
##   still to come too, once per wave. The count a boss wave starts with is that boss's strength
##   (boss_notches); it goes back to 0 when the wave is cleared. Those of the victory wave wait for the hidden boss
##   behind it and go with that one
## - black spots: the little soul flame left where a demon was killed, for the kinds that feed on them
## - the Living Altar that rises on a lane of the wave every few waves, and the bargain it offers
## Levels without the node have none of it.

const GROUP := &"demon_rules"
## Width and height of the flame of a spot.
const SPOT_SIZE := Vector2(1.1, 1.32)
const SPOT_SCENE := preload("res://systems/demon/black_spot.tscn")
const PORTAL_SCENE := preload("res://systems/demon/demon_portal.tscn")
const BARGAIN_SOURCE := &"living_altar"
## The commander's damage bonus in its StatBlock (Commander.WEAPON_DEALT_BONUS): sword and skills.
const DEALT_BONUS := &"weapon_dealt_bonus"
const LIVING_ALTAR := &"living_altar"

@export var data: DemonRulesData

var seals := 0
var _notches := 0
## Waves that have surged.
var _surged: Dictionary[int, bool] = {}
var _spots: Array[Node3D] = []
var _spot_left: Dictionary[Node3D, float] = {}
## The flames of all the spots, drawn as one.
var _spot_flames: MultiMeshInstance3D
var _altar: Enemy
var _altar_wave := 0
var _bargain_left := 0.0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	# In a co-op run they are the server's; the seals and the units come from there.
	if CoopMode.is_client():
		return
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.hidden_wave_started.connect(_on_hidden_wave_started.unbind(1))
	EventBus.hidden_wave_ended.connect(_spend_seals)
	EventBus.run_started.connect(_reset)


static func find(tree: SceneTree) -> DemonRules:
	return tree.get_first_node_in_group(GROUP) as DemonRules if tree != null else null


func waves() -> WaveManager:
	return get_tree().get_first_node_in_group(&"wave_manager") as WaveManager


func _process(delta: float) -> void:
	delta *= TimeManager.arena_scale_for(self)
	for spot in _spots.duplicate():
		_spot_left[spot] -= delta
		if _spot_left[spot] <= 0.0:
			take_spot(spot)
	if _bargain_left > 0.0:
		_bargain_left -= delta
		if _bargain_left <= 0.0:
			_end_bargain()


#region Dark Seals
## A demon died on an altar.
func add_seal() -> void:
	seals += 1
	EventBus.dark_seals_changed.emit(seals, data.seals_per_surge)
	if seals % maxi(1, data.seals_per_surge) == 0:
		var manager := waves()
		surge(manager.current_wave if manager != null else 1)


## Seals the boss of the running boss wave came with.
func boss_notches() -> int:
	return _notches


## Strengthens every unit of a wave, once.
func surge(wave: int) -> void:
	if _surged.has(wave):
		return
	_surged[wave] = true
	for node in get_tree().get_nodes_in_group(&"enemy"):
		_empower(node as Enemy)
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.dark_surge", {})
	EventBus.sfx_requested.emit(&"war_horn", global_position, -1)


func has_surged(wave: int) -> bool:
	return _surged.has(wave)


func _empower(unit: Enemy) -> void:
	if unit == null or unit.is_dead or unit.is_boss() or not _surged.has(unit.spawn_wave):
		return
	if unit.is_in_group(LIVING_ALTAR) or unit.has_meta(&"surged"):
		return
	# Its HP is the number of hits it takes, not a strength.
	if unit is DemonProp and (unit as DemonProp).hits_to_break > 0:
		return
	unit.set_meta(&"surged", true)
	unit.health.set_max_hp(roundi(unit.health.max_hp * data.surge_hp_mult), true)
	unit.wave_speed_mult *= data.surge_speed_mult
	unit.speed_multiplier *= data.surge_speed_mult


func _on_enemy_spawned(node: Node) -> void:
	_empower(node as Enemy)
#endregion


#region Altars
## The altar nearest to a demon, the Living Altar among them. Null when there is none.
func nearest_altar(unit: Enemy) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for node in get_tree().get_nodes_in_group(DemonAltar.GROUP):
		var altar := node as DemonAltar
		var d := altar.global_position.distance_squared_to(unit.global_position)
		if d < best_d:
			best = altar
			best_d = d
	var grown := living_altar()
	if grown != null and grown.global_position.distance_squared_to(unit.global_position) < best_d:
		best = grown
	return best


## Raises the Living Altar beside a lane of the wave. Null without a wave manager or its scene.
func raise_living_altar(wave: int) -> Enemy:
	var manager := waves()
	var scene := manager.get_enemy_scene(LIVING_ALTAR) if manager != null else null
	if scene == null:
		return null
	_drop_living_altar()
	var zones := manager.get_wave_zones(wave)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([manager.run_seed, "living_altar", wave])
	var lane := manager.get_zone_lane_curve(zones[rng.randi_range(0, zones.size() - 1)]) if not zones.is_empty() else null
	if lane == null:
		return null
	var offset := lane.curve.get_baked_length() * data.living_altar_lane_share
	var way := (lane.curve.sample_baked(offset + 0.5) - lane.curve.sample_baked(offset - 0.5)).normalized()
	var side := way.cross(Vector3.UP) * data.living_altar_side * (1.0 if rng.randf() < 0.5 else -1.0)
	_altar = scene.instantiate() as Enemy
	_altar.position = lane.to_global(lane.curve.sample_baked(offset) + side)
	manager.apply_wave_scale_to(_altar, wave)
	_altar_wave = wave
	add_child(_altar)
	EventBus.enemy_spawned.emit(_altar)
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.living_altar", {})
	return _altar


func living_altar() -> Enemy:
	if CoopMode.is_client():
		# The server raised it: here it is whichever copy stands.
		for node in get_tree().get_nodes_in_group(LIVING_ALTAR):
			var copy := node as Enemy
			if copy != null and not copy.is_dead:
				return copy
		return null
	return _altar if is_instance_valid(_altar) and not _altar.is_dead else null


func _drop_living_altar() -> void:
	if living_altar() != null:
		_altar.cull(&"ALTAR_GONE")
	_altar = null


## The commander gave blood at the Living Altar: more damage for a while.
func grant_bargain(commander: Node3D, bonus: float, seconds: float) -> void:
	var stats := commander.get(&"stat_block") as StatBlock
	if stats == null:
		return
	stats.set_add(DEALT_BONUS, BARGAIN_SOURCE, bonus)
	_bargain_left = seconds
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.blood_bargain",
			{"percent": roundi(bonus * 100.0), "seconds": roundi(seconds)})


func bargain_left() -> float:
	return maxf(_bargain_left, 0.0)


func _end_bargain() -> void:
	_bargain_left = 0.0
	var commander := get_tree().get_first_node_in_group(&"commander")
	var stats := commander.get(&"stat_block") as StatBlock if commander != null else null
	if stats != null:
		stats.clear_source(BARGAIN_SOURCE)
#endregion


#region Black spots
func drop_spot(at: Vector3) -> void:
	while _spots.size() >= maxi(1, data.max_spots):
		take_spot(_spots[0])
	var spot := SPOT_SCENE.instantiate() as Node3D
	add_child(spot)
	spot.global_position = Vector3(at.x, 0.04, at.z)
	_spots.append(spot)
	_spot_left[spot] = data.spot_seconds
	_draw_spots()


func _draw_spots() -> void:
	if _spot_flames == null:
		_spot_flames = MultiMeshInstance3D.new()
		_spot_flames.name = "SpotFlames"
		_spot_flames.multimesh = SoulBurn.flames(maxi(1, data.max_spots), SPOT_SIZE)
		_spot_flames.material_override = SoulBurn.FLAME
		_spot_flames.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spot_flames.top_level = true
		_spot_flames.extra_cull_margin = 2.0
		add_child(_spot_flames)
	var many := _spot_flames.multimesh
	for i in mini(_spots.size(), many.instance_count):
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, _spots[i].global_position))
	many.visible_instance_count = mini(_spots.size(), many.instance_count)


## Removes a spot; false when someone else already had it.
func take_spot(spot: Node3D) -> bool:
	var index := _spots.find(spot)
	if index < 0:
		return false
	_spots.remove_at(index)
	_spot_left.erase(spot)
	spot.queue_free()
	_draw_spots()
	return true


## The nearest spot within reach metres, null when there is none.
func nearest_spot(from: Vector3, reach: float) -> Node3D:
	var best: Node3D = null
	var best_d := reach
	for spot in _spots:
		var d := Vector2(spot.global_position.x - from.x, spot.global_position.z - from.z).length()
		if d <= best_d:
			best = spot
			best_d = d
	return best


## Where the spots lie, seen from above.
func spot_places() -> PackedVector2Array:
	var places := PackedVector2Array()
	for spot in _spots:
		places.append(Vector2(spot.global_position.x, spot.global_position.z))
	return places


## Co-op client: the spots the server has.
func follow_spots(places: PackedVector2Array) -> void:
	if places == spot_places():
		return
	for spot in _spots.duplicate():
		take_spot(spot)
	for place in places:
		drop_spot(Vector3(place.x, 0.0, place.y))


func spot_count() -> int:
	return _spots.size()
#endregion


#region Things a wave brings
## Opens a portal on a lane for the wave after `wave`. One per lane and wave: null when it has one.
func open_portal(lane: Path3D, at: Vector3, wave: int) -> DemonPortal:
	if has_portal(lane, wave + 1):
		return null
	var portal := _put_portal(lane, at, wave + 1)
	EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.demon_portal", {})
	EventBus.sfx_requested.emit(&"film_portal", at, -1)
	return portal


func has_portal(lane: Path3D, wave: int) -> bool:
	for node in get_tree().get_nodes_in_group(DemonPortal.GROUP):
		var portal := node as DemonPortal
		if portal.lane == lane and portal.serves(wave):
			return true
	return false


func _put_portal(lane: Path3D, at: Vector3, wave: int) -> DemonPortal:
	var portal := PORTAL_SCENE.instantiate() as DemonPortal
	portal.lane = lane
	portal.wave = wave
	portal.share = data.portal_share
	add_child(portal)
	portal.global_position = Vector3(at.x, 0.0, at.z)
	return portal


## Co-op server: one row for each portal that stands, [lane, where seen from above, wave, what its light turns by].
func pack_portals() -> Array:
	var rows := []
	for node in get_tree().get_nodes_in_group(DemonPortal.GROUP):
		var portal := node as DemonPortal
		rows.append([String(portal.lane.name), Vector2(portal.global_position.x, portal.global_position.z), portal.wave,
				portal.light_clock()])
	return rows


## Co-op client: the portals the server has. Their word and sound come on their own.
func follow_portals(rows: Array) -> void:
	var standing: Array[Node] = []
	for row: Array in rows:
		var lane: Path3D = null
		for node in get_tree().get_nodes_in_group(&"lane_curve"):
			if String(node.name) == row[0]:
				lane = node as Path3D
		if lane == null:
			continue
		var portal: DemonPortal = null
		for node in get_tree().get_nodes_in_group(DemonPortal.GROUP):
			if (node as DemonPortal).lane == lane and (node as DemonPortal).wave == row[2]:
				portal = node
		if portal == null:
			var at: Vector2 = row[1]
			portal = _put_portal(lane, Vector3(at.x, 0.0, at.y), row[2])
			# On the server it stood open from the crack of its warden.
			portal.take_over(row[3])
		standing.append(portal)
	for node in get_tree().get_nodes_in_group(DemonPortal.GROUP):
		if not standing.has(node):
			(node as DemonPortal).close()


## A unit made on the field by one of the wave. It fights at once, counts for the wave and pays nothing,
## so making them is no way to farm.
func raise_unit(scene: PackedScene, maker: Enemy) -> Enemy:
	# A maker already on its way out still has the rest of this frame: it raises nothing more.
	var unit := scene.instantiate() as Enemy if scene != null and not maker.is_queued_for_deletion() else null
	if unit == null:
		return null
	unit.position = maker.global_position
	unit.rotation.y = maker.rotation.y
	unit.lane_path = maker.lane_path
	unit.reward_scale = Vector4.ZERO
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.in_hazard_room = maker.in_hazard_room
	var manager := waves()
	if manager != null:
		manager.apply_wave_scale_to(unit, maker.spawn_wave)
	maker.get_parent().add_child(unit)
	unit.change_state(Enums.EnemyState.ADVANCE)
	# One raised in the Hazard room is no part of the wave: it goes when the room is left.
	if manager != null and not unit.in_hazard_room:
		manager.register_wave_unit(unit)
	EventBus.enemy_spawned.emit(unit)
	return unit
#endregion


func _on_wave_started(wave: int, is_boss: bool) -> void:
	if is_boss:
		_notches = seals
		return
	var past := wave - data.living_altar_from
	if past >= 0 and past % maxi(1, data.living_altar_every) == 0:
		raise_living_altar(wave)


func _on_wave_cleared(wave: int) -> void:
	_surged.erase(wave)
	if wave >= _altar_wave:
		_drop_living_altar()
	var manager := waves()
	if manager == null or not manager.is_boss_wave(wave):
		return
	if wave == GameConfig.victory_wave and manager.is_hidden_wave_ahead():
		return
	_spend_seals()


## The hidden boss is no wave of its own: it comes with what the victory wave left.
func _on_hidden_wave_started() -> void:
	_notches = seals


func _spend_seals() -> void:
	_notches = 0
	seals = 0
	EventBus.dark_seals_changed.emit(0, data.seals_per_surge)


func _reset() -> void:
	seals = 0
	_notches = 0
	_surged.clear()
	for spot in _spots.duplicate():
		take_spot(spot)
	_drop_living_altar()
	if _bargain_left > 0.0:
		_end_bargain()
	EventBus.dark_seals_changed.emit(0, data.seals_per_surge)
