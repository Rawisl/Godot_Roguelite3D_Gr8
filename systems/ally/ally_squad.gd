class_name AllySquad
extends Node3D
## The allies of a run: it brings in the ones the run config names, puts the spot the player drags an ally to on the
## ground, lets an ally hunt all over the map or keep to its zone, sells their levels for gold inside the fortress quarter,
## and takes a life off the card of one that falls. The keys of PLACE_KEYS choose the spot with the mouse instead of a
## drag, and the player can look at an ally for a while. The HUD asks and hears about it all through EventBus. A slot is an
## ally's place in the run, 0 first.

const RULES: AllyRules = preload("res://data/config/ally_rules.tres")
## How far from the navigation mesh a spot may be and still be taken to its nearest point.
const OFF_MESH := 1.5
## Metres to the side of the deploy point the allies start on, one either side.
const START_SIDE := 2.2
## Seconds the zone stays on show after an ally was sent to it.
const SHOW_AFTER := 1.2
## The key of each slot that chooses its spot with the mouse.
const PLACE_KEYS: Array[StringName] = [&"ally_1", &"ally_2"]
## What the commander is told to do that brings the view back to it, besides walking.
const COMES_BACK: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3", &"dodge", &"battle_cry"]
const NOBODY := -1
## Metres to the side of the middle of the quarter each ally rests.
const BED_SIDE := 1.4

## Why the next level of an ally cannot be bought now (block_reason).
const BLOCK_NONE := &""
const BLOCK_UNAVAILABLE := &"UNAVAILABLE"
const BLOCK_LOST := &"LOST"
const BLOCK_MAX := &"MAX"
const BLOCK_NO_GOLD := &"NO_GOLD"

@export var zone_color := Color(0.45, 0.95, 0.6, 0.7)

var allies: Array[AllyHero] = []

## The ally the camera follows, and the one whose spot is being chosen; NOBODY for none.
var watched := NOBODY
var placing := NOBODY

## True while the key of the watched ally holds the view on it.
var _by_key := false

var _ring: RangeRing
var _foot: FootMarker
var _ring_left := 0.0


static func find(tree: SceneTree) -> AllySquad:
	return tree.get_first_node_in_group(&"ally_squad") as AllySquad


## True in a run that brought allies, lost ones included.
static func has_allies(tree: SceneTree) -> bool:
	var squad := find(tree)
	return squad != null and not squad.allies.is_empty()


func _ready() -> void:
	add_to_group(&"ally_squad")
	_ring = RangeRing.new()
	_ring.color = zone_color
	add_child(_ring)
	_foot = FootMarker.new()
	_foot.color = Color(zone_color, 1.0)
	add_child(_foot)
	EventBus.run_started.connect(_on_run_started)
	EventBus.ally_move_dragged.connect(_on_dragged)
	EventBus.ally_move_requested.connect(_on_move_requested)
	EventBus.ally_move_cancelled.connect(_hide_spot)
	EventBus.ally_upgrade_requested.connect(upgrade)
	EventBus.ally_auto_requested.connect(set_auto)
	EventBus.ally_rest_requested.connect(set_rest)
	EventBus.ally_view_requested.connect(_on_view_requested)
	# The commander is needed, or the view goes elsewhere.
	EventBus.town_state_changed.connect(_back_to_commander.unbind(1))
	EventBus.commander_died.connect(_back_to_commander)
	EventBus.hazard_trial_entered.connect(_stand_down.unbind(2))
	EventBus.boss_intro_started.connect(_stand_down.unbind(1))
	EventBus.run_ended.connect(_stand_down.unbind(2))


## F1 and the like put the ring under the mouse; a click sends the ally there, and the key again, the right button or Esc
## gives it up. The HUD hears of the key too, since holding it on looks at the ally. Heard before the HUD and the commander,
## or the click would be a blow as well.
func _input(event: InputEvent) -> void:
	for slot in mini(PLACE_KEYS.size(), allies.size()):
		if event.is_action_pressed(PLACE_KEYS[slot]) and not event.is_echo() and not TimeManager.is_paused \
				and not ScreenManager.has_dialog():
			place(NOBODY if slot == placing else slot)
			EventBus.ally_key_pressed.emit(slot)
			get_viewport().set_input_as_handled()
			return
	if placing == NOBODY:
		return
	var click := event as InputEventMouseButton
	if event.is_action_pressed(&"pause") or (click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT):
		place(NOBODY)
		get_viewport().set_input_as_handled()
	elif click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if get_viewport().gui_get_hovered_control() != null:
			place(NOBODY)
			return
		get_viewport().set_input_as_handled()
		var slot := placing
		if send(slot, _ground_under(slot, _pointer())):
			place(NOBODY)
			_show_spot(allies[slot].fighter.home)
			_ring_left = SHOW_AFTER


## Starts choosing the spot of an ally with the mouse; NOBODY ends it.
func place(slot: int) -> void:
	if slot != NOBODY and (slot < 0 or slot >= allies.size() or allies[slot].lives <= 0):
		return
	if slot == placing:
		return
	placing = slot
	if slot == NOBODY:
		_hide_spot()
	EventBus.ally_placing_changed.emit(slot)


