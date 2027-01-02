extends Node3D
## Automated test runner for the cocoons of the underground map in a co-op run, with the server's cocoon and a player's
## copy of it in one process, both stepped by hand under their own role and the state passed across as bytes:
## - the copy falls, lands, counts down, cracks and splits open with the server's, and only the server moves it on
## - somebody who comes in late sees the stage it is at, without the sounds of the ones before
## - it ends as the server says, and pays what the same cocoon pays in a game of one

const BROOD := preload("res://levels/cave/brood.tscn")
const Brood := preload("res://levels/cave/brood.gd")
const COMMANDER := preload("res://entities/commander/commander.tscn")
const GRUNT := preload("res://entities/enemy/grunt.tscn")
const MemorySave := preload("res://tests/memory_save.gd")
const STEP := 1.0 / 60.0
const COCOON := 12.0
const GOLD_EACH := 7

var passes := 0
var fails := 0
var commander: CharacterBody3D
var _line := Line.new()
var _sent := {}
var _made: Array[Node] = []
var _shakes := 0
## [gold, xp] of every enemy_died.
var _deaths: Array[Array] = []


## The line of the player's machine.
class Line extends Node:
	func send_hit(_id: int, _info: DamageInfo) -> void:
		pass

	func send_effect(_packet: PackedByteArray) -> void:
		pass

	func send_taunt(_id: int, _seconds: float, _lure: Variant) -> void:
		pass

	func node_of(word: Variant) -> Node:
		return word as Node

	func ask(_what: int, _number: float, _text: Variant, _other: Variant) -> void:
		pass

	func is_heard() -> bool:
		return true


class ErrorCounter extends Logger:
	var count := 0

	func _log_error(_function: String, _file: String, _line_number: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		count += int(error_type != ERROR_TYPE_WARNING)


func _ready() -> void:
	MemorySave.use()
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	add_child(_line)
	commander = COMMANDER.instantiate()
	add_child(commander)
	commander.set_physics_process(false)
	await get_tree().process_frame
	EventBus.screen_shake_requested.connect(func(_strength: float, reason: StringName) -> void:
		_shakes += int(reason == &"cave_enemy"))
	EventBus.enemy_died.connect(func(_id: StringName, _wave: int, gold: int, xp: float, _mithril: int, _at: Vector3,
			_source: StringName, _by_hero: bool, _is_boss: bool) -> void: _deaths.append([gold, xp]))

	await test_data()
	await test_whole_life()
	await test_only_the_server_moves_it_on()
	await test_slow_copy()
	await test_late_player()
	await test_words_again()
	await test_lost_word()
	await test_commander()
	await test_health()
	await test_endings()
	await test_rewards()
	await test_shake()
	await test_mark()

	_as(CoopMode.Role.NONE)
	OS.remove_logger(errors)
	assert_true(errors.count == 0, "no red error on the way (%d)" % errors.count)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)


#region Helpers
func _as(role: CoopMode.Role) -> void:
	CoopMode.role = role
	CoopMode.link = _line if role == CoopMode.Role.CLIENT else null


## A cocoon with a share of two, as the director drops one, under the server's role or in a game of one.
func _brood(at := Vector3(30, 0, 0), role := CoopMode.Role.SERVER) -> Brood:
	_as(role)
	var brood := BROOD.instantiate() as Brood
	brood.data = Brood.DEFAULT_DATA.duplicate()
	brood.share = [GRUNT, GRUNT] as Array[PackedScene]
	brood.gold_of = {GRUNT: GOLD_EACH}
	brood.cocoon_seconds = COCOON
	brood.spawn_wave = 3
	brood.position = at
	add_child(brood)
	brood.set_physics_process(false)
	_listen(brood)
	return brood


