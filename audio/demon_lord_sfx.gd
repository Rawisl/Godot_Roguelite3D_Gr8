class_name DemonLordSfx
extends BossSfx
## The voice of one Demon Lord: every sound of its moves (DemonLord.sound), its steps, its heart, and what it does when it
## does nothing. The few that fill the whole field are played flat.
## Made by tools/audio/make_demon_lord_sfx.py.

## Name of a sound -> [kind, volume in dB, takes (0 for a single file of that name)]
const CUES: Dictionary[StringName, Array] = {
	&"sword_windup": [Kind.WINDUP, -7.0, 0], &"sword_windup_light": [Kind.WINDUP, -8.0, 0], &"cleave_swing": [Kind.PLAIN, -5.0, 0],
	&"sweep_swing": [Kind.PLAIN, -4.0, 0], &"fist_swing": [Kind.PLAIN, -7.0, 0], &"cleave_impact": [Kind.HEAVY, -2.0, 0],
	&"sweep_end": [Kind.PLAIN, -6.0, 0], &"fists_windup": [Kind.WINDUP, -8.0, 0], &"fists_impact": [Kind.HEAVY, -2.0, 0],
	&"chain_windup": [Kind.WINDUP, -8.0, 0], &"chain_throw": [Kind.PLAIN, -5.0, 0], &"chain_hit": [Kind.PLAIN, -4.0, 0],
	&"chain_miss": [Kind.PLAIN, -6.0, 0], &"plant_windup": [Kind.WINDUP, -6.0, 0], &"plant_impact": [Kind.HEAVY, -1.0, 0],
	&"throne_fire": [Kind.PLAIN, -11.0, 0],
	&"gate_cast": [Kind.WINDUP, -8.0, 0], &"gate_open": [Kind.PLAIN, -6.0, 0], &"gate_spawn": [Kind.PLAIN, -7.0, 0],
	&"gate_close": [Kind.PLAIN, -7.0, 0], &"drain_cast": [Kind.WINDUP, -8.0, 0], &"soul_fly": [Kind.PLAIN, -13.0, 0],
	&"soul_absorb": [Kind.PLAIN, -7.0, 0], &"dragon_cast": [Kind.WINDUP, -4.0, 0], &"dragon_pass": [Kind.HEAVY, -3.0, 0],
	&"dragon_end": [Kind.PLAIN, -8.0, 0], &"double_cast": [Kind.WINDUP, -9.0, 0], &"double_appear": [Kind.PLAIN, -13.0, 0],
	&"double_true": [Kind.PLAIN, -5.0, 0], &"double_cut": [Kind.PLAIN, -9.0, 0], &"double_vanish": [Kind.PLAIN, -9.0, 0],
	&"chains_cast": [Kind.WINDUP, -8.0, 0], &"chains_fall": [Kind.HEAVY, -4.0, 0], &"cage_lock": [Kind.PLAIN, -6.0, 0],
	&"cage_bolt_1": [Kind.HEAVY, -5.0, 0], &"cage_bolt_2": [Kind.HEAVY, -4.0, 0], &"cage_bolt_3": [Kind.HEAVY, -2.5, 0],
	&"chains_up": [Kind.PLAIN, -9.0, 0], &"brood_cast": [Kind.WINDUP, -9.0, 0], &"egg_fall": [Kind.WARNING, -9.0, 0],
	&"egg_land": [Kind.PLAIN, -6.0, 0],
	&"wing_windup": [Kind.WINDUP, -7.0, 0], &"wing_beat": [Kind.PLAIN, -5.0, 0], &"wing_dash": [Kind.PLAIN, -5.0, 0],
	&"wing_close": [Kind.PLAIN, -6.0, 0], &"leap_air": [Kind.WINDUP, -9.0, 0], &"pounce_impact": [Kind.HEAVY, -1.0, 0],
	&"kneel": [Kind.PLAIN, -6.0, 0], &"breath": [Kind.PLAIN, -12.0, 0], &"eye_windup": [Kind.WINDUP, -7.0, 0],
	&"eye_open": [Kind.PLAIN, -8.0, 0], &"eye_lock": [Kind.WINDUP, -10.0, 0], &"eye_hit": [Kind.HEAVY, -2.0, 0],
	&"eye_close": [Kind.PLAIN, -7.0, 0], &"ruin_start": [Kind.WARNING, -2.0, 0], &"ruin_blast": [Kind.HEAVY, -4.0, 0],
	&"ruin_last": [Kind.HEAVY, 0.0, 0], &"power_return": [Kind.PLAIN, -7.0, 0],
	&"armour_crack": [Kind.PLAIN, -4.0, 0], &"armour_burst": [Kind.WARNING, -2.0, 0], &"plate_clank": [Kind.PLAIN, -11.0, 0],
	&"body_opens": [Kind.PLAIN, -4.0, 0], &"wings_out": [Kind.WARNING, -1.0, 0], &"fall": [Kind.WARNING, -2.0, 0],
	&"fall_body": [Kind.HEAVY, -1.0, 0], &"burn_out": [Kind.PLAIN, -3.0, 0],
	&"step_armour": [Kind.BODY, -13.0, 3], &"step_rite": [Kind.BODY, -15.0, 3], &"step_flesh": [Kind.BODY, -12.0, 3],
	&"idle_armour": [Kind.BODY, -15.0, 0], &"idle_rite": [Kind.BODY, -15.0, 0], &"idle_flesh": [Kind.BODY, -14.0, 0],
	&"heart": [Kind.BODY, -14.0, 0],
}
## Heard all over the field alike.
const FLAT: Array[StringName] = [&"armour_burst", &"wings_out", &"ruin_start", &"ruin_last", &"eye_hit"]
## By stage.
const STEPS: Array[StringName] = [&"step_armour", &"step_rite", &"step_flesh"]
const IDLES: Array[StringName] = [&"idle_armour", &"idle_rite", &"idle_flesh"]
## The sound of a limb on its way, by the pose that is thrown.
const SWINGS: Dictionary[StringName, StringName] = {&"strike": &"cleave_swing", &"sweep": &"sweep_swing", &"slam": &"fist_swing"}

var _lord: DemonLord


func _init() -> void:
	super()
	_cues = CUES
	_flat_cues = FLAT
	_folder = "res://audio/sfx/demon_lord/%s.wav"


## Its body tells it when a foot falls, a limb is thrown or its heart beats.
func listen_to(lord: DemonLord) -> void:
	_lord = lord
	var model := lord.model()
	model.stepped.connect(func() -> void: play(STEPS[clampi(lord.stage, 1, 3) - 1], lord.global_position))
	model.heart_beat.connect(func() -> void:
		if lord.move == null:
			play(&"heart", lord.global_position))
	model.swung.connect(func(pose: StringName) -> void:
		if SWINGS.has(pose):
			play(SWINGS[pose], lord.global_position))
	model.plate_fell.connect(func(at: Vector3) -> void: play(&"plate_clank", at))


func _speaker() -> DemonBoss:
	return _lord


func _idle_cue() -> StringName:
	return IDLES[clampi(_lord.stage, 1, 3) - 1]
