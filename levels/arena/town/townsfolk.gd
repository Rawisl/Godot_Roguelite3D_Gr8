class_name Townsfolk
extends Node3D
## The people of the fortress quarter. The pool is much bigger than what comes out: each run draws a
## few named grown ups and children, a worker, the two gate guards with one more piece of the
## garrison in their colour, and the shopkeeper beside her counter. Child of TownArea. They have no
## physics bodies and nothing gameplay reads them; TownChat lets the commander talk with them and
## TownChatter lets them talk with each other.

const KEEPER := preload("res://contents/assets/characters/shopkeeper/shopkeeper.glb")
const KEEPER_SCRIPT := preload("res://levels/menu_room/shopkeeper.gd")
## Meshes in this group are people, never a stall's building.
const MESH_GROUP := &"townsfolk_mesh"
## East of this is the gate passage, which they leave to the commander.
const EAST_LIMIT := -27.8

## Places to be: where to stand, what to face and what to do there.
const SPOTS: Dictionary = {
	&"anvil": [Vector2(-43.2, -3.2), Vector2(-45.2, -5.6), &"Hammering"],
	&"smith_store": [Vector2(-48.6, -9.6), Vector2(-52.0, -9.6), &"Working_A"],
	&"counter": [Vector2(-37.0, -8.4), Vector2(-39.8, -10.1), &"Interact"],
	&"bakery": [Vector2(-30.8, -6.4), Vector2(-30.4, -10.9), &"Idle_B"],
	&"gate_north": [Vector2(-30.2, -2.8), Vector2(-20.0, -2.8), &"Idle_A"],
	&"gate_south": [Vector2(-30.2, 3.2), Vector2(-20.0, 3.2), &"Idle_A"],
	&"drill": [Vector2(-31.4, 2.0), Vector2(-35.4, 0.0), &"Push_Ups"],
	&"plaza_south": [Vector2(-38.2, 6.2), Vector2(-35.4, 0.0), &"Sit_Floor_Idle"],
	&"plaza_north": [Vector2(-33.6, -4.4), Vector2(-35.4, 0.0), &"Waving"],
	&"plaza_west": [Vector2(-41.6, 2.2), Vector2(-35.4, 0.0), &"Idle_B"],
	&"street_west": [Vector2(-50.8, 0.2), Vector2(-35.4, 0.0), &"Idle_A"],
	&"yard": [Vector2(-50.0, -12.4), Vector2(-45.0, -9.0), &"Sit_Floor_Idle"],
	&"yard_work": [Vector2(-46.0, -12.8), Vector2(-46.0, -16.0), &"Working_B"],
	&"north_street": [Vector2(-37.0, -14.6), Vector2(-37.0, -20.0), &"Idle_B"],
	&"far_corner": [Vector2(-51.6, -14.6), Vector2(-44.0, -8.0), &"Idle_B"],
	&"plaza_east": [Vector2(-33.4, 1.0), Vector2(-35.4, 0.0), &"Idle_A"],
	&"crossroads": [Vector2(-39.6, -2.6), Vector2(-35.4, 0.0), &"Waving"],
	&"west_bend": [Vector2(-46.1, 0.5), Vector2(-50.0, 1.4), &"Idle_B"],
	&"east_street": [Vector2(-34.0, -12.8), Vector2(-34.0, -20.0), &"Idle_A"],
	&"south_corner": [Vector2(-40.2, 4.8), Vector2(-35.4, 0.0), &"Idle_B"],
	&"west_lane": [Vector2(-48.8, -4.4), Vector2(-44.0, -2.0), &"Idle_A"],
	&"rest_a": [Vector2(-45.4, -14.4), Vector2(-43.8, -14.4), &"Sit_Floor_Idle"],
	&"rest_b": [Vector2(-43.6, -14.4), Vector2(-45.2, -14.4), &"Sit_Floor_Idle"],
}

