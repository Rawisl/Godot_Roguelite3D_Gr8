extends Node
## The people of the fortress quarter on the real arena: every spot can be stood on and reached,
## nobody walks out of the town or through a box, only a few come out and the cast changes from run
## to run, every line in every file can be said, nothing is heard twice in a run, the stalls still
## find their own buildings, and in a real run the people can be talked to.

const SAVE := "user://test_town_talk.cfg"

class MemorySaveRepository extends SaveRepository:
	var stored: Dictionary = {}
	func has_data() -> bool: return not stored.is_empty()
	func load_data() -> Dictionary:
		last_error = OK if has_data() else ERR_FILE_NOT_FOUND
		return stored.duplicate(true)
	func save_data(envelope: Dictionary) -> Error:
		stored = envelope.duplicate(true)
		last_error = OK
		return OK


var passes := 0
var fails := 0


func _ready() -> void:
	DirAccess.remove_absolute(SAVE)
	SaveManager.set_repository(MemorySaveRepository.new())
	SaveManager.load_save()
	var level := (load("res://levels/arena/arena_level.tscn") as PackedScene).instantiate()
	var cast := level.get_node(^"TownArea/Townsfolk") as Townsfolk
	cast.cast_seed = 11
	cast.garrison = &"off_duty"
	add_child(level)
	await get_tree().process_frame
	var area := TownArea.find(get_tree())
	var town := area.get_node(^"Townsfolk") as Townsfolk
	town.set_process(false)
	var chat := town.find_children("*", "TownChat", false, false)[0] as TownChat
	var chatter := town.find_children("*", "TownChatter", false, false)[0] as TownChatter
	chatter.set_process(false)
	chat.talk = TownTalk.new(SAVE)
	chatter.talk = chat.talk

	check(town.has_node(^"keeper"), "the shopkeeper is behind her counter")
	_test_cast(town)
	_test_casts_differ(area)
	_test_spots(town.paths, area)
	_test_wandering(town, area)
	_test_scenes(area)
	_test_notice(town)
	_test_looks(town)
	_test_keeper_reach(town, area)
	_test_deck()
	await _test_files(town)
	await _test_chatter(town, area, chatter)
	_test_hails(town, chatter)
	await _test_conversation(town, chat)
	await _test_pat(town, chat)
	_test_sack(area, level.find_child("Fortress", true, false) as Node3D)

	check(area.clamp_point(Vector3(-50, 0, -12)).is_equal_approx(Vector3(-50, 0, -12)),
			"the commander can stand on the market lot")
	check(not area.clamp_point(Vector3(-50, 0, 6)).is_equal_approx(Vector3(-50, 0, 6)),
			"the houses south of the main street stay out of reach")
	for stall: Marker3D in [area.shop_point, area.smithy_point]:
		var building := TownMarkers.building_at(stall.global_position, get_tree())
		check(building != null and not building.is_in_group(Townsfolk.MESH_GROUP),
				"%s finds a building, not a person" % stall.name)

	level.free()
	await _test_camp()
	await _test_real_run()

	DirAccess.remove_absolute(SAVE)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func check(condition: bool, label: String) -> void:
	if condition:
		passes += 1
		print("[PASS] %s" % label)
	else:
		fails += 1
		print("[FAIL] %s" % label)


func _test_cast(town: Townsfolk) -> void:
	var clips: Array[StringName] = [&"Idle_A", &"Interact", &"Walking_A", &"Sit_Floor_Down", &"Sit_Floor_StandUp",
			&"Cheering", &"Melee_Block", &"Ranged_Bow_Idle", &"Ranged_Bow_Draw", &"Ranged_Bow_Aiming_Idle",
			&"Ranged_Bow_Release"]
	clips.append_array(TownDrill.ATTACKS)
	for spot: StringName in Townsfolk.SPOTS:
		clips.append(Townsfolk.SPOTS[spot][2])
	var lost := clips.filter(func(c: StringName) -> bool: return not town.people[0].anim.has_animation(c))
	check(lost.is_empty(), "every clip the town plays was baked %s" % [lost])


func _town_of(area: TownArea, seed_value: int, garrison: StringName = &"") -> Townsfolk:
	var town := Townsfolk.new()
	town.cast_seed = seed_value
	town.garrison = garrison
	area.add_child(town)
	town.set_process(false)
	(town.find_children("*", "TownChatter", false, false)[0] as TownChatter).set_process(false)
	return town


