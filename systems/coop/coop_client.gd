class_name CoopClient
extends Node3D
## Co-op as a player runs it: this player's own commander in a real run (CoopGuestRun) or on the practice
## ground, the other players as CoopAllies and the server's units as puppets. Units are shown a little in the past
## (CoopClock.render_time), and swings and shots at this commander are judged at the moment they are
## seen here, against where the commander stands now. See systems/coop/README.md.
##
## Arguments after "--": --service=http://host:port (another room service than GameConfig's), or straight into a
## room without one: --connect=ws://host:port  --name=A  --code=ROOM  --bot  --delay=MS (each way)  --loss=PERCENT
## --out=PATH (write what was measured as JSON when the server ends the fight, then quit)
## --cut=SECONDS (for tests: the line breaks once, that long into the fight)
## --party=N (with --bot: it starts the run of its room once so many are in, two by default)
## --shots=FOLDER (with --bot: a picture of the screen every few seconds)

signal state_changed
## The run is about to be built.
signal entering
## The loading card is over everything: what stood there before the run can go.
signal covered

## OPENING: with a place in a room whose server is still starting. WAITING: in the room, until everybody has loaded
## the map and its owner lets them into the run. BROKEN: the line of a run broke; the run waits
## here while the client tries to get back in. OVER: the run has ended or this player has left it; the line is closed
## and what is on screen stays only until the next scene.
enum State { IDLE, CONNECTING, WAITING, PLAYING, LOST, BROKEN, OVER, OPENING }

const COMMANDER := preload("res://entities/commander/commander.tscn")
const ARROW := preload("res://entities/projectile/enemy_projectile.tscn")
const GATHER := preload("res://levels/coop/gather/coop_gather.tscn")
const HERO_EVERY := 3
const PING_FAST := 0.2
const PING_SLOW := 1.0
## A swing or shot due longer ago than this, as after a hidden tab, is not judged any more.
const TOO_LATE := 0.3
## Seconds a unit that has died is still known by its number, for a move of a passive card that was on its way to it.
const FALLEN_KEPT := 1.0
const SNAPSHOTS_KEPT := 40
const HEAVY_SWING := 0.6
const AIM_AHEAD := 5.0
const JUMP_DISTANCE := 0.5
## After a stall the shown moment catches up this much faster than time, and jumps when further behind.
const CATCH_UP := 0.15
const CATCH_UP_MAX := 0.75
## Seconds the fight stands still at its end before both sides are compared: hits on their way settle.
const SETTLE := 1.0
## Seconds without a packet after which the server counts as gone.
const SERVER_GONE := 10.0
const RETRY_EVERY := 3.0
## Seconds between two looks whether the room has opened, how many in a row may get no answer, and between two
## reports of how much is loaded.
const KNOCK_EVERY := 1.0
const DEAF_MAX := 3
const LOADED_EVERY := 0.2
const NOTHING_MEASURED := {"frames": 0, "starved": 0, "jumps": 0, "late_events": 0, "gaps": 0, "swings_at_me": 0, "swings_hit": 0,
	"swings_dodged": 0, "swings_outside": 0, "swings_too_late": 0, "swing_shown_error_max": 0.0, "shots": 0, "hits_sent": 0,
	"damage_taken": 0, "falls": 0, "blows": 0, "blows_outside": 0, "breaks": 0, "jumps_of": {}, "clock_error_max": 0.0, "buffer_max": 0.0}

var transport := CoopTransport.new()
var rooms := CoopRooms.new()
var loader := CoopLoader.new()
## The place the room service gave out, {ticket, code, name, public, map, owner, mine, open, place, party}; empty
## when connected without it.
var place := {}
## Slot -> {name, in}: who the service says has a place and the server has not named yet; "in" once it was in.
var _expected: Dictionary = {}
## Slot of whoever the service names first, which makes it their room; -1 when it has not said.
var _first_slot := -1
## The run being played; null on the practice ground and outside a fight.
var run: CoopGuestRun = null
var clock := CoopClock.new()
var state := State.IDLE
## Why the last try ended, for the screen.
var problem := ""
var player_name := ""
var room_code := ""
var _url := ""
var _ticket := 0
var _broken_for := 0.0
var _retry_in := 0.0
var slot := -1
## Slot of the player whose room this is.
var owner_slot := -1
var is_owner: bool:
	get: return slot >= 0 and slot == owner_slot
var _seed := 0
## The map of the room (CoopMaps.ALL).
var map: StringName = CoopMaps.ALL[0]
## How much of the map the server and the others have loaded, 0 to 1.
var server_load := 0.0
var _loads := {}
var _pings_told := {}
var _has_begun := false
## This player was in the room before the run began, and leaves the tavern with the others.
var _saw_wait := false
var _knock_in := 0.0
var _is_knocking := false
var _deaf := 0
var _loaded_told := -1.0
var _loaded_in := 0.0
var _is_entering := false
## The line broke behind the loading card: dealt with once the card is off, for the card still draws the run.
var _broke_entering := false
var _wave_in := 0.0
var _is_leaving := false
var commander: CharacterBody3D
## The other players who are in, by slot.
var allies: Dictionary[int, CoopAlly] = {}
## The units the other players' swords called up.
var _hosts := CoopHostCopies.new()
var names := {}
## Who was in when the word came that the run is over. It is shown a little later, and by then the first may have left.
var _names_at_end := {}
var kills := {}
var units: Dictionary[int, CoopPuppet] = {}
## Number -> [unit that has just died, seconds it is still known].
var _fallen: Dictionary[int, Array] = {}
var out_path := ""
var is_bot := false
var bot_party := 2
var shots_path := ""
var _cut_at := -1.0

