class_name CoopThings
extends Node
## What runs by itself once a unit has let it go: a shard of ice, a crack, a meteor, a spell of the Necromancer, a ring of
## a boss. The players' machines build the same thing and let it run; it hurts nobody there (BattleSide.foes), and it goes
## when the server's own does.

## Built by their own _ready from their fields: all of these travel, the private ones too.
const BY_FIELDS: Array[String] = [
	"res://levels/cave/enemies/frost_shard.gd", "res://levels/cave/enemies/soul_wave.gd", "res://levels/cave/enemies/axe_split.gd",
	"res://levels/cave/enemies/ice_volley.gd", "res://levels/cave/enemies/deadly_arrow.gd", "res://levels/cave/enemies/snowball.gd",
	"res://levels/cave/enemies/frost_pool.gd", "res://levels/cave/enemies/blizzard.gd", "res://levels/cave/enemies/spider_web.gd",
	"res://levels/inferno/enemies/fissure.gd", "res://levels/inferno/enemies/ember_fist.gd",
	"res://levels/cave/enemies/bone_pile.gd", "res://levels/cave/enemies/head_bomb.gd",
	"res://levels/cave/enemies/rock_pillar.gd",
	"res://entities/enemy/demon/boss/shadow_dragon/shadow_hand.gd",
	# What a tower card lays: the server pulls, burns and weakens with it, a player's machine only draws it.
	"res://entities/tower/laser_hole.gd", "res://entities/tower/gravity_shot.gd", "res://entities/tower/smoke_shot.gd",
]
## Built by the functions called on them (CoopMode.repeat), each of which is called there too.
const BY_CALLS: Array[String] = [
	"res://entities/enemy/skills/scythe_boomerang.gd",
	"res://entities/enemy/demon/demon_meteor.gd", "res://entities/enemy/demon/boss/black_dragon/dragon_meteor.gd",
	"res://entities/enemy/demon/boss/demon_wave.gd", "res://entities/enemy/demon/boss/abyss_duelist/duelist_wave.gd",
	"res://entities/enemy/demon/boss/abyss_duelist/duel_ring.gd", "res://entities/enemy/demon/boss/abyss_duelist/parry_ripple.gd",
	"res://entities/enemy/demon/boss/brood_queen/brood_mark.gd", "res://entities/enemy/demon/boss/brood_queen/brood_portal.gd",
	"res://entities/enemy/demon/boss/brood_queen/egg_toss.gd", "res://entities/enemy/demon/boss/chained_dragon/dragon_mark.gd",
	"res://entities/enemy/demon/boss/sacrifice_hierophant/rite_ring.gd", "res://entities/enemy/demon/boss/sacrifice_hierophant/victim_mark.gd",
	"res://entities/enemy/demon/boss/sacrifice_hierophant/blood_thread.gd", "res://entities/enemy/demon/boss/sacrifice_hierophant/blood_offering.gd",
	"res://entities/enemy/demon/boss/sacrifice_hierophant/rain_drop.gd", "res://entities/enemy/demon/boss/sacrifice_hierophant/void_hand.gd",
	"res://entities/enemy/demon/boss/shadow_dragon/shadow_stain.gd", "res://entities/enemy/demon/boss/shadow_dragon/night_veil.gd",
	"res://entities/enemy/demon/elite/elite_wave.gd", "res://entities/enemy/demon/elite/blood_loan.gd",
	"res://entities/enemy/demon/elite/demon_gate.gd", "res://entities/enemy/demon/elite/stone_mound.gd",
	"res://entities/enemy/necromancer/necro_beam.gd", "res://entities/enemy/necromancer/necro_cloud.gd",
	"res://entities/enemy/necromancer/necro_column.gd", "res://entities/enemy/necromancer/necro_meteor.gd",
	"res://entities/enemy/necromancer/necro_orb.gd", "res://entities/enemy/necromancer/necro_phantom.gd",
	"res://entities/enemy/necromancer/necro_pillar.gd", "res://entities/enemy/necromancer/necro_poison_trail.gd",
	"res://entities/enemy/necromancer/necro_ring.gd", "res://entities/enemy/necromancer/necro_star.gd",
	"res://entities/enemy/necromancer/necro_wave.gd",
	"res://entities/enemy/demon/boss/abyss_duelist/duelist_trap.gd", "res://entities/enemy/demon/boss/abyss_duelist/duelist_echo.gd",
	"res://entities/enemy/demon/boss/shadow_dragon/shadow_shroud.gd", "res://entities/enemy/demon/boss/sacrifice_hierophant/blood_chain.gd",
	"res://entities/enemy/demon/boss/sacrifice_hierophant/blood_orb.gd", "res://entities/enemy/demon/boss/sacrifice_hierophant/blood_pulse.gd",
	"res://entities/enemy/demon/boss/sacrifice_hierophant/death_seal.gd", "res://entities/enemy/demon/boss/sacrifice_hierophant/buried_hands.gd",
	"res://art/vfx/demon_mist.gd", "res://art/vfx/iron/iron_breath.gd",
	"res://entities/enemy/demon/boss/dragon/dragon_stream_sign.gd", "res://entities/enemy/demon/demon_pool.gd",
]
## Shown as the server has them from one word to the next (pack() and follow()): script -> its scene.
const BY_STATE: Dictionary[String, String] = {
	"res://entities/enemy/demon/boss/chained_dragon/dragon_links.gd": "res://entities/enemy/demon/boss/chained_dragon/dragon_links.tscn",
	"res://entities/enemy/demon/boss/chained_dragon/dragon_tether.gd": "res://entities/enemy/demon/boss/chained_dragon/dragon_anchor.tscn",
	"res://entities/enemy/demon/boss/chained_dragon/dragon_wreck.gd": "",
}
## What stands on the field for a while and takes part in the fight: somebody who comes in is told of what stands already.
const STANDING: Array[String] = [
	"res://entities/enemy/demon/elite/demon_gate.gd", "res://entities/enemy/demon/elite/stone_mound.gd",
]
## Ticks between two words of these.
const STATE_EVERY := 4
## A spell aimed this near a commander is aimed at that commander.
const AT_HERO := 2.5

