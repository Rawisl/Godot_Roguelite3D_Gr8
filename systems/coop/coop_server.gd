class_name CoopServer
extends Node3D
## The co-op prototype's room: runs headless on a machine of the team, never on a player's. It owns the
## units of one fight on a piece of the first map; each client owns its commander. See systems/coop/README.md.
##
## Arguments after "--":
##   --port=N          port to listen on (default 8770)
##   --units=N         units kept alive (default 8)
##   --seconds=N       stop the fight after N seconds from the moment both players are in, then quit
##   --players=N       players to wait for before the fight starts (default 1)
##   --unit-hp=X       factor on the HP of units (default 1)
##   --out=PATH        write what was measured there as JSON when it ends

const TICK_RATE := 60.0
const SNAPSHOT_EVERY := 4
const PLAYERS_MAX := 2
const NO_TARGET := 255
## A client that has not said hello, or whose commander has not reported, by then is dropped or stands down.
const HELLO_WITHIN := 5.0
const SILENT_AFTER := 1.0
## A player whose line died keeps the place this long; a newcomer may take it sooner.
const GIVE_UP_AFTER := 45.0
const TAKE_OVER_AFTER := 5.0
## Packets beyond this in one second are thrown away. A line that was stuck delivers seconds at once,
## so only a client that keeps it up is dropped.
const PACKETS_PER_SECOND := 300
const FLOOD_SECONDS := 5
const FULL_EVERY := 1.0
## Snapshots a client may be behind on top of what its trip explains, and the queue that ends it.
const UNACKED_MAX := 4
const BACKLOG_MAX := 200000
## How far back a hit may be judged, and the slack on its reach.
const REWIND_MAX := 0.4
const REACH_SLACK := 0.5
## Fastest two hits of one player on one unit.
const HIT_GAP := 0.1
const HITS_PER_SECOND := 40
const RETARGET_EVERY := 0.5
const TAUNT_TIME := 3.0
## The other player has to be this much nearer before a unit turns to them.
const SWITCH_GAIN := 1.3
const SPAWN_RADIUS := 12.0
const SPAWN_EVERY := 0.25
const STATS: CharacterStats = preload("res://data/config/commander_stats.tres")
## Drawing and sound managers of the level that a server has no use for. HitReactionManager also holds
## the clip of a unit that was hit, which only a client shows.
const LEVEL_EXTRAS: Array[NodePath] = [^"OcclusionManager", ^"BuildFxManager", ^"HitFxManager", ^"AuraFxManager",
	^"TowerBuffFxManager", ^"DestroyFxManager", ^"HitReactionManager", ^"SupplyFxManager", ^"TelegraphFxManager",
	^"SkillFxManager", ^"EnemyExplosionFxManager", ^"BossSlamFxManager", ^"NecromancerSfx", ^"BossFxManager",
	^"ImmuneFxManager", ^"Weather", ^"SummonFxManager", ^"WeaponFxManager", ^"LaneWarning"]

@export var port := 8770
@export var units_wanted := 8
@export var level_path: NodePath = ^"Level"

var transport := CoopTransport.new()
var seconds_max := 0.0
var players_wanted := 1
var unit_hp := 1.0
var out_path := ""
## Game seconds since the server started, the clock of every packet.
var now := 0.0

## peer -> {slot, proxy, sent_at (times of unacknowledged snapshots), packets, second, joined}
var _peers: Dictionary = {}
var _seq: Dictionary = {}
var _units: Dictionary[int, Enemy] = {}
var _types: Dictionary[int, int] = {}
var _clip_ids: Dictionary = {}
## id -> last positions, oldest first: [time, position]
var _trail: Dictionary = {}
var _forced: Dictionary = {}
var _last_hit: Dictionary = {}
var _next_id := 1
var _spawn_left := 0.0
var _retarget_left := 0.0
var _started_at := -1.0
var _ended := false
var _rng := RandomNumberGenerator.new()
var _middle := Vector3.ZERO
var _nav_map := RID()
var _tick_ms: Array[float] = []
var stats := {"hits": 0, "refused": 0, "refused_why": {}, "kills": [0, 0], "swings": 0, "swing_hits": 0,
	"snapshots": 0, "skipped": 0, "aimed": 0, "aimless": 0, "switches": 0, "bad_packets": 0, "kicked": 0}


