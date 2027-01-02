class_name CoopServer
extends Node3D
## A co-op room: runs headless on a machine of the team, never on a player's. It owns the units, the waves,
## the towers and the Fortress of one run (CoopHostRun); each client owns its commander. With --units it runs
## a practice fight instead: so many units on a piece of the first map, for as long as anybody plays.
## See systems/coop/README.md.
##
## Arguments after "--":
##   --port=N          port to listen on (default 8770)
##   --units=N         practice fight with N units kept alive, instead of a run
##   --seed=N          seed of the run (default: a new one)
##   --map=ID          map of the run, one of CoopMaps.ALL (default: the first)
##   --wave=N          wave the run starts at, for tests (default 1)
##   --seconds=N       stop the fight after N seconds from the moment both players are in, then quit
##   --players=N       practice fight: players to wait for before it starts (default 1)
##   --code=TEXT       code a player has to give to get in (default: none)
##   --room            one room of the room service (tools/coop_rooms): it says who a player is and whether they
##                     may come in, hears how the room stands on lines that begin with "@room", and the process
##                     ends when the room closes
##   --bind=ADDRESS    address to listen on (default: all)
##   --unit-hp=X       factor on the HP of units, for tests (default 1)
##   --out=PATH        write what was measured there as JSON when it ends

const TICK_RATE := 60.0
## Seconds the end of a run may stay on the players' screens, and a new room waits for its first player.
const RESULT_TIME := 300.0
const FIRST_WITHIN := 90.0
const SNAPSHOT_EVERY := 4
const PLAYERS_MAX := 5
const NO_TARGET := 255
## Seconds the stand-in of a player who has gone stays.
const GONE_AFTER := 12.0
## Seconds a run keeps the place of a player whose line broke.
const KEEP_PLACE := 60.0
## Seconds between two reports of how far everybody has loaded.
const LOADS_EVERY := 0.2
## The same where only the pings have changed.
const PINGS_EVERY := 1.0
## A client that has not said hello, or whose commander has not reported, by then is dropped or stands down.
const HELLO_WITHIN := 5.0
const SILENT_AFTER := 1.0
## A player whose line died keeps the place this long; a newcomer may take it sooner.
const GIVE_UP_AFTER := 45.0
## The same for one who came into a run that goes on and is still loading it.
const LOAD_WITHIN := 180.0
const TAKE_OVER_AFTER := 5.0
## Packets beyond this in one second are thrown away. A line that was stuck delivers seconds at once,
## so only a client that keeps it up is dropped.
const PACKETS_PER_SECOND := 1200
const ASKS_PER_SECOND := 30
## The looks of the passive cards have their own measure: past it a look is lost, never a thing paid for.
const CARD_LISTS_PER_SECOND := 30
const CARD_MOVES_PER_SECOND := 60
## A sword leaves things where its blow lands: farther from its player than this is no blow of theirs. Each player keeps
## this many on the field at most, and the pace told of one stays within these.
const LAID_REACH := 6.0
const LAID_MOST := 4
const LAID_RATE := Vector2(0.5, 2.5)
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
## Hits and effects of one player in one second: a skill over a whole crowd, several times a second.
const HITS_PER_SECOND := 700
## Farthest from the player a skill reaches, and the most one hit of it does, in swings of the bare sword.
const SKILL_REACH := 40.0
const HOSTS_PER_SECOND := 15
## The sizes a unit called up can really be.
const UNIT_SIZE := Vector2(0.5, 3.0)
## Seconds after the demon sword left a player's hand that units of its last call are still taken: they come up one
## after another, and the blow that calls them may wear the sword out.
const SWORD_GRACE := 1.0
const SKILL_SWINGS_MAX := 240.0
const EFFECT_TIME_MAX := 12.0
## Seconds a unit in a whirlwind hangs on after the last word of it: a little more than between two of them.
const HELD_ALOFT := 0.3
const RUN_REACH_MAX := 2.0
const RUN_PUSH_MAX := 2.0
const RUN_DAMAGE_MAX := 30.0
## Damage of one player to one unit in a second, in swings of a plain sword: more than one full skill hit.
const UNIT_SWINGS_PER_SECOND := 360.0
const PUSH_MAX := 12.0
## Most a hit keeps a unit from being warded again, and highest a player throws one up.
const GUARD_BREAK_MAX := 10.0
const LAUNCH_MAX := 6.0
const RETARGET_EVERY := 0.5
const TAUNT_TIME := 3.0
## Metres round a decoy it calls units from: as MirrorFoxSkill, with room for a longer card.
const LURE_RADIUS := 10.0
## A model that stands as its scene has it: turn, place, whether it is seen.
const REST := [Vector3.ZERO, Vector3.ZERO, true]
const SPAWN_RADIUS := 12.0
const SPAWN_EVERY := 0.25
const STATS: CharacterStats = preload("res://data/config/commander_stats.tres")
## Drawing and sound managers of the level that a server has no use for. HitReactionManager also holds
## the clip of a unit that was hit, which only a client shows.
const LEVEL_EXTRAS: Array[NodePath] = [^"OcclusionManager", ^"BuildFxManager", ^"HitFxManager", ^"AuraFxManager",
	^"TowerBuffFxManager", ^"DestroyFxManager", ^"HitReactionManager", ^"SupplyFxManager", ^"TelegraphFxManager",
	^"SkillFxManager", ^"EnemyExplosionFxManager", ^"BossSlamFxManager", ^"NecromancerSfx", ^"BossFxManager",
	^"ImmuneFxManager", ^"SummonFxManager", ^"WeaponFxManager", ^"LaneWarning"]

@export var port := 8770
## Below 0 for a real run.
@export var units_wanted := -1

const PRACTICE_LEVEL := "res://levels/arena/arena_level.tscn"

var transport := CoopTransport.new()
## The run being played; null in a practice fight.
var run: CoopHostRun = null
var run_seed := 0
var map: StringName = CoopMaps.ALL[0]
var first_wave := 1
var room_code := ""
## Behind the room service (--room).
var serves_room := false
var bind_address := "*"
## Players whose line broke in a run, by ticket: {slot, ready, order, until}. The place is kept for them.
var _absent: Dictionary = {}
var _seen_anybody := false
var _closing := false
var _over_for := -1.0
## The players wait in the room until its owner lets everybody into the run. The owner is whoever of those here
## came first.
var _has_begun := false
var _next_order := 1
var _room_told := []
var _loader: CoopLoader = null
var _loads_told := {}
var _loads_in := 0.0
var _pings_told := {}
var _pings_in := 0.0
## What units lost since the last snapshot, for CoopProtocol.hits.
var _lost: Array[Dictionary] = []
## True while a hit is taken off that a player's own machine has shown already.
var _landing := false
var _last_state := ""
## Slot -> the passive cards of that player as everybody was last told.
var _cards_told: Dictionary[int, Array] = {}
## What a sword has left on the field, for as long as it stays: somebody who comes in sees the rest of it. Rows of
## "slot", "sword", "move", "args", "at" (when), "lies" (seconds) and "n", its number, which never starts over.
var _lying: Array[Dictionary] = []
var _laid := 0
## [peer, packet] of what players sent to change the fight while it stood, taken in order once it goes on.
var _waiting: Array = []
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
## Id of a boss without clips -> [pose, move, stage] as the clients know it.
var _acts: Dictionary[int, Array] = {}
## id -> how its model was last told to stand (_tell_bodies).
var _bodies := {}
## Unit id -> what its moves have set up about it, as last told (pack_pieces()).
var _pieces: Dictionary[int, Array] = {}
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
var stats := {"hits": 0, "refused": 0, "refused_why": {}, "kills": [0, 0, 0, 0, 0], "swings": 0, "swing_hits": 0,
	"snapshots": 0, "skipped": 0, "aimed": 0, "aimless": 0, "switches": 0, "bad_packets": 0, "kicked": 0}


