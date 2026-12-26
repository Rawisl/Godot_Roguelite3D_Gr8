extends Node3D
## Acceptance runner for how the fox carries each sword between the swings (FoxCarry, FoxSwordCarry): the greatsword
## dragged along behind with both hands and the furrow it leaves (FrostDrag), the run with a blade in each hand, and
## steps of its own for every kind of sword. Prints PASS/FAIL then quits.

const COMMANDER := preload("res://entities/commander/commander.tscn")
const RUN := &"move/Running_A"
const IDLE := &"general/Idle_A"
const SWORDS: Array[StringName] = [&"sword_base", &"burn", &"frost", &"chain_lightning", &"rampage", &"swift"]
const SPEED := 5.0

var _passed := 0
var _failed := 0
## Where the bones are in the world with the carried pose on, which the skeleton only tells as it is posed.
var _bones: Dictionary[StringName, Vector3] = {}


func _ready() -> void:
	print("\n================ SWORD CARRY ================")
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	add_child(floor_body)
	await test_greatsword()
	await test_twin_blades()
	await test_steps()
	print("SWORD CARRY TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _check(on: bool, what: String) -> void:
	if on:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _commander(sword: StringName) -> CharacterBody3D:
	var commander: CharacterBody3D = COMMANDER.instantiate()
	add_child(commander)
	await get_tree().process_frame
	commander._apply_weapon(sword)
	commander.set_physics_process(false)
	commander.face_toward(Vector3.FORWARD)
	var skeleton: Skeleton3D = commander._body_sway.get_skeleton()
	skeleton.skeleton_updated.connect(func() -> void:
		for bone: StringName in [&"head", &"hips"]:
			_bones[bone] = skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
	if commander._sword_fx != null:
		commander._sword_fx.blade.floor_y = 0.0
	await get_tree().process_frame
	return commander


## Plays a clip for so many seconds while the commander goes along way; each_frame gets the frame's length.
func _play(commander: CharacterBody3D, clip: StringName, time: float, way := Vector3.ZERO, each_frame: Callable = Callable()) -> void:
	commander._anim_player.play(clip)
	if not way.is_zero_approx():
		commander.face_toward(way)
	while time > 0.0:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		time -= delta
		commander.global_position += way * SPEED * delta
		if each_frame.is_valid():
			each_frame.call(delta)


func test_greatsword() -> void:
	print("\n[the ice greatsword]")
	var commander := await _commander(&"frost")
	var carry: FoxSwordCarry = commander._sword_carry
	var fx: SwordFx = commander._sword_fx
	var drag := fx.get_node(^"Drag") as FrostDrag
	var seen := {"high": 0.0, "right": INF, "behind": INF, "hands": 0.0, "frames": 0}
	var watch := func(_delta: float) -> void:
		if carry.weight() < 1.0:
			return
		var tip := fx.blade.tip() - commander.global_position
		seen.frames += 1
		seen.high = maxf(seen.high, absf(tip.y))
		seen.right = minf(seen.right, tip.x)
		seen.behind = minf(seen.behind, tip.z)
		seen.hands = maxf(seen.hands, carry._left_mount.global_position.distance_to(carry._mount.global_position))
	await _play(commander, RUN, 0.9, Vector3.FORWARD, watch)
	_check(seen.frames > 10 and seen.high < 0.15, "Running, its tip stays on the ground (%.2f m off it at most)" % seen.high)
	_check(seen.right > 0.0 and seen.behind > 0.8, "to the right of the fox and behind it (%.2f m, %.2f m)" % [seen.right, seen.behind])
	_check(seen.hands < 0.4, "with the left hand on the grip as well (%.2f m from the right one)" % seen.hands)
	_check(drag.is_dragging() and drag._places.size() > 8 and drag._chips.emitting, "It cuts a furrow and throws up ice (%d places)" % drag._places.size())
	var off := func() -> float:
		var lies := fx.blade.tip() - fx.blade.global_position
		return rad_to_deg(Vector3.LEFT.angle_to(Vector3(lies.x, 0.0, lies.z)))
	await _play(commander, RUN, 0.02, Vector3.RIGHT)
	await get_tree().process_frame
	var turned: float = off.call()
	await _play(commander, RUN, 0.9, Vector3.RIGHT)
	_check(turned > off.call() + 12.0, "Round a corner the tip comes after (%.0f degrees off its way, then %.0f)" % [turned, off.call()])
	seen.high = 0.0
	seen.hands = 0.0
	seen.frames = 0
	await _play(commander, IDLE, 0.5, Vector3.ZERO, watch)
	_check(seen.frames > 5 and seen.high < 0.15 and seen.hands < 0.4, "Standing, both hands hold it the same way (%d frames, %.2f m, %.2f m)" % [seen.frames, seen.high, seen.hands])
	_check(not drag.is_dragging() and not drag._chips.emitting, "and nothing is torn up")
	await _play(commander, IDLE, drag.life)
	_check(drag._places.is_empty(), "The furrow is gone after a while")
	commander.face_toward(Vector3.FORWARD)
	commander._start_attack(1)
	await get_tree().create_timer(0.2).timeout
	_check(carry.weight() == 0.0 and not carry.is_dragging(), "A swing has the arms to itself")
	commander.free()


func test_twin_blades() -> void:
	print("\n[a blade in each hand]")
	var commander := await _commander(&"swift")
	var fx: SwordFx = commander._sword_fx
	var seen := {"hands": INF, "tips": INF, "bent": INF, "frames": 0}
	var watch := func(_delta: float) -> void:
		if commander._sword_carry.weight() < 1.0:
			return
		var chest := _bones[&"head"]
		var hips := _bones[&"hips"]
		seen.frames += 1
		# It runs to -Z, so behind is +Z.
		for hand: Node3D in [commander._sword_carry._left_mount, commander._sword_carry._mount]:
			seen.hands = minf(seen.hands, hand.global_position.z - chest.z)
		for blade: SwordBlade in [fx.blade, fx.off_blade]:
			seen.tips = minf(seen.tips, blade.tip().z - blade.global_position.z)
		seen.bent = minf(seen.bent, hips.z - chest.z)
	await _play(commander, RUN, 0.9, Vector3.FORWARD, watch)
	_check(seen.frames > 10 and seen.bent > 0.12, "It runs bent forward (the neck %.2f m ahead of the hips)" % seen.bent)
	_check(seen.hands > 0.1 and seen.tips > 0.3, "both hands and both blades behind it (%.2f m, %.2f m)" % [seen.hands, seen.tips])
	await _play(commander, IDLE, 0.4)
	_check(commander._sword_carry.weight() == 0.0, "Standing, it holds them as before")
	commander.free()


func test_steps() -> void:
	print("\n[steps]")
	var bounces := {}
	for sword: StringName in SWORDS:
		var commander := await _commander(sword)
		var carry: FoxCarry = commander._body_sway.carry
		bounces[sword] = Vector3(carry.bounce, carry.landing_dip, carry.shoulder_turn)
		_check(commander._sword_carry.carry == carry, "%s: body and arms carry it the same way" % sword)
		commander.free()
	_check(bounces[&"burn"] == bounces[&"chain_lightning"], "The two long swords share their steps")
	var kinds := {}
	for value: Vector3 in bounces.values():
		kinds[value] = true
	_check(kinds.size() == 5, "Every other sword has its own (%d kinds)" % kinds.size())
	_check(bounces[&"frost"].y > bounces[&"sword_base"].y and bounces[&"swift"].y < bounces[&"sword_base"].y,
		"The greatsword lands heavier than the plain sword, the two blades lighter")