var _snapshots: Array[Dictionary] = []
## Events still ahead of the shown moment, in order.
var _events: Array[Dictionary] = []
var _last_seq := -1
var _swings: Dictionary[int, Dictionary] = {}
var _hero_clips: Dictionary = {}
var _relay := CoopRelay.new()
var _ping_left := 0.0
## Just come into a run, or back into it: the next word of where it stands says whether the room stands.
var _is_new_here := false
var _pings := 0
var _middle := Vector3.ZERO
var _practice: Node = null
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
	add_child(rooms)
	# On the way into a room this is a page of the menu, also when the scene was opened by itself. Deferred, after
	# GameState has looked at which scene it is.
	(func() -> void:
		if run == null:
			GameState.current = GameState.AppState.MAIN_MENU).call_deferred()
	add_child(_hosts)
	add_child(_relay)
	_relay.unit_of = func(id: int) -> Node: return units[id].enemy if units.has(id) else null
	transport.opened.connect(func() -> void: transport.send(CoopTransport.SERVER, CoopProtocol.hello(player_name, room_code, _ticket)))
	transport.closed.connect(_on_closed)
	transport.packet_received.connect(func(_peer: int, bytes: PackedByteArray) -> void: _on_packet(bytes))
	# Loaded while the player types; what only the map of the room needs comes after it.
	add_child(loader)
	loader.want(CoopMaps.ALL[0])
	player_name = tr("coop.default_name")
	EventBus.commander_revived.connect(_on_revived)
	EventBus.commander_died.connect(func() -> void: stats["falls"] += 1)
	var url := ""
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		var value := parts[1] if parts.size() > 1 else ""
		match parts[0]:
			"connect": url = value
			"service": rooms.url = value
			"name": player_name = value
			"code": room_code = value
			"bot": is_bot = true
			"party": bot_party = clampi(int(value), 1, CoopServer.PLAYERS_MAX)
			"delay": transport.fake_delay = maxf(0.0, float(value)) / 1000.0
			"loss": transport.fake_loss = clampf(float(value) / 100.0, 0.0, 0.5)
			"out": out_path = value
			"shots": shots_path = value
			"cut": _cut_at = float(value)
	if url != "":
		# Once the level has been drawn, so its loading does not eat into the handshake.
		for i in 3:
			await get_tree().process_frame
		connect_to(url)


func connect_to(url: String) -> void:
	_clear()
	place = {}
	_url = url
	_connect()


func _connect() -> void:
	_ticket = randi() | 1
	_set_state(State.CONNECTING)
	if transport.join(_url) != OK:
		_lose(tr("coop.bad_address"))


## Into the room the service found. A new one is there at once for the player, while its server still starts.
func enter(p_place: Dictionary) -> void:
	_clear()
	place = p_place
	player_name = str(place["name"])
	map = CoopMaps.clean(StringName(str(place.get("map", ""))))
	loader.want(map)
	_url = rooms.play_url(str(place["ticket"]))
	var party: Array = place.get("party", [])
	_expect_all(party)
	_note_first(party)
	_knock_in = KNOCK_EVERY
	_deaf = 0
	if place.get("open", true):
		_connect()
	else:
		_set_state(State.OPENING)


## On the page of a room, before its run.
func is_in_room() -> bool:
	return state in [State.OPENING, State.WAITING] or (state == State.CONNECTING and not place.is_empty())


## Slot -> name of everybody to show on the page of the room: who the server has named, and who the service knows of.
func party_shown() -> Dictionary:
	var party := {}
	for of: int in _expected:
		party[of] = _expected[of]["name"]
	party.merge(names, true)
	return party


## This player's slot, also before the server has said it.
func slot_shown() -> int:
	return slot if slot >= 0 else int(place.get("place", 0))


## Whose room the page shows it to be. The server only knows of those who have reached it, so while the first of the
## party is still on the way the service is believed.
func owner_shown() -> int:
	if _first_slot >= 0 and (_expected.has(_first_slot) or owner_slot < 0):
		return _first_slot
	return owner_slot if owner_slot >= 0 else CoopServer.NO_TARGET


## Everybody the service names, and this player whatever it says.
func _expect_all(party: Array) -> void:
	_expected = {}
	for row: Dictionary in party:
		_expected[int(row["place"])] = {"name": str(row["name"]), "in": bool(row["in"])}
	if not _expected.has(slot_shown()):
		_expected[slot_shown()] = {"name": player_name, "in": false}


## Once the line is open the server says who is in: from the service only who is new and not in yet, and who is gone.
func _expect_newcomers(party: Array) -> void:
	var places := {}
	for row: Dictionary in party:
		var of := int(row["place"])
		places[of] = true
		if not row["in"] and not names.has(of):
			_expected[of] = {"name": str(row["name"]), "in": false}
	for of: int in _expected.keys():
		if not places.has(of) and of != slot_shown():
			_expected.erase(of)


func _note_first(party: Array) -> void:
	if not party.is_empty():
		_first_slot = int(party[0]["place"])
	elif place.get("mine", false):
		_first_slot = slot_shown()


## The server's names have come: who it names is not waited for, nor who had got in and is not among them.
func _forget_named() -> void:
	# The first of the party has just reached the server: the owner it named while they were on the way is out of
	# date until it says again, right after this.
	if _expected.has(_first_slot) and names.has(_first_slot):
		owner_slot = -1
	for of: int in _expected.keys():
		if names.has(of) or _expected[of]["in"]:
			_expected.erase(of)


## How much of the map each player has loaded: slot -> 0 to 1. One's own is known without the server.
func loads() -> Dictionary:
	var all := _loads.duplicate()
	if slot >= 0:
		all[slot] = loader.share()
	return all


## Milliseconds of a trip to the server and back: slot -> ping, without those not known yet. One's own is measured here.
func pings() -> Dictionary:
	var all := _pings_told.duplicate()
	if slot >= 0:
		all[slot] = roundi(clock.rtt * 1000.0)
	return all


