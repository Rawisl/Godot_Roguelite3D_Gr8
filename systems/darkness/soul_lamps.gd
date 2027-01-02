class_name SoulLamps
extends Node3D
## The soul lamps of the dark point and what feeds them. The commander picks up the black spots of dead demons
## (DemonRules) by walking over them and gives them to a lamp by standing at it: the one across the lane gets the
## same fire for nothing more. A pair burns down only while a unit of its lane is on the map; what it holds and what the commander carries last from wave to wave. In WAVE ???,
## with the whole map lit, the lamps rest. The rubble of a fallen tower takes them the same way (TowerRevival) and keeps
## what it got until the tower stands again. The numbers are in DarknessData.
## In a co-op run the server has them, with a load for each player; a player's machine shows them and asks for a burst
## (CoopField).

const GROUP := &"soul_lamps"
## Game seconds between two looks at which lanes have units.
const LOOK_INTERVAL := 0.25
## Metres a co-op player may be farther from a lamp on the server than on their own machine.
const REACH_SLACK := 1.0
const CARRIED_FLAME := preload("res://systems/darkness/carried_flame.tscn")

@export var data: DarknessData

## Black spots the commander carries.
var carried := 0
var _lamps: Array[SoulLamp] = []
## Co-op server: what each player carries and the seconds until the next spot is given, by slot.
var _loads: Dictionary[int, int] = {}
var _waits: Dictionary[int, float] = {}
var _busy_lanes: Dictionary[StringName, bool] = {}
var _look_left := 0.0
var _feed_left := 0.0
var _flame: CarriedFlame
## Co-op client: the flames of the other players who carry spots, by slot.
var _ally_flames: Dictionary[int, CarriedFlame] = {}
## The fallen towers, by the id of their slot.
var _revivals: Dictionary[StringName, TowerRevival] = {}


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	for child in get_children():
		var lamp := child as SoulLamp
		if lamp != null:
			lamp.setup(data)
			for other in _lamps:
				if other.lane == lamp.lane:
					other.twin = lamp
					lamp.twin = other
			_lamps.append(lamp)
	_flame = CARRIED_FLAME.instantiate() as CarriedFlame
	add_child(_flame)
	EventBus.run_started.connect(_reset)
	EventBus.slot_state_changed.connect(_on_slot_state_changed)


static func find(tree: SceneTree) -> SoulLamps:
	return tree.get_first_node_in_group(GROUP) as SoulLamps if tree != null else null


func lamps() -> Array[SoulLamp]:
	return _lamps


func _process(delta: float) -> void:
	var rule := DarknessRule.find(get_tree())
	if rule == null or rule.is_lit():
		_put_all_out()
		for lamp in _lamps:
			lamp.resting = true
		for revival: TowerRevival in _revivals.values():
			revival.hide()
		_flame.trail(null, delta)
		for flame: CarriedFlame in _ally_flames.values():
			flame.trail(null, delta)
		return
	delta *= TimeManager.arena_scale_for(self)
	var hero := _find_commander()
	if CoopMode.is_on():
		if not CoopMode.is_client():
			_serve_players(delta)
	elif hero != null:
		_pick_up(hero.global_position)
		_feed(hero, delta)
	_flame.trail(hero, delta)
	for slot: int in _ally_flames:
		_ally_flames[slot].trail(_ally_of(slot), delta)
	for lamp in _lamps:
		lamp.resting = false
		lamp.hero_carries = hero != null and carried > 0
		lamp.hero_near = hero != null and _flat_gap(lamp.global_position, hero.global_position) <= data.feed_reach
	for revival: TowerRevival in _revivals.values():
		revival.hero_near = hero != null and _flat_gap(revival.global_position, hero.global_position) <= data.revive_reach
	if CoopMode.is_client():
		return
	_look_left -= delta
	if _look_left <= 0.0:
		_look_left = LOOK_INTERVAL
		_look_at_units()
		for lamp in _lamps:
			lamp.slow_lit(LOOK_INTERVAL * 2.0)
	for i in _lamps.size():
		var lamp := _lamps[i]
		# Once for each pair.
		if _busy_lanes.has(lamp.lane) and (lamp.twin == null or _lamps.find(lamp.twin) > i):
			lamp.take_fire(delta)


