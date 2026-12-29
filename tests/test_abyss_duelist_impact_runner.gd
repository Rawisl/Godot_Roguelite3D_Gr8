extends "res://tests/test_abyss_duelist_runner.gd"
## How the heavy blows of the Abyss Duelist are felt: the shake of the camera and the hold of the game (BossFeel).


## Every cue moves the camera here, not only those of one or two moves: how each is felt is under test.
var _whole_feel := load("res://data/bosses/demon/abyss_duelist_feel.tres") as BossFeel


func run() -> void:
	_whole_feel.shaking.clear()
	watch()
	await test_impacts()


## Heavy blows strike the camera once and hold the game as they catch the commander, light ones do neither.
func test_impacts() -> void:
	var shakes: Array[float] = []
	var stops: Array[bool] = [false]
	# Milliseconds of the longest hold.
	var longest := [0]
	var began := [0]
	var held := [0]
	EventBus.screen_shake_requested.connect(func(force: float, source: StringName) -> void:
		if source == BossFeelPlayer.HEAVY:
			shakes.append(force))
	get_tree().process_frame.connect(func() -> void:
		if TimeManager.is_hit_stopped() and not stops[0]:
			held[0] += 1
			began[0] = Time.get_ticks_msec()
		if TimeManager.is_hit_stopped():
			longest[0] = maxi(longest[0], Time.get_ticks_msec() - began[0])
		stops[0] = TimeManager.is_hit_stopped())
	# Move, blows that strike the camera, holds as it hits, holds as it misses.
	for row: Array in [[&"three_cuts", 1, 1, 0], [&"pierce", 1, 1, 0], [&"sky_cleave", 1, 1, 1], [&"spin", 1, 1, 0], [&"twin_flurry", 2, 2, 0]]:
		for hits: bool in [true, false]:
			await meet(3.5)
			shakes.clear()
			held[0] = 0
			if hits:
				await taken(row[0])
			else:
				await slipped(row[0])
			await frames(30)
			var holds: int = row[2] if hits else row[3]
			assert_true(shakes.size() == row[1] and held[0] == holds, "%s, %s: felt %d times, held %d (%d, %d)" % [row[0], "caught" if hits else "missed",
					row[1], holds, shakes.size(), held[0]])
			await clean()
	assert_true(longest[0] >= 60, "a hold lasts long enough to be seen (%d ms)" % longest[0])
	await meet(3.5)
	GameState._settings[&"reduce_flash"] = true
	shakes.clear()
	held[0] = 0
	await play(boss, &"sky_cleave")
	GameState._settings.erase(&"reduce_flash")
	var full := boss.boss().feel.find_cue(&"sky_cleave").strength(true)
	assert_true(held[0] == 0 and shakes.size() == 1 and shakes[0] < full, "with less flashing it only shakes, and less")
	commander.global_position = at(30.0, LANE - 90.0)
	shakes.clear()
	boss.feel(&"armour")
	await frames(20)
	assert_true(shakes.is_empty() and held[0] == 0, "far from the commander nothing is felt")
	await clean()


## Plays a move against a commander who stands still, slowly enough for two holds in a row.
func taken(id: StringName) -> void:
	start(id)
	TimeManager.set_slow(2.0)
	while boss.move != null:
		await get_tree().physics_frame
	TimeManager.set_slow(1.0)


## Plays a move against a commander who slips through every blow of it.
func slipped(id: StringName) -> void:
	start(id)
	TimeManager.set_slow(4.0)
	while boss.move != null:
		commander._cast_iframe = true
		await get_tree().physics_frame
	TimeManager.set_slow(1.0)
	commander._cast_iframe = false