## Where the guards stand and what they look at: the way in, and each other across it.
const GATE_POSTS: Array = [[Vector2(-28.4, -2.4), Vector2(-28.4, 2.6)], [Vector2(-28.4, 2.6), Vector2(-28.4, -2.4)]]
## Sword practice, face to face; or two bows side by side, facing the wall.
const SPAR_POSTS: Array = [Vector2(-35.2, 4.8), Vector2(-33.6, 5.4)]
const BOW_POSTS: Array = [Vector2(-32.2, 4.6), Vector2(-33.6, 5.8)]
## The patrol's rounds, walked one way or the other. No corner on them doubles back, or the second
## soldier would walk through the first.
const ROUNDS: Array = [
	[Vector2(-31.4, -3.4), Vector2(-38.4, -3.6), Vector2(-43.6, -1.0), Vector2(-42.6, 1.8), Vector2(-36.6, 2.6),
			Vector2(-31.4, 0.2)],
	[Vector2(-33.8, -11.0), Vector2(-37.0, -13.4), Vector2(-41.6, -13.0), Vector2(-42.0, -6.4),
			Vector2(-42.6, -2.4), Vector2(-38.0, -1.4), Vector2(-33.6, -4.0)],
	[Vector2(-34.0, -12.8), Vector2(-41.8, -13.6), Vector2(-42.0, -5.0), Vector2(-36.0, -3.0),
			Vector2(-33.2, -7.0)],
]

## The named grown ups; REGULARS_ABOUT of those without a chance of their own are out on a run.
## Heights come from the model times `scale`; 0.75 matches the commander, a child is
## about half of it with a bigger head. See TownLooks for what a look is.
const REGULARS: Array[Dictionary] = [
	{"id": &"de", "name": "Bác Đe", "voice": "tôi", "scale": 0.78, "speed": 1.2, "clip": &"Walking_A",
		"look": {"head": "barbarian", "body": "barbarian", "legs": "ranger"},
		"spots": [&"anvil", &"smith_store", &"yard_work", &"plaza_north", &"counter"]},
	{"id": &"sao", "name": "Cụ Sao", "voice": "tôi", "scale": 0.7, "speed": 0.85, "clip": &"Walking_C",
		"look": {"head": "mage", "hair": "barbarian", "body": "mage", "hat": "mage"},
		"spots": [&"plaza_south", &"plaza_west", &"north_street", &"bakery", &"yard"]},
	{"id": &"la", "name": "Chị Lá", "voice": "tui", "scale": 0.74, "speed": 1.4, "clip": &"Walking_A",
		"look": {"head": "rogue", "body": "ranger", "cape": "ranger"},
		"spots": [&"yard", &"yard_work", &"street_west", &"north_street", &"plaza_south", &"counter"]},
	{"id": &"stranger", "name": "Người trùm mũ", "voice": "ta", "scale": 0.75, "speed": 0.9, "clip": &"Walking_C",
		"chance": 0.2, "look": {"head": "hooded", "body": "hooded", "cape": "hooded", "hat": "hooded"},
		"spots": [&"far_corner", &"street_west", &"north_street"]},
]
const REGULARS_ABOUT := 2
## The old soldier with a name of his own.
const VETERAN: Dictionary = {"id": &"tu", "name": "Lính già Tư", "group": &"soldier", "voice": "lão", "scale": 0.72,
		"speed": 1.1, "clip": &"Walking_B", "look": {"head": "barbarian", "body": "knight", "hat": "knight",
		"gear": [["shield_round", "back"]]},
		"spots": [&"gate_north", &"gate_south", &"drill", &"plaza_north", &"crossroads", &"west_lane"]}
## The children; CHILDREN_ABOUT of them are out on any one run.
const CHILDREN: Array[Dictionary] = [
	{"id": &"nam", "name": "Bé Nấm", "voice": "em", "scale": 0.47, "speed": 2.6, "clip": &"Running_A",
		"look": {"head": "rogue", "body": "rogue", "cape": "rogue", "head_size": 1.14, "happy": true},
		"spots": [&"counter", &"bakery", &"anvil", &"street_west", &"yard", &"north_street", &"plaza_west"]},
	{"id": &"dau", "name": "Bé Đậu", "voice": "con", "scale": 0.45, "speed": 1.6, "clip": &"Walking_A",
		"look": {"head": "knight", "body": "mage", "dye": "wine", "head_size": 1.16, "happy": true},
		"spots": [&"bakery", &"plaza_south", &"plaza_east", &"crossroads", &"west_bend", &"yard"]},
	{"id": &"ti", "name": "Cu Tí", "voice": "con", "scale": 0.5, "speed": 2.4, "clip": &"Running_A",
		"look": {"head": "mage", "hair": "ranger", "body": "ranger", "dye": "green", "head_size": 1.1, "happy": true},
		"spots": [&"plaza_east", &"drill", &"south_corner", &"east_street", &"crossroads", &"plaza_north"]},
]
const CHILDREN_ABOUT := 2