func _ready() -> void:
	_read_args()
	Engine.max_fps = int(TICK_RATE)
	_rng.seed = 1
	add_child(transport)
	transport.peer_joined.connect(_on_peer_joined)
	transport.peer_left.connect(_on_peer_left)
	transport.packet_received.connect(_on_packet)
	var level := get_node(level_path)
	for path in LEVEL_EXTRAS:
		var extra := level.get_node_or_null(path)
		if extra != null:
			extra.queue_free()
	_nav_map = get_world_3d().navigation_map
	_middle = fight_middle(level)
	get_tree().node_added.connect(_on_node_added)
	var error := transport.host(port)
	if error != OK:
		printerr("[coop server] cannot listen on port %d: %s" % [port, error_string(error)])
		get_tree().quit(1)
		return
	print("[coop server] listening on port %d, %d units, version %d" % [port, units_wanted, CoopProtocol.VERSION])


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		var value := parts[1] if parts.size() > 1 else ""
		match parts[0]:
			"port": port = clampi(int(value), 1, 65535)
			"units": units_wanted = clampi(int(value), 0, CoopProtocol.MAX_ENEMIES)
			"seconds": seconds_max = maxf(0.0, float(value))
			"players": players_wanted = clampi(int(value), 1, PLAYERS_MAX)
			"unit-hp": unit_hp = maxf(0.01, float(value))
			"out": out_path = value


## Halfway down the main lane, on open ground.
static func fight_middle(level: Node) -> Vector3:
	var lane := level.get_node_or_null(^"LaneCurve") as Path3D
	if lane == null or lane.curve == null:
		return Vector3.ZERO
	return lane.to_global(lane.curve.sample_baked(lane.curve.get_baked_length() * 0.5))


func _physics_process(delta: float) -> void:
	now += delta
	if _ended:
		if Engine.get_physics_frames() % SNAPSHOT_EVERY == 0:
			_send_snapshots()
		return
	for peer: int in _peers.keys():
		_watch_peer(peer, delta)
	if _heroes().is_empty():
		_clear_units()
	if _started_at < 0.0:
		if _heroes().size() < players_wanted:
			return
		_started_at = now
		_tick_ms.clear()
		print("[coop server] the fight starts")
	_retarget_left -= delta
	if _retarget_left <= 0.0:
		_retarget_left = RETARGET_EVERY
		_send_units_at_heroes()
	if not _heroes().is_empty():
		_spawn_missing(delta)
	_remember_places()
	if Engine.get_physics_frames() % SNAPSHOT_EVERY == 0:
		_send_snapshots()
	if seconds_max > 0.0:
		_tick_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	if seconds_max > 0.0 and now - _started_at >= seconds_max:
		_end()


#region Players
func _on_peer_joined(peer: int) -> void:
	_peers[peer] = {"slot": -1, "proxy": null, "sent_at": [], "packets": 0, "second": 0.0, "joined": now, "rtt": 0.0,
		"floods": 0, "hits": 0, "full_at": -INF, "wants_full": false}
	_seq[peer] = 0


func _on_peer_left(peer: int) -> void:
	if not _peers.has(peer):
		return
	var proxy := _peers[peer]["proxy"] as CoopHeroProxy
	if proxy != null:
		print("[coop server] %s left" % proxy.player_name)
		proxy.remove_from_group(&"commander")
		proxy.queue_free()
	_peers.erase(peer)
	_seq.erase(peer)
	_send_full_to_all()