func _ready() -> void:
	_read_args()
	Engine.max_fps = int(TICK_RATE)
	_rng.seed = 1
	add_child(transport)
	transport.peer_joined.connect(_on_peer_joined)
	transport.peer_left.connect(_on_peer_left)
	transport.packet_received.connect(_on_packet)
	get_tree().node_added.connect(_on_node_added)
	EventBus.pause_changed.connect(_on_pause_changed)
	TimeManager.boss_scene_finished.connect(_on_scene_finished)
	if units_wanted < 0:
		run = CoopHostRun.new()
		run_seed = run_seed if run_seed != 0 else RunLoader.new_seed()
	else:
		_open_practice()
	_nav_map = get_world_3d().navigation_map
	var error := transport.host(port, bind_address)
	if error != OK:
		printerr("[coop server] cannot listen on port %d: %s" % [port, error_string(error)])
		get_tree().quit(1)
		return
	print("[coop server] listening on port %d, %s, version %d" % [port,
			"%d units" % units_wanted if run == null else "run %d" % run_seed, CoopProtocol.VERSION])
	_tell_service()
	if run != null:
		# The room is open already: the players load the map while the server does.
		_loader = CoopLoader.new()
		_loader.finished.connect(_open_run)
		_loader.uses_thread = false
		add_child(_loader)
		_loader.want(map)


func _open_run() -> void:
	if _closing:
		return
	run.relay.id_of = _id_of
	run.relayed.connect(func(index: int, args: Array) -> void: _send_event(CoopProtocol.relayed.bind(index, args)))
	run.shown.connect(func(what: Array) -> void: _send_event(CoopProtocol.show.bind(what)))
	run.over.connect(_on_run_over)
	# A siege wagon waits out of sight before it comes out.
	EventBus.enemy_spawned.connect(func(unit: Node) -> void: _adopt_later.call_deferred(unit))
	add_child(run)
	run.open(run_seed, map, LEVEL_EXTRAS, first_wave, unit_hp)
	_middle = run.entry_point()
	for hero in _heroes():
		hero.position = _middle
	print("[coop server] the map is loaded")


func _open_practice() -> void:
	_has_begun = true
	var level := (load(PRACTICE_LEVEL) as PackedScene).instantiate()
	for path in LEVEL_EXTRAS:
		CoopHostRun._drop(level, path)
	add_child(level)
	_middle = fight_middle(level)


func _exit_tree() -> void:
	# A room that closes while it still loads.
	if run != null and run.get_parent() == null:
		run.free()


func _id_of(unit: Object) -> int:
	var id: Variant = _units.find_key(unit)
	return id if id != null else 0


## The players look at how it ended for as long as they like; the room closes when the last one has left.
func _on_run_over() -> void:
	print("[coop server] the run is over at wave %d" % run.waves.current_wave)
	_over_for = 0.0
	_absent.clear()


## Closes a room nobody is in and nobody is coming back to. Without the room service there is only one room:
## it opens again with a new run.
func _watch_room(delta: float) -> void:
	for ticket: int in _absent.keys():
		if _absent[ticket]["until"] < now:
			_absent.erase(ticket)
	if _over_for >= 0.0:
		_over_for += delta
		if _over_for > RESULT_TIME:
			for peer: int in _peers.keys():
				_drop(peer, "the run is long over")
	_tell_service()
	_loads_in -= delta
	_pings_in -= delta
	_tell_room()
	var is_empty := _heroes().is_empty() and _absent.is_empty()
	if not is_empty or seconds_max > 0.0 or not (_seen_anybody or serves_room and now > FIRST_WITHIN):
		return
	_closing = true
	print("[coop server] nobody is left: the room closes")
	_close_room()


func _close_room() -> void:
	if serves_room:
		get_tree().quit()
	else:
		transport.close()
		get_tree().reload_current_scene()


## One line for the room service whenever something of it changes.
func _tell_service() -> void:
	if not serves_room:
		return
	var here := []
	for client: Dictionary in _peers.values():
		if client["proxy"] != null:
			here.append(client["ticket"])
	var state := JSON.stringify({"here": here, "kept": _absent.keys(), "wave": run.waves.current_wave if run != null and run.is_open else 0,
		"started": _has_begun, "over": _over_for >= 0.0})
	if state != _last_state:
		_last_state = state
		print("@room ", state)


func _read_args() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		var value := parts[1] if parts.size() > 1 else ""
		match parts[0]:
			"port": port = clampi(int(value), 1, 65535)
			"units": units_wanted = clampi(int(value), 0, CoopProtocol.MAX_ENEMIES)
			"seconds": seconds_max = maxf(0.0, float(value))
			"players": players_wanted = clampi(int(value), 1, PLAYERS_MAX)
			"code": room_code = value.strip_edges().to_upper()
			"room": serves_room = true
			"bind": bind_address = value
			"wave": first_wave = clampi(int(value), 1, GameConfig.victory_wave)
			"seed": run_seed = maxi(0, int(value))
			"map": map = CoopMaps.clean(StringName(value))
			"unit-hp": unit_hp = maxf(0.01, float(value))
			"out": out_path = value


## Halfway down the main lane, on open ground.
static func fight_middle(level: Node) -> Vector3:
	var lane := level.get_node_or_null(^"LaneCurve") as Path3D
	if lane == null or lane.curve == null:
		return Vector3.ZERO
	return lane.to_global(lane.curve.sample_baked(lane.curve.get_baked_length() * 0.5))


func _physics_process(delta: float) -> void:
	if _closing:
		return
	now += delta
	_take_waiting()
	if _ended:
		if Engine.get_physics_frames() % SNAPSHOT_EVERY == 0:
			_send_snapshots()
		return
	for peer: int in _peers.keys():
		_watch_peer(peer, delta)
	if run != null:
		_tick_run(delta)
		_watch_room(delta)
		return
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


func _tick_run(delta: float) -> void:
	if not _has_begun:
		return
	_bury_dead()
	_remember_places()
	if Engine.get_physics_frames() % SNAPSHOT_EVERY == 0:
		_send_snapshots()
	var world := run.due_world(delta, _heroes())
	if not world.is_empty():
		_send_world(world)
	if seconds_max > 0.0 and not _heroes().is_empty():
		if _started_at < 0.0:
			_started_at = now
		_tick_ms.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		if now - _started_at >= seconds_max:
			_end()


func _send_world(state: Dictionary) -> void:
	var bytes := CoopProtocol.world(now, state)
	for peer: int in _peers:
		if _peers[peer]["proxy"] != null:
			transport.send(peer, bytes)


#region Players
func _on_peer_joined(peer: int) -> void:
	_peers[peer] = {"slot": -1, "proxy": null, "sent_at": [], "packets": 0, "second": 0.0, "joined": now, "rtt": 0.0,
		"floods": 0, "hits": 0, "asks": 0, "card_lists": 0, "card_moves": 0, "hosts": 0, "dealt": {}, "quits": false, "order": 0, "full_at": -INF, "wants_full": false, "answered": false, "ticket": 0,
		"loaded": 0.0, "trip": 0}
	_seq[peer] = 0


