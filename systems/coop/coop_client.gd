class_name CoopClient
extends Node3D
## The co-op prototype as a player runs it: the first map with this player's own commander, the other
## player as a CoopAlly and the server's units as puppets. Units are shown a little in the past
## (CoopClock.render_time), and swings and shots at this commander are judged at the moment they are
## seen here, against where the commander stands now. See systems/coop/README.md.
##
## Arguments after "--": --connect=ws://host:port  --name=A  --bot  --delay=MS (each way)  --loss=PERCENT
## --out=PATH (write what was measured as JSON when the server ends the fight, then quit)

signal state_changed

enum State { IDLE, CONNECTING, PLAYING, LOST }

const COMMANDER := preload("res://entities/commander/commander.tscn")
const ARROW := preload("res://entities/projectile/enemy_projectile.tscn")
const HERO_EVERY := 3
const PING_FAST := 0.2
const PING_SLOW := 1.0
## A swing or shot due longer ago than this, as after a hidden tab, is not judged any more.
const TOO_LATE := 0.3
const SNAPSHOTS_KEPT := 40
const HEAVY_SWING := 0.6
const JUMP_DISTANCE := 0.5
## After a stall the shown moment catches up this much faster than time, and jumps when further behind.
const CATCH_UP := 0.15
const CATCH_UP_MAX := 0.75
## Seconds the fight stands still at its end before both sides are compared: hits on their way settle.
const SETTLE := 1.0
## Seconds without a packet after which the server counts as gone.
const SERVER_GONE := 10.0
const NOTHING_MEASURED := {"frames": 0, "starved": 0, "jumps": 0, "late_events": 0, "gaps": 0, "swings_at_me": 0, "swings_hit": 0,
	"swings_dodged": 0, "swings_outside": 0, "swings_too_late": 0, "swing_shown_error_max": 0.0, "shots": 0, "hits_sent": 0,
	"damage_taken": 0, "falls": 0, "clock_error_max": 0.0, "buffer_max": 0.0}

@export var level_path: NodePath = ^"Level"

var transport := CoopTransport.new()
var clock := CoopClock.new()
var state := State.IDLE
## Why the last try ended, for the screen.
var problem := ""
var player_name := "Cáo"
var slot := -1
var commander: CharacterBody3D
var ally: CoopAlly
var names := {}
var kills := {}
var units: Dictionary[int, CoopPuppet] = {}
var out_path := ""
var is_bot := false

var _snapshots: Array[Dictionary] = []
## Events still ahead of the shown moment, in order.
var _events: Array[Dictionary] = []
var _last_seq := -1
var _swings: Dictionary[int, Dictionary] = {}
var _hero_clips: Dictionary = {}
var _ping_left := 0.0
var _pings := 0
var _middle := Vector3.ZERO
var _played := 0.0
var _quiet := 0.0
var _unix_zero := 0.0
## The moment of the fight on screen: follows CoopClock.render_time without ever jumping in a stall.
var _shown := -1.0
var _final_hp: Dictionary = {}
var _settle_left := -1.0
var stats := NOTHING_MEASURED.duplicate()


func _ready() -> void:
	add_child(transport)
	transport.opened.connect(func() -> void: transport.send(CoopTransport.SERVER, CoopProtocol.hello(player_name)))
	transport.closed.connect(_on_closed)
	transport.packet_received.connect(func(_peer: int, bytes: PackedByteArray) -> void: _on_packet(bytes))
	_middle = CoopServer.fight_middle(get_node(level_path))
	# No Fortress to pay for a fall here: that belongs to the server, in a later step.
	for fortress in get_tree().get_nodes_in_group(&"fortress"):
		fortress.remove_from_group(&"fortress")
	EventBus.commander_revived.connect(_on_revived)
	EventBus.commander_died.connect(func() -> void: stats["falls"] += 1)
	var url := ""
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		var value := parts[1] if parts.size() > 1 else ""
		match parts[0]:
			"connect": url = value
			"name": player_name = value
			"bot": is_bot = true
			"delay": transport.fake_delay = maxf(0.0, float(value)) / 1000.0
			"loss": transport.fake_loss = clampf(float(value) / 100.0, 0.0, 0.5)
			"out": out_path = value
	if url != "":
		# Once the level has been drawn, so its loading does not eat into the handshake.
		for i in 3:
			await get_tree().process_frame
		connect_to(url)