func _watch_peer(peer: int, delta: float) -> void:
	var client: Dictionary = _peers[peer]
	client["second"] += delta
	if client["second"] >= 1.0:
		client["second"] = 0.0
		client["floods"] = client["floods"] + 1 if client["packets"] > PACKETS_PER_SECOND else 0
		client["packets"] = 0
		client["hits"] = 0
		if client["floods"] >= FLOOD_SECONDS:
			_drop(peer, "too many packets")
			return
	if client["wants_full"] and now - float(client["full_at"]) >= FULL_EVERY:
		_send_full(peer)
	var proxy := client["proxy"] as CoopHeroProxy
	if proxy != null:
		proxy.silent += delta
		if proxy.silent > GIVE_UP_AFTER:
			_drop(peer, "fell silent")
			return
	elif now - float(client["joined"]) > HELLO_WITHIN:
		_drop(peer, "said no hello")
		return
	if transport.backlog(peer) > BACKLOG_MAX:
		_drop(peer, "its line is blocked")


func _drop(peer: int, why: String) -> void:
	stats["kicked"] += 1
	print("[coop server] dropped player connection %d: %s" % [peer, why])
	transport.kick(peer)
	_on_peer_left(peer)


func _heroes() -> Array[CoopHeroProxy]:
	var heroes: Array[CoopHeroProxy] = []
	for client: Dictionary in _peers.values():
		if client["proxy"] != null:
			heroes.append(client["proxy"])
	return heroes


## A player who lost the line and comes back finds the old connection still in the place.
func _free_silent_place() -> void:
	for peer: int in _peers.keys():
		var hero := _peers[peer]["proxy"] as CoopHeroProxy
		if hero != null and hero.silent > TAKE_OVER_AFTER:
			_drop(peer, "fell silent, and another player came")
			return


func _welcome(peer: int, packet: Dictionary) -> void:
	if packet["version"] != CoopProtocol.VERSION:
		transport.send(peer, CoopProtocol.reject(CoopProtocol.Reject.VERSION))
		return
	if _heroes().size() >= PLAYERS_MAX:
		_free_silent_place()
	var taken := _heroes().map(func(hero: CoopHeroProxy) -> int: return hero.slot)
	var slot := range(PLAYERS_MAX).filter(func(i: int) -> bool: return not taken.has(i))
	if slot.is_empty():
		transport.send(peer, CoopProtocol.reject(CoopProtocol.Reject.FULL))
		return
	var proxy := CoopHeroProxy.new()
	proxy.slot = slot[0]
	proxy.player_name = packet["name"]
	proxy.name = "Hero%d" % proxy.slot
	proxy.position = _middle
	proxy.swing_landed.connect(_on_swing_landed.bind(proxy))
	add_child(proxy)
	_peers[peer]["slot"] = proxy.slot
	_peers[peer]["proxy"] = proxy
	print("[coop server] player %d joined" % (proxy.slot + 1))
	transport.send(peer, CoopProtocol.welcome(proxy.slot, now, Time.get_unix_time_from_system() - now))
	_send_full_to_all()
#endregion


#region Packets in
func _on_packet(peer: int, bytes: PackedByteArray) -> void:
	if not _peers.has(peer):
		return
	var client: Dictionary = _peers[peer]
	client["packets"] += 1
	if client["packets"] > PACKETS_PER_SECOND:
		return
	var packet := CoopProtocol.decode(bytes) if bytes.size() <= CoopProtocol.MAX_CLIENT_PACKET else {}
	if packet.is_empty() or (packet["kind"] != CoopProtocol.Kind.HELLO and client["proxy"] == null):
		stats["bad_packets"] += 1
		_drop(peer, "sent a bad packet")
		return
	match packet["kind"]:
		CoopProtocol.Kind.HELLO:
			if client["proxy"] == null:
				_welcome(peer, packet)
		CoopProtocol.Kind.HERO:
			(client["proxy"] as CoopHeroProxy).report(packet["pose"])
			_take_ack(client, packet["ack"])
		CoopProtocol.Kind.PING:
			transport.send(peer, CoopProtocol.pong(packet["sent"], now))
		CoopProtocol.Kind.HIT:
			client["hits"] += 1
			if client["hits"] <= HITS_PER_SECOND:
				_take_hit(client["proxy"], packet)
			else:
				_refuse(&"too_many")
		CoopProtocol.Kind.TAUNT:
			_take_taunt(client["proxy"], packet)
		CoopProtocol.Kind.SWING_RESULT:
			stats["swing_hits"] += int(packet["hit"])
		CoopProtocol.Kind.RESYNC:
			client["wants_full"] = true
		_:
			stats["bad_packets"] += 1
			_drop(peer, "sent a packet only a server sends")