func _on_peer_left(peer: int) -> void:
	if not _peers.has(peer):
		return
	var proxy := _peers[peer]["proxy"] as CoopHeroProxy
	if proxy != null:
		print("[coop server] %s left" % proxy.player_name)
		var ticket: int = _peers[peer]["ticket"]
		# Somebody who has pressed leave does not come back, and a run that is over has no place to keep.
		if run != null and ticket != 0 and not _peers[peer]["quits"] and _over_for < 0.0:
			_absent[ticket] = {"slot": proxy.slot, "ready": proxy.is_ready, "order": _peers[peer]["order"], "until": now + KEEP_PLACE}
		proxy.remove_from_group(&"commander")
		# A boss may be in the middle of a move on this player: the stand-in lies there until that is over.
		proxy.flags |= CoopProtocol.HERO_DEAD | CoopProtocol.HERO_AWAY
		if proxy.is_inside_tree():
			proxy.get_tree().create_timer(GONE_AFTER).timeout.connect(proxy.queue_free)
		else:
			proxy.queue_free()
	_peers.erase(peer)
	_seq.erase(peer)
	_forget_lying()
	_send_full_to_all()
	if run != null:
		run.set_players(_heroes().size())
		if proxy != null and _has_begun:
			run.clear_table(proxy.slot)
			run.count_votes(_heroes())


func _watch_peer(peer: int, delta: float) -> void:
	var client: Dictionary = _peers[peer]
	client["second"] += delta
	if client["second"] >= 1.0:
		client["second"] = 0.0
		client["floods"] = client["floods"] + 1 if client["packets"] > PACKETS_PER_SECOND else 0
		client["packets"] = 0
		client["hits"] = 0
		client["asks"] = 0
		client["card_lists"] = 0
		client["card_moves"] = 0
		client["hosts"] = 0
		client["dealt"].clear()
		if client["floods"] >= FLOOD_SECONDS:
			_drop(peer, "too many packets")
			return
	if client["wants_full"] and now - float(client["full_at"]) >= FULL_EVERY:
		_send_full(peer)
	var proxy := client["proxy"] as CoopHeroProxy
	if proxy != null:
		proxy.silent += delta
		if proxy.holds_card(&"rampage"):
			proxy.demon_held_at = now
		if proxy.silent > (GIVE_UP_AFTER if run == null or client["loaded"] >= 1.0 else LOAD_WITHIN):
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


func _owner() -> CoopHeroProxy:
	var first: CoopHeroProxy = null
	var order := 0
	for client: Dictionary in _peers.values():
		if client["proxy"] != null and (first == null or client["order"] < order):
			first = client["proxy"]
			order = client["order"]
	return first


## Who owns the room and whether its run has begun, whenever one of them changes; how far the map is loaded, by the
## server and by each player, a few times a second.
func _tell_room() -> void:
	var owner := _owner()
	var state := [owner.slot if owner != null else NO_TARGET, _has_begun, is_all_loaded()]
	# All of it can be there a moment before the run stands.
	var loads := {NO_TARGET: 100 if run.is_open else mini(floori(_loader.share() * 100.0), 99)}
	var pings := {}
	for client: Dictionary in _peers.values():
		if client["proxy"] != null:
			loads[(client["proxy"] as CoopHeroProxy).slot] = floori(client["loaded"] * 100.0)
			pings[(client["proxy"] as CoopHeroProxy).slot] = client["trip"]
	# Nobody looks at them once the run is on.
	var is_ping_due := not _has_begun and _pings_in <= 0.0 and pings != _pings_told
	if state == _room_told and (loads == _loads_told or _loads_in > 0.0) and not is_ping_due:
		return
	_room_told = state
	_pings_told = pings
	_pings_in = PINGS_EVERY
	_loads_told = loads.duplicate()
	_loads_in = LOADS_EVERY
	var server_load: int = loads[NO_TARGET]
	loads.erase(NO_TARGET)
	for peer: int in _peers:
		if _peers[peer]["proxy"] != null:
			transport.send(peer, CoopProtocol.room(state[0], state[1], server_load, loads, pings))


## Whether the server and everybody in the room have the map.
func is_all_loaded() -> bool:
	return run.is_open and _peers.values().all(func(client: Dictionary) -> bool: return client["proxy"] == null or client["loaded"] >= 1.0)


## How much of the map a player says to have. True when that was what the packet is about.
func _take_loaded(client: Dictionary, packet: Dictionary) -> bool:
	if packet["what"] != CoopProtocol.Ask.LOADED:
		return false
	var share := clampf(packet["number"], 0.0, 1.0)
	if share >= 1.0 and client["loaded"] < 1.0:
		# Nothing was heard of the commander all the while; the time to be silent begins now.
		(client["proxy"] as CoopHeroProxy).silent = 0.0
	client["loaded"] = share
	return true


## What only the owner may ask. Returns whether it was such a wish.
func _take_owners_ask(hero: CoopHeroProxy, what: int) -> bool:
	if what != CoopProtocol.Ask.BEGIN and what != CoopProtocol.Ask.ABANDON:
		return false
	if hero == _owner():
		if what == CoopProtocol.Ask.BEGIN and not _has_begun and is_all_loaded():
			_has_begun = true
			print("[coop server] the run begins with %d" % _heroes().size())
			_tell_room()
		elif what == CoopProtocol.Ask.ABANDON and _has_begun:
			run.abandon()
	return true


## A player who lost the line and comes back finds the old connection still in the place.
func _free_silent_place() -> void:
	for peer: int in _peers.keys():
		var hero := _peers[peer]["proxy"] as CoopHeroProxy
		if hero != null and hero.silent > TAKE_OVER_AFTER:
			_drop(peer, "fell silent, and another player came")
			return


## The same player comes back before the server has noticed that the old line is dead.
func _drop_ghost(ticket: int) -> void:
	if ticket == 0:
		return
	for peer: int in _peers.keys():
		if _peers[peer]["ticket"] == ticket:
			_drop(peer, "came back over a new line")
			return


## The unit of that id while it is there. Between its death and the next tick the entry may be a freed one.
func _unit_at(id: int) -> Enemy:
	return _units[id] if _units.has(id) and is_instance_valid(_units[id]) else null


## The room service has checked who this is and wrote it into the address: ?seat=N&place=P&name=A. Nobody else
## reaches the port of a room.
func _named_by_service(peer: int) -> Dictionary:
	var query := transport.requested_url(peer).get_slice("?", 1)
	var who := {}
	for part in query.split("&"):
		who[part.get_slice("=", 0)] = part.get_slice("=", 1).uri_decode()
	return who


## The place (slot) the room service gave out; -1 without one there is, and then the server picks.
static func _place_of(who: Dictionary) -> int:
	var said := str(who.get("place", ""))
	if not said.is_valid_int() or int(said) < 0 or int(said) >= PLAYERS_MAX:
		return -1
	return int(said)


## The service has given this place to somebody else, so whoever had it here has none any more: kept or stood in.
func _clear_place(slot: int) -> void:
	for ticket: int in _absent.keys():
		if _absent[ticket]["slot"] == slot:
			_absent.erase(ticket)
	for peer: int in _peers.keys():
		var hero := _peers[peer]["proxy"] as CoopHeroProxy
		if hero != null and hero.slot == slot:
			# Gone for good: no place is kept for this line.
			_peers[peer]["quits"] = true
			_drop(peer, "its place went to another player")