const WORKERS := 1
## What stands beside the two guards, with its odds: the old soldier, one off duty, two recruits at
## practice or a patrol of two. Armed people who stay out of the fight raise questions, so the
## garrison in town stays small.
const GARRISON: Dictionary = {&"tu": 0.4, &"off_duty": 0.4, &"drill": 0.1, &"patrol": 0.1}
## A soldier's temper to its title and the word it calls itself.
const TEMPERS: Dictionary = {
	&"tre": ["Lính mới", "em"],
	&"gia": ["Lão binh", "tôi"],
	&"gion": ["Lính", "tui"],
	&"lo": ["Lính", "em"],
	&"doi": ["Lính", "tui"],
}
## A worker's trade to its title, its own word for itself and where it goes.
const TRADES: Dictionary = {
	&"moc": ["Thợ mộc", "tôi", [&"yard_work", &"anvil", &"smith_store", &"west_lane", &"west_bend", &"north_street"]],
	&"bep": ["Phụ bếp", "tui", [&"bakery", &"counter", &"plaza_north", &"plaza_west", &"east_street"]],
	&"thuoc": ["Thầy thuốc", "tôi", [&"plaza_west", &"plaza_south", &"yard", &"crossroads", &"bakery"]],
	&"nuoc": ["Gánh nước", "tui", [&"street_west", &"west_bend", &"plaza_east", &"east_street", &"counter"]],
}
const SOLDIER_SPOTS: Array[StringName] = [&"drill", &"plaza_north", &"plaza_south", &"plaza_east",
		&"crossroads", &"rest_a", &"rest_b", &"west_bend", &"street_west", &"counter", &"bakery",
		&"south_corner", &"west_lane", &"gate_north", &"gate_south"]
const SOLDIER_NAMES: Array[String] = ["Sửu", "Dần", "Mão", "Tèo", "Bảo", "Khoai", "Cột", "Sứt", "Mập",
		"Đen", "Cò", "Vện", "Tám", "Chín", "Lực", "Nghé", "Rổ", "Bờm", "Gạo", "Tẹt", "Hợi", "Ngọ"]
const WORKER_NAMES: Array[String] = ["Sắn", "Mít", "Bắp", "Mận", "Gừng", "Nếp", "Sung", "Cải", "Me", "Ớt"]

const COLOUR_WORDS: Dictionary = {"red": "đỏ", "blue": "lam", "green": "lục", "wine": "tía"}
const KEEPER_NAME := "Cô chủ quán"
## Beside her counter, where its roof does not hide her from the town camera. TownArea's obstacle
## "Keeper" stands on the same spot.
const KEEPER_AT := Vector3(-37.35, 0.0, -9.85)
const KEEPER_YAW := 0.367
const KEEPER_HEIGHT := 2.0

## Who lives here and where. The fortress quarter's by default; a subclass (CaveFolk) puts its own in
## from _init.
var east_limit := EAST_LIMIT
var places: Dictionary = SPOTS
var gate_posts: Array = GATE_POSTS
var spar_posts: Array = SPAR_POSTS
var bow_posts: Array = BOW_POSTS
var bow_target := TownDrill.TARGET
var rounds: Array = ROUNDS
var regulars: Array[Dictionary] = REGULARS
var regulars_about := REGULARS_ABOUT
var kids: Array[Dictionary] = CHILDREN
var workers := WORKERS
var garrison_odds: Dictionary = GARRISON
var tempers: Dictionary = TEMPERS
var soldier_spots: Array[StringName] = SOLDIER_SPOTS
## The dialogue files of the soldiers, the keeper and the talk overheard between people.
var soldier_book := &"soldier"
var keeper_book := &"keeper"
var chatter_book := "chatter"
var hails: Dictionary = TownChatter.HAILS
var keeper_at := KEEPER_AT
var keeper_yaw := KEEPER_YAW

## Set before the node enters the tree to get the same cast again; 0 draws a new one.
var cast_seed := 0
## Which of GARRISON is out; set before the node enters the tree, or left empty to draw it.
var garrison: StringName
var people: Array[Townsperson] = []
var paths: TownPaths
## The garrison's colour this run.
var company := "red"
## The one person who has stopped for the commander, picked by TownChat; null for nobody.
var focus: Townsperson
var drill: TownDrill
var patrol: TownPatrol

