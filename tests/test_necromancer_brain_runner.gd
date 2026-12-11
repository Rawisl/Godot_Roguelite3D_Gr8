extends Node

## Automated runner for the Necromancer's pure rules and brain (no scene):
## - the last-stand blast rings (100 / 70 / 30 %, nothing past the radius)
## - the stage change's laser columns stay inside the ring and apart while in the air together
## - the big laser waits for 60 s alive, 10 s without a hit and its cooldown
## - a summon respects the per-cast and alive caps; stage 1 is mostly tier C and never A, stage 2 only B and A
## - a star stops homing near the commander; the combo is five phantoms in a 2-2-1 beat after a 2 s windup, the last harder
## - the brain: nothing while holding, the big laser first, a teleport when crowded, the vortex when far,
##   no summon at the cap, cooldowns gate (the shared phantom gap, each phantom's own, the step back), the same seed picks the same move

const NECRO_DATA: NecromancerBossData = preload("res://data/bosses/necromancer_boss.tres")

## Off when driven from the editor or godot-mcp, so results can still be read.
@export var quit_when_done := true

var passes: int = 0
var fails: int = 0
var failed_names: PackedStringArray = []


func _ready() -> void:
	print("\n=======================================================")
	print("        AUTOMATED NECROMANCER BRAIN RUNNER TEST        ")
	print("=======================================================")

	test_r1_blast_rings()
	test_r2_column_spots()
	test_r3_big_laser_gate()
	test_r4_summon_count_and_tiers()
	test_r5_star_and_combo()
	test_b1_holding_does_nothing()
	test_b2_big_laser_wins_when_ready()
	test_b3_close_commander_teleports()
	test_b4_far_commander_vortex_scores()
	test_b5_summon_respects_cap()
	test_b6_cooldowns_gate()
	test_b7_same_seed_same_choice()

	print("=======================================================")
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [passes, fails])
	print("=======================================================\n")
	if quit_when_done:
		get_tree().quit(0 if fails == 0 else 1)


func assert_true(cond: bool, test_name: String) -> void:
	if cond:
		passes += 1
		print("  [PASS] %s" % test_name)
	else:
		fails += 1
		failed_names.append(test_name)
		printerr("  [FAIL] %s" % test_name)


func assert_eq(got: Variant, want: Variant, test_name: String) -> void:
	assert_true(got == want, "%s (got %s, want %s)" % [test_name, str(got), str(want)])


#region Rules
func test_r1_blast_rings() -> void:
	var s := PackedFloat32Array([1.0, 0.7, 0.3])
	assert_eq(NecromancerRules.blast_share(0.0, 15.0, s), 1.0, "R1 centre takes full damage")
	assert_eq(NecromancerRules.blast_share(4.9, 15.0, s), 1.0, "R1 inner ring takes full damage")
	assert_true(is_equal_approx(NecromancerRules.blast_share(5.1, 15.0, s), 0.7), "R1 middle ring takes 70%")
	assert_true(is_equal_approx(NecromancerRules.blast_share(14.9, 15.0, s), 0.3), "R1 outer ring takes 30%")
	assert_eq(NecromancerRules.blast_share(15.1, 15.0, s), 0.0, "R1 nothing past 15 m")


func test_r2_column_spots() -> void:
	var d := NECRO_DATA
	var spots := NecromancerRules.column_spots(Vector3.ZERO, d.revive_strike_radius, d.revive_column_count,
			d.revive_column_interval, d.revive_column_fall_time, d.revive_column_spacing, _seeded_roll(3))
	assert_eq(spots.size(), d.revive_column_count, "R2 one spot per column")
	assert_true(spots.all(func(p): return Vector2(p.x, p.z).length() <= d.revive_strike_radius + 0.001), "R2 every column inside the 10 m ring")
	var apart := true
	for i in spots.size():
		for j in i:
			var together := float(i - j) * d.revive_column_interval < d.revive_column_fall_time
			if together and Vector2(spots[i].x - spots[j].x, spots[i].z - spots[j].z).length() < d.revive_column_spacing:
				apart = false
	assert_true(apart, "R2 columns in the air together never overlap")