## The one kept for this player while nobody else has it, else the first free one; -1 when all are taken.
func _free_slot(kept: Dictionary) -> int:
	var taken := _heroes().map(func(hero: CoopHeroProxy) -> int: return hero.slot)
	for place: Dictionary in _absent.values():
		taken.append(place["slot"])
	if not kept.is_empty() and not taken.has(kept["slot"]):
		return kept["slot"]
	for slot in PLAYERS_MAX:
		if not taken.has(slot):
			return slot
	return -1


## A name for a label: no line breaks or other control characters.
static func clean_name(wanted: String) -> String:
	var clean := wanted.strip_escapes().strip_edges().left(CoopProtocol.NAME_MAX)
	return clean if clean != "" else "?"


func _welcome(peer: int, packet: Dictionary) -> void:
	if packet["version"] != CoopProtocol.VERSION:
		transport.send(peer, CoopProtocol.reject(CoopProtocol.Reject.VERSION))
		return
	if packet["code"].strip_edges().to_upper() != room_code:
		transport.send(peer, CoopProtocol.reject(CoopProtocol.Reject.CODE))
		return
	var given := -1
	if serves_room:
		var who := _named_by_service(peer)
		packet["ticket"] = int(who.get("seat", "0"))
		packet["name"] = str(who.get("name", ""))
		given = _place_of(who)
	if _over_for >= 0.0:
		transport.send(peer, CoopProtocol.reject(CoopProtocol.Reject.OVER))
		return
	var ticket: int = packet["ticket"]
	_drop_ghost(ticket)
	for old: int in _absent.keys():
		if _absent[old]["until"] < now:
			_absent.erase(old)
	var kept: Dictionary = _absent.get(ticket, {})
	_absent.erase(ticket)
	# Before a silent line is looked for, so that nobody else is dropped for it.
	if given >= 0:
		_clear_place(given)
	if _heroes().size() >= PLAYERS_MAX:
		_free_silent_place()
	var slot := given if given >= 0 else _free_slot(kept)
	if slot < 0:
		transport.send(peer, CoopProtocol.reject(CoopProtocol.Reject.FULL))
		return
	var proxy := CoopHeroProxy.new()
	proxy.slot = slot
	proxy.player_name = clean_name(packet["name"])
	proxy.name = "Hero%d" % proxy.slot
	proxy.position = _middle
	proxy.swing_landed.connect(_on_swing_landed.bind(proxy))
	proxy.struck.connect(_on_struck.bind(proxy))
	proxy.controlled.connect(_on_controlled.bind(proxy))
	if run != null:
		proxy.fell.connect(run.on_fell)
		proxy.is_ready = kept.get("ready", false)
	add_child(proxy)
	_seen_anybody = true
	_peers[peer]["slot"] = proxy.slot
	_peers[peer]["proxy"] = proxy
	_peers[peer]["ticket"] = ticket
	_peers[peer]["order"] = kept["order"] if not kept.is_empty() else (ticket if serves_room else _next_order)
	_next_order += 1
	print("[coop server] player %d %s" % [proxy.slot + 1, "joined" if kept.is_empty() else "is back"])
	if run != null:
		run.set_players(_heroes().size())
	transport.send(peer, CoopProtocol.welcome(proxy.slot, now, Time.get_unix_time_from_system() - now,
			run_seed if run != null else 0, map if run != null else &""))
	_send_full_to_all()
	if run != null:
		_room_told = []
		_tell_room()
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
	if not _has_begun and client["proxy"] != null:
		# Nobody moves about in the room; that the line lives is enough.
		(client["proxy"] as CoopHeroProxy).silent = 0.0
	# Nobody is hurt while the fight stands for a boss: what would change it waits until it goes on.
	if TimeManager.is_paused and _changes_the_fight(packet):
		_waiting.append([peer, packet])
		return
	_take_packet(peer, packet)


## Joining, answering, moving, leaving and the words about the room itself change nothing of the fight.
static func _changes_the_fight(packet: Dictionary) -> bool:
	if packet["kind"] == CoopProtocol.Kind.ASK:
		return not packet["what"] in [CoopProtocol.Ask.LOADED, CoopProtocol.Ask.BEGIN, CoopProtocol.Ask.ABANDON]
	return packet["kind"] in [CoopProtocol.Kind.HIT, CoopProtocol.Kind.EFFECT, CoopProtocol.Kind.TAUNT,
			CoopProtocol.Kind.SWING_RESULT, CoopProtocol.Kind.CARDS, CoopProtocol.Kind.CARD_MOVE, CoopProtocol.Kind.HOST]


func _take_waiting() -> void:
	if _waiting.is_empty():
		return
	var waiting := _waiting
	_waiting = []
	for entry: Array in waiting:
		var client: Dictionary = _peers.get(entry[0], {})
		# Of somebody who has left since, nothing is left to do.
		if client.get("proxy") != null:
			_take_packet(entry[0], entry[1])


func _take_packet(peer: int, packet: Dictionary) -> void:
	var client: Dictionary = _peers[peer]
	match packet["kind"]:
		CoopProtocol.Kind.HELLO:
			if client["proxy"] == null:
				_welcome(peer, packet)
		CoopProtocol.Kind.HERO:
			(client["proxy"] as CoopHeroProxy).report(packet["pose"])
			_take_ack(client, packet["ack"])
		CoopProtocol.Kind.PING:
			client["trip"] = packet["trip"]
			transport.send(peer, CoopProtocol.pong(packet["sent"], now))
		CoopProtocol.Kind.HIT:
			client["hits"] += 1
			if client["hits"] <= HITS_PER_SECOND:
				_take_hit(client["proxy"], packet)
			else:
				_refuse(&"too_many")
		CoopProtocol.Kind.EFFECT:
			client["hits"] += 1
			if client["hits"] <= HITS_PER_SECOND:
				_take_effect(client["proxy"], packet)
			else:
				_refuse(&"too_many")
		CoopProtocol.Kind.TAUNT:
			_take_taunt(client["proxy"], packet)
		CoopProtocol.Kind.SWING_RESULT:
			stats["swing_hits"] += int(packet["hit"])
			var swinger := _unit_at(packet["id"])
			if packet["hit"] and swinger != null and not swinger.is_dead and swinger.has_method(&"on_swing_bled"):
				swinger.call(&"on_swing_bled", client["proxy"])
		CoopProtocol.Kind.ASK:
			client["asks"] += 1
			if run != null and client["asks"] <= ASKS_PER_SECOND and not _take_loaded(client, packet) \
					and not _take_owners_ask(client["proxy"], packet["what"]) and _has_begun:
				run.take_ask(client["proxy"], packet, _heroes())
		CoopProtocol.Kind.CARDS:
			client["card_lists"] += 1
			if client["card_lists"] <= CARD_LISTS_PER_SECOND:
				(client["proxy"] as CoopHeroProxy).hold_cards(packet["rows"])
		CoopProtocol.Kind.CARD_MOVE:
			client["card_moves"] += 1
			if client["card_moves"] <= CARD_MOVES_PER_SECOND:
				_show_card_move(client["proxy"], packet)
		CoopProtocol.Kind.HOST:
			client["hosts"] += 1
			if client["hosts"] <= HOSTS_PER_SECOND:
				_pass_host(client["proxy"], packet["rows"])
		CoopProtocol.Kind.LEAVE:
			client["quits"] = true
			transport.kick(peer)
			_on_peer_left(peer)
		CoopProtocol.Kind.RESYNC:
			client["wants_full"] = true
			# Nothing watches the players while the fight stands: one who asks then is answered at once, once a standing.
			if TimeManager.is_paused and not client["answered"]:
				client["answered"] = true
				_send_full(peer)
		_:
			stats["bad_packets"] += 1
			_drop(peer, "sent a packet only a server sends")


