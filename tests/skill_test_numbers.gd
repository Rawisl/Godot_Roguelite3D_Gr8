extends RefCounted
## Fixed numbers for the active skills, so the runners that check how a skill hits (who is inside the
## circle, how far a push goes, what a tick deals) do not change with each balance pass. pin() puts
## them on the skill resources every script shares and keeps the real ones; unpin() puts those back.
## The "_high" rows give the high tier the sizes it had when the runners were written.

const SKILL_DIR := "res://data/skills/%s.tres"

const NUMBERS := {
	&"whirlwind": {
		&"damage": [150.0, 190.0, 230.0], &"radius": [3.0, 3.0, 3.0], &"radius_high": [5.2, 5.2, 5.2],
		&"wave_damage": [75.0, 95.0, 115.0],
	},
	&"sword_wave": {
		&"damage": [175.0, 210.0, 250.0], &"range": [4.0, 4.0, 4.0], &"range_high": [5.8, 5.8, 5.8],
		&"width": [3.0, 3.5, 4.0],
	},
	&"firebomb": {
		&"dps": [60.0, 75.0, 90.0], &"duration": [4.0, 4.0, 4.0], &"radius": [2.5, 3.0, 3.5],
		&"radius_high": [3.75, 4.5, 5.25], &"burn_damage": [60.0, 78.0, 96.0], &"burn_duration": [3.0, 3.0, 3.0],
	},
	&"blade_tempest": {
		&"radius": [3.0, 3.0, 3.0], &"radius_high": [3.9, 3.9, 3.9], &"range": [4.0, 4.0, 4.0],
		&"range_high": [5.8, 5.8, 5.8], &"wave_damage": [120.0, 120.0, 120.0],
		&"whirl_damage": [125.0, 125.0, 125.0], &"width": [4.0, 4.0, 4.0],
	},
	&"ground_pound": {
		&"damage": [200.0, 250.0, 300.0], &"radius": [4.5, 4.5, 4.5], &"wave_damage": [100.0, 125.0, 150.0],
	},
	&"vortex_pull": {
		&"damage": [290.0, 345.0, 390.0], &"damage_high": [365.0, 395.0, 470.0], &"radius": [6.5, 6.5, 6.5],
		&"slow": [0.3, 0.4, 0.5], &"slow_high": [0.4, 0.5, 0.7],
	},
	&"gravity_well": {
		&"cast_range": [13.0, 13.0, 13.0], &"damage": [450.0, 550.0, 650.0], &"pull_speed": [6.0, 6.0, 6.0],
		&"radius": [10.0, 10.0, 10.0],
	},
	&"sky_blade": {
		&"damage": [150.0, 185.0, 220.0], &"radius": [3.0, 3.0, 3.0], &"stun": [0.5, 0.5, 0.5],
		&"wave_damage": [90.0, 110.0, 130.0],
	},
	&"triple_dash": {
		&"cone": [90.0, 90.0, 90.0], &"cone_high": [135.0, 135.0, 135.0], &"reach": [3.6, 3.6, 3.6],
		&"reach_high": [5.76, 5.76, 5.76], &"ring_damage": [150.0, 185.0, 220.0],
		&"slash_damage": [100.0, 125.0, 150.0], &"wave_damage": [90.0, 110.0, 130.0],
	},
	&"blade_rain": {
		&"big_damage": [300.0, 375.0, 450.0], &"crack_damage": [60.0, 75.0, 90.0], &"damage": [30.0, 40.0, 50.0],
		&"hit_interval": [1.0, 1.0, 1.0], &"launch_damage": [75.0, 95.0, 115.0], &"radius": [4.0, 4.0, 4.0],
	},
}

static var _saved: Dictionary = {}


static func pin() -> void:
	for skill_id: StringName in NUMBERS:
		var data := load(SKILL_DIR % skill_id) as SkillData
		if not _saved.has(skill_id):
			_saved[skill_id] = data.values.duplicate()
		var values: Dictionary[StringName, PackedFloat32Array] = {}
		for key: StringName in NUMBERS[skill_id]:
			values[key] = PackedFloat32Array(NUMBERS[skill_id][key])
		data.values = values


static func unpin() -> void:
	for skill_id: StringName in _saved:
		(load(SKILL_DIR % skill_id) as SkillData).values = _saved[skill_id]
	_saved.clear()