func _take_ack(client: Dictionary, ack: float) -> void:
	var sent: Array = client["sent_at"]
	while not sent.is_empty() and sent[0] <= ack + 0.001:
		client["rtt"] = lerpf(client["rtt"], now - sent[0], 0.2)
		sent.pop_front()


func _refuse(why: StringName) -> void:
	stats["refused"] += 1
	stats["refused_why"][why] = int(stats["refused_why"].get(why, 0)) + 1


## A sword hit a client reports: checked against where the unit was at the moment that player saw.
func _take_hit(hero: CoopHeroProxy, packet: Dictionary) -> void:
	var id: int = packet["id"]
	var unit: Enemy = _units.get(id)
	if _ended or unit == null or unit.is_dead:
		# The other player was first: no fault of this one.
		return
	stats["hits"] += 1
	if hero.is_dead or hero.is_away():
		_refuse(&"not_fighting")
		return
	var key := Vector2i(hero.slot, id)
	# By the time it was struck, not the time of arrival: a stuck line delivers two swings at once.
	# Each has to be later than the last and none lies ahead, so nobody gains swings by lying about it.
	var struck_at := minf(packet["struck_at"], now + HIT_GAP)
	if struck_at - float(_last_hit.get(key, -INF)) < HIT_GAP:
		_refuse(&"too_fast")
		return
	var from: Vector3 = packet["from"]
	var strayed := from - hero.global_position
	strayed.y = 0.0
	# Its reports are up to a trip old, and a swing steps forward.
	if strayed.length() > 3.0:
		_refuse(&"not_there")
		return
	var place := _place_at(id, packet["shown_at"])
	var gap := place - from
	gap.y = 0.0
	if gap.length() > reach_max() + REACH_SLACK:
		_refuse(&"out_of_reach")
		return
	var most := STATS.sword_damage * STATS.combo_hit3_mult * 1.05
	if packet["raw"] <= 0.0 or packet["raw"] * packet["dealt_mult"] > most or packet["dealt_mult"] <= 0.0 \
			or packet["push"] < 0.0 or packet["push"] > STATS.sword_knockback_hit3 + 0.01 or packet["poise"] > STATS.poise_hit3 \
			or not packet["damage_type"] in Enums.DamageType.values():
		_refuse(&"too_strong")
		return
	_last_hit[key] = struck_at
	var way := Vector3(sin(packet["yaw"]), 0.0, cos(packet["yaw"]))
	var info := DamageInfo.outgoing(packet["raw"], packet["dealt_mult"], packet["damage_type"], hero, 0.0, way)
	info.poise_damage = packet["poise"]
	info.sword_knockback = packet["push"]
	unit.set_meta(&"coop_hitter", hero.slot)
	unit.take_damage(info)


## Longest a sword reaches: the finisher, to the far side of a unit's body.
static func reach_max() -> float:
	return STATS.sword_range * STATS.combo_hit3_range_mult + 0.4