## Everybody sees the move of a passive card, of one its player holds and only while its fox is up and on the field.
func _show_card_move(hero: CoopHeroProxy, packet: Dictionary) -> void:
	var is_held: bool = hero.holds_card(packet["card"]) or (packet["move"] == &"come" and now - hero.demon_held_at <= SWORD_GRACE)
	if hero.is_dead or hero.is_away() or not is_held:
		return
	if CoopCards.SWORDS.has(packet["card"]):
		_lay(hero, packet["card"], packet["move"], packet["args"])
		return
	# The list goes first: a card just taken would otherwise move before the others have it.
	_tell_cards()
	_send_event(CoopProtocol.show.bind(["card", hero.slot, packet["card"], packet["move"], packet["args"]]))


## The passive cards of each player, whenever they change; everybody builds them on that fox.
func _tell_cards() -> void:
	_forget_lying()
	for hero in _heroes():
		var rows := hero.shown_cards()
		if not _cards_told.has(hero.slot) or _cards_told[hero.slot] != rows:
			_cards_told[hero.slot] = rows
			_send_event(CoopProtocol.show.bind(["cards", hero.slot, rows]))


## What the sword in a player's hand leaves on the field: kept while it stays, and shown to everybody.
func _lay(hero: CoopHeroProxy, sword: StringName, move: StringName, args: Array) -> void:
	var at: Vector3 = args[0]
	# A unit comes up where there is ground for it, which may be well off the fox.
	var is_unit := move == &"come"
	if at.distance_to(hero.global_position) > (SKILL_REACH if is_unit else LAID_REACH) \
			or (is_unit and (not _bound_unit(args) or _units_up(hero.slot) >= CoopProtocol.HOST_MOST)):
		_refuse(&"laid")
		return
	args[1] = wrapf(args[1], -PI, PI)
	if not is_unit and args.size() > 2:
		args[2] = clampf(args[2], LAID_RATE.x, LAID_RATE.y)
	_laid += 1
	_lying.append({"slot": hero.slot, "sword": sword, "move": move, "args": args, "at": now, "lies": CoopCards.lies_for(sword), "n": _laid})
	if not is_unit:
		var theirs := _lying.filter(func(row: Dictionary) -> bool: return row["slot"] == hero.slot and row["move"] != &"come")
		if theirs.size() > LAID_MOST:
			_lying.erase(theirs[0])
	_send_event(CoopProtocol.show.bind(["sword", hero.slot, sword, move, args, 0.0, _laid]))


## Holds what is said of a unit that came up to what there can be; false when there is no such unit at all.
func _bound_unit(args: Array) -> bool:
	if args[2] < 1 or args[2] > 255 or args[3] < 0 or args[3] >= CoopProtocol.UNIT_SCENES.size():
		return false
	args[5] = clampf(args[5], UNIT_SIZE.x, UNIT_SIZE.y)
	var waves := run.waves if run != null else null
	args[6] = clampi(args[6], 1, maxi(1, waves.current_wave) if waves != null else 1)
	return true


## The units of a player that came up and whose time still runs.
func _units_up(slot: int) -> int:
	_forget_lying()
	return _lying.filter(func(row: Dictionary) -> bool: return row["slot"] == slot and row["move"] == &"come").size()


## Where the units a player called up are goes on to the others: of those that came up and whose time still runs, and
## near that player's fox. The sword in hand does not count, they fight on after another is taken.
func _pass_host(hero: CoopHeroProxy, rows: Array) -> void:
	_forget_lying()
	var up := {}
	for row in _lying:
		if row["slot"] == hero.slot and row["move"] == &"come":
			up[row["args"][2]] = true
	var near := rows.filter(func(row: Dictionary) -> bool:
		return up.has(row["number"]) and (row["pos"] as Vector3).distance_to(hero.global_position) <= SKILL_REACH)
	if near.is_empty():
		return
	var bytes := CoopProtocol.hosted(now, hero.slot, near)
	for peer: int in _peers:
		var other := _peers[peer]["proxy"] as CoopHeroProxy
		if other != null and other != hero:
			transport.send(peer, bytes)


## What has had its time, and what was left by one who is down, off the field or gone, is gone too.
func _forget_lying() -> void:
	if _lying.is_empty():
		return
	var up := {}
	for hero in _heroes():
		if not hero.is_dead and not hero.is_away():
			up[hero.slot] = true
	_lying = _lying.filter(func(row: Dictionary) -> bool: return up.has(row["slot"]) and now - row["at"] < row["lies"])


func _take_ack(client: Dictionary, ack: float) -> void:
	var sent: Array = client["sent_at"]
	while not sent.is_empty() and sent[0] <= ack + 0.001:
		client["rtt"] = lerpf(client["rtt"], now - sent[0], 0.2)
		sent.pop_front()


func _refuse(why: StringName) -> void:
	stats["refused"] += 1
	stats["refused_why"][why] = int(stats["refused_why"].get(why, 0)) + 1


## A hit a client reports: checked against where the unit was at the moment that player saw. A skill, a
## passive card and a weapon's effect have no swing behind them, so only their reach and size are checked.
func _take_hit(hero: CoopHeroProxy, packet: Dictionary) -> void:
	var id: int = packet["id"]
	var unit := _unit_at(id)
	if _ended or unit == null or unit.is_dead:
		# The other player was first: no fault of this one.
		return
	stats["hits"] += 1
	if hero.is_dead or hero.is_away():
		_refuse(&"not_fighting")
		return
	if packet["flags"] & (CoopProtocol.HIT_SKILL | CoopProtocol.HIT_PASSIVE | CoopProtocol.HIT_WEAPON_EFFECT | CoopProtocol.HIT_DOT) != 0:
		_take_skill_hit(hero, unit, packet)
		return
	# A sword may strike twice at once, one blow of each damage type.
	var key := Vector3i(hero.slot, id, packet["damage_type"])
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
	# A weapon or a card may lengthen the sword of a run and make it stronger; the server knows of neither.
	var stretch := 1.0 if run == null else RUN_REACH_MAX
	if gap.length() > reach_max() * stretch + REACH_SLACK + _girth(unit, from):
		_refuse(&"out_of_reach")
		return
	var most := STATS.attack * STATS.attack_pct_hit3 / 100.0 * (1.05 if run == null else RUN_DAMAGE_MAX)
	if packet["raw"] <= 0.0 or packet["raw"] * packet["dealt_mult"] > most or packet["dealt_mult"] <= 0.0 \
			or packet["push"] < 0.0 or packet["push"] > STATS.sword_knockback_hit3 * (1.0 if run == null else RUN_PUSH_MAX) + 0.01 or packet["poise"] > STATS.poise_hit3 \
			or not packet["damage_type"] in Enums.DamageType.values():
		_refuse(&"too_strong")
		return
	_last_hit[key] = struck_at
	_land_hit(hero, unit, packet)


func _take_skill_hit(hero: CoopHeroProxy, unit: Enemy, packet: Dictionary) -> void:
	if _flat_gap(unit, hero) > SKILL_REACH:
		_refuse(&"out_of_reach")
		return
	var damage: float = packet["raw"] * packet["dealt_mult"]
	if packet["raw"] <= 0.0 or packet["dealt_mult"] <= 0.0 or damage > STATS.attack * SKILL_SWINGS_MAX \
			or packet["push"] < 0.0 or packet["push"] > PUSH_MAX or not packet["damage_type"] in Enums.DamageType.values():
		_refuse(&"too_strong")
		return
	_land_hit(hero, unit, packet)


