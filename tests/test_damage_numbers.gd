extends Node

## Automated test runner verifying floating damage numbers:
## - a hit on an enemy shows a white number, on the commander a red one, a heal a green "+n"
## - heals add up and show once per 0.5 s tick, even if healing stops before the tick
## - the first hit on a unit that sets its HP in _ready (wave-scaled, over 100) is not a heal
## - RESIST and IMMUNE show their tag in gray
## - hits close together on screen and in time add up into one number, whoever dealt them
## - an added hit makes the number swell then settle; a bigger total is larger and redder, up to a cap
## - hits landing in quick succession flash a number at most 3 times a second
## - at most 60 numbers on screen; the oldest is reused
## - nothing shows when disabled

const LAYER_SCRIPT := preload("res://art/vfx/damage_number_layer.gd")

@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var layer: DamageNumberLayer

func _ready() -> void:
	print("\n=======================================================")
	print("       AUTOMATED DAMAGE NUMBER TEST                    ")
	print("=======================================================")

	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 10, 10)
	cam.look_at(Vector3.ZERO)
	layer = LAYER_SCRIPT.new()
	add_child(layer)

	var enemy := _target(&"enemy", Vector3.ZERO)
	var commander := _target(&"commander", Vector3(3, 0, 0))
	await get_tree().process_frame

	var e_health: HealthComponent = enemy.get_node("Health")
	var c_health: HealthComponent = commander.get_node("Health")

	e_health.take_damage(DamageInfo.new(7))
	var item := _last()
	assert_true(item.amount == 7 and item.kind == DamageNumberLayer.Kind.NORMAL, "enemy hit shows a normal number")
	assert_true(layer._labels[_last_index()].label_settings.font_color.is_equal_approx(DamageNumberLayer.COLORS[DamageNumberLayer.Kind.NORMAL]), "normal number is white")
	var jitter: Vector3 = item.world - (enemy.global_position + DamageNumberLayer.HEAD_OFFSET)
	assert_true(absf(jitter.x) <= 0.3 and absf(jitter.z) <= 0.3, "random offset within 0.3 m")

	c_health.take_damage(DamageInfo.new(5))
	assert_true(_last().kind == DamageNumberLayer.Kind.COMMANDER, "commander hit shows a red number")

	c_health.hp = 50
	layer._last_hp[c_health] = 50
	for k in 6:
		c_health.heal(1)
		await get_tree().create_timer(0.05, true, false, true).timeout
	assert_true(_count(DamageNumberLayer.Kind.HEAL) == 0, "no heal number before the tick")
	await get_tree().create_timer(0.3, true, false, true).timeout
	assert_true(_count(DamageNumberLayer.Kind.HEAL) == 1 and layer._labels[_last_index()].text == "+6",
		"heal stopped early still shows its total +6 at the tick")

	await get_tree().create_timer(0.9, true, false, true).timeout
	# Counted as they appear: at 60 fps the loop outlasts the first number.
	var shown := {}
	for k in 22:
		c_health.heal(1)
		await get_tree().create_timer(0.05, true, false, true).timeout
		for number in layer._items:
			if number != null and number.kind == DamageNumberLayer.Kind.HEAL:
				shown[number] = true
	var ticks := shown.size()
	assert_true(ticks >= 2 and ticks <= 3, "steady healing shows one number per 0.5 s tick (%d)" % ticks)
	await get_tree().create_timer(0.6, true, false, true).timeout

	var scaled := ScaledEnemy.new()
	scaled.add_to_group(&"enemy")
	var s_health := HealthComponent.new()
	s_health.name = "Health"
	scaled.add_child(s_health)
	add_child(scaled)
	s_health.take_damage(DamageInfo.new(20))
	await get_tree().create_timer(0.6, true, false, true).timeout
	assert_true(_count(DamageNumberLayer.Kind.HEAL) == 0 and layer._heal_pending.is_empty(),
		"first hit on a unit with more HP than the scene default is not shown as a heal")
	scaled.queue_free()

	layer.show_number(enemy, 3, DamageNumberLayer.Kind.RESIST)
	assert_true(layer._labels[_last_index()].text.ends_with(tr("fbk.resist")), "RESIST tag shown")
	layer.show_number(enemy, 0, DamageNumberLayer.Kind.IMMUNE)
	assert_true(layer._labels[_last_index()].text == tr("fbk.immune"), "IMMUNE tag shown")

	var tower := Tower.new()
	var before := layer.active_count()
	e_health.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL, tower))
	e_health.take_damage(DamageInfo.new(12, Enums.DamageType.PHYSICAL, tower))
	assert_true(layer.active_count() == before + 1 and _last().amount == 22, "two hits in a row merge into 22")

	await get_tree().create_timer(layer.merge_window + 0.1, true, false, true).timeout
	before = layer.active_count()
	e_health.take_damage(DamageInfo.new(10, Enums.DamageType.PHYSICAL, tower))
	assert_true(layer.active_count() == before + 1 and _last().amount == 10, "a hit after the merge window starts a new number")
	await _test_merge_and_growth(enemy)

	var wallet := GoldManager.new()
	add_child(wallet)
	var gold_total := wallet.gold
	wallet.add_kill_gold(0.4, false, enemy.global_position)
	assert_true(wallet.gold == gold_total and _count(DamageNumberLayer.Kind.GOLD) == 0,
		"no coin popup before fractional gold is paid")
	wallet.add_kill_gold(1.6, false, enemy.global_position)
	var gold_slot := _last_index()
	assert_true(wallet.gold == gold_total + 2 and _last().kind == DamageNumberLayer.Kind.GOLD
		and layer._labels[gold_slot].text == "+2" and layer._gold_icons[gold_slot].visible,
		"paid kill gold shows the exact amount and a coin icon")
	await get_tree().process_frame
	layer._process(0.0)
	assert_true(layer._gold_icons[gold_slot].is_visible_in_tree(), "coin icon renders with its floating number")
	wallet.free()


	for i in 100:
		layer.show_number(enemy, i + 1, DamageNumberLayer.Kind.COMMANDER)
	assert_true(layer.active_count() == 60 and layer.get_child_count() == 60, "never more than 60 numbers")

	await get_tree().create_timer(1.0, true, false, true).timeout
	assert_true(layer.active_count() == 0, "numbers fade out")

	layer.enabled = false
	e_health.take_damage(DamageInfo.new(5))
	assert_true(layer.active_count() == 0, "nothing shows when disabled")

	tower.free()
	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done and DisplayServer.get_name() == "headless":
		get_tree().quit(0 if fails == 0 else 1)
		return

	enemy.queue_free()
	commander.queue_free()
	layer.enabled = true
	_demo(cam)