var _area: TownArea
var _rng := RandomNumberGenerator.new()
var _taken: Array[Vector2] = []
var _soldier_names: Array = []
var _shadows := MultiMeshInstance3D.new()


func _ready() -> void:
	_area = get_parent() as TownArea
	var obstacles: Array[CollisionShape3D] = []
	for shape: Node in _area.get_node(^"Obstacles").get_children():
		if shape is CollisionShape3D:
			obstacles.append(shape)
	paths = TownPaths.new(_area.boundary, obstacles, east_limit)
	if cast_seed != 0:
		_rng.seed = cast_seed
	else:
		_rng.randomize()
	company = TownLooks.COMPANY[_rng.randi_range(0, TownLooks.COMPANY.size() - 1)]
	_soldier_names = _shuffled(SOLDIER_NAMES)
	_cast_regulars()
	_cast_garrison()
	_cast_workers()
	_add_keeper()
	_add_shadows()
	var chatter := TownChatter.new()
	add_child(chatter)
	var chat := TownChat.new()
	add_child(chat)
	chatter.talk = chat.talk


func _process(delta: float) -> void:
	var commander := Vector2.INF
	var node := get_tree().get_first_node_in_group(&"commander") as Node3D
	if node != null:
		commander = Vector2(node.global_position.x, node.global_position.z)
	step(delta, commander)


## Moves everyone on. `commander` is its ground position, INF when there is none.
func step(delta: float, commander: Vector2) -> void:
	for person in people:
		person.attracted = person == focus
		person.step(delta, commander, people)
	if drill != null:
		drill.step(delta)
	if patrol != null:
		patrol.step(delta)
	update_shadows()


## Puts each blob back under its walker; also for whoever else moves them (TownSack).
func update_shadows() -> void:
	for i in people.size():
		var person := people[i]
		_shadows.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * person.scale.x / 0.75),
				person.position + Vector3(0, 0.03, 0)))


## The names a line can call on: who is speaking, and who else is about this run. `speaker` is
## null for the keeper.
func words_for(speaker: Townsperson) -> Dictionary:
	var voice := speaker.voice if speaker != null else "tôi"
	var soldiers := _names(speaker, func(p: Townsperson) -> bool: return p.group == &"soldier")
	var idle := _names(speaker, func(p: Townsperson) -> bool: return p.group == &"soldier" and p.role == &"wander")
	return {
		"ten": speaker.display_name if speaker != null else KEEPER_NAME,
		"toi": voice,
		"Toi": voice.left(1).to_upper() + voice.substr(1),
		"mau": COLOUR_WORDS[company],
		"linh": _any(idle, _any(soldiers, "Lính Bảo")),
		"linh2": _any(soldiers, "Lính Tèo"),
		"gac": _any(_names(speaker, func(p: Townsperson) -> bool: return p.role == &"post"), "Lính gác"),
		"tuan": _any(_names(speaker, func(p: Townsperson) -> bool: return p.role == &"patrol"), "Lính tuần"),
		"tap": _any(_names(speaker, func(p: Townsperson) -> bool: return p.role == &"drill"), "Lính tập"),
		"nhoc": _any(_names(speaker, func(p: Townsperson) -> bool: return p.child), "Bé Nấm"),
		"tho": _any(_names(speaker, func(p: Townsperson) -> bool: return p.group == &"folk" and not p.named), "Thợ mộc Sắn"),
	}


func _names(but: Townsperson, wanted: Callable) -> Array:
	return people.filter(func(p: Townsperson) -> bool: return p != but and wanted.call(p)) \
			.map(func(p: Townsperson) -> String: return p.display_name)


func _any(names: Array, otherwise: String) -> String:
	return otherwise if names.is_empty() else names[_rng.randi_range(0, names.size() - 1)]


## The person of that node name, null for the keeper or nobody.
func person(id: StringName) -> Townsperson:
	return get_node_or_null(NodePath(id)) as Townsperson


func _cast_regulars() -> void:
	var often: Array = []
	var out: Array = []
	for entry in regulars:
		if not entry.has("chance"):
			often.append(entry)
		elif _rng.randf() < float(entry.chance):
			out.append(entry)
	out.append_array(_some(often, regulars_about))
	for entry: Dictionary in out:
		_settle_named(entry.duplicate(true))
	for entry: Dictionary in _some(kids, CHILDREN_ABOUT):
		var data := entry.duplicate(true)
		data.merge({"spare": &"child", "group": &"child", "child": true})
		_settle_named(data)