## The camp in the Ice Abyss, on the real cave level: its own people, soldiers for the most part and
## fewer than in the fortress quarter, on ground they can walk.
func _test_camp() -> void:
	var level := (load("res://levels/cave/cave_level.tscn") as PackedScene).instantiate()
	add_child(level)
	await get_tree().process_frame
	await get_tree().process_frame
	var area := level.get_node(^"TownArea") as TownArea
	var town := area.get_node(^"Townsfolk") as Townsfolk
	town.set_process(false)
	var chatter := town.find_children("*", "TownChatter", false, false)[0] as TownChatter
	chatter.set_process(false)
	var chat := town.find_children("*", "TownChat", false, false)[0] as TownChat
	check(town is CaveFolk, "the camp has people of its own")

	var soldiers := town.people.filter(func(p: Townsperson) -> bool: return p.group == &"soldier").size()
	check(town.people.size() == 7 and soldiers == 6 and town.people.all(func(p: Townsperson) -> bool: return not p.child),
			"seven of them, six soldiers, no children (%d, %d)" % [town.people.size(), soldiers])
	check(town.has_node(^"keeper") and level.find_children("*", "Node3D", true, false).filter(
			func(n: Node) -> bool: return n.scene_file_path.ends_with("shopkeeper.glb")).size() == 1,
			"one shopkeeper, and she is one of them")

	var spots: Array = []
	for spot: StringName in CaveFolk.CAVE_SPOTS:
		spots.append([spot, CaveFolk.CAVE_SPOTS[spot][0]])
		if not town.people[0].anim.has_animation(CaveFolk.CAVE_SPOTS[spot][2]):
			spots.append(["no clip " + spot, Vector2.ZERO])
	for post: Array in CaveFolk.CAVE_GATE_POSTS:
		spots.append(["gate", post[0]])
	for at: Vector2 in CaveFolk.CAVE_SPAR_POSTS + CaveFolk.CAVE_BOW_POSTS:
		spots.append(["drill", at])
	var bad := spots.filter(func(s: Array) -> bool:
		var at: Vector2 = s[1]
		return not (town.paths.is_free(at) and town.paths.is_open(at)) \
				or town.paths.path(Vector2(-27.0, 0.0), at).is_empty() \
				or area.stall_at(Vector3(at.x, 0, at.y)) != TownArea.STALL_NONE)
	check(bad.is_empty(), "every spot can be stood on, reached and talked at %s" % [bad.map(func(s: Array) -> String: return str(s[0]))])
	var stray := 0
	for round_of: Array in CaveFolk.CAVE_ROUNDS:
		for i in round_of.size():
			if not town.paths.is_free(round_of[i]) \
					or town.paths.path(round_of[i], round_of[(i + 1) % round_of.size()]).is_empty():
				stray += 1
	check(stray == 0, "and every round can be walked")
	for seed_value in 30:
		var other := CaveFolk.new()
		other.cast_seed = seed_value + 1
		area.add_child(other)
		other.set_process(false)
		(other.find_children("*", "TownChatter", false, false)[0] as TownChatter).set_process(false)
		var names := {}
		for person in other.people:
			names[person.display_name] = true
		if other.people.size() != 7 or names.size() != 7:
			bad.append(seed_value + 1)
		other.free()
	check(bad.is_empty(), "thirty casts, each of seven different people")

	var walked_in_box := false
	for tick in 1500:
		town.step(0.2, Vector2.INF)
		for person in town.people:
			walked_in_box = walked_in_box or _too_close(area, person.ground_position())
	check(not walked_in_box, "five minutes of walking and nobody goes through anything")

	_test_keeper_reach(town, area)
	await _test_files(town)
	chat.talk = TownTalk.new(SAVE)
	chatter.talk = chat.talk
	chatter.hear_all = true
	var chats := 0
	var current := -1
	for tick in 4000:
		town.step(0.15, Vector2.INF)
		chatter.step(0.15, Vector2.INF)
		if not chatter.pair.is_empty() and chatter._walker == null and not chatter.is_talking():
			await get_tree().process_frame
		if chatter.is_talking() and chatter._line == 0 and hash(chatter._serial) != current:
			chats += 1
			current = hash(chatter._serial)
	check(chats >= 14, "the camp talks among itself (%d chats)" % chats)

	var commander := get_tree().get_first_node_in_group(&"commander")
	check(commander != null and area.get_node(^"Obstacles").get_child_count() > 10, "the camp's walls are known")
	level.free()


## The town sacked with its own people and enemies standing where the battle left them.
func _test_sack(area: TownArea, model: Node3D) -> void:
	var town := _town_of(area, 7, &"patrol")
	var enemies: Array[Node] = []
	for i in 6:
		var enemy := (load(TownSack.UNITS % "grunt") as PackedScene).instantiate() as Node3D
		add_child(enemy)
		enemy.global_position = model.global_transform * Vector3(4.0 + i, 0.0, -5.0 + i * 2.0)
		enemies.append(enemy)
	var sack := TownSack.new()
	add_child(sack)
	var hidden := func(point: Vector3) -> bool: return (model.global_transform.affine_inverse() * point).x < 30.0
	var before := {}
	for person in town.people:
		before[person] = person.global_position
	sack.setup(model, area, town, enemies, Vector3.INF, hidden)
	check(town.visible and town.people.all(func(p: Townsperson) -> bool: return p.global_position == before[p]),
			"the sack starts with everyone where they were")
	check(sack.defenders.size() == 4 and sack.civilians.size() == town.people.size() - 4, "soldiers and townsfolk told apart")
	check(sack.raiders.filter(func(r: SackActor) -> bool: return r.node in enemies).size() == enemies.size(),
			"the battle's own enemies are the raiders")
	sack.alarm()
	check(sack.raiders.size() == TownSack.LEAST, "topped up to a band")
	var late := sack.raiders.filter(func(r: SackActor) -> bool: return not r.node in enemies)
	check(late.all(func(r: SackActor) -> bool: return not hidden.call(r.node.global_position)),
			"the extra ones start where the camera is not looking")

	var everyone: Array[SackActor] = []
	everyone.append_array(sack.raiders)
	everyone.append_array(sack.defenders)
	everyone.append_array(sack.civilians)
	var jump := 0.0
	var through := true
	var last := everyone.map(func(a: SackActor) -> Vector3: return a.node.global_position)
	for frame in 420:
		if frame == 42:
			sack.breach()
		sack.advance(1.0 / 30.0)
		for i in everyone.size():
			var at: Vector3 = everyone[i].node.global_position
			jump = maxf(jump, at.distance_to(last[i]))
			last[i] = at
		for raider in sack.raiders:
			var local := model.global_transform.affine_inverse() * raider.node.global_position
			through = through and (local.x > 0.0 or local.x < -4.5 or absf(local.z) <= 2.2)
	check(jump < 0.7, "nobody ever jumps (furthest in one step %.2f m)" % jump)
	check(through, "raiders come in by the gate")
	check(sack.defenders.all(func(a: SackActor) -> bool: return a.down), "every soldier is struck down")
	check(sack.defenders.all(func(a: SackActor) -> bool:
		return String(a.anim.current_animation) in ["Death_A", "Death_B", "Hit_B", ""]), "and stays down")
	var crying := sack.civilians.filter(func(a: SackActor) -> bool:
		return String(a.anim.current_animation).begins_with("Grieve_") and not a.busy())
	check(crying.size() == sack.civilians.size(), "every one of the townsfolk ends in tears (%d of %d)"
			% [crying.size(), sack.civilians.size()])
	var closest := INF
	var widest := 0.0
	for i in sack.civilians.size():
		var at: Vector3 = sack.civilians[i].node.global_position
		check(town.paths.is_open(Vector2(at.x, at.z)), "a place on open ground %s" % at.snappedf(0.1))
		for j in range(i + 1, sack.civilians.size()):
			var apart: float = at.distance_to(sack.civilians[j].node.global_position)
			closest = minf(closest, apart)
			widest = maxf(widest, apart)
	check(closest > 0.5 and widest > 8.0, "each in a place of their own (nearest %.1f, furthest %.1f)" % [closest, widest])
	sack.free()
	for enemy in enemies:
		enemy.free()
	town.free()