## Whether the run could begin now.
func is_all_loaded() -> bool:
	var all := loads()
	return state == State.WAITING and server_load >= 1.0 and names.keys().all(func(of: int) -> bool: return all.get(of, 0.0) >= 1.0)


## Asks the service about the room: until its server has started, and then who else has a place in it.
func _knock(delta: float) -> void:
	_knock_in -= delta
	if _knock_in > 0.0 or _is_knocking or place.is_empty():
		return
	# With everybody in and the server ready there is nothing left to ask about.
	if state == State.WAITING and server_load >= 1.0 and _expected.is_empty():
		return
	_knock_in = KNOCK_EVERY
	_is_knocking = true
	var ticket: String = place["ticket"]
	var answer := await rooms.resume(ticket)
	_is_knocking = false
	# Left, or gone into another room meanwhile.
	if not is_in_room() or place.get("ticket") != ticket:
		return
	var party: Array = answer["data"].get("party", []) if answer["ok"] else []
	# Once the line is open, the line itself tells when the room is gone.
	if state != State.OPENING:
		if answer["ok"]:
			_expect_newcomers(party)
			_note_first(party)
			state_changed.emit()
		return
	_deaf = _deaf + 1 if answer["error"] == CoopRooms.OFFLINE else 0
	if answer["ok"]:
		_expect_all(party)
		_note_first(party)
		state_changed.emit()
	if answer["ok"] and answer["data"].get("open", true):
		_connect()
	elif answer["error"] == &"GONE":
		_lose(tr("coop.err_open"))
	elif _deaf >= DEAF_MAX:
		_lose(tr("coop.err_offline"))


## Tells the room and the page how much of the map is here.
func _tell_loaded(delta: float) -> void:
	_loaded_in -= delta
	var share := loader.share()
	if share == _loaded_told or (_loaded_in > 0.0 and share < 1.0):
		return
	_loaded_told = share
	_loaded_in = LOADED_EVERY
	if state == State.WAITING:
		ask(CoopProtocol.Ask.LOADED, share, &"", &"")
	state_changed.emit()


## Goes for good: the room does not keep the place.
func leave() -> void:
	if state in [State.OPENING, State.CONNECTING] and not place.is_empty():
		rooms.give_up(str(place["ticket"]))
	transport.close_with(CoopProtocol.leave())
	_clear()
	_set_state(State.IDLE)


## What this player asks of the server (CoopMode.ask).
func ask(what: int, number: float, text: StringName, other: StringName) -> void:
	transport.send(CoopTransport.SERVER, CoopProtocol.ask(what, number, text, other))


func _open_practice() -> void:
	_practice = (load(CoopServer.PRACTICE_LEVEL) as PackedScene).instantiate()
	add_child(_practice)
	_middle = CoopServer.fight_middle(_practice)
	# No Fortress to pay for a fall here.
	for fortress in get_tree().get_nodes_in_group(&"fortress"):
		fortress.remove_from_group(&"fortress")


func _open_run(run_seed: int) -> void:
	run = CoopGuestRun.new()
	run.stats = stats
	run.scenery.unit_of = _relay.unit_of
	run.scenery.hero_of = func(from: int) -> Node3D: return commander if from == slot else allies.get(from)
	add_child(run)
	GameState.current = GameState.AppState.RUN
	run.open(self, slot, run_seed, map)
	# Once everybody has heard that the run ended.
	run.over.connect(_on_run_over, CONNECT_DEFERRED)
	run.ally_cast.connect(func(from: int, skill_id: StringName, level: int, high: bool) -> void:
		if allies.has(from) and not allies[from].is_away:
			allies[from].fx.cast(skill_id, level, high))
	run.ally_cut.connect(func(from: int, skill_id: StringName, is_release: bool) -> void:
		if allies.has(from):
			allies[from].fx.cut(skill_id, is_release))
	run.ally_cards.connect(func(from: int, rows: Array) -> void:
		if allies.has(from):
			allies[from].fx.set_cards(rows))
	run.ally_card.connect(func(from: int, card: StringName, move: StringName, args: Array) -> void:
		if allies.has(from):
			_show_card_move(allies[from], card, move, args))
	run.ally_sword.connect(func(from: int, sword: StringName, move: StringName, args: Array, age: float, number: int) -> void:
		if not allies.has(from):
			return
		# A unit that came up stands on the field by itself, and outlives the fox.
		if move == &"come":
			_hosts.come(from, allies[from], args, age)
		else:
			allies[from].fx.sword_move(sword, move, args, age, number))
	commander = run.commander


## The window closes in the middle of a fight: that is leaving, not a broken line.
func _exit_tree() -> void:
	if state == State.PLAYING or state == State.WAITING:
		transport.close_at_exit(CoopProtocol.leave())


## Esc on the way in (ScreenManager asks the scene). False leaves the key to the run.
func go_back() -> bool:
	if state in [State.PLAYING, State.BROKEN, State.OVER] or _is_entering:
		return false
	if is_in_room():
		leave()
	elif not (%CoopHud as CoopHud).close_box():
		to_menu()
	return true


## The owner of the room lets everybody in it into the run.
func begin() -> void:
	if state == State.WAITING and is_owner:
		ask(CoopProtocol.Ask.BEGIN, 0.0, &"", &"")


## Whether a tower card is still in the pool the players share (CoopMode.may_draw).
func may_draw(card: StringName) -> bool:
	return run == null or run.may_draw(card)


## What the server means by a word of CoopMode.word_of, null for what is not here.
func node_of(word: Variant) -> Node:
	return run.scenery.unpack(word) as Node if run != null and typeof(run.scenery.unpack(word)) == TYPE_OBJECT else null