func _test_merge_and_growth(enemy: Node3D) -> void:
	await get_tree().create_timer(1.0, true, false, true).timeout
	var near := _target(&"enemy", enemy.position + Vector3(0.3, 0, 0))
	var far := _target(&"enemy", enemy.position + Vector3(-6, 0, 0))

	layer.show_number(enemy, 10)
	var slot := _last_index()
	layer.show_number(near, 15)
	assert_true(layer.active_count() == 1 and layer._items[slot].amount == 25 and layer._labels[slot].text == "25",
		"hits on two enemies side by side merge")
	layer.show_number(far, 5)
	assert_true(layer.active_count() == 2 and layer._items[slot].amount == 25, "a hit far away keeps its own number")
	layer.show_number(near, 3, DamageNumberLayer.Kind.RESIST)
	layer.show_number(near, 3, DamageNumberLayer.Kind.COMMANDER)
	assert_true(layer.active_count() == 4 and layer._items[slot].amount == 25, "other kinds do not merge into plain damage")

	# The curves are read at chosen times, so frame pacing cannot change the result.
	var item: DamageNumberLayer.FloatingNumber = layer._items[slot]
	var rest: float = layer._scale_of(item, item.born + layer.swell_time + layer.settle_time)
	var peak: float = layer._scale_of(item, item.born + layer.swell_time)
	var dip: float = layer._scale_of(item, item.born + layer.swell_time + layer.settle_time * 0.8)
	assert_true(is_equal_approx(peak, rest * layer.merge_pop) and dip < rest, "an added hit swells the number, then it dips and settles")
	var mid: float = item.born + layer.swell_time * 0.5
	var before_add: float = layer._scale_of(item, mid)
	var lift_before: float = layer._lift(item, mid)
	layer._add_to_number(slot, 10, mid, false)
	assert_true(is_equal_approx(layer._scale_of(item, mid), before_add) and is_equal_approx(layer._lift(item, mid), lift_before),
		"a hit added mid-pop carries on from the current size and height")

	item.first = TimeManager.pausable_real_time - layer.merge_max_time - 0.1
	layer.show_number(enemy, 1)
	assert_true(layer._items[slot].amount == 35, "a number past its longest merge time takes no more hits")

	var last_scale := 0.0
	var last_green := 2.0
	var grows := true
	for amount: int in [20, 60, 160, 320]:
		var sample := _sample(amount)
		var size_now: float = layer._scale_of(sample, 1.0)
		var green: float = layer._color_of(sample, 1.0).g
		grows = grows and size_now > last_scale and green < last_green
		last_scale = size_now
		last_green = green
	assert_true(grows, "a bigger total is larger and closer to red")
	var huge := _sample(99999)
	assert_true(is_equal_approx(layer._scale_of(huge, 1.0), layer.max_scale) and is_equal_approx(last_scale, layer.max_scale),
		"size reaches its cap at 1600% of a normal attack and stops there")
	assert_true(layer._ramp(_sample(20)) == 0.0 and layer._ramp(_sample(319)) < 1.0,
		"one normal attack is plain, just under 1600% is not full yet")

	# A hit every 0.1 s for 3 s, at chosen times.
	var flashes := {}
	for k in 30:
		layer._add_to_number(slot, 1, 100.0 + k * 0.1, false)
		flashes[item.flash_at] = true
	var most_per_second := 0
	for start: float in flashes:
		var in_second := flashes.keys().filter(func(at: float) -> bool: return at >= start and at < start + 1.0)
		most_per_second = maxi(most_per_second, in_second.size())
	assert_true(flashes.size() > 1 and most_per_second <= 3, "rapid hits flash a number at most 3 times a second (%d)" % most_per_second)

	for stand_in in get_tree().get_nodes_in_group(&"commander"):
		stand_in.remove_from_group(&"commander")
		stand_in.add_to_group(&"_stand_in")
	var fighter := StrongCommander.new()
	fighter.add_to_group(&"commander")
	add_child(fighter)
	assert_true(is_equal_approx(layer._normal_attack_damage(), 75.0), "the floor follows the commander's level")
	fighter.free()
	_test_stack()
	for stand_in in get_tree().get_nodes_in_group(&"_stand_in"):
		stand_in.remove_from_group(&"_stand_in")
		stand_in.add_to_group(&"commander")
	for i in layer._items.size():
		layer._release(i)
	near.free()
	far.free()