func _place_at(id: int, time: float) -> Vector3:
	var trail: Array = _trail.get(id, [])
	if trail.is_empty():
		return _units[id].global_position
	var wanted := clampf(time, now - REWIND_MAX, now)
	for i in range(trail.size() - 1, 0, -1):
		if trail[i - 1][0] <= wanted:
			var share := inverse_lerp(trail[i - 1][0], trail[i][0], minf(wanted, trail[i][0]))
			return (trail[i - 1][1] as Vector3).lerp(trail[i][1], share)
	return trail[0][1]


func _take_taunt(hero: CoopHeroProxy, packet: Dictionary) -> void:
	var unit: Enemy = _units.get(packet["id"])
	if unit == null or unit.is_dead or hero.is_dead or hero.is_away():
		return
	if unit.global_position.distance_to(hero.global_position) > STATS.battle_cry_radius + 2.0:
		return
	_forced[packet["id"]] = {"slot": hero.slot, "until": now + clampf(packet["seconds"], 0.0, 10.0)}
	_retarget_left = 0.0
#endregion


#region Units
func _spawn_missing(delta: float) -> void:
	_spawn_left -= delta
	if _spawn_left > 0.0 or _units.size() >= units_wanted:
		return
	_spawn_left = SPAWN_EVERY if units_wanted <= 20 else 0.0
	var type := 1 if _next_id % 3 == 0 else 0
	var unit := (load(CoopProtocol.UNIT_SCENES[type]) as PackedScene).instantiate() as Enemy
	var angle := _rng.randf() * TAU
	unit.position = _on_nav(_middle + Vector3(cos(angle), 0.0, sin(angle)) * SPAWN_RADIUS * _rng.randf_range(0.8, 1.2))
	unit.spawn_grace = false
	unit.is_in_spawn_zone = false
	unit.wave_hp_mult = unit_hp
	while _units.has(_next_id):
		_next_id = _next_id % 60000 + 1
	var id := _next_id
	_next_id = _next_id % 60000 + 1
	_units[id] = unit
	_types[id] = type
	add_child(unit)
	unit.change_state(Enums.EnemyState.ADVANCE)
	unit.swing_started.connect(_on_swing_started.bind(id, unit))
	unit.swing_cut.connect(func() -> void: _send_event(CoopProtocol.swing_cut.bind(id)))
	unit.health.died.connect(_on_unit_died.bind(id, unit))
	_send_event(CoopProtocol.spawn.bind(_unit_row(id)))
	_aim(id, unit, _heroes_on_field())


func _on_nav(point: Vector3) -> Vector3:
	var closest := NavigationServer3D.map_get_closest_point(_nav_map, point)
	return point if closest == Vector3.ZERO else closest


func _unit_row(id: int) -> Dictionary:
	var unit := _units[id]
	return {"id": id, "type": _types[id], "pos": unit.position, "yaw": unit.rotation.y,
		"hp": unit.health.get_health_ratio() if unit.is_node_ready() else 1.0}


func _on_unit_died(id: int, unit: Enemy) -> void:
	if not _units.has(id):
		return
	var killer: int = unit.get_meta(&"coop_hitter", NO_TARGET)
	if killer < PLAYERS_MAX:
		stats["kills"][killer] += 1
	_forget(id)
	_send_event(CoopProtocol.death.bind(id, killer))


func _forget(id: int) -> void:
	_units.erase(id)
	_types.erase(id)
	_trail.erase(id)
	_forced.erase(id)
	for slot in PLAYERS_MAX:
		_last_hit.erase(Vector2i(slot, id))


## Nobody is connected: the next players start with fresh units, not with ones that wandered off.
func _clear_units() -> void:
	for id: int in _units.keys():
		var unit := _units[id]
		_forget(id)
		unit.queue_free()


func _remember_places() -> void:
	for id: int in _units:
		var trail: Array = _trail.get_or_add(id, [])
		trail.append([now, _units[id].global_position])
		if trail.size() > int((REWIND_MAX + 0.1) * TICK_RATE):
			trail.pop_front()


func _heroes_on_field() -> Array:
	return _heroes().filter(func(hero: CoopHeroProxy) -> bool: return not hero.is_dead and not hero.is_away())