## Whether a wish reaches the server now. While the line is broken it would be lost, and with it what was paid for it
## (CoopMode.is_heard).
func is_heard() -> bool:
	return state == State.PLAYING and transport.is_open()


## The owner gives the run up, for everybody.
func abandon() -> void:
	if state == State.PLAYING and is_owner:
		ask(CoopProtocol.Ask.ABANDON, 0.0, &"", &"")


## Leaves whatever room this is in for the main menu. Out of a run nothing else comes on screen: it stands as it is
## until the menu is there. A map that is still loading gets its last part first (CoopLoader.stop).
func to_menu() -> void:
	if ScreenManager.is_fading() or _is_leaving:
		return
	_is_leaving = true
	await loader.stop()
	if not is_inside_tree():
		return
	if run != null:
		_close_run()
		run.process_mode = PROCESS_MODE_DISABLED
		GameState.current = GameState.AppState.MAIN_MENU
	else:
		leave()
	ScreenManager.change_scene(GameState.SCENES[GameState.AppState.MAIN_MENU])


## Everybody for the scene of a won run, by slot, so that every machine lines them up the same: {slot, name, is_dead}.
func party_at_end() -> Array[Dictionary]:
	var everybody: Dictionary = _names_at_end if not _names_at_end.is_empty() else names
	var slots: Array = everybody.keys()
	if not slot in slots:
		slots.append(slot)
	slots.sort()
	var party: Array[Dictionary] = []
	for of_slot: int in slots:
		var down := false
		if of_slot == slot:
			down = commander != null and commander.get(&"is_dead") == true
		elif allies.has(of_slot):
			down = allies[of_slot].is_dead
		party.append({"slot": of_slot, "name": everybody.get(of_slot, player_name), "is_dead": down})
	return party


## The end of the run: the foxes leaving the field if it is won, then the results as in any run.
func _on_run_over(end_type: StringName, summary: Dictionary) -> void:
	if out_path != "":
		return
	var party := party_at_end()
	_close_run()
	summary["coop"] = true
	if end_type == GameState.VICTORY:
		var gather := GATHER.instantiate() as CoopGather
		add_child(gather)
		await gather.play(party)
		if not is_inside_tree():
			return
	GameState.finish_run(end_type, summary)


## The place in the room is given up and the server is no longer followed; the world stays as it was last seen.
func _close_run() -> void:
	GameState.resume()
	transport.close_with(CoopProtocol.leave())
	# Nobody tells it what to do any more, and it must not start waves of its own.
	run.waves.process_mode = PROCESS_MODE_DISABLED
	CoopMode.finish()
	_set_state(State.OVER)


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
	if state == State.OVER:
		return
	if _is_entering and run != null:
		_broke_entering = true
		return
	if run != null and (state == State.PLAYING or state == State.BROKEN):
		_break_off()
		return
	if state in [State.CONNECTING, State.WAITING, State.PLAYING]:
		_lose(tr("coop.no_answer" if state == State.CONNECTING else "coop.lost_line"))


## The line is gone but the run is not: this player's gold, cards and level stay, and the place is kept.
func _break_off() -> void:
	if state != State.BROKEN:
		_broken_for = 0.0
	_retry_in = RETRY_EVERY
	transport.close()
	_forget_fight()
	_set_state(State.BROKEN)


func _try_again(delta: float) -> void:
	_broken_for += delta
	_retry_in -= delta
	if _broken_for > CoopServer.KEEP_PLACE:
		_lose(tr("coop.lost_line"))
	elif _retry_in <= 0.0:
		_retry_in = RETRY_EVERY
		transport.close()
		# A room that has gone looks like a broken line; only the service can tell them apart.
		if not place.is_empty() and (await rooms.resume(place["ticket"]))["error"] == &"GONE":
			if state == State.BROKEN:
				_lose(tr("coop.room_gone"))
			return
		if state == State.BROKEN:
			transport.join(_url)


## Drops the standing a boss called for, when the fight it stands in is left or has ended. The shot is put away at
## once, so that the view and the HUD are back before anything else takes them.
func _drop_standing() -> void:
	if is_inside_tree():
		for group: StringName in [StagedBoss.BREAK_STAGE, &"boss_entrance_stage"]:
			var stage := get_tree().get_first_node_in_group(group)
			if stage != null and stage.get(&"playing"):
				stage.call(&"stop")
	TimeManager.cancel_boss_intro()
	TimeManager.cancel_boss_scene()


## Everything that came over the line; the server sends it anew.
func _forget_fight() -> void:
	_drop_standing()
	_is_new_here = true
	for puppet: CoopPuppet in units.values():
		puppet.enemy.queue_free()
	units.clear()
	_fallen.clear()
	_snapshots.clear()
	_events.clear()
	_swings.clear()
	_last_seq = -1
	clock = CoopClock.new()
	_pings = 0
	_quiet = 0.0
	_shown = -1.0
	for ally: CoopAlly in allies.values():
		ally.queue_free()
	allies.clear()
	_hosts.clear()


func _clear() -> void:
	_forget_fight()
	_played = 0.0
	names = {}
	_names_at_end = {}
	_expected = {}
	_first_slot = -1
	kills = {}
	stats = NOTHING_MEASURED.duplicate(true)
	transport.bytes_in = 0
	transport.bytes_out = 0
	_settle_left = -1.0
	slot = -1
	owner_slot = -1
	server_load = 0.0
	_loads = {}
	_pings_told = {}
	_has_begun = false
	_saw_wait = false
	_loaded_told = -1.0
	if run != null:
		GameState.resume()
		# At once: its signals may not reach the next one.
		run.free()
		run = null
		commander = null
		GameState.current = GameState.AppState.MAIN_MENU
	elif commander != null:
		commander.queue_free()
		commander = null
	if _practice != null:
		_practice.free()
		_practice = null
	problem = ""


