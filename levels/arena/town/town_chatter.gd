class_name TownChatter
extends Node
## The townspeople's own talk, overheard in small boards over their heads: two who are near each
## other trade a few lines, or one walks over to another. Guards and other soldiers who cannot be
## talked to hail the commander as it passes. Chats only start where the commander can see them,
## so none of them is spent on an empty street.

## Two this close can talk where they stand.
const NEAR := 3.4
const VISIT_REACH := 16.0
const STAND_OFF := 1.25
const VISIT_CHANCE := 0.35
## A walk over that takes longer than this is given up.
const VISIT_TIME := 14.0
## Both speakers have to be this close to the commander for a chat to start.
const EARSHOT := 16.0
const FIRST_WAIT := 2.5
const GAP := Vector2(4.0, 9.0)
## How often a chat is about the latest news when there is any.
const NEWS_CHANCE := 0.6
const HAIL_REACH := 2.6
const HAIL_REST := 25.0
const HAIL_TIME := 2.2
const HAILS: Dictionary = {
	&"post": ["Cổng yên, thưa chỉ huy!", "Chào chỉ huy!", "Mời chỉ huy qua.", "Có tụi này gác đây rồi.",
			"Chưa thấy con nào lọt qua hết.", "Chỉ huy đi cẩn thận."],
	&"drill": ["Chỉ huy xem đường này!", "Đang luyện, thưa chỉ huy!", "Thêm một hiệp nữa!",
			"Chỉ huy! Coi tay em nè!", "Chưa mỏi đâu ạ!"],
	&"patrol": ["Đội tuần chào chỉ huy!", "Một vòng nữa là giao ca.", "Phía này sạch, thưa chỉ huy.",
			"Tụi này đi tiếp đây.", "Đêm nay tụi này lo."],
}

## Tests hear everything, with no camera or commander to go by.
var hear_all := false
var talk: TownTalk
## The two chatting, or about to.
var pair: Array[Townsperson] = []
var board := TownBubble.new()
var hail := TownBubble.new()

var _town: Townsfolk
var _resource: DialogueResource
var _cues := PackedStringArray()
## Each: [Townsperson, words].
var _lines: Array = []
var _line := -1
var _left := 0.0
var _wait := FIRST_WAIT
var _walker: Townsperson
var _walked := 0.0
var _serial := 0
var _hailer: Townsperson
var _hail_left := 0.0
var _hail_queues: Dictionary = {}
## Person to seconds before it hails again; present while the commander is beside it.
var _near: Dictionary[Townsperson, bool] = {}
var _rested: Dictionary[Townsperson, float] = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_town = get_parent() as Townsfolk
	_rng.randomize()
	_resource = load(TownChat.DIALOGUE % _town.chatter_book)
	_cues = _resource.get_cues()
	var layer := CanvasLayer.new()
	# Under the HUD and every menu.
	layer.layer = 1
	add_child(layer)
	layer.add_child(board)
	layer.add_child(hail)


func _process(delta: float) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	step(delta, Vector2.INF if commander == null else Vector2(commander.global_position.x, commander.global_position.z))


## Moves the chat on by `delta`. `commander` is its ground position, INF when there is none.
func step(delta: float, commander: Vector2) -> void:
	if talk == null:
		return
	if not _can_overhear():
		stop()
		hail.visible = false
		return
	_hail(delta, commander)
	if _walker != null:
		_approach(delta)
	elif not _lines.is_empty():
		_speak(delta)
	elif pair.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			_wait = 1.0
			start(commander)


## Gets two people talking, if there are two to be had. Returns whether it did.
func start(commander: Vector2) -> bool:
	var found := _find(commander)
	if found.is_empty():
		return false
	pair = [found[0], found[1]]
	if found[2] == Vector2.INF:
		_open()
	else:
		_walker = pair[0]
		_walked = 0.0
		_walker.visit(found[2])
		# The other waits for them.
		pair[1].attend = found[2]
	return true


## Ends the chat this person is in, if any: the commander wants a word with them.
func drop(person: Townsperson) -> void:
	if person in pair:
		stop()
	if person == _hailer:
		hail.visible = false


func stop() -> void:
	_serial += 1
	if not pair.is_empty():
		_wait = _rng.randf_range(GAP.x, GAP.y)
	for person in pair:
		person.attend = Vector2.INF
		person.go_home()
	pair.clear()
	_lines.clear()
	_line = -1
	_walker = null
	board.visible = false


func is_talking() -> bool:
	return not _lines.is_empty()


func _can_overhear() -> bool:
	if hear_all:
		return true
	var tree := get_tree()
	return TownStallPrompt.usable_inside(tree) and not TownStallPanel.is_any_open(tree)


## [first, second, where the first walks to (INF to stay put)], empty when nobody can.
func _find(commander: Vector2) -> Array:
	var free := _town.people.filter(func(p: Townsperson) -> bool:
		return not p.posed and not p.noticing and p.attend == Vector2.INF and p.is_still() \
				and (hear_all or (p.ground_position().distance_to(commander) <= EARSHOT and _in_sight(p))))
	var near: Array = []
	var visits: Array = []
	for i in free.size():
		var a: Townsperson = free[i]
		for j in free.size():
			var b: Townsperson = free[j]
			if i == j:
				continue
			var distance := a.ground_position().distance_to(b.ground_position())
			if i < j and (distance <= NEAR or (a.role == &"post" and b.role == &"post") \
					or (a.role == &"drill" and b.role == &"drill")):
				near.append([a, b, Vector2.INF])
			elif distance > NEAR and distance <= VISIT_REACH and a.role == &"wander" and b.role != &"patrol":
				visits.append([a, b])
	if not visits.is_empty() and (near.is_empty() or _rng.randf() < VISIT_CHANCE):
		for attempt in 4:
			var visit: Array = visits[_rng.randi_range(0, visits.size() - 1)]
			var at := _town.paths.beside(visit[1].ground_position(), visit[0].ground_position(), STAND_OFF)
			if at != Vector2.INF:
				return [visit[0], visit[1], at]
	if near.is_empty():
		return []
	return near[_rng.randi_range(0, near.size() - 1)]