func _show_spot(at: Vector3, blocked := false) -> void:
	_ring.show_at(at, RULES.zone_radius, blocked)
	_foot.show_at(at, blocked)


func _hide_spot() -> void:
	_ring.hide_ring()
	_foot.hide()


## Has the camera follow an ally; NOBODY gives it back to the commander.
func watch(slot: int) -> void:
	if slot != NOBODY and (slot < 0 or slot >= allies.size() or allies[slot].is_dead):
		return
	if slot == watched:
		return
	watched = slot
	_by_key = false
	EventBus.ally_view_changed.emit(slot, allies[slot] if slot != NOBODY else null)


## Looks at the ally, or at the commander again. By key the view stays on the ally until the key is let go. The key had
## started choosing a spot, which ends here.
func _on_view_requested(slot: int, by_key: bool) -> void:
	if slot < 0 or slot >= allies.size() or allies[slot].is_dead:
		return
	place(NOBODY)
	watch(NOBODY if slot == watched and not by_key else slot)
	_by_key = by_key


## Something calls for the commander: the view goes back to it, unless a key holds it on an ally.
func _back_to_commander() -> void:
	if not _by_key:
		watch(NOBODY)


func _stand_down() -> void:
	place(NOBODY)
	watch(NOBODY)


## The mouse, or the middle of the screen in the third-person view, which has no cursor.
func _pointer() -> Vector2:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return get_viewport().get_visible_rect().get_center()
	return get_viewport().get_mouse_position()


## True once the player gives the commander something to do.
func _calls_commander() -> bool:
	var hero := _commander()
	if hero != null and hero.has_method(&"command_input") and hero.command_input() != null \
			and not hero.command_input().get_move_vector().is_zero_approx():
		return true
	if Input.is_action_just_pressed(&"attack") and get_viewport().gui_get_hovered_control() == null:
		return true
	return COMES_BACK.any(func(action: StringName) -> bool: return Input.is_action_just_pressed(action))


func _process(delta: float) -> void:
	if _by_key and not Input.is_action_pressed(PLACE_KEYS[watched]):
		watch(NOBODY)
	elif watched != NOBODY and not _by_key and _calls_commander():
		watch(NOBODY)
	if placing != NOBODY:
		_on_dragged(placing, _pointer())
	if _ring_left > 0.0:
		_ring_left -= delta
		if _ring_left <= 0.0:
			_hide_spot()


func _on_run_started() -> void:
	var run := get_tree().get_first_node_in_group(&"run_state") as RunState
	var none: Array[StringName] = []
	bring(run.get_allies() if run != null else none, run.run_seed if run != null else 0)


## Puts these allies on the field beside the commander, in place of any there. Each brings the lives of its card; one
## without any stays home.
func bring(ids: Array[StringName], run_seed: int = 0) -> void:
	_stand_down()
	for ally in allies:
		ally.queue_free()
	allies.clear()
	var hero := _commander()
	var from := hero.global_position if hero != null else global_position
	var meta := SaveManager.get_section(SaveManager.META)
	for id in ids.slice(0, RULES.max_per_run):
		var data := AllyRoster.find(id)
		if data == null:
			push_warning("AllySquad: no ally %s" % id)
			continue
		if not HeroCollection.is_owned(meta, id):
			continue
		var slot := allies.size()
		var ally := data.scene.instantiate() as AllyHero
		var beside := from + Vector3(0.0, 0.0, START_SIDE if slot % 2 == 0 else -START_SIDE)
		ally.setup(data, to_local(_on_mesh(beside)), hash([run_seed, id]))
		ally.lives = HeroCollection.lives(meta, id)
		allies.append(ally)
		add_child(ally)
		ally.fighter.set_home(ally.global_position)
		ally.fell.connect(_on_fell.bind(slot))
		ally.rest_changed.connect(func(on: bool) -> void: EventBus.ally_rest_changed.emit(slot, on))
		ally.returned.connect(_on_returned.bind(slot))
		ally.health.hp_changed.connect(func(hp: int, max_hp: int) -> void: EventBus.ally_hp_changed.emit(slot, hp, max_hp))
		EventBus.ally_joined.emit(slot, data)
		EventBus.ally_lives_changed.emit(slot, ally.lives)
		EventBus.ally_hp_changed.emit(slot, ally.health.hp, ally.health.max_hp)
		EventBus.ally_upgraded.emit(slot, ally.level, data.upgrade_cost(ally.level))


## Why the next level of an ally cannot be bought now, BLOCK_NONE when it can. The commander has to be inside the fortress
## quarter; the ally may be anywhere, also on its way back from a fall.
func block_reason(slot: int) -> StringName:
	var hero := _commander()
	var purse := _purse()
	if slot < 0 or slot >= allies.size() or purse == null or hero == null or not hero.has_method(&"is_in_town") \
			or not hero.call(&"is_in_town"):
		return BLOCK_UNAVAILABLE
	var ally := allies[slot]
	if ally.lives <= 0:
		return BLOCK_LOST
	var cost := ally.data.upgrade_cost(ally.level)
	if cost < 0:
		return BLOCK_MAX
	return BLOCK_NONE if purse.gold >= cost else BLOCK_NO_GOLD