#region Packets
func _on_packet(bytes: PackedByteArray) -> void:
	_quiet = 0.0
	var packet := CoopProtocol.decode(bytes)
	if packet.is_empty():
		_lose(tr("coop.other_version"))
		return
	var kind: int = packet["kind"]
	if kind in CoopProtocol.EVENTS:
		if _last_seq >= 0 and packet["seq"] != (_last_seq + 1) & 0xFFFF:
			stats["gaps"] += 1
			transport.send(CoopTransport.SERVER, CoopProtocol.resync())
		_last_seq = packet["seq"]
		if kind == CoopProtocol.Kind.SIGNAL and packet["index"] == CoopRelay.SIGNALS.find(&"run_ended"):
			_names_at_end = names.duplicate()
		_events.append(packet)
		# A standing tree runs no frame of the fight: what is due by the moment on screen is run as it comes, so a
		# boss that comes in right after the word of it is there to be shown.
		if state == State.PLAYING and TimeManager.is_paused:
			_run_events(_shown)
		return
	match kind:
		CoopProtocol.Kind.WELCOME:
			_unix_zero = packet["unix_zero"]
			if run != null and run.run_seed == packet["seed"] and slot == packet["slot"]:
				clock.start(packet["now"])
				_set_state(State.PLAYING)
				run.lay_table_again()
				return
			if run != null:
				_lose(tr("coop.lost_place"))
				return
			slot = packet["slot"]
			_seed = packet["seed"]
			map = CoopMaps.clean(packet["map"])
			clock.start(packet["now"])
			if _seed != 0:
				loader.want(map)
				_loaded_told = -1.0
				_set_state(State.WAITING)
				return
			_open_practice()
			_spawn_commander()
			_quiet = 0.0
			_set_state(State.PLAYING)
		CoopProtocol.Kind.HOSTED:
			_hosts.hear(packet["slot"], packet["at"], packet["rows"])
		CoopProtocol.Kind.ROOM:
			owner_slot = packet["owner"]
			server_load = packet["server_load"] / 100.0
			_loads = packet["loads"]
			for of: int in _loads:
				_loads[of] /= 100.0
			_pings_told = packet["pings"]
			_has_begun = packet["begun"]
			_saw_wait = _saw_wait or not _has_begun
			state_changed.emit()
		CoopProtocol.Kind.REJECT:
			_lose(tr({CoopProtocol.Reject.FULL: "coop.full", CoopProtocol.Reject.CODE: "coop.wrong_code", CoopProtocol.Reject.OVER: "coop.room_gone"}.get(packet["reason"], "coop.other_version")))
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
			_forget_named()
			_meet_allies()
			_events.append(packet)
		CoopProtocol.Kind.WORLD:
			if run != null:
				run.follow(packet["state"])
				state_changed.emit()
				_stand_with_the_room(packet)


## Building the world takes seconds in which nothing moves, so the word that it is coming is on screen first.
func _enter_run() -> void:
	if _is_entering:
		return
	_is_entering = true
	if _saw_wait and not is_bot:
		await (%CoopHud as CoopHud).play_departure()
		# The line may have broken on the way out.
		if state != State.WAITING or not is_inside_tree():
			_is_entering = false
			return
	entering.emit()
	for i in 2:
		await get_tree().process_frame
	await ScreenManager.cover_run()
	covered.emit()
	if state == State.WAITING:
		_open_run(_seed)
		_ready_commander()
	# What this machine draws for the first time is drawn behind the card, not in the fight.
	await ScreenManager.uncover_run(RunLoader.scene_of(map) if run != null else "")
	_is_entering = false
	if state != State.WAITING or run == null:
		return
	# What came meanwhile is told again, from where the run stands now.
	_snapshots.clear()
	_events.clear()
	_last_seq = -1
	_quiet = 0.0
	_is_new_here = true
	_set_state(State.PLAYING)
	_meet_allies()
	transport.send(CoopTransport.SERVER, CoopProtocol.resync())
	if _broke_entering:
		_broke_entering = false
		_on_closed()


func send_hit(id: int, info: DamageInfo) -> void:
	stats["hits_sent"] += 1
	transport.send(CoopTransport.SERVER, CoopProtocol.hit(id, _shown, clock.server_now(), commander.global_position, info,
			PassiveRunner.cleanses_dead(get_tree())))


func send_effect(packet: PackedByteArray) -> void:
	transport.send(CoopTransport.SERVER, packet)


func send_cards(rows: Array) -> void:
	transport.send(CoopTransport.SERVER, CoopProtocol.cards(rows))


## Where the units this player's sword called up are (CoopHostShare).
func send_host(rows: Array) -> void:
	transport.send(CoopTransport.SERVER, CoopProtocol.host(rows))


## A passive card of this player does move (PassiveEffect.tell).
func tell_card(card: StringName, move: StringName, args: Array) -> void:
	# The server would take a packet for a card it has no place for as a broken one.
	if not CoopCards.is_told(card, move):
		return
	var types := CoopCards.types_of(card, move)
	var wire := args.duplicate()
	for i in types.size():
		if types[i] != TYPE_OBJECT:
			continue
		var puppet: CoopPuppet = (wire[i] as Enemy).net_link if is_instance_valid(wire[i]) else null
		# A unit the others do not have: there is nothing they could aim it at.
		if puppet == null and wire[i] != null:
			return
		wire[i] = puppet.id if puppet != null else 0
	transport.send(CoopTransport.SERVER, CoopProtocol.card_move(card, move, wire))


func send_taunt(id: int, seconds: float, lure: Variant) -> void:
	transport.send(CoopTransport.SERVER, CoopProtocol.taunt(id, seconds, lure))


