class_name CoopField
extends RefCounted
## What a map has for its players to use, in a co-op run: the stone throwers of the Inferno, the soul lamps and the fallen
## towers of the dark point; and what stands or burns there for a while, the marked spots of the Inferno's wagons, the
## portals and lit roads of the dark point, and its count of Dark Seals. The server has them. Their state goes to the
## players with that of the run (CoopHostRun.get_world_state), and what a player does with one is asked for
## (CoopProtocol.Ask.THROWER, LAMP).
## Maps without them send nothing.

const THROWERS := &"siege_catapult"
## Who marks where the Inferno's wagons wait.
const SIEGE := &"siege_director"
## What a player does with a thrower: takes the arm and lets it go, throws a stone at a place, looses one by hand, and
## says what that one met. THEIRS is the demons' own stone.
const TAKE := &"take"
const LEAVE := &"leave"
const THROW := &"throw"
const LOOSE := &"loose"
const HIT := &"hit"
const HEAD := &"head"
const MISS := &"miss"
const THEIRS := &"theirs"


## Its place among the throwers, the same on every machine.
static func number_of(thrower: Node) -> int:
	return thrower.get_tree().get_nodes_in_group(THROWERS).find(thrower)


static func thrower(tree: SceneTree, number: int) -> Node3D:
	var all := tree.get_nodes_in_group(THROWERS)
	return all[number] as Node3D if number >= 0 and number < all.size() else null


## A place or a speed as short text, for the packet of an ask.
static func pack_place(at: Vector3) -> StringName:
	return StringName("%.1f;%.1f;%.1f" % [at.x, at.y, at.z])


## Anything that is no place is the middle of the map.
static func read_place(text: String) -> Vector3:
	var parts := text.split(";")
	if parts.size() != 3 or not (parts[0].is_valid_float() and parts[1].is_valid_float() and parts[2].is_valid_float()):
		return Vector3.ZERO
	return Vector3(float(parts[0]), float(parts[1]), float(parts[2])).clampf(-CoopProtocol.WORLD_LIMIT, CoopProtocol.WORLD_LIMIT)


#region Server
static func pack(tree: SceneTree) -> Dictionary:
	var state := {}
	var throwers := tree.get_nodes_in_group(THROWERS).map(func(node: Node) -> Array: return node.call(&"pack"))
	if not throwers.is_empty():
		state["throwers"] = throwers
	var siege := tree.get_first_node_in_group(SIEGE)
	if siege != null:
		state["wagons_due"] = siege.call(&"pack")
	var lamps := SoulLamps.find(tree)
	if lamps != null:
		state["lamps"] = lamps.pack()
	var rules := DemonRules.find(tree)
	if rules != null:
		state["portals"] = rules.pack_portals()
		state["seals"] = rules.seals
	var guides := tree.get_nodes_in_group(LaneGuide.GROUP)
	if not guides.is_empty():
		var lit := {}
		for node in guides:
			var wave := (node as LaneGuide).lit_wave()
			if wave > 0:
				lit[String((node as LaneGuide).lane)] = wave
		state["lit"] = lit
	return state


static func take_ask(tree: SceneTree, hero: CoopHeroProxy, packet: Dictionary) -> void:
	var number := int(packet["number"])
	if packet["what"] == CoopProtocol.Ask.THROWER:
		var asked := thrower(tree, number)
		if asked != null:
			asked.call(&"take_ask", hero, hero.slot, StringName(packet["text"]), read_place(packet["other"]))
		return
	var lamps := SoulLamps.find(tree)
	if lamps != null:
		lamps.burst_for(hero, number)
#endregion


#region Client
## is_first: nothing has been said of the run to this machine yet, or not since the line was lost.
static func follow(tree: SceneTree, state: Dictionary, seat: int, is_first := false) -> void:
	var throwers: Array = state.get("throwers", [])
	for i in throwers.size():
		var mine := thrower(tree, i)
		if mine != null:
			mine.call(&"follow", throwers[i], is_first)
	var siege := tree.get_first_node_in_group(SIEGE)
	if siege != null and state.has("wagons_due"):
		siege.call(&"follow", state["wagons_due"])
	var lamps := SoulLamps.find(tree)
	if lamps != null and state.has("lamps"):
		lamps.follow(state["lamps"], seat)
	var rules := DemonRules.find(tree)
	if rules != null:
		rules.follow_portals(state.get("portals", []))
		# Each seal after the first look comes by its signal.
		if is_first and state.has("seals"):
			rules.seals = state["seals"]
			EventBus.dark_seals_changed.emit(rules.seals, rules.data.seals_per_surge)
	_follow_lit(tree, state.get("lit", {}), is_first)


## lit: zone -> the wave its road burns for. A road goes out with its wave by the signal of it; only a first look puts
## one out.
static func _follow_lit(tree: SceneTree, lit: Dictionary, is_first: bool) -> void:
	for node in tree.get_nodes_in_group(LaneGuide.GROUP):
		var guide := node as LaneGuide
		var wave: int = lit.get(String(guide.lane), 0)
		if wave > 0:
			if is_first:
				guide.stand_lit(wave)
			else:
				guide.follow(wave)
		elif is_first:
			guide.go_out()


## Something to see that the server told of (CoopMode.tell).
static func show(tree: SceneTree, what: Array) -> void:
	if what[0] == "lamp":
		var lamps := SoulLamps.find(tree)
		if lamps != null:
			lamps.show_burst(what[1], what[2])
		return
	var shown := thrower(tree, what[1])
	if shown != null:
		shown.call(&"show_ask", what[2], what[3], what[4] if what.size() > 4 else -1)
#endregion