func _test_casts_differ(area: TownArea) -> void:
	var casts: Array[String] = []
	var colours := {}
	var garrisons := {}
	var everyone := {}
	var crowded: Array = []
	var bunched := 0
	for seed_value in 40:
		var other := _town_of(area, seed_value + 1)
		var soldiers := other.people.filter(func(p: Townsperson) -> bool: return p.group == &"soldier").size()
		var talkers := other.people.filter(func(p: Townsperson) -> bool: return p.talkable).size()
		var names := {}
		for person in other.people:
			names[person.display_name] = true
			everyone[person.display_name] = true
		if other.people.size() > 10 or soldiers > 4 or talkers < 5 or names.size() != other.people.size():
			crowded.append("%d: %d people, %d soldiers, %d to talk to" % [seed_value + 1, other.people.size(),
					soldiers, talkers])
		var standing := other.people.filter(func(p: Townsperson) -> bool: return p.role == &"wander")
		for i in standing.size():
			for j in range(i + 1, standing.size()):
				if standing[i].ground_position().distance_to(standing[j].ground_position()) < 3.0:
					bunched += 1
		casts.append(str(other.people.map(func(p: Townsperson) -> String: return "%s %s" % [p.display_name, p.look])))
		colours[other.company] = true
		garrisons[other.garrison] = garrisons.get(other.garrison, 0) + 1
		other.free()
	var again := _town_of(area, 1)
	check(str(again.people.map(func(p: Townsperson) -> String: return "%s %s" % [p.display_name, p.look])) == casts[0],
			"a seed brings the same town back")
	again.free()
	check(crowded.is_empty(), "a few people, few of them soldiers, some to talk to %s" % [crowded.slice(0, 4)])
	check(bunched <= 8, "who stand apart from each other (%d close pairs in forty towns)" % bunched)
	var distinct := {}
	for cast in casts:
		distinct[cast] = true
	check(distinct.size() == casts.size(), "and every other seed another town")
	check(colours.size() == TownLooks.COMPANY.size() and garrisons.size() == Townsfolk.GARRISON.size(),
			"the garrison changes colour and what it is up to %s" % [garrisons])
	check(everyone.size() > 40, "with different people (%d names in forty runs)" % everyone.size())


func _test_spots(paths: TownPaths, area: TownArea) -> void:
	var points: Dictionary = {}
	var in_stall: Array = []
	for spot: StringName in Townsfolk.SPOTS:
		var at: Vector2 = Townsfolk.SPOTS[spot][0]
		points[String(spot)] = at
		if area.stall_at(Vector3(at.x, 0, at.y)) != TownArea.STALL_NONE:
			in_stall.append(spot)
	check(in_stall.is_empty(), "nobody stands where E would open a stall instead %s" % [in_stall])
	var posts: Array = Townsfolk.SPAR_POSTS + Townsfolk.BOW_POSTS
	for post: Array in Townsfolk.GATE_POSTS:
		posts.append(post[0])
	for i in posts.size():
		points["post%d" % i] = posts[i]
	for i in Townsfolk.ROUNDS.size():
		for j in Townsfolk.ROUNDS[i].size():
			points["round%d.%d" % [i, j]] = Townsfolk.ROUNDS[i][j]
	var blocked: Array = []
	var unreachable: Array = []
	for name: String in points:
		var at: Vector2 = points[name]
		if not paths.is_free(at):
			blocked.append(name)
		for other: String in points:
			var to: Vector2 = points[other]
			if name != other:
				var route := paths.path(at, to)
				if route.is_empty() or route[route.size() - 1].distance_to(to) > 0.1:
					unreachable.append("%s>%s" % [name, other])
	check(blocked.is_empty(), "every spot, post and patrol turn is free ground %s" % [blocked])
	check(unreachable.is_empty(), "and can be reached from every other %s" % [unreachable.slice(0, 6)])


## Five minutes of town life in 20 steps a second.
func _test_wandering(town: Townsfolk, area: TownArea) -> void:
	var strayed: Array = []
	var visited: Dictionary = {}
	for tick in 6000:
		town.step(0.05, Vector2.INF)
		for person in town.people:
			if _too_close(area, person.ground_position()) and not strayed.has(person.id):
				strayed.append(person.id)
			if person.role == &"wander":
				visited.get_or_add(person.id, {})[person.claim()] = true
	check(strayed.is_empty(), "nobody leaves the town or brushes into a box %s" % [strayed])
	var homebodies := town.people.filter(func(p: Townsperson) -> bool:
		return p.role == &"wander" and visited[p.id].size() < 2)
	check(homebodies.is_empty(), "everyone free to wander gets about")


## A patrol and a drill come out on some runs only: each in a town of its own.
func _test_scenes(area: TownArea) -> void:
	var town := _town_of(area, 5, &"patrol")
	var strayed := false
	var nearest := INF
	var furthest := 0.0
	var walked := 0.0
	var last := town.patrol.leader.ground_position()
	for tick in 6000:
		town.step(0.05, Vector2.INF)
		var lead := town.patrol.leader.ground_position()
		walked += lead.distance_to(last)
		last = lead
		strayed = strayed or _too_close(area, lead) or _too_close(area, town.patrol.follower.ground_position())
		if tick > 200:
			var gap := town.patrol.follower.ground_position().distance_to(lead)
			nearest = minf(nearest, gap)
			furthest = maxf(furthest, gap)
	check(walked > 150.0 and not strayed, "the patrol keeps going round (%.0f m)" % walked)
	check(furthest < TownPatrol.GAP + 0.1 and nearest > 0.4,
			"the second soldier keeps a step behind (%.1f to %.1f m)" % [nearest, furthest])
	town.free()

	var arms := {}
	for seed_value in 12:
		town = _town_of(area, seed_value + 1, &"drill")
		if not arms.has(town.drill.bows):
			var drilled := {}
			for tick in 600:
				town.step(0.05, Vector2.INF)
				for soldier in town.drill.pair:
					drilled[soldier.anim.current_animation] = true
			arms[town.drill.bows] = drilled.size()
		town.free()
	check(arms.size() == 2 and arms.values().all(func(count: int) -> bool: return count >= 2),
			"recruits practise with swords or with bows %s" % [arms])