func _send_pose(is_away := false) -> void:
	var player: AnimationPlayer = commander.get(&"_anim_player")
	if _hero_clips.is_empty():
		_hero_clips = CoopServer._index_clips(player)
	var clip := CoopServer.clip_state(player, _hero_clips)
	var flags := 0
	if commander.get(&"is_dodging"):
		flags |= CoopProtocol.HERO_DODGING
	if commander.call(&"_dodge_recovering"):
		flags |= CoopProtocol.HERO_RECOVERING
	if commander.get(&"is_dead"):
		flags |= CoopProtocol.HERO_DEAD
	if is_away or commander.call(&"is_in_town"):
		flags |= CoopProtocol.HERO_AWAY
	if commander.call(&"is_untouchable"):
		flags |= CoopProtocol.HERO_UNTOUCHABLE
	if commander.get(&"is_attacking"):
		flags |= CoopProtocol.HERO_SWINGING
	if commander.call(&"is_grabbed"):
		flags |= CoopProtocol.HERO_HELD
	var health: HealthComponent = commander.get(&"health")
	var facing: Vector3 = commander.call(&"model_facing")
	var aim: Vector3 = commander.get(&"aim_point")
	if not aim.is_finite():
		aim = commander.global_position + (commander.get(&"aim_dir") as Vector3) * AIM_AHEAD
	var pivot := commander.get_node_or_null(^"AimPivot") as Node3D
	var model := pivot.get_node_or_null(^"Model") as Node3D if pivot != null else null
	var weapon: WeaponData = commander.get(&"_equipped_weapon_data")
	transport.send(CoopTransport.SERVER, CoopProtocol.hero({
		"pos": commander.global_position, "velocity": commander.velocity, "yaw": atan2(facing.x, facing.z),
		"clip": clip.get("clip", 255), "phase": clip.get("phase", 1.0), "hp": health.hp, "max_hp": health.max_hp, "flags": flags,
		"aim": aim.clampf(-CoopProtocol.WORLD_LIMIT, CoopProtocol.WORLD_LIMIT),
		"lift": model.global_position - pivot.global_position if model != null else Vector3.ZERO,
		"weapon": maxi(0, CoopProtocol.WEAPONS.find(weapon.id)) if weapon != null else 0,
	}, _snapshots[-1]["at"] if not _snapshots.is_empty() else 0.0))
#endregion


#region The local commander and the others
func _spawn_commander() -> void:
	commander = COMMANDER.instantiate() as CharacterBody3D
	commander.position = _middle + Vector3(0.0, 0.0, -1.5 if slot == 0 else 1.5)
	add_child(commander)
	_ready_commander()


func _ready_commander() -> void:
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
	if commander == null or run != null:
		return
	(commander.get(&"town_state") as TownState).reset()
	# The buff of a fall is picked on a card this test does not show, and the server knows nothing of it.
	(commander.get(&"revive_state") as CommanderRevive).reset()
	commander.global_position = _middle


## One fox for each of the others who are in. Somebody new in a place that was free a moment ago gets a new one.
func _meet_allies() -> void:
	for other: int in allies.keys():
		if not names.has(other) or allies[other].player_name != names[other]:
			allies[other].queue_free()
			allies.erase(other)
	if commander != null:
		for other: int in names:
			if other != slot and not allies.has(other):
				var ally := CoopAlly.new()
				add_child(ally)
				ally.setup(other, names[other])
				allies[other] = ally
	state_changed.emit()
#endregion


func _physics_process(delta: float) -> void:
	if state == State.BROKEN:
		_try_again(delta)
	if is_in_room():
		_knock(delta)
		_tell_loaded(delta)
	if state != State.PLAYING and state != State.WAITING:
		return
	# In frames that ran, so a hidden tab does not count as silence of the server.
	_quiet += delta
	if _quiet > SERVER_GONE:
		_on_closed()
		return
	clock.tick(delta)
	_ping_left -= delta
	if _ping_left <= 0.0:
		_ping_left = PING_FAST if _pings < CoopClock.SAMPLES else PING_SLOW
		_pings += 1
		transport.send(CoopTransport.SERVER, CoopProtocol.ping(int(CoopClock.real_now() * 1000000.0), roundi(clock.rtt * 1000.0)))
	if state == State.WAITING:
		if is_bot and names.size() >= bot_party and is_all_loaded():
			begin()
		if run != null:
			# Behind the loading card: it is still there, though not on the field yet.
			_wave_in -= delta
			if _wave_in <= 0.0:
				_wave_in = PING_SLOW
				_send_pose(true)
			return
		# Who comes into a run that goes on loads the map first.
		if _has_begun and loader.is_done():
			_enter_run()
		return
	if Engine.get_physics_frames() % HERO_EVERY == 0:
		_send_pose()
	if _snapshots.is_empty():
		return
	_played += delta
	for id: int in _fallen.keys():
		_fallen[id][1] -= delta
		if _fallen[id][1] <= 0.0:
			_fallen.erase(id)
	if _cut_at >= 0.0 and _played > _cut_at:
		_cut_at = -1.0
		stats["breaks"] += 1
		_break_off()
		return
	_advance_shown(delta)
	_run_events(_shown)
	_show(_shown)
	_hosts.tick(_shown, delta, allies)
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
			var kind := puppet.enemy.scene_file_path.get_file().get_basename()
			stats["jumps_of"][kind] = int(stats["jumps_of"].get(kind, 0)) + 1
		puppet.set_meta(&"shown", true)
	var own_a := _pose_of(a, slot)
	var own_b := _pose_of(b, slot)
	if run != null and not own_a.is_empty() and not own_b.is_empty():
		run.keep_held((own_a["pos"] as Vector3).lerp(own_b["pos"], share), int(own_b["flags"]) & CoopProtocol.HERO_HELD != 0,
				get_physics_process_delta_time())
	for ally: CoopAlly in allies.values():
		var pose_a := _pose_of(a, ally.slot)
		var pose_b := _pose_of(b, ally.slot)
		if pose_b.is_empty():
			continue
		if pose_a.is_empty():
			pose_a = pose_b
		var pose := pose_a if share < 0.5 else pose_b
		# Between two marks of one clip the fox is told where the clip stands now and where it goes next.
		var mark := -1.0
		if pose_a["clip"] == pose_b["clip"] and pose_b["phase"] >= pose_a["phase"] and b["at"] > shown:
			pose = pose.duplicate()
			pose["phase"] = lerpf(pose_a["phase"], pose_b["phase"], share)
			mark = pose_b["phase"]
		ally.show_pose((pose_a["pos"] as Vector3).lerp(pose_b["pos"], share), lerp_angle(pose_a["yaw"], pose_b["yaw"], share),
				pose, mark, b["at"] - shown)