## Buys the next level of an ally with the run's gold. False when block_reason has one.
func upgrade(slot: int) -> bool:
	if block_reason(slot) != BLOCK_NONE:
		return false
	var ally := allies[slot]
	if not _purse().try_spend(ally.data.upgrade_cost(ally.level)):
		return false
	ally.set_level(ally.level + 1)
	EventBus.ally_upgraded.emit(slot, ally.level, ally.data.upgrade_cost(ally.level))
	return true


## Sends an ally into the fortress quarter to rest, or calls it back out. Nothing happens on a map without a quarter.
func set_rest(slot: int, on: bool) -> void:
	if slot < 0 or slot >= allies.size() or allies[slot].wants_rest == on:
		return
	var area := TownArea.find(get_tree())
	if not on:
		allies[slot].end_rest()
	elif area == null or area.revive_point == null or allies[slot].is_dead:
		EventBus.ally_rest_changed.emit(slot, false)
	else:
		# The spot before the gate, or the nearest way in where the quarter is open all round.
		var door := area.outside_gate.global_position if area.outside_gate != null else area.clamp_point(allies[slot].global_position)
		var side := BED_SIDE if slot % 2 == 0 else -BED_SIDE
		allies[slot].go_to_rest(_on_mesh(door), area.revive_point.global_position + Vector3(0.0, 0.0, side))


## Lets an ally hunt all over the map, or keep to its zone again. Hunting ends its rest.
func set_auto(slot: int, on: bool) -> void:
	if slot < 0 or slot >= allies.size() or allies[slot].lives <= 0:
		return
	if on:
		allies[slot].end_rest()
	if allies[slot].fighter.is_hunting == on:
		return
	allies[slot].fighter.set_hunting(on)
	EventBus.ally_auto_changed.emit(slot, on)


## Sends an ally to a spot on the ground: its zone moves there, and an ally that hunts or rests stops to keep to it. False when
## nobody can stand there, or it is gone for good.
func send(slot: int, at: Vector3) -> bool:
	if slot < 0 or slot >= allies.size() or allies[slot].lives <= 0 or not can_stand(at):
		return false
	set_auto(slot, false)
	allies[slot].end_rest()
	allies[slot].fighter.set_home(_on_mesh(at))
	return true


func can_stand(at: Vector3) -> bool:
	if not at.is_finite():
		return false
	var spot := _on_mesh(at)
	if Vector2(spot.x - at.x, spot.z - at.z).length() > OFF_MESH:
		return false
	for zone: Area3D in get_tree().get_nodes_in_group(&"spawn_zone"):
		if not zone.get_meta(&"commander_may_enter", false) and WaveManager.is_in_zone(zone, spot):
			return false
	return true


## The life goes off the card at once and into the save, so closing the game does not bring it back. One the Healer lent was
## never on the card.
func _on_fell(slot: int) -> void:
	var ally := allies[slot]
	ally.lives -= 1
	if not ally.has_lent_life:
		HeroCollection.lose_life(SaveManager.get_section(SaveManager.META), ally.data.id)
		if SaveManager.can_write:
			SaveManager.save_now()
	if watched == slot:
		watch(NOBODY)
	if placing == slot and ally.lives <= 0:
		place(NOBODY)
	EventBus.ally_lives_changed.emit(slot, ally.lives)
	EventBus.ally_fell.emit(slot, ally.respawn_left if ally.lives > 0 else -1.0)


## Its lives first: the Healer may have given it one.
func _on_returned(slot: int) -> void:
	EventBus.ally_lives_changed.emit(slot, allies[slot].lives)
	EventBus.ally_returned.emit(slot)


func _on_dragged(slot: int, screen: Vector2) -> void:
	if slot < 0 or slot >= allies.size() or allies[slot].lives <= 0:
		return
	var at := _ground_under(slot, screen)
	_ring_left = 0.0
	if at.is_finite():
		var fine := can_stand(at)
		_show_spot(_on_mesh(at) if fine else at, not fine)
	else:
		_hide_spot()


func _on_move_requested(slot: int, screen: Vector2) -> void:
	if slot >= 0 and slot < allies.size() and send(slot, _ground_under(slot, screen)):
		_show_spot(allies[slot].fighter.home)
		_ring_left = SHOW_AFTER
	else:
		_hide_spot()


## The ground under a place on the screen, INF when there is none.
func _ground_under(slot: int, screen: Vector2) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return Vector3.INF
	var hit: Variant = Plane(Vector3.UP, allies[slot].fighter.home.y).intersects_ray(
			camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	return hit if hit != null else Vector3.INF


## The nearest place on the navigation mesh, the same one where a scene has none.
func _on_mesh(at: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0 or NavigationServer3D.map_get_regions(map).is_empty():
		return at
	return NavigationServer3D.map_get_closest_point(map, at)


func _purse() -> GoldManager:
	return get_tree().get_first_node_in_group(&"gold_manager") as GoldManager


func _commander() -> Node3D:
	return get_tree().get_first_node_in_group(&"commander") as Node3D