var scenery: CoopScenery
## Server: thing -> its number. Client: number -> its copy.
var _numbers: Dictionary[Node, int] = {}
var _copies: Dictionary[int, Node3D] = {}
var _last := 0
## Server: a thing of STANDING -> {"made": the word that made it, "calls": the words of the calls on it since}.
var _standing: Dictionary[Node, Dictionary] = {}
## Server: somebody new has come, and what stands is to be told again.
var _anew := false
## Client: the Necromancer's spells, which their boss ticks on the server, and the pool his cloud drips into.
var _spells: Array[NecroSpell] = []
var _trail: NecroPoisonTrail
## Server: thing -> what was last told of it. Client: the copies, and ticks since the last word.
var _states: Dictionary[Node, Array] = {}
## Untyped: a copy that was freed is still a key to erase.
var _follows := {}
var _ticks := 0


## What lies on the field for the sword to break (Choppable, the ice spider's web).
static func to_cut(tree: SceneTree) -> Array[Node]:
	return tree.get_nodes_in_group(&"enemy_skill_object").filter(func(thing: Node) -> bool: return thing.has_method(&"take_swing"))


#region Server
## The swing of a player: what it cuts is cut on every machine.
func take_swing(hero: Node3D, direction: Vector3) -> void:
	for thing in to_cut(get_tree()):
		if thing.call(&"take_swing", hero, direction) and _numbers.has(thing):
			scenery.shown.emit(["thing_call", _numbers[thing], &"cut", [scenery.pack(hero), direction]])


## A new node of the field (CoopScenery).
func meet(node: Node) -> void:
	var script := (node.get_script() as Script).resource_path
	if script in BY_FIELDS:
		_tell_fields.call_deferred(node)
	elif BY_STATE.has(script):
		_states[node] = []
		node.tree_exiting.connect(func() -> void: _states.erase(node), CONNECT_ONE_SHOT)


func _tell_states() -> void:
	for thing: Node in _states.keys():
		if not is_instance_valid(thing) or thing.is_queued_for_deletion():
			continue
		var state: Array = thing.call(&"pack")
		if _states[thing] == state:
			continue
		_states[thing] = state
		if not _numbers.has(thing):
			_number(thing)
		scenery.shown.emit(["thing_state", _numbers[thing], BY_STATE.keys().find(CoopScenery.script_of(thing)), state])