## The shopkeeper can be talked to from somewhere that is not also a stall's.
func _test_keeper_reach(town: Townsfolk, area: TownArea) -> void:
	var chat := town.find_children("*", "TownChat", false, false)[0] as TownChat
	var keeper := town.get_node(^"keeper") as Node3D
	var spots := 0
	for x in range(-30, 31):
		for z in range(-30, 31):
			var at := Vector2(keeper.position.x + x * 0.1, keeper.position.z + z * 0.1)
			if not _too_close(area, at) and area.stall_at(Vector3(at.x, 0, at.y)) == TownArea.STALL_NONE \
					and chat.nearest(at) == keeper:
				spots += 1
	check(spots > 20, "the shopkeeper can be talked to away from the stall (%d spots)" % spots)


func _test_deck() -> void:
	const PATH := "user://test_town_deck.cfg"
	DirAccess.remove_absolute(PATH)
	var books: Array = [["t", PackedStringArray(["hello_1", "chat_1", "chat_2", "chat_3", "tre_chat_1",
			"gia_chat_1", "busy_1", "busy_2", "war_1", "clean_1", "clean_2", "clean_3", "revived_1"])]]
	var talk := TownTalk.new(PATH)
	var x := func() -> String: return talk.pick(&"x", &"tre", false, books).get("cue", "")
	check(x.call() == "hello_1", "a first meeting opens with hello")
	var heard: Array = [x.call()]
	check(x.call().begins_with("busy_"), "after two talks a wave, only a brush-off")
	for round_number in 3:
		talk.new_round()
		talk.combat = false
		heard.append(x.call())
	heard.sort()
	check(heard == ["chat_1", "chat_2", "chat_3", "tre_chat_1"],
			"no small talk comes twice, and another's temper is never borrowed %s" % [heard])
	talk.new_round()
	talk.combat = false
	check(x.call().begins_with("busy_"), "with nothing new left, a brush-off instead of a repeat")

	talk.new_round()
	talk.combat = false
	talk.tell("clean")
	var tellers: Array = []
	# The shared greeting has been used, so their first word goes straight to the news.
	for name: StringName in [&"a", &"b", &"c"]:
		tellers.append(String(talk.pick(name, &"", false, books).get("cue", "")).get_slice("_", 0))
	check(tellers.count("clean") == TownTalk.TELLERS, "news is brought up by two, not by everyone %s" % [tellers])
	var own: Array = [["d", PackedStringArray(["hello_1", "chat_1", "war_1", "revived_1"])]]
	talk.tell("revived")
	var d := func() -> String: return talk.pick(&"d", &"", true, own).get("cue", "")
	check(d.call().begins_with("hello"), "a regular greets the first time")
	check(d.call() == "revived_1", "then news comes before small talk")
	talk.combat = true
	check(d.call() == "war_1", "a wave leaves only war talk")
	var again := TownTalk.new(PATH)
	check(not String(again.pick(&"d", &"", true, own).cue).begins_with("hello"),
			"a regular remembers the commander next run")

	DirAccess.remove_absolute(PATH)
	var pool: Array = [["u", PackedStringArray(["chat_1", "chat_2", "chat_3", "chat_4"])]]
	var first := TownTalk.new(PATH)
	var told: Array = [first.pick(&"y", &"", false, pool).cue, first.pick(&"y", &"", false, pool).cue]
	var next := TownTalk.new(PATH)
	var fresh: Array = [next.pick(&"y", &"", false, pool).cue, next.pick(&"y", &"", false, pool).cue]
	check(fresh.all(func(c: String) -> bool: return not c in told),
			"the next run starts with what was not heard %s then %s" % [told, fresh])
	DirAccess.remove_absolute(PATH)


