class_name CoopHostCopies
extends Node3D
## The units another player's demon sword called up, as this machine shows them: the real scene of each kind, posed by
## a CoopPuppet from what its owner tells (CoopHostShare), with a HeroAlly that only draws. They are on no side here and
## on no collision layer, so nothing strikes them and they strike nothing. They stand by themselves, not under that
## player's fox, so they can finish sinking after it has gone.

## Seconds without a word of one before it falls.
const SILENT_GONE := 2.0
## Places are shown this much further back than the rest, so there is nearly always a next one to go to.
const LAG := 0.1
## Marks of one player kept at most.
const MARKS_KEPT := 20
const SWORD := &"rampage"
## Seconds between two pictures being built.
const BUILD_GAP := 0.05
## How far the wind-up or the blow of a boss has to step between two marks to be a new one.
const STEP_OF_A_BLOW := 0.3
## Seconds of wind-up of a pose no move of the boss names.
const WINDUP := 0.6
## The owner's calling sound lives in this scene.
const HOST_SCENE := "res://entities/commander/demon_host.tscn"

## Slot of a player -> number of a unit -> its copy.
var _copies: Dictionary[int, Dictionary] = {}
## Slot -> where that player's units were told to be, oldest first: [when, number -> row].
var _marks: Dictionary[int, Array] = {}
## Slot -> the fox whose units these are.
var _foxes: Dictionary[int, Variant] = {}
## Seconds until the next may be built.
var _wait := 0.0
## Units told of and not built yet, oldest first: "slot", "number", "told", "age" (seconds since it came up) and
## "fresh" (it was still rising when heard of). Putting a unit in the tree takes long enough to be seen, and who comes
## in late hears of every one at once: they are built one at a time, a moment apart.
var _queue: Array[Dictionary] = []
var _call: AudioStreamPlayer
## Held: a load of what nothing holds reads the file again, long enough to be seen.
var _weapon := load(CoopCards.WEAPON_PATH % SWORD) as WeaponData


class Copy:
	## The unit, its HeroAlly and its CoopPuppet; all freed with the unit when it has fallen.
	var unit: Variant
	var ally: Variant
	var puppet: Variant
	## Seconds of its time left, and since it was last heard of.
	var left := 0.0
	var silent := 0.0
	## Of a boss moved by its poses: their names, how far the last one was wound up, what was left of its blow, and
	## whether that one has been thrown.
	var poses: Array[StringName] = []
	var wind := 0.0
	var blow := 0.0
	var is_thrown := false


func _ready() -> void:
	var host := (load(HOST_SCENE) as PackedScene).instantiate()
	_call = host.get_node(^"Call") as AudioStreamPlayer
	host.remove_child(_call)
	host.free()
	add_child(_call)


## A unit of the player in slot came up, age seconds ago; told as CoopCards types the move "come".
func come(slot: int, fox: CoopAlly, told: Array, age: float) -> void:
	var number: int = told[2]
	var theirs: Dictionary = _copies.get_or_add(slot, {})
	var waiting := _queue.filter(func(one: Dictionary) -> bool: return one["slot"] == slot)
	var up := theirs.values().filter(func(one: Copy) -> bool: return is_instance_valid(one.unit) and not (one.unit as Enemy).is_dead)
	if age >= _seconds() or theirs.has(number) or up.size() + waiting.size() >= CoopProtocol.HOST_MOST \
			or waiting.any(func(one: Dictionary) -> bool: return one["number"] == number):
		return
	_foxes[slot] = fox
	_queue.append({"slot": slot, "number": number, "told": told, "age": age, "fresh": age < HeroAlly.RISE_TIME})


## Seconds one lasts.
func _seconds() -> float:
	return _weapon.get_param(&"ally_time")


# Not in tick: a slow frame runs two physics ticks, and building two would make the next one slower still.
func _process(delta: float) -> void:
	_wait -= delta
	while _wait <= 0.0 and not _queue.is_empty():
		var next: Dictionary = _queue.pop_front()
		if next["age"] < _seconds():
			_build(next["slot"], next["number"], next["told"], next["age"], next["fresh"])
			_wait = BUILD_GAP


func _build(slot: int, number: int, told: Array, age: float, is_fresh: bool) -> void:
	var seconds := _seconds()
	var theirs: Dictionary = _copies.get_or_add(slot, {})
	var unit := (load(CoopProtocol.UNIT_SCENES[told[3]]) as PackedScene).instantiate() as Enemy
	unit.is_ally = true
	unit.spawn_wave = told[6]
	unit.reward_scale = Vector4.ZERO
	# One that waited may have walked on since it was told of.
	var marks: Array = _marks.get(slot, [])
	var newest: Variant = null if marks.is_empty() else (marks.back()[1] as Dictionary).get(number)
	unit.position = told[0] if newest == null else newest["pos"]
	unit.rotation.y = told[1] if newest == null else newest["yaw"]
	add_child(unit)
	if told[4]:
		unit.make_elite(1.0)
	unit.scale = Vector3.ONE * float(told[5])
	var copy := Copy.new()
	copy.unit = unit
	var puppet := CoopPuppet.new()
	puppet.setup(unit, number, self)
	copy.puppet = puppet
	# One just called rises from the start; its time has run on all the same.
	var ally := HeroAlly.show_copy(unit, seconds, 0.0 if is_fresh else age)
	ally.left = seconds - age
	ally.arm(_weapon.get_param(&"ally_blast_radius"), _weapon.get_param(&"ally_blast_mult"))
	copy.ally = ally
	copy.poses = CoopHostShare.pose_names(unit)
	copy.left = seconds - age
	theirs[number] = copy
	# Once for those of one call, which come up one right after another.
	if is_fresh and not _call.playing and ally.is_heard():
		_call.play()