func _settle_named(data: Dictionary) -> void:
	data.named = true
	data.book = data.get("book", data.id)
	_settle(_make(data))


func _cast_garrison() -> void:
	for i in gate_posts.size():
		var post: Array = gate_posts[i]
		var guard := _make(_soldier("gac%d" % (i + 1), "Lính gác", [["sword", "right"], ["shield_square", "left"]]))
		guard.role = &"post"
		guard.talkable = false
		guard.spots.assign([{"at": post[0], "face": post[1], "clip": &"Idle_A"}])
		_settle(guard)
	if garrison == &"":
		garrison = _weighted(garrison_odds)
	match garrison:
		&"tu":
			var data := VETERAN.duplicate(true)
			# He serves in this run's company; his shield shows it.
			data.look.dye = company
			_settle_named(data)
		&"off_duty":
			_cast_off_duty()
		&"drill":
			_cast_drill()
		&"patrol":
			_cast_patrol()


func _cast_drill() -> void:
	var bows := _rng.randf() < 0.5
	var posts: Array = bow_posts if bows else spar_posts
	var pair: Array[Townsperson] = []
	for i in 2:
		var gear: Array = [["bow", "left"]] if bows else [["sword", "right"], ["shield_round", "left"]]
		var soldier := _make(_soldier("tap%d" % (i + 1), "Lính tập", gear))
		soldier.role = &"drill"
		soldier.talkable = false
		var face: Vector2 = bow_target if bows else posts[1 - i]
		soldier.spots.assign([{"at": posts[i], "face": face, "clip": &"Ranged_Bow_Idle" if bows else &"Idle_A"}])
		_settle(soldier)
		pair.append(soldier)
	drill = TownDrill.new(pair, bows, bow_target)


func _cast_patrol() -> void:
	var walkers: Array[Townsperson] = []
	for i in 2:
		var gear: Array = [["axe" if _rng.randf() < 0.35 else "sword", "right"]]
		gear.append([["shield_badge", "shield_round", "shield_square"][_rng.randi_range(0, 2)], "back"])
		var data := _soldier("tuan%d" % (i + 1), "Lính tuần", gear)
		data.scale = 0.74
		var walker := _make(data)
		walker.role = &"patrol"
		walker.talkable = false
		walker.spots.assign([{"at": rounds[0][0], "face": rounds[0][1], "clip": &"Idle_A"}])
		add_child(walker)
		people.append(walker)
		walkers.append(walker)
	var walk: Array[Vector2] = []
	walk.assign(rounds[_rng.randi_range(0, rounds.size() - 1)])
	if _rng.randf() < 0.5:
		walk.reverse()
	patrol = TownPatrol.new(paths, walk, walkers[0], walkers[1])


func _cast_off_duty(id := "linh1") -> void:
	# No two off duty of one temper.
	var free := tempers.keys().filter(func(t: StringName) -> bool:
		return not people.any(func(p: Townsperson) -> bool: return p.trait_name == t))
	var temper: StringName = _shuffled(free)[0]
	var gear: Array = [["shield_round", "back"]] if _rng.randf() < 0.3 else []
	var data := _soldier(id, tempers[temper][0], gear)
	data.voice = tempers[temper][1]
	data.temper = temper
	data.spots = _some(soldier_spots, 6)
	# The new recruit drowns in a helmet; the old hand has gone grey.
	if temper == &"tre":
		data.look.hat = "knight"
		data.look.head_size = 1.08
	elif temper == &"gia":
		data.look.hair = "barbarian"
	_settle(_make(data))


func _cast_workers() -> void:
	var trades := _shuffled(TRADES.keys())
	var names := _shuffled(WORKER_NAMES)
	for i in workers:
		var trade: StringName = trades[i]
		var look := TownLooks.random(_rng)
		_settle(_make({"id": StringName("dan%d" % (i + 1)), "name": "%s %s" % [TRADES[trade][0], names[i]],
				"voice": TRADES[trade][1], "temper": trade, "book": &"folk", "group": &"folk", "look": look,
				"scale": _rng.randf_range(0.68, 0.77), "speed": _rng.randf_range(1.0, 1.5), "clip": _walk_clip(),
				"spots": _some(TRADES[trade][2], 5)}))