func _land_hit(hero: CoopHeroProxy, unit: Enemy, packet: Dictionary) -> void:
	var way := Vector3(sin(packet["yaw"]), 0.0, cos(packet["yaw"]))
	var flags: int = packet["flags"]
	var info := DamageInfo.outgoing(packet["raw"], packet["dealt_mult"], packet["damage_type"], hero, 0.0, way,
			flags & CoopProtocol.HIT_DOT != 0)
	info.poise_damage = packet["poise"]
	info.sword_knockback = packet["push"]
	CoopProtocol.set_flags(info, flags)
	info.guard_break = clampf(packet["guard_break"], 0.0, GUARD_BREAK_MAX)
	hero.cleanses_dead = flags & CoopProtocol.HIT_CLEANSES != 0
	# Many small hits add up to no more than a few big ones.
	for client: Dictionary in _peers.values():
		if client["proxy"] == hero:
			var dealt: Dictionary = client["dealt"]
			dealt[packet["id"]] = float(dealt.get(packet["id"], 0.0)) + info.raw * info.dealt_mult
			if dealt[packet["id"]] > STATS.attack * UNIT_SWINGS_PER_SECOND:
				_refuse(&"too_much")
				return
	_landing = true
	unit.take_damage(info)
	_landing = false


## Something took HP off a unit: a player, a tower, a fire that burns on. One row for all of a kind until the next
## snapshot.
func _note_loss(amount: int, info: DamageInfo, id: int) -> void:
	if info == null or amount <= 0:
		return
	var hero := info.source as CoopHeroProxy if is_instance_valid(info.source) else null
	var flags := CoopProtocol.flags_of(info) | int(info.resist < 1.0) * CoopProtocol.HIT_RESISTED
	var from := hero.slot if hero != null and _landing else NO_TARGET
	for row in _lost:
		if row["id"] == id and row["from"] == from and row["flags"] == flags and row["damage_type"] == info.damage_type:
			row["amount"] += amount
			return
	_lost.append({"id": id, "from": from, "amount": amount, "damage_type": info.damage_type, "flags": flags,
		"yaw": atan2(info.hit_direction.x, info.hit_direction.z)})


## Before the snapshot, and before the death of a unit, which its last hit comes with.
func _send_losses() -> void:
	if _lost.is_empty():
		return
	var rows := _lost
	_lost = []
	_send_event(CoopProtocol.hits.bind(rows))


static func _flat_gap(a: Node3D, b: Node3D) -> float:
	var gap := a.global_position - b.global_position
	gap.y = 0.0
	return gap.length()


## What a skill, a passive card or a weapon does to a unit besides damage. The unit's own rules decide
## whether it takes: bosses are not stunned, a stun is followed by a rest.
func _take_effect(hero: CoopHeroProxy, packet: Dictionary) -> void:
	var unit := _unit_at(packet["id"])
	if _ended or unit == null or unit.is_dead or hero.is_dead or hero.is_away():
		return
	var x: float = packet["x"]
	var seconds := clampf(packet["y"], 0.0, EFFECT_TIME_MAX)
	var way: Vector3 = (packet["way"] as Vector3).limit_length(PUSH_MAX)
	var damage_type: int = packet["damage_type"]
	if _flat_gap(unit, hero) > SKILL_REACH or x < 0.0 or (damage_type != -1 and not damage_type in Enums.DamageType.values()):
		_refuse(&"bad_effect")
		return
	match packet["what"]:
		CoopProtocol.Effect.SLOW:
			# The players' slows are kept apart, like those of two cards.
			unit.apply_slow(minf(x, 0.95), seconds, damage_type, StringName("%s%d" % [packet["source"], hero.slot]))
		CoopProtocol.Effect.WOUND:
			# A player with a weaker card does not take the deeper wound of another away.
			unit.apply_wound(maxf(minf(x, 1.0), unit.wound_pct if unit.wound_timer > 0.0 else 0.0), seconds)
		CoopProtocol.Effect.BURN:
			var is_weaker: bool = unit.burn_timer > 0.0 and unit.burn_source != hero and x / maxf(seconds, 0.01) < unit.burn_per_tick
			if damage_type != -1 and not is_weaker:
				unit.apply_burn(minf(x, STATS.attack * SKILL_SWINGS_MAX), seconds, damage_type, hero, 1.0, way != Vector3.ZERO, false,
						StringName(packet["source"]))
		CoopProtocol.Effect.STUN:
			unit.apply_stun(x)
		CoopProtocol.Effect.FREEZE:
			unit.apply_freeze(x)
		CoopProtocol.Effect.FREEZE_ANEW:
			unit.apply_freeze_anew(x)
		CoopProtocol.Effect.PUSH:
			unit.apply_displacement(way, minf(x, PUSH_MAX))
		CoopProtocol.Effect.SLIDE:
			unit.apply_skill_slide(way, minf(x, EFFECT_TIME_MAX))
		CoopProtocol.Effect.PULL:
			unit.apply_skill_slide(way, minf(x, EFFECT_TIME_MAX), true)
			if packet["y"] > 0.0:
				unit.hold_aloft(minf(packet["y"], LAUNCH_MAX), HELD_ALOFT)
		CoopProtocol.Effect.KNOCK:
			unit.apply_knockback(way)
		CoopProtocol.Effect.LAUNCH:
			unit.apply_launch(minf(x, LAUNCH_MAX), seconds, way)
		CoopProtocol.Effect.HEAL_CUT:
			unit.apply_heal_cut(minf(x, 1.0), seconds, StringName("%s%d" % [packet["source"], hero.slot]))
		CoopProtocol.Effect.POISE:
			unit.break_poise(way, minf(x, PUSH_MAX))
		CoopProtocol.Effect.LUNGE:
			unit.break_lunge(minf(x, EFFECT_TIME_MAX))
		CoopProtocol.Effect.CHANNEL:
			if unit.is_channeling():
				unit.interrupt_channel()
		CoopProtocol.Effect.DOWN:
			unit.reveal()
			unit.pull_down()


## Longest a sword reaches: the finisher, to the far side of a unit's body.
static func reach_max() -> float:
	return STATS.sword_range * STATS.combo_hit3_range_mult + 0.4


## Metres from the middle of a unit to its side, seen from a place: a boss is hit long before its middle is in reach, and
## so is the end of a wagon.
static func _girth(unit: Enemy, from: Vector3) -> float:
	if unit.is_boss():
		return 5.0
	var gap := unit.global_position - from
	gap.y = 0.0
	return maxf(0.5 * unit.scale.x, gap.length() - sqrt(unit.flat_hit_distance_sq(from)))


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
	var unit := _unit_at(packet["id"])
	if unit == null or unit.is_dead or hero.is_dead or hero.is_away():
		return
	var by: Node3D = hero
	if packet["lure"] != null:
		# The practice fight knows no skills.
		if run == null or (packet["lure"] as Vector3).distance_to(hero.global_position * Vector3(1.0, 0.0, 1.0)) > SKILL_REACH:
			return
		by = _lure_at(hero, packet["lure"], clampf(packet["seconds"], 0.0, 10.0))
	if unit.global_position.distance_to(by.global_position) > (STATS.battle_cry_radius if by == hero else LURE_RADIUS) + 2.0:
		return
	if run != null:
		# As for one player, a cry does not move a unit that already follows one: the first to cry keeps it until
		# the time is up, or until that player falls or goes.
		if unit.taunted_by_player and is_instance_valid(unit.current_target) and unit.current_target != hero \
				and unit.current_target != by and unit._is_target_valid(unit.current_target):
			return
		unit.apply_commander_taunt(by, clampf(packet["seconds"], 0.0, 10.0))
		return
	_forced[packet["id"]] = {"slot": hero.slot, "until": now + clampf(packet["seconds"], 0.0, 10.0)}
	_retarget_left = 0.0