func connect_to(url: String) -> void:
	_clear()
	_set_state(State.CONNECTING)
	if transport.join(url) != OK:
		_lose("Địa chỉ không hợp lệ")


func leave() -> void:
	transport.close()
	_clear()
	_set_state(State.IDLE)


func _set_state(new_state: State) -> void:
	state = new_state
	state_changed.emit()


func _lose(why: String) -> void:
	transport.close()
	_clear()
	problem = why
	_set_state(State.LOST)
	if out_path != "":
		printerr("[coop client] %s" % why)
		get_tree().quit(1)


func _on_closed() -> void:
	if state == State.CONNECTING or state == State.PLAYING:
		_lose("Mất kết nối với server" if state == State.PLAYING else "Không kết nối được tới server")


func _clear() -> void:
	for puppet: CoopPuppet in units.values():
		puppet.enemy.queue_free()
	units.clear()
	_snapshots.clear()
	_events.clear()
	_swings.clear()
	_last_seq = -1
	clock = CoopClock.new()
	_pings = 0
	_quiet = 0.0
	_played = 0.0
	_shown = -1.0
	names = {}
	kills = {}
	stats = NOTHING_MEASURED.duplicate()
	transport.bytes_in = 0
	transport.bytes_out = 0
	_settle_left = -1.0
	if ally != null:
		ally.queue_free()
		ally = null
	if commander != null:
		commander.queue_free()
		commander = null


#region Packets
func _on_packet(bytes: PackedByteArray) -> void:
	_quiet = 0.0
	var packet := CoopProtocol.decode(bytes)
	if packet.is_empty():
		_lose("Server gửi dữ liệu lạ, có thể khác phiên bản")
		return
	var kind: int = packet["kind"]
	if kind in CoopProtocol.EVENTS:
		if _last_seq >= 0 and packet["seq"] != (_last_seq + 1) & 0xFFFF:
			stats["gaps"] += 1
			transport.send(CoopTransport.SERVER, CoopProtocol.resync())
		_last_seq = packet["seq"]
		_events.append(packet)
		return
	match kind:
		CoopProtocol.Kind.WELCOME:
			slot = packet["slot"]
			_unix_zero = packet["unix_zero"]
			clock.start(packet["now"])
			_spawn_commander()
			_set_state(State.PLAYING)
		CoopProtocol.Kind.REJECT:
			_lose("Phòng đã đủ người" if packet["reason"] == CoopProtocol.Reject.FULL else "Khác phiên bản game với server")
		CoopProtocol.Kind.PONG:
			clock.on_pong(packet["sent"], packet["now"])
		CoopProtocol.Kind.SNAPSHOT:
			clock.on_snapshot(packet["at"])
			var by_id := {}
			for unit: Dictionary in packet["enemies"]:
				by_id[unit["id"]] = unit
			_snapshots.append({"at": packet["at"], "heroes": packet["heroes"], "units": by_id})
			if _snapshots.size() > SNAPSHOTS_KEPT:
				_snapshots.pop_front()
		CoopProtocol.Kind.FULL:
			_last_seq = packet["seq"]
			names = packet["names"]
			_meet_ally()
			_events.append(packet)


func send_hit(id: int, info: DamageInfo) -> void:
	stats["hits_sent"] += 1
	transport.send(CoopTransport.SERVER, CoopProtocol.hit(id, _shown, clock.server_now(), commander.global_position, info))


func send_taunt(id: int, seconds: float) -> void:
	transport.send(CoopTransport.SERVER, CoopProtocol.taunt(id, seconds))


func _send_pose() -> void:
	var player: AnimationPlayer = commander.get(&"_anim_player")
	if _hero_clips.is_empty():
		_hero_clips = CoopServer._index_clips(player)
	var clip := CoopServer.clip_state(player, _hero_clips)
	var flags := 0
	if commander.get(&"is_dodging"):
		flags |= CoopProtocol.HERO_DODGING
	if commander.get(&"is_dead"):
		flags |= CoopProtocol.HERO_DEAD
	if commander.call(&"is_in_town"):
		flags |= CoopProtocol.HERO_AWAY
	if commander.call(&"is_untouchable"):
		flags |= CoopProtocol.HERO_UNTOUCHABLE
	var health: HealthComponent = commander.get(&"health")
	var facing: Vector3 = commander.call(&"model_facing")
	transport.send(CoopTransport.SERVER, CoopProtocol.hero({
		"pos": commander.global_position, "velocity": commander.velocity, "yaw": atan2(facing.x, facing.z),
		"clip": clip.get("clip", 255), "phase": clip.get("phase", 1.0), "hp": health.hp, "max_hp": health.max_hp, "flags": flags,
	}, _snapshots[-1]["at"] if not _snapshots.is_empty() else 0.0))