## Numbers apart share a draw layer, one that covers another goes over it with its edge and all.
func _test_stack() -> void:
	for i in 3:
		layer._labels[i].size = Vector2(80, 40)
		layer._labels[i].scale = Vector2.ONE
		layer._labels[i].position = [Vector2.ZERO, Vector2(30, 10), Vector2(400, 0)][i]
	var order: Array[int] = [0, 1, 2]
	layer._stack(order)
	var z := func(i: int) -> int: return layer._labels[i].z_index
	assert_true(z.call(0) == z.call(2) and layer._outlines[0].z_index == layer._outlines[2].z_index, "numbers apart share a draw layer")
	assert_true(layer._outlines[0].z_index < z.call(0) and z.call(0) < layer._outlines[1].z_index and layer._outlines[1].z_index < z.call(1),
		"a number over another hides what is under it")


## A settled plain number of this total, for a commander whose normal attack does 20.
func _sample(amount: int) -> DamageNumberLayer.FloatingNumber:
	var sample := DamageNumberLayer.FloatingNumber.new()
	sample.amount = amount
	sample.attack = 20.0
	return sample


## Visual check: one dummy per kind, spread along a row, each firing on its own beat forever.
func _demo(cam: Camera3D) -> void:
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 14.0
	cam.position = Vector3(0, 12, 12)
	cam.look_at(Vector3.ZERO)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-50, 30, 0)
	add_child(light)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 40)
	ground.mesh = plane
	ground.material_override = preload("res://art/materials/env_grass.tres")
	add_child(ground)

	var names := ["Normal", "Commander", "Heal (0.5 s)", "RESIST", "IMMUNE", "Rapid merge"]
	var dummies: Array[Node3D] = []
	for i in names.size():
		var d := _target(&"commander" if i == 1 else &"enemy", Vector3(-10 + i * 4, 0, 0))
		var body := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1, 1.6, 1)
		body.mesh = box
		body.position.y = 0.8
		d.add_child(body)
		var caption := Label3D.new()
		caption.text = names[i]
		caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		caption.position = Vector3(0, 0.2, 1.4)
		caption.font_size = 40
		caption.modulate = Color.BLACK
		d.add_child(caption)
		dummies.append(d)
	await get_tree().process_frame

	var healths: Array[HealthComponent] = []
	for d in dummies:
		healths.append(d.get_node("Health"))
	_drip_heal(healths[2])
	while is_inside_tree():
		for h in healths:
			h.hp = 50
			layer._last_hp[h] = 50
		healths[0].take_damage(DamageInfo.new(randi_range(5, 30)))
		healths[1].take_damage(DamageInfo.new(randi_range(5, 20)))
		layer.show_number(dummies[3], randi_range(2, 10), DamageNumberLayer.Kind.RESIST)
		layer.show_number(dummies[4], 0, DamageNumberLayer.Kind.IMMUNE)
		# Ten growing hits add up into one number that swells on each and climbs from white to red.
		for k in 10:
			layer.show_number(dummies[5], 8 + k * 6)
			await get_tree().create_timer(0.1).timeout
		await get_tree().create_timer(0.9).timeout