func _pose_of(snapshot: Dictionary, of_slot: int) -> Dictionary:
	for pose: Dictionary in snapshot["heroes"]:
		if pose["slot"] == of_slot:
			return pose
	return {}


func _add_unit(row: Dictionary) -> void:
	var unit := _copy_of(row)
	if unit != null and run != null:
		run.greet(unit)


## A unit of a full picture of the field stood before this player heard of it: it does not come out anew.
func _add_standing_unit(row: Dictionary) -> void:
	var unit := _copy_of(row)
	if unit != null and run != null:
		run.greet_standing(unit)


## The copy of a unit, not yet greeted; null when it is here already.
func _copy_of(row: Dictionary) -> Enemy:
	if units.has(row["id"]):
		return null
	_fallen.erase(row["id"])
	var unit := (load(CoopProtocol.UNIT_SCENES[row["type"]]) as PackedScene).instantiate() as Enemy
	unit.position = row["pos"]
	unit.rotation.y = row["yaw"]
	unit.spawn_wave = row["wave"]
	unit.reward_scale = row["pays"]
	var curse := int(row["look"]) / CoopProtocol.LOOK_CURSE
	if run != null and curse > 0 and curse <= run.waves.curse_cards.size():
		unit.apply_curse(run.waves.curse_cards[curse - 1])
	add_child(unit)
	if int(row["look"]) & CoopProtocol.LOOK_ELITE:
		unit.make_elite(1.0)
	unit.scale = Vector3.ONE * float(row["size"])
	var boss := unit as BossEnemy
	if boss != null:
		boss.scale_hp(float(row["max_hp"]) / maxf(1.0, boss.max_armor_hp + boss.max_core_hp))
		boss.take_over(row["armour"], row["hp"])
	unit.health.restore_state(float(row["hp"]) * int(row["max_hp"]), row["max_hp"], 0.0)
	var puppet := CoopPuppet.new()
	puppet.setup(unit, row["id"], self)
	units[row["id"]] = puppet
	return unit


func _remove_unit(id: int) -> CoopPuppet:
	_end_swing(id, true)
	var puppet := units[id]
	units.erase(id)
	return puppet


func _kill_unit(event: Dictionary) -> void:
	if not units.has(event["id"]):
		return
	var killer: int = event["killer"]
	kills[killer] = int(kills.get(killer, 0)) + 1
	var how := CoopProtocol.DEATHS[event["how"]]
	var puppet := _remove_unit(event["id"])
	_fallen[event["id"]] = [puppet.enemy, FALLEN_KEPT]
	puppet.die(how, how == &"HERO" and killer != slot, event["by_hero"])
	var ally: CoopAlly = allies.get(killer)
	if ally != null and how == &"HERO":
		ally.fx.on_kill()
	if killer == slot:
		EventBus.commander_enemy_killed.emit(commander, event["by_sword"])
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
				_add_standing_unit(row)
			for id: int in units.keys():
				if not alive.has(id):
					_remove_unit(id).enemy.queue_free()
		CoopProtocol.Kind.SPAWN:
			_add_unit(event["unit"])
		CoopProtocol.Kind.DEATH:
			_kill_unit(event)
		CoopProtocol.Kind.SWING:
			_begin_swing(event)
		CoopProtocol.Kind.SWING_LAND:
			_land_swing(event, late)
		CoopProtocol.Kind.SWING_CUT:
			_end_swing(event["id"], true)
		CoopProtocol.Kind.SHOT:
			_fly_shot(event, late)
		CoopProtocol.Kind.SIGNAL:
			if run != null and event["index"] < CoopRelay.SIGNALS.size():
				_run_signal(CoopRelay.SIGNALS[event["index"]], event, late)
		CoopProtocol.Kind.HITS:
			_show_hits(event["rows"])
		CoopProtocol.Kind.SHOW:
			# What cards a player holds and the phase a boss is in are how things stand, not moments that can pass. What a
			# sword left lies on the field too, and has lain so much longer by now.
			var what: Array = event["what"]
			var is_lying := str(what[0]) == "sword"
			if is_lying:
				what[5] = float(what[5]) + maxf(late, 0.0)
			# The same for what stands, told once to one who has just come in, whose machine may well stall then.
			var is_standing := str(what[0]) == "things_standing"
			if is_standing:
				for row: Array in what[1]:
					row[2] = float(row[2]) + maxf(late, 0.0)
			if run != null and str(what[0]) == "boss_break":
				_stand_for_break(what, event["at"])
			elif run != null and (late <= TOO_LATE or is_lying or is_standing or str(what[0]) in ["cards", "boss_phase"]):
				run.show(what)
		CoopProtocol.Kind.HURT:
			if run != null and event["target"] == slot and late <= TOO_LATE:
				run.take_hurt(event, units[event["id"]].enemy if units.has(event["id"]) else null)
		CoopProtocol.Kind.CONTROL:
			if run != null and event["target"] == slot and late <= TOO_LATE:
				run.take_control(event)
		CoopProtocol.Kind.END:
			_final_hp = event["hp"]
			_settle_left = SETTLE
			commander.process_mode = PROCESS_MODE_DISABLED