## Every cue of every file runs to its end, whatever is answered, with every name filled in.
func _test_files(town: Townsfolk) -> void:
	var cave := town is CaveFolk
	var named: Dictionary = {String(town.keeper_book): Townsfolk.KEEPER_NAME}
	var cast: Array = town.regulars + town.kids + [CaveFolk.SERGEANT if cave else Townsfolk.VETERAN]
	for entry: Dictionary in cast:
		named[String(entry.get("book", entry.id))] = entry.name
	var speaker: Townsperson = town.people.filter(func(p: Townsperson) -> bool: return p.book == town.soldier_book)[0]
	var words := town.words_for(speaker)
	words.merge({"a": "Lính A", "b": "Lính B", "atoi": "tui", "btoi": "em", "Atoi": "Tui", "Btoi": "Em"})
	check(town.words_for(null).keys() == town.words_for(speaker).keys(), "the keeper has every name too")

	var broken: Array = []
	var thin: Array = []
	var talks := 0
	var soldier_book := String(town.soldier_book)
	var files: Array = named.keys() + [soldier_book, town.chatter_book]
	if not cave:
		files.append_array(["folk", "child"])
	for id: String in files:
		var resource := load(TownChat.DIALOGUE % id) as DialogueResource
		var voices: Array = [named.get(id, speaker.display_name), TownChat.COMMANDER_NAME]
		if id == town.chatter_book:
			voices = ["A", "B"]
		var kinds: Dictionary = {}
		for cue in resource.get_cues():
			talks += 1
			var parts := cue.split("_")
			var kind := parts[parts.size() - 2]
			var who := "_".join(parts.slice(0, parts.size() - 2))
			kinds["%s:%s" % [who, kind]] = kinds.get("%s:%s" % [who, kind], 0) + 1
			var queue: Array = [cue]
			var steps := 0
			while not queue.is_empty() and steps < 40:
				steps += 1
				var line: DialogueLine = await resource.get_next_dialogue_line(queue.pop_back(), [words])
				if line == null:
					continue
				var text := line.text
				for response in line.responses:
					text += response.text
				if not line.character in voices or text.contains("{{") or text.contains("[["):
					broken.append("%s %s: %s: %s" % [id, cue, line.character, text])
				if line.responses.is_empty():
					queue.append(line.next_id)
				for response in line.responses:
					queue.append(response.next_id)
			if steps >= 40:
				broken.append("%s %s never ends" % [id, cue])
		var wanted: Dictionary = {}
		if named.has(id):
			wanted = {":hello": 1, ":chat": 7, ":war": 2, ":low": 1, ":boss": 1, ":revived": 1, ":rare": 1, ":busy": 2}
		elif id == town.chatter_book:
			wanted = {"post:chat": 6, "drill:chat": 6, "patrol:chat": 8, "ss:chat": 14, "sf:chat": 8, "ff:chat": 8,
					"sc:chat": 6, "fc:chat": 6, "cc:chat": 8}
			if cave:
				# One civilian and no children: fewer kinds of pair to write for.
				wanted = {"post:chat": 6, "drill:chat": 4, "patrol:chat": 7, "ss:chat": 10, "sf:chat": 8}
			for key: String in kinds:
				var pair := key.get_slice(":", 0)
				var ids := pair.split("_")
				var known := func(who: String) -> bool: return named.has("cave_" + who if cave else who)
				if not pair in ["post", "drill", "patrol", "ss", "sf", "ff", "sc", "fc", "cc"] \
						and not (ids.size() == 2 and known.call(ids[0]) and known.call(ids[1])):
					broken.append("chatter has a pair nobody makes: " + pair)
		else:
			for news in TownTalk.NEWS:
				# No weather gets down into the abyss.
				if not (cave and news in TownTalk.WEATHERS.values()):
					wanted[":" + news] = 1
			wanted.merge({":chat": 10, ":war": 2, ":busy": 5}, true)
			var tempers: Array = []
			if id == soldier_book:
				tempers = town.tempers.keys()
			elif id == "folk":
				tempers = Townsfolk.TRADES.keys()
			for temper: StringName in tempers:
				wanted["%s:hello" % temper] = 2
				wanted["%s:chat" % temper] = 6
		for key: String in wanted:
			if kinds.get(key, 0) < wanted[key]:
				thin.append("%s %s %d/%d" % [id, key, kinds.get(key, 0), wanted[key]])
	check(broken.is_empty(), "every talk runs to its end in the right voice %s" % [broken.slice(0, 5)])
	check(thin.is_empty(), "no one runs short of anything %s" % [thin])
	var plenty := 150 if cave else 450
	check(talks > plenty, "and there is plenty of it (%d talks)" % talks)


## Ten minutes of the town chatting among itself.
func _test_chatter(town: Townsfolk, area: TownArea, chatter: TownChatter) -> void:
	chatter.hear_all = true
	var said: Array[String] = []
	var speakers := {}
	var visits := 0
	var strayed := false
	var current := -1
	var walking := false
	var chats := 0
	for tick in 4000:
		town.step(0.15, Vector2.INF)
		chatter.step(0.15, Vector2.INF)
		if chatter._walker != null and not walking:
			visits += 1
		walking = chatter._walker != null
		if not chatter.pair.is_empty() and chatter._walker == null and not chatter.is_talking():
			await get_tree().process_frame
		if chatter.is_talking() and chatter._line >= 0:
			var line := hash([chatter._serial, chatter._line])
			if line != current:
				if chatter._line == 0:
					chats += 1
				current = line
				said.append(chatter.board.text)
				speakers[chatter.board.speaker] = true
		for person in town.people:
			strayed = strayed or _too_close(area, person.ground_position())
	# Ten simulated minutes: a chat at least every twenty-five seconds.
	check(chats >= 20 and speakers.size() >= 6,
			"the town talks among itself (%d chats, %d lines, %d people)" % [chats, said.size(), speakers.size()])
	check(visits > 5, "some walk over to do it (%d visits)" % visits)
	check(not strayed, "and keep clear of the walls on the way")
	# Short answers such as "Đi!" turn up in more than one talk; whole lines must not.
	var long_repeats := said.filter(func(l: String) -> bool: return l.length() > 24 and said.count(l) > 1)
	check(long_repeats.is_empty(), "no line of chatter is heard twice %s" % [long_repeats.slice(0, 4)])

	chatter.stop()
	chatter._wait = 100000.0
	for tick in 800:
		town.step(0.05, Vector2.INF)
	var away := town.people.filter(func(p: Townsperson) -> bool: return p.attend != Vector2.INF or p._away)
	check(away.is_empty(), "everyone goes back to their own business")

	var pair := town.people
	chatter.pair = [pair[0], pair[1]]
	pair[0].attend = pair[1].ground_position()
	chatter.drop(pair[0])
	check(chatter.pair.is_empty() and pair[0].attend == Vector2.INF, "a word with the commander ends a chat")
	chatter.hear_all = false


## Soldiers who cannot be talked to greet the commander in passing.
func _test_hails(town: Townsfolk, chatter: TownChatter) -> void:
	chatter.hear_all = true
	chatter.stop()
	chatter._wait = 100000.0
	chatter.step(TownChatter.HAIL_REST * 2.0, Vector2.INF)
	var guard: Townsperson = town.people.filter(func(p: Townsperson) -> bool: return p.role == &"post")[0]
	var beside := guard.ground_position() + Vector2(0, 0.9 if guard.position.z < 0 else -0.9)
	chatter.step(0.05, beside)
	check(chatter.hail.speaker == guard.display_name and not chatter.hail.text.is_empty(),
			"a guard hails the commander (%s)" % chatter.hail.text)
	var first := chatter.hail.text
	chatter.hail.text = ""
	chatter.step(5.0, Vector2.INF)
	chatter.step(0.05, beside)
	check(chatter.hail.text.is_empty(), "but not every time it passes")
	chatter.step(TownChatter.HAIL_REST, Vector2.INF)
	chatter.step(0.05, beside)
	check(chatter.hail.text != first and not chatter.hail.text.is_empty(), "and in other words later")
	chatter.hear_all = false