#region Co-op
## Server: each player in turn, with that player's own load.
func _serve_players(delta: float) -> void:
	for hero in Heroes.all(get_tree()):
		var player := hero as CoopHeroProxy
		if player == null or player.is_dead or player.is_away():
			continue
		carried = _loads.get(player.slot, 0)
		_feed_left = _waits.get(player.slot, 0.0)
		_pick_up(player.global_position)
		_feed(player, delta)
		_loads[player.slot] = carried
		_waits[player.slot] = _feed_left


## Server: a player bursts a lamp. Nothing when that player is not at it, or it cannot burst now.
func burst_for(hero: Node3D, number: int) -> void:
	if number < 0 or number >= _lamps.size():
		return
	var lamp := _lamps[number]
	var strength := lamp.fuel / data.lamp_most
	lamp.hero_near = _flat_gap(lamp.global_position, hero.global_position) <= data.feed_reach + REACH_SLACK
	for each in lamp.pair():
		each.burst_by = hero
	if lamp.burst():
		CoopMode.tell(["lamp", number, strength])


## Server: what every player has to know, for follow().
func pack() -> Dictionary:
	var rules := DemonRules.find(get_tree())
	var souls := {}
	for id: StringName in _revivals:
		souls[id] = _revivals[id].souls
	return {"fuel": _lamps.map(func(lamp: SoulLamp) -> float: return lamp.fuel), "loads": _loads.duplicate(), "souls": souls,
		"spots": rules.spot_places() if rules != null else PackedVector2Array()}


## Client: as the server has them.
func follow(state: Dictionary, seat: int) -> void:
	var fuel: Array = state["fuel"]
	for i in mini(fuel.size(), _lamps.size()):
		_lamps[i].follow(fuel[i])
	var load: int = state["loads"].get(seat, 0)
	if load != carried:
		_carry(load)
	_follow_loads(state["loads"], seat)
	for id: StringName in state["souls"]:
		if _revivals.has(id):
			_revivals[id].follow(state["souls"][id])
	var rules := DemonRules.find(get_tree())
	if rules != null:
		rules.follow_spots(state["spots"])


## Client: a lamp some player burst.
func show_burst(number: int, strength: float) -> void:
	if number < 0 or number >= _lamps.size():
		return
	for lamp in _lamps[number].pair():
		lamp.show_burst(strength)


## Client: a tower stands again.
func show_revival(slot: Slot) -> void:
	TowerRevival.blaze(self, slot.anchor.global_position, _fire_look())


func number_of(lamp: SoulLamp) -> int:
	return _lamps.find(lamp)


## Client: a flame behind each other player who carries spots.
func _follow_loads(loads: Dictionary, seat: int) -> void:
	for slot: int in loads:
		if slot == seat:
			continue
		var flame: CarriedFlame = _ally_flames.get(slot)
		if flame == null:
			if loads[slot] <= 0:
				continue
			flame = CARRIED_FLAME.instantiate() as CarriedFlame
			flame.visible = false
			add_child(flame)
			_ally_flames[slot] = flame
		flame.show_count(loads[slot], data.carry_most)


## Null while that player is down, away or gone: then there is nobody to float behind.
func _ally_of(slot: int) -> CoopAlly:
	for node in get_tree().get_nodes_in_group(SkillActor.SHOWN):
		var ally := node as CoopAlly
		if ally != null and ally.slot == slot and not ally.is_dead and not ally.is_queued_for_deletion():
			return ally
	return null
#endregion


## What a burst shows, for the shader warm-up: it is built in code when a lamp first bursts.
func get_warmup_nodes() -> Array[Node]:
	var look := _fire_look() if not _lamps.is_empty() else null
	if look == null:
		return []
	var shock := MeshInstance3D.new()
	shock.mesh = AbyssShapes.shock()
	shock.material_override = AbyssShock.SOFT
	var nodes: Array[Node] = [SoulBurn.sample(), AbyssFire.bed(1, AbyssFire.SOFT, true), shock]
	for kind: AbyssSparks.Kind in [AbyssSparks.Kind.EMBER, AbyssSparks.Kind.MOTE, AbyssSparks.Kind.SMOKE]:
		var sparks := AbyssSparks.new()
		sparks._dress(kind, 1, look)
		nodes.append(sparks)
	return nodes