func _approach(delta: float) -> void:
	_walked += delta
	if _walker.posed or _walked > VISIT_TIME:
		stop()
		return
	if not _walker.is_still():
		return
	_walker = null
	_open()


## Picks what the two say and reads it out of the file.
func _open() -> void:
	var picked := _pick()
	if picked.is_empty():
		stop()
		return
	var speakers: Array[Townsperson] = picked[1]
	var words := _town.words_for(speakers[0])
	# Children do not say "con" to each other the way they do to grown ups.
	var peers := speakers[0].child and speakers[1].child
	for i in 2:
		var prefix: String = ["a", "b"][i]
		var voice := "tui" if peers else speakers[i].voice
		words[prefix] = speakers[i].display_name
		words[prefix + "toi"] = voice
		words[prefix.to_upper() + "toi"] = voice.left(1).to_upper() + voice.substr(1)
	for i in pair.size():
		pair[i].attend = pair[1 - i].ground_position()
	var serial := _serial
	var lines: Array = []
	var id: String = picked[0]
	while lines.size() < 8:
		var line: DialogueLine = await _resource.get_next_dialogue_line(id, [words])
		if serial != _serial or not is_inside_tree():
			return
		if line == null:
			break
		lines.append([speakers[1] if line.character == "B" else speakers[0], line.text])
		id = line.next_id
	if lines.is_empty():
		stop()
		return
	_lines = lines
	_line = -1
	_left = 0.0


## [cue, [who is A, who is B]], empty when these two have nothing left to say.
func _pick() -> Array:
	var keys := _keys(pair[0], pair[1])
	var kinds: Array[String] = ["chat"]
	if talk.combat:
		kinds = ["war"]
	else:
		var topic := talk.topic()
		if not topic.is_empty() and _rng.randf() < NEWS_CHANCE:
			kinds.push_front(topic)
	for kind in kinds:
		for key: Array in keys:
			var result := talk.line(_town.chatter_book, _cues, kind, key[0])
			if not result.is_empty():
				return [result.cue, key[1]]
	return []


## The cue keys that fit two people, most particular first, each with who speaks as A and B.
func _keys(one: Townsperson, two: Townsperson) -> Array:
	var keys: Array = []
	var both: Array[Townsperson] = [one, two]
	var swapped: Array[Townsperson] = [two, one]
	if one.role == two.role and one.role != &"wander":
		keys.append([String(one.role), both if _rng.randf() < 0.5 else swapped])
	keys.append(["%s_%s" % [one.id, two.id], both])
	keys.append(["%s_%s" % [two.id, one.id], swapped])
	# Soldier, folk, child, in that order: "sf" has the soldier as A.
	var order: Array[StringName] = [&"soldier", &"folk", &"child"]
	var first := order.find(one.group)
	var second := order.find(two.group)
	var sorted := both if first < second or (first == second and _rng.randf() < 0.5) else swapped
	keys.append([String(sorted[0].group).left(1) + String(sorted[1].group).left(1), sorted])
	return keys


func _speak(delta: float) -> void:
	if pair.any(func(p: Townsperson) -> bool: return p.posed):
		stop()
		return
	_left -= delta
	if _left <= 0.0:
		_line += 1
		if _line >= _lines.size():
			stop()
			return
		var speaker: Townsperson = _lines[_line][0]
		var words: String = _lines[_line][1]
		board.say(speaker.display_name, words)
		_left = clampf(1.5 + words.length() * 0.05, 2.2, 5.5)
		TownNod.on(speaker)
	_place(board, _lines[_line][0])


func _hail(delta: float, commander: Vector2) -> void:
	for person: Townsperson in _rested.keys():
		_rested[person] -= delta
		if _rested[person] <= 0.0:
			_rested.erase(person)
	for person in _town.people:
		var close := person.ground_position().distance_to(commander) <= HAIL_REACH
		if close and not _near.has(person) and not _rested.has(person) and not person.posed and not person in pair:
			_rested[person] = HAIL_REST
			TownNod.on(person)
			if _town.hails.has(person.role) and _hail_left <= 0.0:
				_hailer = person
				_hail_left = HAIL_TIME
				hail.say(person.display_name, _next_hail(person.role))
		if close:
			_near[person] = true
		else:
			_near.erase(person)
	_hail_left -= delta
	hail.visible = _hail_left > 0.0 and _hailer != null
	if hail.visible:
		_place(hail, _hailer)


## The role's hails in a shuffled order, each once before any comes back.
func _next_hail(role: StringName) -> String:
	var queue: Array = _hail_queues.get(role, [])
	if queue.is_empty():
		queue = (_town.hails[role] as Array).duplicate()
		queue.shuffle()
		_hail_queues[role] = queue
	return queue.pop_back()


func _place(bubble: TownBubble, person: Townsperson) -> void:
	var camera := get_viewport().get_camera_3d()
	bubble.visible = camera != null and _in_sight(person)
	if bubble.visible:
		bubble.point_at(camera.unproject_position(_head(person)), bubble.get_viewport_rect().size)


func _in_sight(person: Townsperson) -> bool:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(_head(person)):
		return false
	return get_viewport().get_visible_rect().grow(-30.0).has_point(camera.unproject_position(_head(person)))


static func _head(person: Townsperson) -> Vector3:
	return person.global_position + Vector3(0, person.scale.y * 2.55, 0)