## A player's copy, made as the client makes one: no data, and the health the server's has.
func _copy(own: Brood, at := Vector3.ZERO) -> Brood:
	_as(CoopMode.Role.CLIENT)
	var unit := BROOD.instantiate() as Brood
	unit.position = at
	unit.spawn_wave = 3
	add_child(unit)
	unit.health.restore_state(own.health.hp, own.health.max_hp, 0.0)
	var puppet := CoopPuppet.new()
	puppet.setup(unit, _made.size() + 1, _line)
	puppet.set_physics_process(false)
	_listen(unit)
	return unit


## Counts the thuds and the cracks a cocoon sounds.
func _listen(brood: Brood) -> void:
	_made.append(brood)
	brood.set_meta(&"land", 0)
	brood.set_meta(&"crack", 0)
	brood.child_entered_tree.connect(func(node: Node) -> void:
		var voice := node as AudioStreamPlayer3D
		if voice == null:
			return
		var which := &"land" if voice.stream == Brood.LAND_SOUND else &"crack"
		brood.set_meta(which, int(brood.get_meta(which)) + 1))


func _state_of(own: Brood) -> Array:
	_as(CoopMode.Role.SERVER)
	return bytes_to_var(var_to_bytes(own.pack()))


func _tell(copy: Brood, state: Array) -> void:
	_as(CoopMode.Role.CLIENT)
	copy.follow(state)


## The server says it whenever it changes.
func _pass_on(own: Brood, copy: Brood) -> void:
	var state := _state_of(own)
	if _sent.get(own) != state:
		_sent[own] = state
		_tell(copy, state)


func _server_steps(own: Brood, count: int) -> void:
	_as(CoopMode.Role.SERVER)
	for i in count:
		own._physics_process(STEP)


func _copy_steps(copy: Brood, count: int, delta := STEP) -> void:
	_as(CoopMode.Role.CLIENT)
	for i in count:
		copy.roll_along(delta)