func test_r3_big_laser_gate() -> void:
	var d := NECRO_DATA
	assert_true(not NecromancerRules.big_laser_ready(59.9, 30.0, 0.0, d), "R3 locked before 60 s alive")
	assert_true(not NecromancerRules.big_laser_ready(61.0, 9.9, 0.0, d), "R3 needs 10 s without a hit")
	assert_true(not NecromancerRules.big_laser_ready(61.0, 12.0, 0.5, d), "R3 waits for its cooldown")
	assert_true(NecromancerRules.big_laser_ready(60.0, 10.0, 0.0, d), "R3 ready at 60 s and 10 s")


func test_r4_summon_count_and_tiers() -> void:
	var d := NECRO_DATA
	assert_eq(NecromancerRules.summon_count(0, d), 4, "R4 at most 4 per summon")
	assert_eq(NecromancerRules.summon_count(6, d), 2, "R4 fills up to the alive cap")
	assert_eq(NecromancerRules.summon_count(8, d), 0, "R4 nothing at the cap")
	var p2 := NecromancerRules.pick_summons(2, 200, d, _seeded_roll(7))
	assert_true(p2.size() == 200 and p2.all(func(id): return d.summon_tier_b.has(id) or d.summon_tier_a.has(id)),
			"R4 stage 2 brings only tier B and A")
	var p1 := NecromancerRules.pick_summons(1, 1000, d, _seeded_roll(7))
	var c := p1.filter(func(id): return d.summon_tier_c.has(id)).size()
	assert_true(c > 700 and c < 900, "R4 stage 1 is mostly tier C (%d / 1000)" % c)
	assert_true(not p1.any(func(id): return d.summon_tier_a.has(id)), "R4 stage 1 never brings tier A")
	assert_true(d.summon_tier_b.has(&"sniper"), "R4 the Sniper is tier B")


func test_r5_star_and_combo() -> void:
	var d := NECRO_DATA
	assert_true(not NecromancerRules.star_homes(1.9, 10.0, d), "R5 a star inside 2 m and heading at the commander flies straight")
	assert_true(NecromancerRules.star_homes(2.1, 10.0, d), "R5 it keeps homing outside 2 m")
	assert_true(NecromancerRules.star_homes(1.5, 60.0, d), "R5 and inside 2 m when it is not heading at the commander")
	var steps := NecromancerRules.combo_schedule(d)
	assert_eq(steps.size(), 5, "R5 five hits")
	var want := [2.0, 2.2, 3.2, 3.4, 4.4]
	var close := true
	for i in 5:
		close = close and absf(float(steps[i].appear) - want[i]) < 0.001
	assert_true(close, "R5 2 s windup, then a 2-2-1 beat: 0.2, 1, 0.2, 1 s")
	var ghosts := {}
	for st in steps:
		ghosts[st.ghost] = true
	assert_eq(ghosts.size(), 5, "R5 every hit is a phantom of its own")
	assert_true(steps[0].clip != steps[1].clip and steps[0].clip != &"light_attack_3", "R5 light hits alternate LA1 and LA2")
	assert_eq(steps[4].clip, &"light_attack_3", "R5 the last hit is LA3")
	assert_true(steps[4].damage > steps[0].damage, "R5 the last hit is harder")
	assert_true(is_equal_approx(NecromancerRules.clip_speed_for(Vector2(0.4, 0.6), 0.25), 2.0), "R5 the clip speed puts the hit at the lead")
#endregion


#region Brain
func test_b1_holding_does_nothing() -> void:
	var s := _ready_situation()
	s.holding = true
	s.time_alive = 70.0
	s.no_hit_time = 20.0
	assert_eq(NecromancerBrain.decide(s, NECRO_DATA, _seeded_roll(1)), &"", "B1 a holding boss picks nothing")