func _test_conversation(town: Townsfolk, chat: TownChat) -> void:
	chat.talk = TownTalk.new(SAVE)
	var input := CommanderInput.new()
	add_child(input)
	Input.action_press(&"move_right")
	check(input.get_move_vector() != Vector2.ZERO, "the commander walks before the talk")
	var silent: Array = []
	var everyone: Array = []
	everyone.append_array(town.people.filter(func(p: Townsperson) -> bool: return p.talkable))
	everyone.append(town.get_node(^"keeper"))
	for who: Node3D in everyone:
		chat.open(who)
		await get_tree().process_frame
		await get_tree().process_frame
		if not chat.balloon.is_open() or input.get_move_vector() != Vector2.ZERO:
			silent.append(chat.display_name(who))
		EventBus.wave_started.emit(1, false)
		if chat.balloon.is_open():
			silent.append(chat.display_name(who) + " through the alarm")
		chat.talk.combat = false
	check(silent.is_empty(), "everyone talkable opens a board that holds the commander %s" % [silent])
	check(input.get_move_vector() != Vector2.ZERO, "and walks again after it")
	var guard: Townsperson = town.people.filter(func(p: Townsperson) -> bool: return p.role == &"post")[0]
	check(chat.nearest(guard.ground_position()) != guard, "a guard on duty offers no talk")
	Input.action_release(&"move_right")
	input.queue_free()


## Every person is one mesh, gear included, children have a second face, and any drawn worker or
## soldier can be built.
func _test_looks(town: Townsfolk) -> void:
	var many: Array = []
	var faceless: Array = []
	for person in town.people:
		var meshes := person.model.find_children("*", "MeshInstance3D", true, false)
		if meshes.size() != 1 or (meshes[0] as MeshInstance3D).mesh.get_surface_count() != 1:
			many.append(person.id)
		var body := meshes[0] as MeshInstance3D
		var calm := body.mesh
		TownLooks.set_happy(person.model, true)
		if person.child != (body.mesh != calm):
			faceless.append(person.id)
		TownLooks.set_happy(person.model, false)
		if body.mesh != calm:
			faceless.append(person.id)
	check(many.is_empty(), "each person is one mesh with one material %s" % [many])
	check(faceless.is_empty(), "children, and only they, can smile with their eyes shut %s" % [faceless])

	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen: Dictionary = {}
	for i in 60:
		var look := TownLooks.random(rng)
		seen[str(look)] = true
		TownLooks.build(look).free()
		var soldier := TownLooks.soldier(rng, TownLooks.COMPANY[i % TownLooks.COMPANY.size()])
		seen[str(soldier)] = true
		TownLooks.build(soldier).free()
	check(seen.size() > 95, "two rarely look alike (%d looks in 120)" % seen.size())

	var bare := {"head": "knight", "body": "knight"}
	var armed := {"head": "knight", "body": "knight",
			"gear": [["sword", "right"], ["shield_round", "left"], ["shield_square", "back"]]}
	var extra := 0
	for piece: String in ["sword", "shield_round", "shield_square"]:
		extra += (TownLooks.PARTS.parts["gear/" + piece].vertex as PackedVector3Array).size()
	check(_vertices(armed) - _vertices(bare) == extra, "weapons and shields are part of the same mesh")

	var head: Dictionary = TownLooks.PARTS.parts["rogue/Head"]
	var most := 0
	for i: int in head.hair:
		if head.vertex[i].distance_to(head.under_helmet[i]) > head.vertex[most].distance_to(head.under_helmet[most]):
			most = i
	var helmeted := TownLooks.build({"head": "rogue", "body": "knight", "hat": "knight"})
	var points: PackedVector3Array = (helmeted.get_node(^"Rig_Medium/Skeleton3D/Body") as MeshInstance3D).mesh \
			.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	helmeted.free()
	check(_has_near(points, head.under_helmet[most]) and not _has_near(points, head.vertex[most]),
			"hair is drawn in under a helmet made for another head")
	var cloaked := {"head": "knight", "body": "knight", "cape": "knight", "gear": [["shield_round", "back"]]}
	var shield := (TownLooks.PARTS.parts["gear/shield_round"].vertex as PackedVector3Array).size()
	check(_vertices(cloaked) - _vertices(bare) == shield, "a shield on the back takes the cape's place")


func _has_near(points: PackedVector3Array, at: Vector3) -> bool:
	for point in points:
		if point.distance_to(at) < 0.002:
			return true
	return false