## Somebody new has come: everything that still stands is told again.
func tell_anew() -> void:
	for thing in _states:
		_states[thing] = []
	_anew = true


## In one word, so that all of it is there before the first call on any of it: one gate leads to another.
func _tell_standing() -> void:
	var rows := []
	for thing: Node in _standing:
		if is_instance_valid(thing) and not thing.is_queued_for_deletion():
			rows.append([_standing[thing]["made"], _standing[thing]["calls"], thing.call(&"age")])
	scenery.shown.emit(["things_standing", rows])


func _tell_fields(node: Variant) -> void:
	if not is_instance_valid(node) or not (node as Node).is_inside_tree():
		return
	var fields := {}
	for field in _fields(node, true):
		fields[field] = scenery.pack(node.get(field))
	scenery.shown.emit(["thing", _number(node), BY_FIELDS.find(CoopScenery.script_of(node)), fields, (node as Node3D).global_position,
			node.scene_file_path, (node as Node3D).global_rotation.y])


## A function that builds thing, or changes it, is called with args.
func repeat(thing: Node3D, method: StringName, args: Array) -> void:
	var which := BY_CALLS.find(CoopScenery.script_of(thing))
	if which < 0 and not _numbers.has(thing):
		return
	# A thing goes when the server's does, so it may be told to last for ever.
	var plain := args.map(func(value: Variant) -> Variant: return ["@inf"] if value is float and is_inf(value) else scenery.pack(value))
	if _numbers.has(thing):
		call_later(thing, ["thing_call", _numbers[thing], method, plain])
		return
	var number := _number(thing)
	var fields := {}
	for field in _fields(thing, false):
		fields[field] = scenery.pack(thing.get(field))
	# Where it stands is known at the end of the tick at the latest, and so is what its boss sets on it by hand.
	_tell_made.call_deferred(thing, [number, which, thing.scene_file_path, thing.is_inside_tree(), fields, method, plain])


## Server: a later call on a thing, told after what was made this tick; dropped when the thing is gone by then.
func call_later(thing: Object, message: Array) -> void:
	_tell_call.call_deferred(thing, message)


func _tell_call(thing: Variant, message: Array) -> void:
	if is_instance_valid(thing) and _numbers.has(thing):
		scenery.shown.emit(message)
		if _standing.has(thing):
			(_standing[thing]["calls"] as Array).append(message)


func _tell_made(thing: Variant, made: Array) -> void:
	if not is_instance_valid(thing) or not (thing as Node).is_inside_tree():
		return
	var body := thing as Node3D
	# Whom it goes along with is often set on it right after.
	for property in body.get_property_list():
		var bearer: Variant = body.get(property["name"]) if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE != 0 else null
		if not String(property["name"]).begins_with("_") and (bearer is Enemy or bearer is CoopHeroProxy):
			made[4][property["name"]] = scenery.pack(bearer)
	var message := ["thing_made"] + made + [body.global_position, body.global_rotation.y, _ties(body), body.visible]
	scenery.shown.emit(message)
	if CoopScenery.script_of(body) in STANDING:
		_standing[body] = {"made": message, "calls": []}


## What a spell asks its boss for as it goes: where it comes from and whom it is meant for.
func _ties(thing: Node3D) -> Array:
	var spell := thing as NecroSpell
	if spell == null or not spell.owner_boss is Necromancer:
		return []
	var boss := spell.owner_boss as Necromancer
	var from := thing.global_position
	var aim: Variant = null
	if spell is NecroBeam:
		from = (spell as NecroBeam).origin_fn.call()
		aim = _aim_of((spell as NecroBeam).aim_fn.call(), boss)
	elif spell is NecroMeteor:
		aim = _aim_of((spell as NecroMeteor).aim_fn.call(), boss)
	return [scenery.pack(boss), from - boss.global_position, aim]