#endregion


#region The local commander and the other one
func _spawn_commander() -> void:
	commander = COMMANDER.instantiate() as CharacterBody3D
	commander.position = _middle + Vector3(0.0, 0.0, -1.5 if slot == 0 else 1.5)
	add_child(commander)
	CoopAlly.paint(commander, slot)
	_hero_clips = {}
	var health: HealthComponent = commander.get(&"health")
	health.damaged.connect(func(amount: int, _info: DamageInfo) -> void: stats["damage_taken"] += amount)
	if is_bot:
		var bot := CoopBot.new()
		bot.client = self
		add_child(bot)


## A fall ends in the quarter, as in the game; here the fight goes on at once.
func _on_revived() -> void:
	if commander == null:
		return
	(commander.get(&"town_state") as TownState).reset()
	# The buff of a fall is picked on a card this test does not show, and the server knows nothing of it.
	(commander.get(&"revive_state") as CommanderRevive).reset()
	commander.global_position = _middle


func _meet_ally() -> void:
	var other := names.keys().filter(func(s: int) -> bool: return s != slot)
	if other.is_empty():
		if ally != null:
			ally.queue_free()
			ally = null
	elif ally == null:
		ally = CoopAlly.new()
		add_child(ally)
		ally.setup(other[0], names[other[0]])
	state_changed.emit()
#endregion


func _physics_process(delta: float) -> void:
	if state != State.PLAYING:
		return
	# In frames that ran, so a hidden tab does not count as silence of the server.
	_quiet += delta
	if _quiet > SERVER_GONE:
		_lose("Mất kết nối với server")
		return
	clock.tick(delta)
	_ping_left -= delta
	if _ping_left <= 0.0:
		_ping_left = PING_FAST if _pings < CoopClock.SAMPLES else PING_SLOW
		_pings += 1
		transport.send(CoopTransport.SERVER, CoopProtocol.ping(int(CoopClock.real_now() * 1000000.0)))
	if Engine.get_physics_frames() % HERO_EVERY == 0:
		_send_pose()
	if _snapshots.is_empty():
		return
	_played += delta
	_advance_shown(delta)
	_run_events(_shown)
	_show(_shown)
	_follow_swings(_shown)
	if _settle_left > 0.0:
		_settle_left -= delta
		if _settle_left <= 0.0:
			_finish(_final_hp)
			return
	if _played > 3.0:
		stats["buffer_max"] = maxf(stats["buffer_max"], clock.buffer)
		# Only means something when both run on one machine.
		stats["clock_error_max"] = maxf(stats["clock_error_max"],
				absf(clock.server_now() - (Time.get_unix_time_from_system() - _unix_zero)))


## When snapshots stop coming the fight on screen waits for them instead of leaping ahead: units,
## swings and shots all hold together, and then run a little faster until they are back in time.
func _advance_shown(delta: float) -> void:
	var wanted := clock.render_time()
	var newest: float = _snapshots[-1]["at"]
	# Never past what has arrived: events there would all count as too late.
	if _shown < 0.0 or absf(wanted - _shown) > CATCH_UP_MAX:
		_shown = minf(wanted, newest)
	var next := move_toward(_shown + delta, wanted, CATCH_UP * delta)
	if next > newest:
		stats["starved"] += int(_played > 3.0)
		next = maxf(_shown, newest)
	_shown = next


