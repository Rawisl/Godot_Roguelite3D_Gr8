extends Node
## The boot picture on screens wider than it: nobody appears in sight, enemies, house and fox come in from the screen's real
## edge; the fox keeps a third of the width behind it and the house stops with its door two thirds across. On a 16:9 screen
## all is where it was baked.
## Run headless: godot --headless res://tests/test_boot_art_runner.tscn

const ART := preload("res://ui/screens/boot_art.gd")
const WIDE: Array[float] = [140.0, 293.0, 640.0]

var _passed := 0
var _failed := 0


func _ready() -> void:
	# _process finds its bar and its label by their unique names.
	var boot: Control = preload("res://ui/screens/boot.tscn").instantiate()
	boot.set_script(null)
	add_child(boot)
	var art := boot.get_node(^"Runner") as ART
	art.set_process(false)
	_test_picture(art)
	_test_baked_ways()
	for side in WIDE:
		art._side = side
		_test_places(art, side)
		_test_edges(art, side)
	for side: float in [0.0] + WIDE:
		for done_at: int in [-60, -5, 20, 70, 100]:
			_test_end(side, done_at)
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _test_picture(art: ART) -> void:
	art._side = 0.0
	assert_true(art._fox_shift() == 0.0 and art._house_lead() == ART.HOUSE_LEAD, "on a 16:9 screen the fox and the house keep their baked places")


## What lengthening the way in relies on: an enemy comes nearer by the same step and runs in strides of the same length.
func _test_baked_ways() -> void:
	for encounter in ART.ENCOUNTERS:
		var even := true
		for i in ART.STRIDE:
			var now: Array = ART.POSES[encounter.x + i]
			var later: Array = ART.POSES[encounter.x + i + ART.STRIDE]
			for part in range(1, now.size() - 1):
				even = even and now[part].slice(0, 4) == later[part].slice(0, 4) and now[part][4] - later[part][4] == ART.STRIDE * ART.ENEMY_STEP
		assert_true(even, "the enemy of frame %d comes in by even steps" % encounter.x)
		assert_true(ART.POSES[encounter.x - 1].size() == 2 and ART.POSES[encounter.x].size() > 2
				and ART.POSES[encounter.y].size() == 2 and ART.POSES[encounter.y - 1].size() > 2, "and its encounter is that long")


func _test_places(art: ART, side: float) -> void:
	var width := ART.WIDTH + side * 2.0
	assert_true(absf((side + ART.FOX_AT + art._fox_shift()) / width - 1.0 / 3.0) < 0.002, "%d more on either side: the fox keeps a third behind it" % side)
	var door := ART.DOOR_AT - (art._house_lead() - ART.HOUSE_LEAD) * art._pixels_per_tick()
	assert_true(absf((side + door) / width - 2.0 / 3.0) < 0.005, "and the door stops two thirds across")


func _test_edges(art: ART, side: float) -> void:
	for encounter in ART.ENCOUNTERS:
		var nearest := INF
		for part: Array in ART.POSES[encounter.x].slice(1, -1):
			nearest = minf(nearest, part[4])
		var first := nearest + art._fox_shift() + art._lead(encounter) * ART.ENEMY_STEP
		assert_true(first >= ART.WIDTH + side and first - ART.ENEMY_STEP < ART.WIDTH + side, "the enemy of frame %d is first drawn just outside" % encounter.x)


## Loading ends at a tick: an enemy in sight is fought to its end, none comes after it, and the house starts outside.
func _test_end(side: float, done_at: int) -> void:
	var boot: Control = preload("res://ui/screens/boot.tscn").instantiate()
	boot.set_script(null)
	add_child(boot)
	var art := boot.get_node(^"Runner") as ART
	art.set_process(false)
	art._side = side
	art._tick = done_at
	art._intro = mini(ART.RUN + done_at, ART.RUN)
	art._frame = maxi(done_at, 0)
	art.finish_loading()
	var in_sight := false
	for encounter in ART.ENCOUNTERS:
		in_sight = in_sight or (done_at >= encounter.x - art._lead(encounter) and done_at < encounter.y)
	var ends_clear: bool = art._solo_from <= 0 or ART.POSES[art._solo_from % ART.POSES.size()].size() == 2
	assert_true(in_sight == (art._solo_from > done_at) and ends_clear, "side %d, loaded at %d: the fox is alone from %d" % [side, done_at, art._solo_from])
	assert_true(-art._house_ticks * art._pixels_per_tick() >= side, "and the house comes from outside")
	boot.free()