## Every unit goes for a player: the one who cried at it, else the nearer one.
func _send_units_at_heroes() -> void:
	var heroes := _heroes_on_field()
	for id: int in _units:
		_aim(id, _units[id], heroes)
		if not heroes.is_empty() and not _units[id].is_dead:
			stats["aimed" if _units[id].current_target is CoopHeroProxy else "aimless"] += 1


func _aim(id: int, unit: Enemy, heroes: Array) -> void:
	if unit.is_dead or heroes.is_empty():
		return
	var at_hero := unit.current_target is CoopHeroProxy
	# The hold of the taunt never runs out while a player stands there, or the unit would leave for the Fortress.
	if at_hero:
		unit.taunt_timer = maxf(unit.taunt_timer, TAUNT_TIME)
	if unit.current_state == Enums.EnemyState.STAGGER:
		return
	# A swing or shot at a player being wound up is finished first.
	if unit.current_state == Enums.EnemyState.ATTACK and at_hero and not unit.is_attacking_active:
		return
	var wanted := pick_hero(unit, heroes, _forced_hero(id, heroes))
	if unit.current_target != wanted or not unit.taunted_by_player:
		stats["switches"] += int(at_hero and unit.current_target != wanted)
		unit.apply_commander_taunt(wanted, TAUNT_TIME)


func _forced_hero(id: int, heroes: Array) -> CoopHeroProxy:
	var order: Dictionary = _forced.get(id, {})
	if order.is_empty() or order["until"] < now:
		return null
	for hero: CoopHeroProxy in heroes:
		if hero.slot == order["slot"]:
			return hero
	return null


static func pick_hero(unit: Node3D, heroes: Array, forced: Node3D = null) -> Node3D:
	if forced != null:
		return forced
	var best: Node3D = null
	var best_gap := INF
	for hero: Node3D in heroes:
		var gap := unit.global_position.distance_to(hero.global_position)
		# The one it already goes for counts as nearer than it is, so it does not turn to and fro.
		if hero == unit.get(&"current_target"):
			gap /= SWITCH_GAIN
		if gap < best_gap:
			best = hero
			best_gap = gap
	return best


func _on_swing_started(windup: float, id: int, unit: Enemy) -> void:
	var hero := unit.current_target as CoopHeroProxy
	if hero == null:
		return
	stats["swings"] += 1
	_send_event(CoopProtocol.swing.bind(id, hero.slot, unit._melee_reach(), unit.data.attack_arc_deg, windup))


func _on_swing_landed(unit: Enemy, reach: float, arc_deg: float, hero: CoopHeroProxy) -> void:
	var id: Variant = _units.find_key(unit)
	if id == null:
		return
	_send_event(CoopProtocol.swing_land.bind(id, hero.slot, reach, arc_deg, unit.scaled_damage, unit.data.damage_type,
			unit.data.knockback_force))


## A shot leaves: Archer adds it to the tree and launches it in the same call, so it is read just after.
func _on_node_added(node: Node) -> void:
	if node is Projectile:
		_send_shot.call_deferred(node)


func _send_shot(shot: Projectile) -> void:
	if not is_instance_valid(shot) or not shot.has_launched:
		return
	var id: Variant = _units.find_key(shot.source)
	if id == null:
		return
	var hero := shot.intended_target as CoopHeroProxy
	# The clients fly it again and judge it against themselves; here it may still hit a wall.
	shot.collision_mask &= ~CoopHeroProxy.HURT_LAYER
	if hero != null:
		shot.intended_target = null
	_send_event(CoopProtocol.shot.bind(id, hero.slot if hero != null else NO_TARGET, shot.start_pos, shot.target_pos,
			shot.speed, shot.damage, shot.damage_type))
#endregion