func _vertices(look: Dictionary) -> int:
	var model := TownLooks.build(look)
	var body := model.get_node(^"Rig_Medium/Skeleton3D/Body") as MeshInstance3D
	var count := (body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	model.free()
	return count


## The pat from start to finish on the real commander: it is held, the paw reaches the head, the
## child smiles, and everybody is let go; the alarm bell breaks it off.
func _test_pat(town: Townsfolk, chat: TownChat) -> void:
	var commander := (load("res://entities/commander/commander.tscn") as PackedScene).instantiate() as Node3D
	add_child(commander)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var child: Townsperson = town.people.filter(func(p: Townsperson) -> bool: return p.child)[0]
	check(get_tree().get_first_node_in_group(&"commander") == commander, "the commander is there to pat")
	commander.global_position = Vector3(-35.4, commander.global_position.y, 0.0)
	var town_state: TownState = commander.get(&"town_state")
	town_state.in_town = true
	child.position = Vector3(-34.4, 0.0, 0.3)
	chat.pat_head(town.get_node(^"keeper"))
	check(not chat.pat.is_running(), "grown ups do not get patted")

	var skeleton := child.model.get_node(^"Rig_Medium/Skeleton3D") as Skeleton3D
	var body := skeleton.get_node(^"Body") as MeshInstance3D
	var calm := body.mesh
	chat.pat_head(child)
	check(chat.pat.is_running() and DialogueBalloon.any_open(get_tree()), "patting a child holds the commander")
	check(chat.pat.find_children("*", "Label3D", true, false).is_empty(), "with no words over the child")
	var fox := commander.find_child("Fox_Rig", true, false).get_node(^"Skeleton3D") as Skeleton3D
	var smiled := false
	var gap := INF
	var started := Time.get_ticks_msec()
	while chat.pat.is_running() and Time.get_ticks_msec() - started < 8000:
		await get_tree().process_frame
		smiled = smiled or body.mesh != calm
		if chat.pat.is_running() and chat.pat._time > TownPat.TOUCH + 0.3 and chat.pat._time < TownPat.LEAVE - 0.2:
			await fox.skeleton_updated
			if not chat.pat.is_running():
				break
			var paw := fox.global_transform * fox.get_bone_global_pose(fox.find_bone(&"forearm.L"))
			var tip := paw.origin + paw.basis.y.normalized() * PatReach.PAW
			gap = minf(gap, tip.distance_to(chat.pat.paw_target(chat.pat._time)))
	check(smiled, "the child shuts its eyes and smiles")
	check(gap < 0.12, "the paw reaches the child's head (%.2f m short at best)" % gap)
	check(not chat.pat.is_running() and not DialogueBalloon.any_open(get_tree()), "and the pat ends by itself")
	check(body.mesh == calm, "with the child's eyes open again")

	child.posed = false
	child.position = Vector3(-34.4, 0.0, 0.3)
	chat.pat_head(child)
	await get_tree().process_frame
	EventBus.wave_started.emit(2, false)
	check(not chat.pat.is_running() and not child.posed, "the alarm breaks a pat off")
	chat.talk.combat = false


## The guide of the late lessons is in the scene in most runs; it must not silence the town.
func _test_real_run() -> void:
	SaveManager.mark_beginner_done()
	SaveManager.mark_guide_page_seen(HazardIntro.SEEN_KEY)
	for key: String in BossArmorIntro.SEEN_KEYS.values():
		SaveManager.mark_guide_page_seen(key)
	GameState.current = GameState.AppState.RUN
	RunLoader.hand_over(RunLoader.build_player_config())
	# The run takes its config only as the tree's own scene; this runner stays beside it.
	get_tree().current_scene = null
	get_tree().change_scene_to_packed(load("res://main.tscn"))
	for i in 30:
		await get_tree().process_frame
	var action := get_tree().current_scene.find_child("FirstAction", true, false) as FirstAction
	if action != null and action.visible:
		action.close()
	var area := TownArea.find(get_tree())
	var town := area.get_node(^"Townsfolk") as Townsfolk
	var chat := town.find_children("*", "TownChat", false, false)[0] as TownChat
	chat.talk = TownTalk.new(SAVE)
	(town.find_children("*", "TownChatter", false, false)[0] as TownChatter).talk = chat.talk
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	commander.get(&"town_state").enter(area.revive_point.global_position)
	check(BeginnerRun.find(get_tree()) != null, "a real run has the guide in it")
	var who: Townsperson = town.people.filter(func(p: Townsperson) -> bool: return p.talkable)[0]
	for turn in 8:
		var at: Vector3 = who.global_position + Vector3.BACK.rotated(Vector3.UP, turn * TAU / 8.0) * 1.4
		if not _too_close(area, Vector2(at.x, at.z)) and area.stall_at(at) == TownArea.STALL_NONE:
			commander.global_position = Vector3(at.x, commander.global_position.y, at.z)
			break
	for i in 30:
		await get_tree().process_frame
	check(chat.prompt.visible and chat.prompt.who == who.display_name, "standing by someone offers a talk")
	var stopped := town.people.filter(func(p: Townsperson) -> bool: return p.noticing)
	check(stopped == [who], "and only they stop for it")
	var labels := chat.find_children("*", "Label3D", true, false).filter(
			func(l: Label3D) -> bool: return l.is_in_group(TownMarkers.GROUND_HINT_GROUP))
	check(labels.is_empty(), "with nothing printed on the ground")
	for down in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.keycode = KEY_E
		key.pressed = down
		Input.parse_input_event(key)
		for i in 5:
			await get_tree().process_frame
	check(chat.balloon.is_open(), "and E opens it")
	chat.balloon.close()
	for i in 10:
		await get_tree().process_frame
	check(chat.balloon.is_in_group(&"frees_cursor") == false, "the pointer is the camera's again after the talk")
	_mouse(chat.prompt.row_center(TownChat.TALK))
	for i in 3:
		await get_tree().process_frame
	check(chat.balloon.is_open(), "and so does a real click on its button")
	check(chat.balloon.is_in_group(&"frees_cursor"), "with the pointer let go for the replies")
	chat.balloon.close()
	await _test_any_press(town, chat, who)
	await _test_buttons(town, chat, commander, area)


## While a talk is up every key and click is its own and moves it on, but only E, Space or a click
## on it answers for the commander.
func _test_any_press(town: Townsfolk, chat: TownChat, who: Townsperson) -> void:
	var balloon := chat.balloon
	chat.open(who)
	await _frames(3)
	check(balloon._label.is_typing, "a line types itself out")
	_key(KEY_J)
	await _frames(3)
	check(balloon.is_open() and not balloon._label.is_typing, "any key finishes the line")
	var presses := 0
	while balloon.is_open() and presses < 60:
		if balloon._replies.visible:
			_key(KEY_E)
		elif presses % 3 == 0:
			_key(KEY_J)
		elif presses % 3 == 1:
			_key(KEY_SPACE)
		else:
			_mouse(Vector2(12, 12))
		await _frames(3)
		presses += 1
	check(not balloon.is_open(), "and keys or clicks anywhere wind the talk to its end (%d)" % presses)

	var book := load(TownChat.DIALOGUE % "de") as DialogueResource
	var words := town.words_for(who)
	var asking := ""
	for cue in book.get_cues():
		var line: DialogueLine = await book.get_next_dialogue_line(cue, [words])
		if line != null and line.responses.size() > 1:
			asking = cue
			break
	balloon.start(book, asking, [words])
	await _frames(3)
	_key(KEY_J)
	await _frames(3)
	var shown := balloon._line
	_key(KEY_J)
	_mouse(Vector2(12, 12))
	await _frames(3)
	check(balloon._replies.visible and balloon._line == shown, "a stray key or click answers nothing")
	_key(KEY_DOWN)
	await _frames(3)
	check(get_viewport().gui_get_focus_owner() == balloon._replies.get_child(1), "the arrows pick a reply")
	_key(KEY_SPACE)
	await _frames(5)
	check(balloon._line != shown, "and Space answers with it")
	balloon.start(book, asking, [words])
	await _frames(3)
	_key(KEY_J)
	await _frames(3)
	shown = balloon._line
	var second := balloon._replies.get_child(1) as Button
	var over := InputEventMouseMotion.new()
	over.position = get_viewport().get_screen_transform() * second.get_global_rect().get_center()
	Input.parse_input_event(over)
	await _frames(3)
	check(get_viewport().gui_get_focus_owner() == second, "a pointer over a reply lights it")
	_mouse(second.get_global_rect().get_center())
	await _frames(5)
	check(balloon._line != shown, "and a click on it answers")
	balloon.close()


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


## A child offers two: one lit from the start, the arrows and the pointer move the light, in the
## top down view and in the chase view.
func _test_buttons(town: Townsfolk, chat: TownChat, commander: Node3D, area: TownArea) -> void:
	var child: Townsperson = town.people.filter(func(p: Townsperson) -> bool: return p.child)[0]
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	for view in ["top down", "chase"]:
		if view == "chase":
			rig.toggle_view()
		_stand_by(commander, child, area)
		for i in 90:
			await get_tree().process_frame
		var tag := chat.prompt
		check(tag.visible and tag.rows.size() == 2 and tag.focused_action() == TownChat.TALK,
				"%s: a child's tag has talk lit" % view)
		_key(KEY_DOWN)
		for i in 3:
			await get_tree().process_frame
		check(tag.focused_action() == TownChat.PAT, "%s: the down arrow lights the pat" % view)
		_key(KEY_UP)
		for i in 3:
			await get_tree().process_frame
		check(tag.focused_action() == TownChat.TALK, "%s: and the up arrow goes back" % view)
		if view == "chase":
			# Without a window there is no pointer to capture, so this only happens in one.
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				check(tag._note.contains("Alt"), "chase: the tag says how to get the pointer")
			_hold(KEY_ALT, true)
			for i in 10:
				await get_tree().process_frame
			check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "chase: holding Alt gives the pointer back")
		var over := InputEventMouseMotion.new()
		over.position = get_viewport().get_screen_transform() * tag.row_center(TownChat.PAT)
		Input.parse_input_event(over)
		for i in 3:
			await get_tree().process_frame
		check(tag.focused_action() == TownChat.PAT, "%s: a pointer over a button lights it" % view)
		_mouse(tag.row_center(TownChat.PAT))
		for i in 3:
			await get_tree().process_frame
		check(chat.pat.is_running(), "%s: and a click on it pats" % view)
		_hold(KEY_ALT, false)
		chat.pat.stop()
		for i in 10:
			await get_tree().process_frame
	rig.toggle_view()