## Where the units of the player in slot were at the moment at.
func hear(slot: int, at: float, rows: Array) -> void:
	var theirs: Dictionary = _copies.get(slot, {})
	var by_number := {}
	for row: Dictionary in rows:
		by_number[row["number"]] = row
		if theirs.has(row["number"]):
			(theirs[row["number"]] as Copy).silent = 0.0
	var marks: Array = _marks.get_or_add(slot, [])
	marks.append([at, by_number])
	while marks.size() > MARKS_KEPT:
		marks.pop_front()


## Puts every copy where it was at the shown moment; those of a fox that fell, left the field or left the run melt.
## allies: slot -> CoopAlly.
func tick(shown: float, delta: float, allies: Dictionary) -> void:
	for one in _queue:
		one["age"] += delta
	for slot: int in _copies.keys():
		var fox: Variant = allies.get(slot)
		if not is_instance_valid(fox) or not is_same(fox, _foxes.get(slot)) or fox.is_dead or fox.is_away:
			_melt(slot)
			continue
		var theirs: Dictionary = _copies[slot]
		var between := _between(slot, shown - LAG)
		for number: int in theirs.keys():
			var copy: Copy = theirs[number]
			copy.left -= delta
			copy.silent += delta
			if not is_instance_valid(copy.unit):
				# Kept until its time is over, or word that it came up, sent again, would raise it once more.
				if copy.left <= 0.0:
					theirs.erase(number)
				continue
			if (copy.unit as Enemy).is_dead:
				continue
			if copy.silent > SILENT_GONE:
				(copy.ally as HeroAlly).fall_quietly()
			elif not between.is_empty():
				_pose(copy, number, between)


## The copy of that number of the player in slot; null or freed for none.
func copy_of(slot: int, number: int) -> Variant:
	var copy: Copy = _copies.get(slot, {}).get(number)
	return copy.unit if copy != null else null


## Takes them all away at once: the fight is about to be told anew.
func clear() -> void:
	for child in get_children():
		if child != _call:
			child.queue_free()
	_queue.clear()
	_copies.clear()
	_marks.clear()
	_foxes.clear()


func _melt(slot: int) -> void:
	for copy: Copy in _copies[slot].values():
		if is_instance_valid(copy.unit) and not (copy.unit as Enemy).is_dead:
			(copy.ally as HeroAlly).melt()
	_queue = _queue.filter(func(one: Dictionary) -> bool: return one["slot"] != slot)
	_copies.erase(slot)
	_marks.erase(slot)
	_foxes.erase(slot)


## The two marks around a moment as [from, to, share of the way], empty while there is none.
func _between(slot: int, moment: float) -> Array:
	var marks: Array = _marks.get(slot, [])
	while marks.size() > 1 and marks[1][0] <= moment:
		marks.pop_front()
	if marks.is_empty():
		return []
	var a: Array = marks[0]
	var b: Array = marks[1] if marks.size() > 1 else a
	var share := clampf(inverse_lerp(a[0], b[0], moment), 0.0, 1.0) if b[0] > a[0] else 1.0
	return [a[1], b[1], share]


func _pose(copy: Copy, number: int, between: Array) -> void:
	var to: Variant = between[1].get(number, between[0].get(number))
	if to == null:
		return
	var from: Variant = between[0].get(number, to)
	var share: float = between[2]
	var near: Dictionary = from if share < 0.5 else to
	var unit := copy.unit as Enemy
	if unit is DemonBoss:
		_show_move(copy, unit as DemonBoss, near)
	# Its own HP and nothing it suffers: what runs out is run out here (HeroAlly), and no word of the owner may undo it.
	(copy.puppet as CoopPuppet).show((from["pos"] as Vector3).lerp(to["pos"], share), lerp_angle(from["yaw"], to["yaw"], share), {
		"clip": near["clip"], "phase": near["phase"], "speed": near["speed"], "hp": unit.health.get_health_ratio(),
		"status": int(unit.health.shell > 0) * CoopProtocol.UNIT_SHELLED})


## A boss of the dark point shows a move by its pose. A dragon's model starts the motion as the pose is taken and
## throws it when told (take_pose, show_blow); the others read the pose off the boss.
func _show_move(copy: Copy, boss: DemonBoss, mark: Dictionary) -> void:
	var place: int = mark["clip"]
	var pose: StringName = copy.poses[place] if place < copy.poses.size() else &""
	var wind: float = mark["phase"]
	var blow: float = mark["speed"]
	# The same pose wound up once more is a new one.
	if pose != boss.pose or (pose != &"" and wind > 0.0 and (copy.is_thrown or wind < copy.wind - STEP_OF_A_BLOW)):
		if pose == &"":
			boss.pose = &""
		else:
			boss.take_pose(pose, _windup_of(boss, pose))
		copy.is_thrown = false
	if blow > copy.blow + STEP_OF_A_BLOW:
		boss.show_blow()
		copy.is_thrown = true
	copy.wind = wind
	copy.blow = blow


func _windup_of(boss: DemonBoss, pose: StringName) -> float:
	for move: DemonBossMove in boss.boss().moves:
		if move.pose == pose:
			return move.windup
	return WINDUP


#region What a CoopPuppet asks of its link: a picture has nothing to tell the server
func send_hit(_id: int, _info: DamageInfo) -> void:
	pass


func send_effect(_packet: PackedByteArray) -> void:
	pass


func send_taunt(_id: int, _seconds: float, _lure: Variant) -> void:
	pass
#endregion