#region Packets out
## make packs the event for one client, given its next sequence number and the time.
func _send_event(make: Callable) -> void:
	for peer: int in _peers:
		if _peers[peer]["proxy"] == null:
			continue
		_seq[peer] = (_seq[peer] + 1) & 0xFFFF
		var bytes: PackedByteArray = _call_with(make, _seq[peer])
		transport.send(peer, bytes)


## bind() puts its arguments last, after seq and now.
func _call_with(make: Callable, seq: int) -> PackedByteArray:
	return make.call(seq, now)


func _send_full_to_all() -> void:
	for peer: int in _peers:
		if _peers[peer]["proxy"] != null:
			_send_full(peer)


func _send_full(peer: int) -> void:
	_peers[peer]["full_at"] = now
	_peers[peer]["wants_full"] = false
	var names := {}
	for hero in _heroes():
		names[hero.slot] = hero.player_name
	var rows: Array[Dictionary] = []
	for id: int in _units:
		rows.append(_unit_row(id))
	transport.send(peer, CoopProtocol.full(_seq[peer], now, names, rows))


func _send_snapshots() -> void:
	var heroes: Array[Dictionary] = []
	for hero in _heroes():
		heroes.append(hero.pose())
	var rows: Array[Dictionary] = []
	for id: int in _units:
		rows.append(_pose_row(id))
	var bytes := CoopProtocol.snapshot(now, heroes, rows)
	for peer: int in _peers:
		var client: Dictionary = _peers[peer]
		if client["proxy"] == null:
			continue
		var sent: Array = client["sent_at"]
		# A line that no longer answers gets no more: what waits in it would only arrive old.
		if sent.size() > UNACKED_MAX + ceili(float(client["rtt"]) * TICK_RATE / SNAPSHOT_EVERY):
			stats["skipped"] += 1
			# One now and then, so an answer that was lost does not stop it for good.
			if now - float(sent[-1]) < 1.0:
				continue
			sent.clear()
		sent.append(now)
		stats["snapshots"] += 1
		transport.send(peer, bytes)


func _pose_row(id: int) -> Dictionary:
	var unit := _units[id]
	var row := {"id": id, "pos": unit.global_position, "yaw": unit.rotation.y, "clip": 255, "phase": 1.0, "speed": 1.0,
		"hp": unit.health.get_health_ratio()}
	row.merge(clip_state(unit.anim_player, _clip_ids.get_or_add(_types[id], _index_clips(unit.anim_player))), true)
	return row


static func _index_clips(player: AnimationPlayer) -> Dictionary:
	var ids := {}
	var names := CoopPuppet.clip_names(player)
	for i in names.size():
		ids[names[i]] = i
	return ids


static func clip_state(player: AnimationPlayer, ids: Dictionary) -> Dictionary:
	if player == null:
		return {}
	var clip := String(player.assigned_animation)
	if not ids.has(clip):
		return {}
	var phase := 1.0
	if player.is_playing():
		phase = player.current_animation_position / maxf(player.current_animation_length, 0.001)
	return {"clip": ids[clip], "phase": phase, "speed": player.speed_scale}
#endregion


func _end() -> void:
	_ended = true
	var hp := {}
	for id: int in _units:
		hp[id] = _units[id].health.get_health_ratio()
		_units[id].set_physics_process(false)
	_send_event(CoopProtocol.end.bind(hp))
	_write_report()
	# The clients compare against the last snapshots, a moment after the end reached them.
	await get_tree().create_timer(4.0).timeout
	get_tree().quit()


func _write_report() -> void:
	_tick_ms.sort()
	var count := _tick_ms.size()
	var report := stats.duplicate()
	report["seconds"] = now - _started_at
	report["units"] = _units.size()
	report["tick_ms_p50"] = _tick_ms[count / 2] if count > 0 else 0.0
	report["tick_ms_p99"] = _tick_ms[int(count * 0.99)] if count > 0 else 0.0
	report["memory_mb"] = OS.get_static_memory_usage() / 1048576.0
	print("[coop server] RESULT ", JSON.stringify(report))
	if out_path != "":
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report))