#region Showing the server's units
func _show(shown: float) -> void:
	stats["frames"] += int(_played > 3.0)
	while _snapshots.size() > 2 and _snapshots[1]["at"] <= shown:
		_snapshots.pop_front()
	var a := _snapshots[0]
	var b := _snapshots[1] if _snapshots.size() > 1 else a
	var share := clampf(inverse_lerp(a["at"], b["at"], shown), 0.0, 1.0) if b["at"] > a["at"] else 1.0
	for id: int in units:
		var from: Variant = a["units"].get(id)
		var to: Variant = b["units"].get(id, from)
		if to == null:
			continue
		if from == null:
			from = to
		var puppet := units[id]
		var before := puppet.enemy.global_position
		var pos: Vector3 = (from["pos"] as Vector3).lerp(to["pos"], share)
		puppet.show(pos, lerp_angle(from["yaw"], to["yaw"], share), from if share < 0.5 else to)
		if puppet.has_meta(&"shown") and before.distance_to(pos) > JUMP_DISTANCE:
			stats["jumps"] += 1
		puppet.set_meta(&"shown", true)
	if ally == null:
		return
	var pose_a := _pose_of(a, ally.slot)
	var pose_b := _pose_of(b, ally.slot)
	if not pose_b.is_empty():
		if pose_a.is_empty():
			pose_a = pose_b
		ally.show_pose((pose_a["pos"] as Vector3).lerp(pose_b["pos"], share), lerp_angle(pose_a["yaw"], pose_b["yaw"], share),
				pose_a if share < 0.5 else pose_b)


func _pose_of(snapshot: Dictionary, of_slot: int) -> Dictionary:
	for pose: Dictionary in snapshot["heroes"]:
		if pose["slot"] == of_slot:
			return pose
	return {}


func _add_unit(row: Dictionary) -> void:
	if units.has(row["id"]):
		return
	var unit := (load(CoopProtocol.UNIT_SCENES[row["type"]]) as PackedScene).instantiate() as Enemy
	unit.position = row["pos"]
	unit.rotation.y = row["yaw"]
	add_child(unit)
	var puppet := CoopPuppet.new()
	puppet.setup(unit, row["id"], self)
	units[row["id"]] = puppet


func _remove_unit(id: int, dies: bool) -> void:
	_end_swing(id, true)
	var puppet := units[id]
	units.erase(id)
	if dies:
		puppet.die()
	else:
		puppet.enemy.queue_free()
#endregion


#region Events
func _run_events(shown: float) -> void:
	while not _events.is_empty() and _events[0]["at"] <= shown:
		var event: Dictionary = _events.pop_front()
		var late: float = shown - event["at"]
		if late > 0.05 and _played > 3.0:
			stats["late_events"] += 1
		_run_event(event, late)


func _run_event(event: Dictionary, late: float) -> void:
	match event["kind"]:
		CoopProtocol.Kind.FULL:
			var alive := {}
			for row: Dictionary in event["units"]:
				alive[row["id"]] = true
				_add_unit(row)
			for id: int in units.keys():
				if not alive.has(id):
					_remove_unit(id, false)
		CoopProtocol.Kind.SPAWN:
			_add_unit(event["unit"])
		CoopProtocol.Kind.DEATH:
			if units.has(event["id"]):
				_remove_unit(event["id"], true)
				kills[event["killer"]] = int(kills.get(event["killer"], 0)) + 1
		CoopProtocol.Kind.SWING:
			_begin_swing(event)
		CoopProtocol.Kind.SWING_LAND:
			_land_swing(event, late)
		CoopProtocol.Kind.SWING_CUT:
			_end_swing(event["id"], true)
		CoopProtocol.Kind.SHOT:
			_fly_shot(event, late)
		CoopProtocol.Kind.END:
			_final_hp = event["hp"]
			_settle_left = SETTLE
			commander.process_mode = PROCESS_MODE_DISABLED


func _begin_swing(event: Dictionary) -> void:
	var id: int = event["id"]
	if not units.has(id):
		return
	_end_swing(id, true)
	var unit := units[id].enemy
	var swing := {"at": event["at"], "from": unit.global_position, "mark": unit.global_position, "windup": event["windup"],
		"since": CoopClock.real_now(), "marked": event["target"] == slot or event["windup"] >= HEAVY_SWING}
	_swings[id] = swing
	if swing["marked"]:
		EventBus.melee_telegraph_started.emit(Enemy.SWING_MARK, swing["mark"], unit._facing(), event["reach"], event["arc"], 0.0, event["windup"])


