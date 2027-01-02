class_name CoopMode
extends RefCounted
## Whether this process is in a co-op run, and on which side. The systems of a normal run ask it in the few
## places where several players make a difference: time never stops or speeds up, nothing is written to the
## account, and on a player's machine the waves, the Fortress and the towers only follow the server.

enum Role { NONE, SERVER, CLIENT }

static var role := Role.NONE
## CLIENT: the CoopClient that carries this player's wishes to the server. SERVER: the CoopScenery that shows
## the units' effects on the clients.
static var link: Node = null
## CLIENT: which player this is, from 0. Each draws other cards out of the same run.
static var seat := 0


static func is_on() -> bool:
	return role != Role.NONE


static func is_client() -> bool:
	return role == Role.CLIENT


static func is_server() -> bool:
	return role == Role.SERVER


static func start(p_role: Role, p_link: Node = null) -> void:
	role = p_role
	link = p_link
	SaveManager.hold()


static func stop() -> void:
	role = Role.NONE
	link = null
	seat = 0
	SaveManager.release()


## The run is over and the line closed: its last film and the results are those of a normal run, which may stop
## time. The account stays out of it until stop().
static func finish() -> void:
	role = Role.NONE
	link = null


## Client: whether this tower card can be drawn, or the other players have the last ones on their tables.
static func may_draw(card: StringName) -> bool:
	return not is_client() or not is_instance_valid(link) or bool(link.call(&"may_draw", card))


## Client: whether the server can hear a wish now. Whoever takes a price for one asks this first: a wish sent while the
## line is broken is lost.
static func is_heard() -> bool:
	return not is_client() or not is_instance_valid(link) or bool(link.call(&"is_heard"))


## Server: something every player gets or sees on their own machine (CoopGuestRun.show).
static func tell(what: Array) -> void:
	if role == Role.SERVER and is_instance_valid(link):
		link.emit_signal(&"shown", what)


## Server: a static function of an effect script (a key of CoopScenery.ECHOED) begins, to be called on the players'
## machines too. A server draws nothing itself. What one effect draws with another comes with the first there.
static func echo(maker: StringName, method: StringName, args: Array) -> void:
	if role == Role.SERVER and is_instance_valid(link):
		link.call(&"echo", maker, method, args)


## Server: the effect the last echo told of is this node, so that what is done to it later (refine) reaches the copies,
## and so does its end.
static func track(effect: Node) -> void:
	if role == Role.SERVER and is_instance_valid(link):
		link.call(&"track", effect)


## Server: a function that changes an effect already told of is called; the players' copies of it get the same call.
static func refine(effect: Node, method: StringName, args: Array) -> void:
	if role == Role.SERVER and is_instance_valid(link):
		link.call(&"refine", effect, method, args)


## Server: a function that builds thing is called; the players' machines build the same (CoopThings.BY_CALLS).
static func repeat(thing: Node3D, method: StringName, args: Array) -> void:
	if role == Role.SERVER and is_instance_valid(link):
		link.call(&"repeat", thing, method, args)


## Server: a boss has a part of itself (its model, its chains, its voice) do something by a call that no pose tells of. The
## players' copies of it do the same (CoopScenery.LIMB_CALLS).
static func act_out(limb: Node, method: StringName, args: Array) -> void:
	if role == Role.SERVER and is_instance_valid(link):
		link.call(&"act_out", limb, method, args)


## Client: a passive card of this player does move; the other players' copies of it do the same (CoopCards).
static func tell_card(card: StringName, move: StringName, args: Array) -> void:
	if is_client() and is_instance_valid(link):
		link.call(&"tell_card", card, move, args)


## Client: where the units this player's sword called up are (CoopHostShare).
static func tell_host(rows: Array) -> void:
	if is_client() and is_instance_valid(link):
		link.call(&"send_host", rows)


## Server: a unit or a player as plain values, for what a unit tells of itself in pack().
static func word_of(node: Node) -> Variant:
	return link.call(&"pack", node) if role == Role.SERVER and is_instance_valid(link) and is_instance_valid(node) else null


## Server: as word_of, for a unit. Null for one that has no number yet: its word would be a place, and no unit.
static func word_of_unit(unit: Node) -> Variant:
	var word: Variant = word_of(unit)
	return word if word is Array and word[0] == "@unit" else null


## Client: who that is here, null for nobody it knows.
static func node_of(word: Variant) -> Node:
	return link.call(&"node_of", word) if is_client() and is_instance_valid(link) and word is Array else null


## Sends a wish to the server (CoopProtocol.Ask). Nothing happens here until the server answers.
static func ask(what: int, number := 0.0, text := &"", other := &"") -> void:
	if is_instance_valid(link):
		link.call(&"ask", what, number, text, other)