## Both for so many seconds, the words passed as they change.
func _run(own: Brood, copy: Brood, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		_server_steps(own, 1)
		_pass_on(own, copy)
		_copy_steps(copy, 1)


func _number(brood: Brood) -> int:
	return brood._count.text.to_int()


func _marks(brood: Brood) -> int:
	return brood.find_children("*", "SpawnCircle", false, false).size()


func _die(copy: Brood, how: StringName) -> void:
	_as(CoopMode.Role.CLIENT)
	(copy.net_link as CoopPuppet).die(how, false, how == &"HERO")


func _clear() -> void:
	_as(CoopMode.Role.NONE)
	for node: Variant in _made:
		if is_instance_valid(node):
			# While it is still there: the engine cannot list the exception of a freed body.
			commander.remove_collision_exception_with(node)
			node.queue_free()
	_made.clear()
	_sent.clear()
	commander.global_position = Vector3.ZERO
	await get_tree().process_frame
	await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
#endregion


func test_data() -> void:
	print("[TEST] a copy has data of its own")
	var own := _brood()
	var one := _copy(own, Vector3(-3, 0, 0))
	var other := _copy(own, Vector3(3, 0, 0))
	assert_true(one.data is CaveBroodData and other.data is CaveBroodData, "a copy made without data has the cocoon's")
	assert_true(one.data != other.data and one.data != Brood.DEFAULT_DATA, "each its own, not the shared one")
	await _clear()


func test_whole_life() -> void:
	print("[TEST] a fall, a hang and a split, followed")
	var own := _brood()
	var copy := _copy(own)
	var off := 0.0
	var landed := [-1, -1]
	var hatched := [-1, -1]
	var apart := 0
	for i in roundi((1.5 + COCOON + 1.0) / STEP):
		_server_steps(own, 1)
		_pass_on(own, copy)
		_copy_steps(copy, 1)
		var pair: Array[Brood] = [own, copy]
		for side in 2:
			if landed[side] < 0 and pair[side].stage == Brood.Stage.COCOON:
				landed[side] = i
			if hatched[side] < 0 and pair[side].stage == Brood.Stage.RIFT:
				hatched[side] = i
		if own.stage == Brood.Stage.FALLING and copy.stage == Brood.Stage.FALLING:
			off = maxf(off, absf(own._cocoon.position.y - copy._cocoon.position.y))
		if own.stage == Brood.Stage.COCOON and copy.stage == Brood.Stage.COCOON and i > landed[0]:
			apart = maxi(apart, absi(_number(own) - _number(copy)))
	assert_true(off < 0.5, "it falls with the server's (%.2f m apart at most)" % off)
	assert_true(landed[0] > 0 and absi(landed[1] - landed[0]) <= 1, "lands with it (steps %s)" % [landed])
	assert_true(apart <= 1, "counts down with it (%d apart at most)" % apart)
	assert_true(hatched[0] > 0 and absi(hatched[1] - hatched[0]) <= 1, "and splits open with it (steps %s)" % [hatched])
	assert_true(own.get_meta(&"land") == 1 and copy.get_meta(&"land") == 1, "one thud on each")
	assert_true(own.get_meta(&"crack") == 2 and copy.get_meta(&"crack") == 2,
			"and the same cracks (%d and %d)" % [own.get_meta(&"crack"), copy.get_meta(&"crack")])
	await _clear()


func test_only_the_server_moves_it_on() -> void:
	print("[TEST] the copy waits for the server")
	var own := _brood()
	var copy := _copy(own)
	_run(own, copy, 3.0)
	_copy_steps(copy, roundi(20.0 / STEP))
	assert_true(copy.stage == Brood.Stage.COCOON and _number(copy) == 0 and is_zero_approx(copy._cocoon.position.y),
			"its time over, it hangs at nought until told (%s)" % copy._count.text)
	_server_steps(own, roundi(COCOON / STEP))
	_pass_on(own, copy)
	assert_true(own.stage == Brood.Stage.RIFT and copy.stage == Brood.Stage.RIFT, "and splits open when told")
	await _clear()


func test_slow_copy() -> void:
	print("[TEST] a copy a fifth slower than the server")
	var own := _brood()
	var copy := _copy(own)
	var apart := 0
	for i in roundi(11.0 / STEP):
		_server_steps(own, 1)
		_pass_on(own, copy)
		_copy_steps(copy, 1, STEP * 0.8)
		if own.stage == Brood.Stage.COCOON and copy.stage == Brood.Stage.COCOON:
			apart = maxi(apart, absi(_number(own) - _number(copy)))
	assert_true(apart <= 1, "its number stays with the server's (%d apart at most)" % apart)
	await _clear()


func test_late_player() -> void:
	print("[TEST] somebody who comes in late")
	var own := _brood()
	_server_steps(own, roundi(0.5 / STEP))
	var copy := _copy(own)
	assert_true(_marks(copy) == 0, "a copy marks no spot before it hears from the server")
	_tell(copy, _state_of(own))
	assert_true(copy.stage == Brood.Stage.FALLING and copy._cocoon.position.y > 1.0 and _marks(copy) == 1,
			"during the fall: in the air, its spot marked")
	_server_steps(own, roundi(8.5 / STEP))
	var hung := _copy(own)
	_tell(hung, _state_of(own))
	assert_true(hung.stage == Brood.Stage.COCOON and is_zero_approx(hung._cocoon.position.y) and hung._count.visible
			and absi(_number(hung) - _number(own)) <= 1 and _marks(hung) == 0,
			"while it hangs: on the floor with the number (%s of %s), no mark" % [hung._count.text, own._count.text])
	assert_true(hung.get_meta(&"land") == 0 and hung.get_meta(&"crack") == 0, "without the sounds it missed")
	_server_steps(own, roundi(COCOON / STEP))
	var split := _copy(own)
	_tell(split, _state_of(own))
	await get_tree().process_frame
	assert_true(split.stage == Brood.Stage.RIFT and not is_instance_valid(split._cocoon) and not split._count.visible
			and split.get_node("Model").get_child_count() > 0 and _marks(split) == 0, "once split: the rift alone")
	assert_true(split.get_meta(&"land") == 0 and split.get_meta(&"crack") == 0, "without a sound")
	await _clear()


func test_words_again() -> void:
	print("[TEST] a word said again")
	var own := _brood()
	var copy := _copy(own)
	_run(own, copy, 7.0)
	var word := _state_of(own)
	var number := copy._count.text
	var heard := [copy.get_meta(&"land"), copy.get_meta(&"crack")]
	_tell(copy, word)
	assert_true(copy._count.text == number and heard == [copy.get_meta(&"land"), copy.get_meta(&"crack")] and heard == [1, 1],
			"changes no number and sounds nothing (%s, %s)" % [copy._count.text, heard])
	_run(own, copy, COCOON)
	_tell(copy, word)
	assert_true(copy.stage == Brood.Stage.RIFT, "and one from before the split does not bring the cocoon back")
	await _clear()


func test_lost_word() -> void:
	print("[TEST] the word of the split is lost")
	var own := _brood()
	var copy := _copy(own)
	_run(own, copy, 3.0)
	_server_steps(own, roundi(COCOON / STEP))
	_copy_steps(copy, roundi(COCOON / STEP))
	assert_true(own.stage == Brood.Stage.RIFT and copy.stage == Brood.Stage.COCOON, "the copy still hangs")
	_run(own, copy, 1.5)
	assert_true(copy.stage == Brood.Stage.RIFT, "the next word splits it")
	await _clear()


func test_commander() -> void:
	print("[TEST] the sword and the body of the commander")
	var own := _brood(Vector3(60, 0, 0))
	var copy := _copy(own, Vector3(0, 0, -2.5))
	commander.aim_dir = Vector3.FORWARD
	commander.aim_point = Vector3.INF
	_tell(copy, _state_of(own))
	assert_true(commander._lunge_target() != copy, "the sword does not reach for one still falling")
	_run(own, copy, 2.0)
	assert_true(copy.stage == Brood.Stage.COCOON and commander._lunge_target() == copy, "it does for the cocoon")
	assert_true(not copy in commander.get_collision_exceptions(), "which stands in the way")
	_run(own, copy, COCOON)
	assert_true(copy.stage == Brood.Stage.RIFT and commander._lunge_target() == copy, "and for the rift")
	assert_true(copy in commander.get_collision_exceptions(), "which can be walked into")
	var late := _copy(own, Vector3(0, 0, 8))
	_tell(late, _state_of(own))
	assert_true(late in commander.get_collision_exceptions(), "for somebody who came late too")
	await _clear()


func test_health() -> void:
	print("[TEST] the health of the rift")
	var own := _brood()
	var copy := _copy(own)
	_run(own, copy, 3.0)
	own.health.restore_state(own.health.max_hp * 0.5, own.health.max_hp, 0.0)
	copy.health.restore_state(copy.health.max_hp * 0.5, copy.health.max_hp, 0.0)
	var before := own.health.max_hp
	_run(own, copy, COCOON)
	assert_true(own.health.max_hp > before and copy.health.max_hp == own.health.max_hp,
			"the copy's full health grows with it (%d and %d)" % [copy.health.max_hp, own.health.max_hp])
	assert_true(absf(float(copy.health.hp) / copy.health.max_hp - float(own.health.hp) / own.health.max_hp) < 0.01,
			"and it is as hurt as it was")
	await _clear()


func test_endings() -> void:
	print("[TEST] how a copy ends")
	var seconds := {"while it falls": 0.5, "while it hangs": 3.0, "once split": COCOON + 3.0}
	for when: String in seconds:
		var own := _brood()
		var copy := _copy(own)
		_run(own, copy, seconds[when])
		var model := copy.get_node("Model") as Node3D
		_die(copy, &"OTHER")
		await _wait(0.2)
		assert_true(is_instance_valid(copy) and not copy.is_queued_for_deletion() and model.scale.y < 0.9
				and not copy._count.visible and (copy._mark == null), "fallen in %s: it flattens, number and mark gone" % when)
		await _wait(0.8)
		assert_true(not is_instance_valid(copy), "and is gone within a second")

		var burst := _copy(own)
		_tell(burst, _state_of(own))
		_die(burst, &"HERO")
		assert_true(burst.is_queued_for_deletion(), "burst %s: gone at once" % when)
		await _clear()

	var alone := _brood(Vector3.ZERO, CoopMode.Role.NONE)
	for i in roundi(3.0 / STEP):
		alone._physics_process(STEP)
	alone.take_damage(DamageInfo.new(999999, Enums.DamageType.PHYSICAL, commander))
	assert_true(alone.is_queued_for_deletion(), "in a game of one a burst cocoon is gone at once, as before")
	await _clear()


func test_rewards() -> void:
	print("[TEST] what closing it pays")
	var alone := _brood(Vector3.ZERO, CoopMode.Role.NONE)
	for i in roundi(3.0 / STEP):
		alone._physics_process(STEP)
	_deaths.clear()
	alone.take_damage(DamageInfo.new(999999, Enums.DamageType.PHYSICAL, commander))
	var single: Array = _deaths[0] if _deaths.size() == 1 else [0, 0.0]
	await _clear()

	var own := _brood()
	var copy := _copy(own)
	_run(own, copy, 3.0)
	_deaths.clear()
	_die(copy, &"HERO")
	var shared: Array = _deaths[0] if _deaths.size() == 1 else [0, 0.0]
	assert_true(single[0] > 0 and shared[0] == single[0], "a player's machine pays the same gold (%s and %s)" % [shared[0], single[0]])
	assert_true(single[1] > 0.0 and is_equal_approx(shared[1], single[1]), "and XP (%s and %s)" % [shared[1], single[1]])
	await _clear()

	own = _brood()
	copy = _copy(own)
	_run(own, copy, COCOON + 2.0)
	var before := int(copy.data.gold_reward)
	own.share.pop_front()
	_pass_on(own, copy)
	assert_true(before == GOLD_EACH * 2 and copy.data.gold_reward == GOLD_EACH,
			"a unit let out takes its gold with it (%d then %d)" % [before, copy.data.gold_reward])
	await _clear()


func test_shake() -> void:
	print("[TEST] the shake of the landing")
	for near: bool in [true, false]:
		commander.global_position = Vector3(3.0 if near else 40.0, 0, 0)
		var alone := _brood(Vector3.ZERO, CoopMode.Role.NONE)
		_shakes = 0
		for i in roundi(2.0 / STEP):
			alone._physics_process(STEP)
		assert_true(_shakes == int(near), "a game of one, %s: %d" % ["near" if near else "far", _shakes])
		var own := _brood(Vector3.ZERO)
		_shakes = 0
		_server_steps(own, roundi(2.0 / STEP))
		assert_true(_shakes == 0, "the server asks for none (%d)" % _shakes)
		var copy := _copy(own, Vector3.ZERO)
		var falling := [Brood.Stage.FALLING, 0, COCOON, own.health.max_hp, 0]
		_tell(copy, falling)
		_shakes = 0
		_tell(copy, _state_of(own))
		assert_true(_shakes == int(near), "a player's machine, %s: %d" % ["near" if near else "far", _shakes])
		await _clear()
		commander.global_position = Vector3.ZERO


func test_mark() -> void:
	print("[TEST] the mark where it lands")
	var alone := _brood(Vector3.ZERO, CoopMode.Role.NONE)
	var mark := alone._mark
	assert_true(mark != null and mark.awake and _marks(alone) == 1, "it is marked while the cocoon falls")
	var ring := mark.find_children("*", "GeometryInstance3D", true, false)
	var body := HitReactionManager.body_meshes(alone)
	assert_true(not ring.is_empty() and ring.all(func(mesh: Node) -> bool: return not mesh in body), "a blow does not flash the mark")
	for i in roundi(2.0 / STEP):
		alone._physics_process(STEP)
	assert_true(alone.stage == Brood.Stage.COCOON and not mark.awake, "it fades as the cocoon lands")
	await _wait(mark.fade_time + 0.2)
	assert_true(_marks(alone) == 0, "and is gone after that")
	await _clear()
