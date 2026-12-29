class_name CoopField
extends RefCounted
## What a map has for its players to use, in a co-op run: the stone throwers of the Inferno, the soul lamps and the fallen
## towers of the dark point. The server has them. Their state goes to the players with that of the run
## (CoopHostRun.get_world_state), and what a player does with one is asked for (CoopProtocol.Ask.THROWER, LAMP).
## Maps without them send nothing.

const THROWERS := &"siege_catapult"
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
	var lamps := SoulLamps.find(tree)
	if lamps != null:
		state["lamps"] = lamps.pack()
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
static func follow(tree: SceneTree, state: Dictionary, seat: int) -> void:
	var throwers: Array = state.get("throwers", [])
	for i in throwers.size():
		var mine := thrower(tree, i)
		if mine != null:
			mine.call(&"follow", throwers[i])
	var lamps := SoulLamps.find(tree)
	if lamps != null and state.has("lamps"):
		lamps.follow(state["lamps"], seat)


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