## Stands where a player's decoy does (MirrorFoxSkill), which only exists on that player's machine: it takes the blows
## aimed at it without harm and goes with its time.
class Lure extends Node3D:
	var slot := 0
	var left := 0.0

	func take_damage(_info: Variant) -> void:
		pass

	func _physics_process(delta: float) -> void:
		left -= delta
		if left <= 0.0:
			queue_free()


func _lure_at(hero: CoopHeroProxy, at: Vector3, seconds: float) -> Lure:
	for node in get_children():
		var known := node as Lure
		if known != null and known.slot == hero.slot and not known.is_queued_for_deletion():
			if (known.global_position * Vector3(1.0, 0.0, 1.0)).distance_to(at) < 0.5:
				known.left = maxf(known.left, seconds)
				return known
			# One each: the older one has had its time.
			known.queue_free()
	var lure := Lure.new()
	lure.slot = hero.slot
	lure.left = seconds
	add_child(lure)
	lure.global_position = Vector3(at.x, hero.global_position.y, at.z)
	return lure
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
	add_child(unit)
	unit.change_state(Enums.EnemyState.ADVANCE)
	var id := _adopt(unit)
	unit.health.died.connect(_on_unit_died.bind(id, unit))
	_aim(id, unit, _heroes_on_field())


## Takes a unit under the server's care: gives it an id and tells the clients. 0 for one they cannot show.
func _adopt(unit: Enemy) -> int:
	var type := CoopProtocol.UNIT_SCENES.find(unit.scene_file_path)
	if type < 0 or unit.is_dead or unit.process_mode == PROCESS_MODE_DISABLED or _id_of(unit) != 0:
		return 0
	while _units.has(_next_id):
		_next_id = _next_id % 60000 + 1
	var id := _next_id
	_next_id = _next_id % 60000 + 1
	if unit.has_method(&"make_all_clips"):
		unit.call(&"make_all_clips")
	_units[id] = unit
	_types[id] = type
	unit.swing_started.connect(_on_swing_started.bind(id, unit))
	unit.health.damaged.connect(_note_loss.bind(id))
	unit.swing_cut.connect(func() -> void: _send_event(CoopProtocol.swing_cut.bind(id)))
	_send_event(CoopProtocol.spawn.bind(_unit_row(id)))
	return id


## Every way a unit of a run goes ends here: killed, culled, blown up, freed with its wave.
func _bury_dead() -> void:
	for id: int in _units.keys():
		var unit: Variant = _units[id]
		if not is_instance_valid(unit) or (unit as Node).is_queued_for_deletion() and not (unit as Enemy).is_dead:
			_forget(id)
			_send_event(CoopProtocol.death.bind(id, NO_TARGET, CoopProtocol.DEATHS.find(&"OTHER"), false))
		elif (unit as Enemy).is_dead:
			_on_unit_died(id, unit)


func _on_nav(point: Vector3) -> Vector3:
	var closest := NavigationServer3D.map_get_closest_point(_nav_map, point)
	return point if closest == Vector3.ZERO else closest


func _unit_row(id: int) -> Dictionary:
	var unit := _units[id]
	var curse := run.waves.curse_cards.find(unit.curse) + 1 if run != null and unit.curse != null else 0
	return {"id": id, "type": _types[id], "pos": unit.global_position, "yaw": unit.rotation.y, "hp": unit.health.get_health_ratio(),
		"max_hp": unit.health.max_hp, "wave": unit.spawn_wave, "size": unit.scale.x,
		"look": int(unit.is_elite) * CoopProtocol.LOOK_ELITE | curse * CoopProtocol.LOOK_CURSE, "pays": unit.reward_scale,
		"armour": (unit as BossEnemy).current_phase if unit is BossEnemy else Enums.BossPhase.ARMORED}


func _on_unit_died(id: int, unit: Enemy) -> void:
	if not _units.has(id):
		return
	var killer := _killer_of(unit)
	if killer < PLAYERS_MAX:
		stats["kills"][killer] += 1
	_send_losses()
	_forget(id)
	var how := maxi(0, CoopProtocol.DEATHS.find(unit.killer_source))
	var by_sword := unit.last_blow() != null and not unit.last_blow().is_skill
	_send_event(CoopProtocol.death.bind(id, killer, how, unit.health.hit_by_commander, by_sword))


## Slot of the player whose blow ended the unit, NO_TARGET for a tower's or its own end.
func _killer_of(unit: Enemy) -> int:
	var hero := unit.last_hitter as CoopHeroProxy if is_instance_valid(unit.last_hitter) else null
	return hero.slot if hero != null else NO_TARGET


func _forget(id: int) -> void:
	_units.erase(id)
	_types.erase(id)
	_trail.erase(id)
	_acts.erase(id)
	_acts.erase(-id)
	_bodies.erase(id)
	_forced.erase(id)
	for slot in PLAYERS_MAX:
		for damage_type: int in Enums.DamageType.values():
			_last_hit.erase(Vector3i(slot, id, damage_type))


## Nobody is connected: the next players start with fresh units, not with ones that wandered off.
func _clear_units() -> void:
	for id: int in _units.keys():
		var unit := _units[id]
		_forget(id)
		unit.queue_free()


func _remember_places() -> void:
	for id: int in _units:
		if not is_instance_valid(_units[id]):
			continue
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
	return forced if forced != null else Heroes.pick(heroes, unit.global_position, unit.get(&"current_target"))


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
## A blow that is no common swing: a skill, a blast, a boss. The player's machine has the last word.
func _on_struck(info: DamageInfo, hero: CoopHeroProxy) -> void:
	var id := _id_of(info.source) if is_instance_valid(info.source) else 0
	_send_event(CoopProtocol.hurt.bind(id, hero.slot, info))


func _on_controlled(what: CoopProtocol.Grip, seconds: float, toward: Vector3, speed: float, stop: float, hero: CoopHeroProxy) -> void:
	_send_event(CoopProtocol.control.bind(hero.slot, what, seconds, toward, speed, stop))


func _on_node_added(node: Node) -> void:
	if node is Projectile:
		_send_shot.call_deferred(node)
	elif node is Enemy and run != null:
		# Once whoever made it has set it up.
		_adopt_later.call_deferred(node)


func _adopt_later(unit: Variant) -> void:
	if is_instance_valid(unit) and (unit as Node).is_inside_tree():
		_adopt(unit)