func _aim_of(at: Vector3, boss: Necromancer) -> Array:
	var hero := boss._get_valid_commander()
	if hero != null and at.distance_to(hero.global_position) < AT_HERO:
		return [scenery.pack(hero), at - hero.global_position]
	return [null, at]


## A new number. A node taken from a pool gets a new one each time; the last of them is the one that is gone with it.
func _number(thing: Node) -> int:
	_last += 1
	if not _numbers.has(thing):
		thing.tree_exiting.connect(func() -> void:
			var number: int = _numbers[thing]
			_numbers.erase(thing)
			_standing.erase(thing)
			scenery.shown.emit(["thing_gone", number]), CONNECT_ONE_SHOT)
	_numbers[thing] = _last
	return _last


## Server: 0 for what has no number.
func number_of(thing: Node) -> int:
	return _numbers.get(thing, 0)


## The names of its plain fields, and of those that name a unit or a commander when the private ones are asked for.
static func _fields(node: Node, with_private: bool) -> Array[String]:
	var names: Array[String] = []
	for property in node.get_property_list():
		var name: String = property["name"]
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0 or name.begins_with("_") and not with_private:
			continue
		var value: Variant = node.get(name)
		if value == null or value is Callable or value is Signal or value is Dictionary:
			continue
		if value is Array and ((value as Array).is_empty() or (value as Array).any(func(item: Variant) -> bool: return item is Object)):
			continue
		if value is Node and not (value is Enemy or value is CoopHeroProxy) or value is Material:
			continue
		names.append(name)
	return names
#endregion


#region Client
func show(what: Array) -> void:
	match what[0]:
		"thing":
			if what[2] < 0 or what[2] >= BY_FIELDS.size():
				return
			var thing := _new(what[5], BY_FIELDS[what[2]])
			if thing == null:
				return
			_set_fields(thing, what[3])
			scenery.holder.add_child(thing)
			thing.global_position = what[4]
			thing.global_rotation.y = what[6]
			_keep(what[1], thing)
		"thing_made":
			_make(what)
		"things_standing":
			_stand_anew(what[1])
		"thing_state":
			_follow(what)
		"thing_call":
			var known: Variant = _copies.get(what[1])
			if is_instance_valid(known):
				_call(known, what[2], what[3])
		"thing_gone":
			var gone: Variant = _copies.get(what[1])
			_copies.erase(what[1])
			if is_instance_valid(gone) and not (gone as Node).is_queued_for_deletion():
				# A pooled effect goes back to its pool: freed, the pool would hand it out again.
				if (gone as Node).get_parent() is AbyssPool:
					AbyssPool.give_back(gone)
				else:
					(gone as Node).queue_free()


static func _new(scene: String, script: String) -> Node3D:
	if scene.is_empty():
		return (load(script) as GDScript).new()
	if not (scene.begins_with("res://entities/enemy/") or scene.begins_with("res://levels/")) or not ResourceLoader.exists(scene):
		return null
	return (load(scene) as PackedScene).instantiate() as Node3D


func _follow(what: Array) -> void:
	if what[2] < 0 or what[2] >= BY_STATE.size():
		return
	var known: Variant = _copies.get(what[1])
	if not is_instance_valid(known):
		var thing := _new(BY_STATE.values()[what[2]], BY_STATE.keys()[what[2]])
		scenery.holder.add_child(thing)
		_keep(what[1], thing)
		known = thing
	(known as Node).call(&"follow", what[3])
	if (known as Node).has_method(&"go"):
		_follows[known] = 0


func _make(what: Array) -> void:
	if what[2] < 0 or what[2] >= BY_CALLS.size():
		return
	var scene: String = what[3]
	var thing := _new(scene, BY_CALLS[what[2]])
	if thing == null:
		return
	_set_fields(thing, what[5])
	if not what[4] and not _call(thing, what[6], what[7]):
		thing.free()
		return
	scenery.holder.add_child(thing)
	thing.global_position = what[8]
	thing.global_rotation.y = what[9]
	thing.visible = what[11]
	_keep(what[1], thing)
	if what[4] and not _call(thing, what[6], what[7]):
		thing.queue_free()
		return
	if thing is NecroSpell:
		_tie(thing as NecroSpell, what[10])