func _find_commander() -> Node3D:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	var health := hero.get(&"health") as HealthComponent if hero != null else null
	return hero if health != null and health.is_alive() else null


func _pick_up(from: Vector3) -> void:
	var rules := DemonRules.find(get_tree())
	if rules == null:
		return
	while carried < data.carry_most:
		var spot := rules.nearest_spot(from, data.pick_reach)
		if spot == null or not rules.take_spot(spot):
			return
		_carry(carried + 1)


func _feed(hero: Node3D, delta: float) -> void:
	var from := hero.global_position
	_feed_left = maxf(_feed_left - delta, 0.0)
	if carried <= 0 or _feed_left > 0.0:
		return
	for lamp in _lamps:
		if _flat_gap(lamp.global_position, from) <= data.feed_reach and lamp.has_room():
			_feed_left = data.feed_interval
			_carry(carried - 1)
			lamp.add_fire(data.spot_burn)
			for each in lamp.pair():
				_send_soul(hero, each.bowl(), each.take_soul)
			return
	for revival: TowerRevival in _revivals.values():
		if _flat_gap(revival.global_position, from) <= data.revive_reach:
			_feed_left = data.feed_interval
			_carry(carried - 1)
			_send_soul(hero, revival.global_position + Vector3.UP * 0.6, revival.take_soul)
			if revival.add_soul() and revival.slot.revive():
				# On a server every player's machine blazes as its tower stands (show_revival).
				if not CoopMode.is_server():
					TowerRevival.blaze(self, revival.global_position, _fire_look())
				EventBus.sfx_requested.emit(&"fire_burst", revival.global_position, -1)
			return


## The picture of a soul that leaves the flame at the commander's shoulder. A server has no flame that trails each
## player: it takes the place one would float at.
func _send_soul(hero: Node3D, to: Vector3, landed: Callable) -> void:
	var from := _flame.place_by(hero) if CoopMode.is_server() else _flame.global_position
	SoulWisp.fly(self, from + Vector3.UP * 0.3, to, _fire_look(), landed)


func _fire_look() -> DemonFxLook:
	return _lamps[0].fire_look


func _on_slot_state_changed(slot_id: StringName, state: StringName) -> void:
	var old: TowerRevival = _revivals.get(slot_id)
	if old != null:
		_revivals.erase(slot_id)
		old.queue_free()
	if state != &"RUINED":
		return
	for node in get_tree().get_nodes_in_group(&"slot"):
		var slot := node as Slot
		if slot != null and slot.slot_id == slot_id:
			var revival := TowerRevival.on(slot, data.revive_souls)
			_revivals[slot_id] = revival
			add_child(revival)
			revival.global_position = slot.anchor.global_position
			return


## Which lanes have a unit of theirs on the map, and the leeches that have come up to a lamp.
func _look_at_units() -> void:
	_busy_lanes.clear()
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var unit := node as Enemy
		if unit == null or unit.is_dead:
			continue
		if is_instance_valid(unit.lane_path):
			_busy_lanes[unit.lane_path.name] = true
		var leech := unit as ManaLeech
		if leech != null and not leech.has_drunk:
			_let_drink(leech)


func _let_drink(leech: ManaLeech) -> void:
	for lamp in _lamps:
		if lamp.is_burning() and _flat_gap(lamp.global_position, leech.global_position) <= data.leech_reach:
			lamp.take_fire(data.leech_drink)
			leech.drink_from(lamp)
			return


func _flat_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _carry(count: int) -> void:
	carried = count
	_flame.show_count(carried, data.carry_most)
	EventBus.soul_sparks_changed.emit(carried, data.carry_most)


func _put_all_out() -> void:
	for lamp in _lamps:
		lamp.hero_near = false
		lamp.take_fire(lamp.fuel)


func _reset() -> void:
	_put_all_out()
	_loads.clear()
	_waits.clear()
	_carry(0)
	for flame: CarriedFlame in _ally_flames.values():
		flame.queue_free()
	_ally_flames.clear()
	for revival: TowerRevival in _revivals.values():
		revival.queue_free()
	_revivals.clear()