func _send_shot(shot: Projectile) -> void:
	if not is_instance_valid(shot) or not shot.has_launched:
		return
	var id: Variant = _units.find_key(shot.source)
	if id == null:
		return
	var hero := shot.intended_target as CoopHeroProxy
	# The clients fly it again and judge it against themselves; here it may still hit a wall.
	shot.spares_commander = true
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
	# Told again to everybody: a player who has just come knows none of them.
	_acts.clear()
	_bodies.clear()
	_pieces.clear()
	_cards_told.clear()
	if run != null:
		run.scenery.tell_anew()
	_peers[peer]["full_at"] = now
	_peers[peer]["wants_full"] = false
	var names := {}
	for hero in _heroes():
		names[hero.slot] = hero.player_name
	var rows: Array[Dictionary] = []
	for id: int in _units:
		if is_instance_valid(_units[id]):
			rows.append(_unit_row(id))
	transport.send(peer, CoopProtocol.full(_seq[peer], now, names, rows))
	if run != null and run.is_open:
		transport.send(peer, CoopProtocol.world(now, run.get_world_state(_heroes())))
	# No snapshot goes out while the fight stands, and who has just come has seen none.
	if TimeManager.is_paused:
		transport.send(peer, _snapshot())
	_forget_lying()
	for row in _lying:
		_seq[peer] = (_seq[peer] + 1) & 0xFFFF
		transport.send(peer, CoopProtocol.show(_seq[peer], now,
				["sword", row["slot"], row["sword"], row["move"], row["args"], now - row["at"], row["n"]]))


## The pose, the move and the stage of each demon boss, and what a unit with a state of its own says (pack()), whenever
## one of them changes.
func _tell_acts() -> void:
	for id: int in _units:
		var unit := _unit_at(id)
		if unit != null and unit.has_method(&"pack"):
			var state: Array = unit.call(&"pack")
			if _acts.get(id) != state:
				_acts[id] = state
				_send_event(CoopProtocol.show.bind(["state", id, state]))
			continue
		var boss := unit as DemonBoss
		if boss == null:
			continue
		var act := [boss.pose, boss.move.id if boss.move != null else &"", boss.stage]
		if _acts.get(id) != act:
			_acts[id] = act
			_send_event(CoopProtocol.show.bind(["act", id] + act))


## How a boss holds its model against its body: it whirls, leans, leaps, sinks into the floor. A demon boss is moved by its
## own model on both sides. A regular unit only tells that it is gone from sight until it stands up again.
func _tell_bodies() -> void:
	for id: int in _units:
		var unit := _unit_at(id)
		if unit == null or unit.is_dead or unit is DemonBoss:
			continue
		var model := unit.get_node_or_null(^"Model") as Node3D
		if model == null:
			continue
		var body := [Vector3.ZERO, Vector3.ZERO, model.visible or not unit.is_reviving]
		if unit.is_boss():
			body = [model.rotation.snappedf(0.01), model.position.snappedf(0.01), model.visible]
		if _bodies.get(id, REST) != body:
			_bodies[id] = body
			_send_event(CoopProtocol.show.bind(["body", id] + body))
		if not unit.is_boss():
			continue
		if unit.has_method(&"pack_pieces"):
			var pieces: Array = unit.call(&"pack_pieces")
			if _pieces.get(id, []) != pieces:
				_pieces[id] = pieces
				_send_event(CoopProtocol.show.bind(["pieces", id, pieces]))
		var chains := []
		for child in unit.get_children():
			if &"anchor_color" in child and not (child.get(&"ends") as PackedVector3Array).is_empty() and not child.is_queued_for_deletion():
				var ends: PackedVector3Array = child.get(&"ends")
				chains.append([ends[0].snappedf(0.01), ends[1].snappedf(0.01), child.get(&"with_hook"), child.get(&"anchor_color")])
		if _acts.get(-id, []) != chains:
			_acts[-id] = chains
			_send_event(CoopProtocol.show.bind(["chains", id, chains]))


## A tree that stands sends no snapshot of its own, and a player's machine runs only what a snapshot has reached:
## without one of the moment the fight stood still, the players would stand after it has gone on here.
func _on_pause_changed(paused: bool) -> void:
	if not paused:
		for client: Dictionary in _peers.values():
			client["answered"] = false
		return
	# What this frame has put off is sent by then, so the snapshot goes after it.
	await get_tree().process_frame
	_send_snapshots(true)


## Whoever was filmed may stand somewhere else now: told before the fight's clock moves, or a player's machine would
## show it gliding there. Deferred: the stage has yet to put it there.
func _on_scene_finished() -> void:
	_send_snapshots.call_deferred(true)


## With to_all, a line that has fallen behind gets this one too.
func _send_snapshots(to_all := false) -> void:
	_send_losses()
	_tell_acts()
	_tell_bodies()
	_tell_cards()
	var bytes := _snapshot()
	for peer: int in _peers:
		var client: Dictionary = _peers[peer]
		if client["proxy"] == null:
			continue
		var sent: Array = client["sent_at"]
		# A line that no longer answers gets no more: what waits in it would only arrive old.
		if not to_all and sent.size() > UNACKED_MAX + ceili(float(client["rtt"]) * TICK_RATE / SNAPSHOT_EVERY):
			stats["skipped"] += 1
			# One now and then, so an answer that was lost does not stop it for good.
			if now - float(sent[-1]) < 1.0:
				continue
			sent.clear()
		sent.append(now)
		stats["snapshots"] += 1
		transport.send(peer, bytes)


func _snapshot() -> PackedByteArray:
	var heroes: Array[Dictionary] = []
	for hero in _heroes():
		heroes.append(hero.pose())
	var rows: Array[Dictionary] = []
	for id: int in _units:
		if is_instance_valid(_units[id]):
			rows.append(_pose_row(id))
	return CoopProtocol.snapshot(now, heroes, rows)


func _pose_row(id: int) -> Dictionary:
	var unit := _units[id]
	var row := body_row(unit, _clip_ids.get_or_add(Vector2i(_types[id], unit.model_number()), _index_clips(unit.anim_player)))
	row.merge({"id": id, "hp": unit.health.get_health_ratio(), "status": CoopPuppet.status_of(unit)})
	return row


## Where a unit is and what its body does, as CoopPuppet.show takes it; ids numbers its clips (_index_clips).
static func body_row(unit: Enemy, ids: Dictionary) -> Dictionary:
	var row := {"pos": unit.global_position, "yaw": unit.rotation.y, "clip": 255, "phase": 1.0, "speed": 1.0}
	if unit is DemonBoss:
		var boss := unit as DemonBoss
		row.merge({"pos": boss.global_position + Vector3.UP * boss.lift, "phase": boss.pose_wind, "speed": boss.pose_blow}, true)
	elif unit is DemonEnemy:
		row.merge(_act_of(unit as DemonEnemy), true)
	else:
		row.merge(clip_state(unit.anim_player, ids), true)
	return row


static func _act_of(unit: DemonEnemy) -> Dictionary:
	if unit.is_blowing():
		return {"clip": CoopProtocol.Act.BLOW, "phase": unit.blow_share()}
	if unit.is_casting():
		return {"clip": CoopProtocol.Act.CAST, "phase": clampf(1.0 - unit.cast_left / maxf(unit.demon().cast_time, 0.01), 0.0, 1.0)}
	if unit.current_state == Enums.EnemyState.ATTACK and not unit.is_attacking_active:
		return {"clip": CoopProtocol.Act.SWING, "phase": clampf(unit.attack_windup_timer / maxf(unit._get_attack_windup(), 0.05), 0.0, 1.0)}
	return {"clip": CoopProtocol.Act.NONE, "phase": 0.0}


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
	if run != null:
		# What changed since the last one was sent.
		_send_world(run.get_world_state(_heroes()))
		run.process_mode = PROCESS_MODE_DISABLED
		_bury_dead()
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
	report["strayed"] = _heroes().map(func(hero: CoopHeroProxy) -> int: return hero.strayed)
	report["memory_mb"] = OS.get_static_memory_usage() / 1048576.0
	if run != null:
		report["run"] = run.get_report()
	print("[coop server] RESULT ", JSON.stringify(report))
	if out_path != "":
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report))