## The cone goes with a unit that is pushed; the unit's own step forward is already part of it.
func _follow_swings(shown: float) -> void:
	for id: int in _swings:
		var swing := _swings[id]
		if not swing["marked"] or not units.has(id):
			continue
		var unit := units[id].enemy
		var facing := unit._facing()
		var step := clampf((unit.global_position - swing["from"]).dot(facing), 0.0, GameConfig.enemy_attack_lunge)
		var mark := unit.global_position - facing * step
		EventBus.telegraph_updated.emit(Enemy.SWING_MARK, swing["mark"], mark, minf(shown - swing["at"], swing["windup"]))
		swing["mark"] = mark


func _end_swing(id: int, cut: bool) -> void:
	if not _swings.has(id):
		return
	if cut and _swings[id]["marked"]:
		EventBus.telegraph_cancelled.emit(Enemy.SWING_MARK, _swings[id]["mark"])
	_swings.erase(id)


## The same test as Enemy._execute_melee_strike, with the unit as shown and the commander as it stands.
func _land_swing(event: Dictionary, late: float) -> void:
	var id: int = event["id"]
	if not units.has(id):
		return
	var unit := units[id].enemy
	unit._sound_attack(&"enemy_swing")
	if event["target"] == slot and _swings.has(id) and _played > 3.0:
		var seen: float = CoopClock.real_now() - _swings[id]["since"]
		stats["swing_shown_error_max"] = maxf(stats["swing_shown_error_max"], _swings[id]["windup"] - seen)
	_end_swing(id, false)
	if event["target"] != slot:
		return
	stats["swings_at_me"] += 1
	if late > TOO_LATE:
		stats["swings_too_late"] += 1
		return
	var gap := commander.global_position - unit.global_position
	gap.y = 0.0
	var inside := swing_covers(gap, unit._facing(), event["reach"], event["arc"])
	var health: HealthComponent = commander.get(&"health")
	var before := health.hp
	if inside:
		commander.call(&"take_damage", DamageInfo.new(event["damage"], event["damage_type"], unit, event["knockback"],
				gap.normalized() if gap.length_squared() > 0.001 else Vector3.FORWARD))
	var was_hit := health.hp < before
	stats["swings_hit" if was_hit else ("swings_dodged" if inside else "swings_outside")] += 1
	transport.send(CoopTransport.SERVER, CoopProtocol.swing_result(id, was_hit))


## gap: flat way from the unit to the commander.
static func swing_covers(gap: Vector3, facing: Vector3, reach: float, arc_deg: float) -> bool:
	if gap.length() > reach:
		return false
	return gap.length_squared() < 0.0001 or facing.angle_to(gap.normalized()) <= deg_to_rad(arc_deg) * 0.5


func _fly_shot(event: Dictionary, late: float) -> void:
	stats["shots"] += 1
	if late > TOO_LATE:
		return
	var archer: Enemy = units[event["id"]].enemy if units.has(event["id"]) else null
	var arrow := ARROW.instantiate() as Projectile
	add_child(arrow)
	arrow.launch(event["from"], event["to"], event["damage"], archer, event["damage_type"], true, 2.5,
			commander if event["target"] == slot else null, event["speed"])
	# Also when the archer is gone: an arrow of the enemy never hurts the enemy.
	arrow.source_is_enemy = true
	if archer != null:
		archer._sound_attack(&"enemy_bow")
#endregion


## The server stopped the fight: compares what stands here with what it says stands there.
func _finish(hp: Dictionary) -> void:
	var wrong := 0
	for id: int in hp:
		if not units.has(id) or absf(units[id].enemy.health.get_health_ratio() - hp[id]) > 0.03:
			wrong += 1
	for id: int in units:
		if not hp.has(id):
			wrong += 1
	var report := stats.duplicate()
	report.merge({"slot": slot, "units_wrong": wrong, "units": units.size(), "rtt_ms": clock.rtt * 1000.0,
		"kb_per_second_in": transport.bytes_in / 1024.0 / maxf(_played, 0.1),
		"kb_per_second_out": transport.bytes_out / 1024.0 / maxf(_played, 0.1), "seconds": _played, "kills": kills})
	print("[coop client] RESULT ", JSON.stringify(report))
	if out_path != "":
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report))
		get_tree().quit()
		return
	leave()
	problem = "Trận thử đã kết thúc"
	_set_state(State.LOST)