func _stand_by(commander: Node3D, who: Node3D, area: TownArea) -> void:
	for turn in 8:
		var at: Vector3 = who.global_position + Vector3.BACK.rotated(Vector3.UP, turn * TAU / 8.0) * 1.4
		if not _too_close(area, Vector2(at.x, at.z)) and area.stall_at(at) == TownArea.STALL_NONE:
			commander.global_position = Vector3(at.x, commander.global_position.y, at.z)
			return


func _key(code: Key) -> void:
	_hold(code, true)
	_hold(code, false)


func _hold(code: Key, down: bool) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	key.keycode = code
	key.pressed = down
	Input.parse_input_event(key)


func _mouse(at: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = get_viewport().get_screen_transform() * at
		Input.parse_input_event(click)


## Outside the outline, or nearer a box than a person is wide.
func _too_close(area: TownArea, at: Vector2) -> bool:
	if not Geometry2D.is_point_in_polygon(at, area.boundary):
		return true
	for obstacle: CollisionShape3D in area.get_node(^"Obstacles").get_children():
		var half := (obstacle.shape as BoxShape3D).size * 0.5 + Vector3.ONE * 0.2
		var local := obstacle.global_transform.affine_inverse() * Vector3(at.x, obstacle.global_position.y, at.y)
		if absf(local.x) < half.x and absf(local.z) < half.z:
			return true
	return false


func _test_notice(town: Townsfolk) -> void:
	var person: Townsperson = town.people.filter(func(p: Townsperson) -> bool: return p.role == &"wander")[0]
	var before := person.position
	var beside := Vector2(before.x + 1.0, before.z)
	person.attracted = true
	for tick in 200:
		person.step(0.05, beside, town.people)
	check(person.position.is_equal_approx(before), "the one the commander picked stays put")
	person.attracted = false
	_test_one_at_a_time(town)


## Two beside the commander: one is picked and stops, the other carries on.
func _test_one_at_a_time(town: Townsfolk) -> void:
	var chat := town.find_children("*", "TownChat", false, false)[0] as TownChat
	var two := town.people.filter(func(p: Townsperson) -> bool: return p.role == &"wander").slice(0, 2)
	var were: Array = [two[0].position, two[1].position]
	two[0].position = Vector3(-35.4, 0, 0)
	two[1].position = Vector3(-33.6, 0, 0)
	var first: Node3D = chat.nearest(Vector2(-34.8, 0))
	check(first == two[0], "the nearer of two is picked")
	check(chat.nearest(Vector2(-34.4, 0), first) == first, "and kept while the other is hardly nearer")
	check(chat.nearest(Vector2(-33.9, 0), first) == two[1], "until the other is clearly nearer")
	town.focus = two[0]
	town.step(0.05, Vector2(-34.6, 0))
	check(town.people.filter(func(p: Townsperson) -> bool: return p.noticing) == [two[0]],
			"only the picked one stops for the commander")
	town.focus = null
	two[0].position = were[0]
	two[1].position = were[1]
