class_name CoopMode
extends RefCounted
## Whether this process is in a co-op run, and on which side. The systems of a normal run ask it in the few
## places where two players make a difference: time never stops or speeds up, nothing is written to the
## account, and on a player's machine the waves, the Fortress and the towers only follow the server.

enum Role { NONE, SERVER, CLIENT }

static var role := Role.NONE
## CLIENT: the CoopClient that carries this player's wishes to the server. SERVER: the CoopScenery that shows
## the units' effects on the clients.
static var link: Node = null
## CLIENT: which player this is, from 0. The two draw different cards out of the same run.
static var seat := 0


static func is_on() -> bool:
	return role != Role.NONE


static func is_client() -> bool:
	return role == Role.CLIENT


static func start(p_role: Role, p_link: Node = null) -> void:
	role = p_role
	link = p_link
	SaveManager.hold()


static func stop() -> void:
	role = Role.NONE
	link = null
	seat = 0
	SaveManager.release()


## Server: an effect of enemy_move_fx, to be shown on the players' machines. A server draws nothing itself.
static func echo(method: StringName, args: Array) -> void:
	if role == Role.SERVER and is_instance_valid(link):
		link.call(&"echo", method, args)


## Sends a wish to the server (CoopProtocol.Ask). Nothing happens here until the server answers.
static func ask(what: int, number := 0.0, text := &"", other := &"") -> void:
	if is_instance_valid(link):
		link.call(&"ask", what, number, text, other)