## A move of another player's passive card, with its units looked up here. One aimed at a unit this machine does not have
## is dropped.
func _show_card_move(ally: CoopAlly, card: StringName, move: StringName, args: Array) -> void:
	var types := CoopCards.types_of(card, move)
	var got := args.duplicate()
	for i in types.size():
		if types[i] != TYPE_OBJECT:
			continue
		if got[i] == 0:
			got[i] = null
			continue
		var unit := _unit_or_fallen(got[i])
		if unit == null:
			return
		got[i] = unit
	ally.fx.card_move(card, move, got)


func _unit_or_fallen(id: int) -> Enemy:
	if units.has(id):
		return units[id].enemy
	var kept: Array = _fallen.get(id, [])
	return kept[0] if not kept.is_empty() and is_instance_valid(kept[0]) else null


## Damage that did not start on this machine: another player's, a tower's, a fire's.
func _show_hits(rows: Array) -> void:
	for row: Dictionary in rows:
		if row["from"] == slot or not units.has(row["id"]):
			continue
		var ally: CoopAlly = allies.get(row["from"])
		units[row["id"]].show_hit(row, ally)
		if ally != null and row["flags"] & (CoopProtocol.HIT_SKILL | CoopProtocol.HIT_PASSIVE | CoopProtocol.HIT_WEAPON_EFFECT | CoopProtocol.HIT_DOT) == 0:
			ally.fx.strike(units[row["id"]].enemy)


func _run_signal(signal_name: StringName, event: Dictionary, late: float) -> void:
	# Before anybody hears of it, as on the server.
	if signal_name == &"state_changed" and event["args"][0] == &"BOSS_INTRO" and late <= TOO_LATE:
		_stand_for_intro()
	# The owner of the room may give the run up while it stands for a boss: how it ended is not kept waiting.
	if signal_name == &"run_ended" and TimeManager.standing_left() > 0.0:
		_drop_standing()
		_go_on()
	# The local run ends itself, with its own numbers.
	if signal_name != &"run_ended":
		_relay.replay(event["index"], event["args"])
	if run != null:
		run.on_signal(signal_name, event["args"])


## The whole room stands still while a boss comes in. The server does so for as long, and its clock with it.
func _stand_for_intro() -> void:
	# One who came in just as it began already stands for the rest of it (_stand_with_the_room): a second standing
	# would wait for the first, and the first for it.
	if TimeManager.standing_left() > 0.0:
		return
	TimeManager.begin_boss_intro()
	clock.hold(GameConfig.boss_intro_duration)
	if not TimeManager.boss_intro_finished.is_connected(_go_on):
		TimeManager.boss_intro_finished.connect(_go_on, CONNECT_ONE_SHOT)


## ["boss_break", unit, seconds, plan], sent at `at`: the room stands that long while a boss's armour gives way, and
## the shot of it is filmed here. With no seconds the break plays where the boss is. One whose word comes late stands
## for the rest of it, and much later than that the armour just goes.
func _stand_for_break(what: Array, at: float) -> void:
	var puppet: CoopPuppet = units.get(int(what[1]))
	var boss: StagedBoss = puppet.enemy as StagedBoss if puppet != null else null
	var length: float = what[2]
	if length <= 0.0:
		if boss != null:
			boss.drop_armour(false)
		return
	# Already standing for the rest of this one (_stand_with_the_room): the clock is held for just that.
	if TimeManager.standing_left() > 0.0:
		if boss != null:
			boss.drop_armour(true)
		return
	var missed := maxf(0.0, clock.render_time() - at)
	if missed < 0.1:
		missed = 0.0
	var left := length - missed
	clock.hold(length)
	if left > 0.0:
		TimeManager.begin_boss_scene(left)
		if not TimeManager.boss_scene_finished.is_connected(_go_on):
			TimeManager.boss_scene_finished.connect(_go_on, CONNECT_ONE_SHOT)
		var stage := get_tree().get_first_node_in_group(StagedBoss.BREAK_STAGE)
		if boss != null and stage != null and missed <= TOO_LATE:
			stage.call(&"show", boss, left, what[3])
			if stage.get(&"playing"):
				return
	else:
		_go_on()
	if boss != null:
		boss.drop_armour(true)


## Somebody who comes in, or back, while the room stands for a boss stands for the rest of it. Nothing is filmed.
func _stand_with_the_room(packet: Dictionary) -> void:
	if not _is_new_here or state != State.PLAYING:
		return
	_is_new_here = false
	var left: float = packet["state"].get("standing", 0.0)
	if left <= 0.0 or TimeManager.is_paused:
		return
	clock.start(packet["at"])
	clock.hold(left)
	TimeManager.begin_boss_scene(left)
	if not TimeManager.boss_scene_finished.is_connected(_go_on):
		TimeManager.boss_scene_finished.connect(_go_on, CONNECT_ONE_SHOT)
	# What came with the word is there for the standing, the units above all.
	_shown = packet["at"]
	_run_events(_shown)


## The server's clock runs again: a ping at once, to set ours by it.
func _go_on() -> void:
	clock.go_on()
	_ping_left = 0.0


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
	if run != null:
		report["run"] = run.get_report()
	print("[coop client] RESULT ", JSON.stringify(report))
	if out_path != "":
		var file := FileAccess.open(out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(report))
		get_tree().quit()
		return
	leave()
	problem = tr("coop.practice_over")
	_set_state(State.LOST)