## Everything of STANDING as the server has it now: rows of [the word that made it, the calls on it since, its age].
func _stand_anew(rows: Array) -> void:
	var numbers := rows.map(func(row: Array) -> int: return row[0][1])
	# One that went while the line was lost.
	for number: int in _copies.keys():
		var copy := copy_of(number)
		if copy != null and not numbers.has(number) and CoopScenery.script_of(copy) in STANDING:
			_copies.erase(number)
			copy.queue_free()
	for row: Array in rows:
		if copy_of(row[0][1]) == null:
			_make(row[0])
	for row: Array in rows:
		for call: Array in row[1]:
			show(call)
	for row: Array in rows:
		var copy := copy_of(row[0][1])
		if copy != null:
			copy.call(&"catch_up", row[2])


func _keep(number: int, thing: Node3D) -> void:
	# A node taken from a pool stands for its new number only.
	for old: int in _copies.keys():
		if is_same(_copies[old], thing):
			_copies.erase(old)
	_copies[number] = thing


## Client: null for what is not here.
func copy_of(number: int) -> Node3D:
	var known: Variant = _copies.get(number)
	return known if is_instance_valid(known) else null


## False when something it is to be called with is not here.
func _call(thing: Node3D, method: StringName, args: Array) -> bool:
	if thing.is_queued_for_deletion():
		return true
	var here := args.map(scenery.unpack)
	if here.has(CoopScenery.LOST) or method.begins_with("_") or not thing.has_method(method):
		return false
	thing.callv(method, here)
	return true


func _set_fields(thing: Node, fields: Dictionary) -> void:
	for field: String in fields:
		var value: Variant = scenery.unpack(fields[field])
		if not (value is Array and value == CoopScenery.LOST):
			thing.set(field, value)


func _tie(spell: NecroSpell, ties: Array) -> void:
	_spells.append(spell)
	if ties.is_empty():
		return
	var boss := scenery.unpack(ties[0]) as Node3D
	if boss == null:
		return
	var offset: Vector3 = ties[1]
	var at := spell.global_position
	var from := func() -> Vector3: return boss.global_position + offset if is_instance_valid(boss) else at
	if spell is NecroOrb:
		(spell as NecroOrb).follow_fn = from
	elif spell is NecroBeam:
		var beam := spell as NecroBeam
		beam.origin_fn = from
		beam.aim_fn = _aim_from(ties[2])
	elif spell is NecroMeteor:
		(spell as NecroMeteor).aim_fn = _aim_from(ties[2])
	elif spell is NecroPoisonTrail:
		_trail = spell as NecroPoisonTrail
	elif spell is NecroCloud:
		(spell as NecroCloud).on_drop = func(spot: Vector3) -> void:
			if is_instance_valid(_trail):
				_trail.add_spot(Vector3(spot.x, at.y, spot.z))


func _aim_from(aim: Array) -> Callable:
	var hero: Variant = scenery.unpack(aim[0])
	var offset: Vector3 = aim[1]
	if not hero is Node3D:
		return func() -> Vector3: return offset
	return func() -> Vector3: return (hero as Node3D).global_position + offset if is_instance_valid(hero) else offset


func _physics_process(delta: float) -> void:
	_ticks += 1
	if CoopMode.role == CoopMode.Role.SERVER:
		if _anew:
			_anew = false
			_tell_standing()
		if _ticks % STATE_EVERY == 0:
			_tell_states()
	for copy: Variant in _follows.keys():
		if not is_instance_valid(copy):
			_follows.erase(copy)
			continue
		_follows[copy] = mini(_follows[copy] + 1, STATE_EVERY)
		if _follows[copy] < STATE_EVERY:
			(copy as Node).call(&"go", float(_follows[copy]) / STATE_EVERY)
		elif _follows[copy] == STATE_EVERY:
			(copy as Node).call(&"go", 1.0)
	for i in range(_spells.size() - 1, -1, -1):
		var spell: Variant = _spells[i]
		if not is_instance_valid(spell) or (spell as Node).is_queued_for_deletion():
			_spells.remove_at(i)
		elif not (spell as NecroSpell).tick(delta):
			(spell as NecroSpell).vanish()
			_spells.remove_at(i)
#endregion