## What _make needs for a soldier of this run's company.
func _soldier(id: String, title: String, gear: Array) -> Dictionary:
	var look := TownLooks.soldier(_rng, company)
	look.gear = gear
	return {"id": StringName(id), "name": "%s %s" % [title, _soldier_names.pop_back()], "voice": "tui",
			"group": &"soldier", "book": soldier_book, "look": look, "scale": _rng.randf_range(0.72, 0.77),
			"speed": _rng.randf_range(1.0, 1.4), "clip": _walk_clip(), "spots": []}


func _make(entry: Dictionary) -> Townsperson:
	var person := Townsperson.new()
	person.name = String(entry.id)
	person.id = entry.id
	person.book = entry.book
	person.spare_book = entry.get("spare", &"")
	person.trait_name = entry.get("temper", &"")
	person.group = entry.get("group", &"folk")
	person.named = entry.get("named", false)
	person.voice = entry.voice
	person.display_name = entry.name
	person.child = entry.get("child", false)
	person.look = entry.look
	person.speed = entry.speed
	person.walk_clip = entry.clip
	# The clips walk about 1.7 m a second and run about 4 at full size.
	person.stride = (4.0 if entry.clip == &"Running_A" else 1.7) * float(entry.scale)
	person.scale = Vector3.ONE * float(entry.scale)
	for spot: StringName in entry.spots:
		var data: Array = places[spot]
		person.spots.append({"at": data[0], "face": data[1], "clip": data[2]})
	var model := TownLooks.build(person.look)
	person.model = model
	person.add_child(model)
	person.anim = model.get_node(^"AnimationPlayer")
	for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
		mesh.add_to_group(MESH_GROUP)
	_sleep_off_screen(person, person.anim)
	return person


func _settle(person: Townsperson) -> void:
	add_child(person)
	person.settle(paths, _taken)
	_taken.append(person.claim())
	people.append(person)


func _weighted(odds: Dictionary) -> StringName:
	var total := 0.0
	for chance: float in odds.values():
		total += chance
	var roll := _rng.randf() * total
	for key: StringName in odds:
		roll -= float(odds[key])
		if roll <= 0.0:
			return key
	return odds.keys().back()


func _walk_clip() -> StringName:
	return [&"Walking_A", &"Walking_B", &"Walking_C"][_rng.randi_range(0, 2)]


func _shuffled(source: Array) -> Array:
	var rest := source.duplicate()
	var out: Array = []
	while not rest.is_empty():
		out.append(rest.pop_at(_rng.randi_range(0, rest.size() - 1)))
	return out


func _some(source: Array, count: int) -> Array:
	return _shuffled(source).slice(0, count)


## Skinning a person nobody can see is wasted work; they keep walking all the same.
func _sleep_off_screen(owner_node: Node3D, anim: AnimationPlayer) -> void:
	var notifier := VisibleOnScreenNotifier3D.new()
	notifier.aabb = AABB(Vector3(-1.5, 0, -1.5), Vector3(3, 3, 3))
	notifier.screen_entered.connect(anim.set.bind(&"active", true))
	notifier.screen_exited.connect(anim.set.bind(&"active", false))
	owner_node.add_child(notifier)
	# Off until first seen: the arena is where a run is spent, and it cannot see them.
	anim.active = false


func _add_keeper() -> void:
	var keeper := KEEPER.instantiate() as Node3D
	keeper.name = "keeper"
	keeper.set_script(KEEPER_SCRIPT)
	add_child(keeper)
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in keeper.find_children("*", "MeshInstance3D", true, false):
		var box := keeper.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
		mesh.add_to_group(MESH_GROUP)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var factor := KEEPER_HEIGHT / maxf(bounds.size.y, 0.01)
	keeper.scale = Vector3.ONE * factor
	keeper.position = keeper_at - Vector3(0, bounds.position.y * factor, 0)
	keeper.rotation.y = keeper_yaw


## The soft blob drawn under one person.
static func shadow_mesh() -> PlaneMesh:
	var fade := Gradient.new()
	fade.set_color(0, Color(0, 0, 0, 0.45))
	fade.set_color(1, Color(0, 0, 0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = fade
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = texture
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.3, 1.3)
	quad.material = material
	return quad


## One blob under each walker, all drawn together.
func _add_shadows() -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = shadow_mesh()
	# One more than the walkers: the keeper's, which never moves.
	multi.instance_count = people.size() + 1
	multi.set_instance_transform(people.size(), Transform3D(Basis(), keeper_at + Vector3(0, 0.03, 0)))
	_shadows.multimesh = multi
	_shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadows)