## 1 HP every 0.05 s like the heal station, stopping mid-tick so the wait-for-tick case shows too.
func _drip_heal(h: HealthComponent) -> void:
	while is_inside_tree():
		h.hp = 50
		layer._last_hp[h] = 50
		for k in 14:
			h.heal(1)
			await get_tree().create_timer(0.05).timeout
		await get_tree().create_timer(0.6).timeout


## A levelled commander.
class StrongCommander extends Node3D:
	func get_sword_raw_damage() -> float:
		return 50.0

	func get_weapon_dealt_bonus() -> float:
		return 0.5


## Sets its HP in _ready like Enemy does after the wave scale, above the HealthComponent default of 100.
class ScaledEnemy extends Node3D:
	func _ready() -> void:
		var h: HealthComponent = get_node("Health")
		h.max_hp = 250
		h.hp = 250


func _target(group: StringName, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.add_to_group(group)
	n.position = pos
	var h := HealthComponent.new()
	h.name = "Health"
	h.max_hp = 100
	n.add_child(h)
	add_child(n)
	return n

func _last_index() -> int:
	var best := -1
	var best_born := -INF
	for i in layer._items.size():
		var it: DamageNumberLayer.FloatingNumber = layer._items[i]
		if it != null and it.born >= best_born:
			best_born = it.born
			best = i
	return best

func _count(kind: DamageNumberLayer.Kind) -> int:
	var n := 0
	for it in layer._items:
		if it != null and it.kind == kind:
			n += 1
	return n

func _last() -> DamageNumberLayer.FloatingNumber:
	return layer._items[_last_index()]

func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		printerr("  [FAIL] %s" % test_name)