func test_b2_big_laser_wins_when_ready() -> void:
	var s := _ready_situation()
	s.time_alive = 61.0
	s.no_hit_time = 11.0
	assert_eq(NecromancerBrain.decide(s, NECRO_DATA, _seeded_roll(1)), NecromancerBrain.BIG_LASER, "B2 the big laser goes first")
	s.commander_valid = false
	assert_eq(NecromancerBrain.decide(s, NECRO_DATA, _seeded_roll(1)), NecromancerBrain.BIG_LASER, "B2 also while the commander is down")


func test_b3_close_commander_teleports() -> void:
	var s := _ready_situation()
	s.dist = 3.0
	assert_eq(NecromancerBrain.decide(s, NECRO_DATA, _seeded_roll(1)), NecromancerBrain.TELEPORT, "B3 teleport under 4 m")


func test_b4_far_commander_vortex_scores() -> void:
	var s := _ready_situation()
	s.dist = 9.0
	assert_true(NecromancerBrain.score_all(s, NECRO_DATA)[NecromancerBrain.VORTEX] > 0.0, "B4 the vortex scores near its 10 m reach")
	s.dist = 11.0
	assert_eq(NecromancerBrain.score_all(s, NECRO_DATA)[NecromancerBrain.VORTEX], 0.0, "B4 no vortex past its 10 m reach")
	s.dist = 5.0
	assert_eq(NecromancerBrain.score_all(s, NECRO_DATA)[NecromancerBrain.VORTEX], 0.0, "B4 no vortex on a close commander")


func test_b5_summon_respects_cap() -> void:
	var s := _ready_situation()
	s.summons_alive = 8
	assert_eq(NecromancerBrain.score_all(s, NECRO_DATA)[NecromancerBrain.SUMMON], 0.0, "B5 no summon at the cap")


func test_b6_cooldowns_gate() -> void:
	var s := _ready_situation()
	s.cd_phantom = 2.0
	var sc := NecromancerBrain.score_all(s, NECRO_DATA)
	assert_true(sc[NecromancerBrain.PHANTOM_COMBO] == 0.0 and sc[NecromancerBrain.PHANTOM_SLAM] == 0.0
			and sc[NecromancerBrain.POISON_CLOUD] > 0.0, "B6 the shared phantom gap gates both phantoms, not the cloud")
	s = _ready_situation()
	s.dist = 6.0
	s.cd_combo = 5.0
	sc = NecromancerBrain.score_all(s, NECRO_DATA)
	assert_true(sc[NecromancerBrain.PHANTOM_COMBO] == 0.0 and sc[NecromancerBrain.PHANTOM_SLAM] > 0.0, "B6 each phantom has its own cooldown")
	s = _ready_situation()
	s.dist = 5.0
	s.cd_reposition = 3.0
	assert_eq(NecromancerBrain.score_all(s, NECRO_DATA)[NecromancerBrain.REPOSITION], 0.0, "B6 the step back waits for its cooldown")


func test_b7_same_seed_same_choice() -> void:
	var a := NecromancerBrain.decide(_ready_situation(), NECRO_DATA, _seeded_roll(42))
	var b := NecromancerBrain.decide(_ready_situation(), NECRO_DATA, _seeded_roll(42))
	assert_true(a != &"" and a == b, "B7 the same seed makes the same choice (%s)" % a)
#endregion


#region Helpers
func _ready_situation() -> NecromancerBrain.Situation:
	var s := NecromancerBrain.Situation.new()
	s.commander_valid = true
	s.dist = 10.0
	s.phase = 1
	s.time_alive = 20.0
	s.no_hit_time = 0.0
	return s


func _seeded_roll(seed_value: int) -> Callable:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return func() -> float: return rng.randf()
#endregion
