extends Node
## Plays each skill's sounds on EventBus.skill_cast. AudioManager adds it as a child.
##
## A cue plays at seconds into the cast and should last fit seconds of game time (a number, or the
## name of a func below that reads it from the skill). Each play picks one of the cue's sounds at
## random, sets the pitch so the clip's length meets fit (clamped to PITCH_FIT_MIN..PITCH_FIT_MAX,
## since a large change sounds wrong) and moves it by up to PITCH_JITTER either way so repeats
## differ. A clip still longer than fit fades out over FADE seconds as fit ends. A cue with cut
## stops, with the same fade, when the cast is cut (EventBus.skill_cast_interrupted).
## A skill whose entry is a func name builds its cues on each cast (blade_tempest: one per sword
## wave thrown; sky_blade: one per stroke of the X, with the clip). Blade Rain is followed on its own (_follow_rain):
## one long sound plays while the swords fly and fades when they are gone or first strike the floor;
## each small sword's crack plays a rock smash, and the great sword's landing a deeper, booming one.
## A cue with blade is a cut of the sword in hand: with one that has an element it plays a swing of that sword (SwordFx),
## with the cue's own sound soft under it (UNDER_BLADE_DB) unless the cue says alone.
## Bulwark has its own sounds (BULWARK_CUES), played on the same pool. Its attack events follow
## the actual strikes, so a cancelled swing fades.

const DIR := "res://audio/sfx/skills/"
const BULWARK_DIR := "res://audio/sfx/bulwark/"
const BULWARK_CUES: Dictionary[StringName, Dictionary] = {
	&"slash": {files = ["swing_slash"], db = -5.0, cut = true},
	&"stab": {files = ["swing_stab"], db = -5.0, cut = true},
	&"downswing": {files = ["swing_down"], db = -6.0, cut = true},
	&"impact": {files = ["impact_1", "impact_2", "impact_3"], db = -3.0},
	&"block": {files = ["block"], db = -7.0},
	&"bash": {files = ["bash"], db = -3.0},
	&"shield_break": {files = ["shield_break"], db = -3.0},
	&"axe_throw": {files = ["axe_throw"], db = -4.0},
	&"charge": {files = ["charge"], db = -3.0},
	&"armor_break": {files = ["armor_break"], db = -3.0},
	&"death": {files = ["death"], db = -2.0},
}
## The bosses' staged armour breaks (tools/audio/make_break_sfx.py for the cave's,
## make_campaign_break_sfx.py for the campaign's, make_inferno_break_sfx.py the Inferno's), layered from recordings and sent on
## bulwark_sfx like the rest of what those bosses sound like. A break_charge_ cue is cut by the burst.
const BREAK_DIR := "res://audio/sfx/boss_break/"
const BREAK_CUES: Dictionary[StringName, float] = {
	&"break_charge_golem": -8.0,
	&"break_charge_crystal": -8.0,
	&"break_charge_abyss": -8.0,
	&"break_charge_jailer": -8.0,
	&"break_charge_shield": -8.0,
	&"break_charge_priest": -8.0,
	&"break_golem": -5.0,
	&"break_crystal": -5.0,
	&"break_abyss": -5.0,
	&"break_jailer": -5.0,
	&"break_shield": -5.0,
	&"break_priest": -5.0,
	# The campaign's.
	&"break_charge_gatebreaker": -8.0,
	&"break_charge_white_bone": -8.0,
	&"break_charge_iron_wall": -8.0,
	&"break_charge_stinger": -8.0,
	&"break_charge_butcher": -8.0,
	&"break_charge_night_blade": -8.0,
	&"break_gatebreaker": -5.0,
	&"break_white_bone": -5.0,
	&"break_iron_wall": -5.0,
	&"break_stinger": -5.0,
	&"break_butcher": -5.0,
	&"break_night_blade": -5.0,
	# The Inferno's (make_inferno_break_sfx.py).
	&"break_charge_vac_lua": -8.0,
	&"break_charge_hoa_son": -8.0,
	&"break_charge_thiet_quyen": -8.0,
	&"break_charge_xich_kiem": -8.0,
	&"break_charge_tan_ky": -8.0,
	&"break_vac_lua": -5.0,
	&"break_hoa_son": -5.0,
	&"break_thiet_quyen": -5.0,
	&"break_xich_kiem": -5.0,
	&"break_tan_ky": -5.0,
	&"break_charge_viem_long_rise": -6.0,
	&"break_charge_viem_long_fall": -6.0,
	&"break_viem_long_rise": -5.0,
	&"break_viem_long_fall": -5.0,
}
const PITCH_FIT_MIN := 0.85
const PITCH_FIT_MAX := 1.2
const PITCH_JITTER := 0.06
const FADE := 0.12
const VOLUME_DB := -4.0
## Players kept for skill sounds; a new cue past this many takes the oldest.
const MAX_PLAYERS := 10
const GROUND_POUND_PIECES := 3
## Seconds before the Gravity Well burst that its thunder starts, so the crack lands with the burst.
const THUNDER_LEAD := 0.2
const RAIN_VOLUME_DB := -12.0
const IMPACT_VOLUME_DB := -8.0
## The great sword's landing: a deeper, booming rock smash (blade_rain_land.ogg), louder than the rest.
const LAND_VOLUME_DB := -4.0
const FINISHER_PITCH := 0.9
const DODGE_VOLUME_DB := -13.0
## How much quieter a cut's own sound is under the swing of an element's sword.
const UNDER_BLADE_DB := -9.0
const DODGE_PITCH := 0.88

## skill id -> cues: {at, sounds (file names in DIR), fit, cut}.
var cues := {
	&"whirlwind": [{"at": 0.0, "sounds": ["whirlwind.ogg"], "fit": 0.45, "blade": true, "blade_pitch": 0.9}],
	&"sword_wave": [{"at": 0.0, "sounds": ["sword_wave.ogg"], "fit": 0.45, "blade": true}],
	&"firebomb": [{"at": 0.0, "sounds": ["firebomb.ogg"], "fit": &"firebomb_time", "volume_db": VOLUME_DB - 12.0}],
	&"blade_tempest": &"tempest_cues",
	&"sky_blade": &"sky_blade_cues",
	&"triple_dash": [
		{"at": 0.0, "sounds": ["sword.ogg"], "fit": TripleDashSkill.DASH_GAP, "cut": true, "blade": true},
		{"at": TripleDashSkill.DASH_GAP, "sounds": ["sword.ogg"], "fit": TripleDashSkill.DASH_GAP, "cut": true, "blade": true},
		# The third cut is the spin at the end of the long last dash (TripleDashSkill.ring_time()).
		{"at": TripleDashSkill.DASH_GAP * 2.0 + TripleDashSkill.LAST_DASH_TIME, "sounds": ["sword_long.ogg"],
			"fit": TripleDashSkill.RING_LIFE, "cut": true, "blade": true, "blade_pitch": 0.9},
	],
	&"ground_pound": [{"at": 0.0, "sounds": _numbered("ground_pound", GROUND_POUND_PIECES), "fit": 0.6}],
	&"vortex_pull": [{"at": 0.0, "sounds": ["vortex_pull.ogg"], "fit": VortexPullSkill.CAST_TIME + 0.5, "cut": true, "volume_db": VOLUME_DB - 6.0}],
	&"gravity_well": [
		{"at": 0.0, "sounds": ["gravity_well_hum.ogg"], "fit": GravityWellSkill.BURST, "cut": true},
		{"at": GravityWellSkill.BURST - THUNDER_LEAD, "sounds": ["gravity_well_burst.ogg"], "fit": 1.8, "cut": true, "volume_db": VOLUME_DB - 6.0},
	],
	&"blade_rain": [],
	# The bolt lands with the cast, so the crack plays at once; the thunder of the Gravity Well is reused.
	# Fox Fire: a soft ignite as the orbs form; the launches and the hits play from its moments below.
	&"fox_fire": [{"at": 0.0, "sounds": ["firebomb.ogg"], "fit": 0.5, "volume_db": VOLUME_DB - 8.0}],
	# Torrent: water pouring down, landing with a thud and a splash (made with tools/audio/sfx_workbench.py);
	# the pool hits play from its moments.
	&"torrent": [{"at": 0.0, "sounds": ["torrent_fall.ogg"], "fit": 1.5, "volume_db": VOLUME_DB}],
	# Mirror Fox: a glassy shimmer as the decoy forms; its pulses and burst play from its moments.
	&"mirror_fox": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.5, "volume_db": VOLUME_DB - 8.0, "pitch": 1.15}],
	# Spirit Shield: a low hum as the shell goes up; each blocked blow and the break play from their moments.
	# Phantom Echo: a glassy shimmer as the phantom forms.
	&"phantom_echo": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.4, "volume_db": VOLUME_DB - 8.0, "pitch": 1.3}],
	# Arcane Lance: magic gathering, rising in the short charge; the launch, hits and breaking play from moments.
	&"arcane_lance": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.3, "volume_db": VOLUME_DB - 8.0, "pitch": 0.75}],
	# Celestial Rupture: a low rising hum while the circle gathers; the fall plays from its moment.
	&"celestial_rupture": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.8, "volume_db": VOLUME_DB - 4.0, "pitch": 0.6}],
	&"spirit_shield": [{"at": 0.0, "sounds": ["sword_long.ogg"], "fit": 0.6, "volume_db": VOLUME_DB - 8.0, "pitch": 0.8}],
	# Spirit Talisman (tools/audio/make_talisman_sfx.py): a puff of magic and eight paper snaps as the fan
	# opens; each talisman leaving, landing (by colour), the last blast and the burning play from its moments.
	&"spirit_talisman": [{"at": 0.0, "sounds": ["talisman_summon.ogg"], "volume_db": VOLUME_DB - 5.0, "cut": true}],
	# Nine Tails (tools/audio/make_nine_tails_sfx.py): the tails waking and nine ignitions; each fireball leaving
	# and hitting and the flames dying play from moments, the low fire while they stand from its effect.
	&"nine_tails": [{"at": 0.0, "sounds": ["tails_cast.ogg"], "volume_db": VOLUME_DB - 5.0, "cut": true}],
	# Blood Pact (tools/audio/make_blood_pact_sfx.py): the life drawn out, pouring down and pressed together over the
	# wind-up; the burst plays from its moment.
	&"blood_pact": [{"at": 0.0, "sounds": ["pact_pay.ogg"], "volume_db": VOLUME_DB - 4.0, "cut": true}],
	# Soul Lantern (tools/audio/make_soul_lantern_sfx.py): each hit plays from its moment; the lantern's bell, hum,
	# souls gathered, dashes and end come from its effect (soul_lantern_fx.gd).
	&"soul_lantern": [],
	# Eclipse (tools/audio/make_eclipse_sfx.py): the pull rising while the ring closes; it drops out at the hold (the
	# hold moment), so the burst comes out of silence.
	&"eclipse": [{"at": 0.0, "sounds": ["eclipse_close.ogg"], "volume_db": VOLUME_DB - 4.0, "cut": true}],
	# Spirit Line: the wind of the Whirlwind as the two pylons rise, very deep and quick: the fit raises the pitch by
	# PITCH_FIT_MAX, so it plays at about half the clip's own. While it stands only the blows on the enemies are
	# heard (HitReactionManager); the break, drawn in as it goes, plays from its moment.
	&"spirit_line": [{"at": 0.0, "sounds": ["whirlwind.ogg"], "fit": 0.3, "volume_db": VOLUME_DB + 2.0, "pitch": 0.42,
		"offsets": {"whirlwind.ogg": 0.02}}],
	# Mirror Array (tools/audio/make_mirror_array_sfx.py): the mirrors forming, charging and the beam loosed; its effect
	# (mirror_array_fx.gd) plays the cut of the Sword Wave for each leg of the beam and a thud for each mirror that breaks.
	&"mirror_array": [{"at": 0.0, "sounds": ["mirror_summon.ogg"], "volume_db": VOLUME_DB - 5.0}],
	# Ice Lotus (tools/audio/make_ice_lotus_sfx.py): the bud growing; each layer, the full bloom, the shatter and the
	# ice crumbling off an enemy play from their moments. Not cut: the trap stays whatever happens to the commander.
	&"ice_lotus": [{"at": 0.0, "sounds": ["ice_plant.ogg"], "volume_db": VOLUME_DB - 6.0}],
	# Chain Bolt (tools/audio/make_chain_bolt_sfx.py): the charge in the paw; its effect (chain_bolt_fx.gd)
	# plays the strikes, which rise one by one, the last one and the dying crackle.
	&"chain_bolt": [{"at": 0.0, "sounds": ["chain_charge.ogg"], "volume_db": VOLUME_DB - 7.0, "cut": true}],
	# Star Shower (tools/audio/make_star_shower_sfx.py): the start of Ice Lotus over a low murmur and the wind of the
	# falling stars; each landing and the last play from their moments, the last fall from its effect.
	&"star_shower": [
		{"at": 0.0, "sounds": ["ice_plant.ogg"], "volume_db": VOLUME_DB - 6.0},
		{"at": 0.0, "sounds": ["star_cast.ogg"], "volume_db": VOLUME_DB - 6.0},
	],
	# After Image: the cut of the Sword Wave as the commander dashes; the burst plays from its moment.
	&"after_image": [{"at": 0.0, "sounds": ["sword_wave.ogg"], "fit": 0.45}],
	# Moon Beat (tools/audio/make_moon_beat_sfx.py): a crystal chime and the first beat, with no fit so game speed
	# cannot stretch or fade it; the later beats, the mark on the line, the waves and the end play from their moments.
	&"moon_beat": [{"at": 0.0, "sounds": ["moon_cast.ogg"], "volume_db": VOLUME_DB - 4.0, "cut": true}],
	# Star Chart (tools/audio/make_star_chart_sfx.py): every sound of the cast and of the waiting stars comes from
	# its effects (star_chart_fx.gd, star_chart_motes_fx.gd).
	&"star_chart": [],
	&"lightning_strike": [{"at": 0.0, "sounds": ["gravity_well_burst.ogg"], "fit": 1.2, "volume_db": VOLUME_DB - 4.0}],
}

## skill id -> moment -> cue, played when the skill reports that moment (EventBus.skill_moment).
var moment_cues := {
	&"spirit_shield": {
		&"block": {"sounds": ["sword.ogg"], "fit": 0.25, "volume_db": VOLUME_DB - 4.0, "pitch": 1.4},
		&"break": {"sounds": ["ground_pound_1.ogg"], "fit": 0.7, "volume_db": VOLUME_DB - 3.0, "pitch": 1.15},
	},
	&"mirror_fox": {
		&"pulse": {"sounds": ["sword.ogg"], "fit": 0.25, "volume_db": VOLUME_DB - 10.0, "pitch": 0.9},
		&"explode": {"sounds": ["ground_pound_3.ogg"], "fit": 0.8, "volume_db": VOLUME_DB - 4.0, "pitch": 1.1},
	},
	# Phantom Echo: a short, sharp cut at each swing of the phantom, the last one fuller.
	&"celestial_rupture": {
		&"pulse": {"sounds": ["ground_pound_1.ogg"], "fit": 0.6, "volume_db": VOLUME_DB - 6.0, "pitch": 0.9},
		&"strike": {"sounds": ["ground_pound_3.ogg"], "fit": 1.3, "volume_db": VOLUME_DB + 2.0, "pitch": 0.75},
	},
	&"arcane_lance": {
		&"launch": {"sounds": ["sword_wave.ogg"], "fit": 0.45, "volume_db": VOLUME_DB - 3.0, "pitch": 0.8},
		&"hit": {"sounds": ["sword.ogg"], "fit": 0.15, "volume_db": VOLUME_DB - 8.0, "pitch": 1.7},
		&"end": {"sounds": ["gravity_well_burst.ogg"], "fit": 0.35, "volume_db": VOLUME_DB - 10.0, "pitch": 1.8},
	},
	&"phantom_echo": {
		&"slash": {"sounds": ["sword.ogg"], "fit": 0.25, "volume_db": VOLUME_DB - 6.0, "pitch": 1.45, "blade": true, "blade_pitch": 1.15},
		&"final": {"sounds": ["sword_wave.ogg"], "fit": 0.4, "volume_db": VOLUME_DB - 4.0, "pitch": 1.2, "blade": true},
	},
	&"torrent": {
		# The wind of the Whirlwind, deeper and shorter: the fit raises the pitch by PITCH_FIT_MAX, so it plays at
		# about 0.74 of the clip's own.
		&"tick": {"sounds": ["whirlwind.ogg"], "fit": 0.35, "volume_db": VOLUME_DB - 6.0, "pitch": 0.62},
	},
	&"wind_step": {
		&"pulse": {"sounds": ["whirlwind.ogg"], "fit": 0.4, "volume_db": VOLUME_DB - 9.0, "pitch": 1.1},
	},
	&"spirit_talisman": {
		&"launch": {"sounds": ["talisman_launch_1.ogg", "talisman_launch_2.ogg", "talisman_launch_3.ogg"], "volume_db": VOLUME_DB - 7.0},
		&"hit_red": {"sounds": ["talisman_hit_red.ogg"], "volume_db": VOLUME_DB - 4.0},
		&"hit_yellow": {"sounds": ["talisman_hit_yellow.ogg"], "volume_db": VOLUME_DB - 6.0},
		&"hit_blue": {"sounds": ["talisman_hit_blue.ogg"], "volume_db": VOLUME_DB - 6.0},
		&"hit_white": {"sounds": ["talisman_hit_white.ogg"], "volume_db": VOLUME_DB - 6.0},
		&"final": {"sounds": ["talisman_final.ogg"], "volume_db": VOLUME_DB},
		&"burn": {"sounds": ["talisman_burn.ogg"], "volume_db": VOLUME_DB - 6.0},
	},
	&"nine_tails": {
		&"launch": {"sounds": ["tails_launch_1.ogg", "tails_launch_2.ogg", "tails_launch_3.ogg"], "volume_db": VOLUME_DB - 12.0},
		&"hit": {"sounds": ["tails_hit_1.ogg", "tails_hit_2.ogg", "tails_hit_3.ogg"], "volume_db": VOLUME_DB - 9.0},
		&"end": {"sounds": ["tails_end.ogg"], "volume_db": VOLUME_DB - 8.0},
	},
	&"blood_pact": {
		# The rock smash of Ground Pound, as that skill plays it, as the spikes thrust up. Nothing sounds after it.
		&"burst": {"sounds": _numbered("ground_pound", GROUND_POUND_PIECES), "fit": 0.6, "offsets": {"ground_pound_3.ogg": 0.1}},
	},
	&"spirit_line": {
		&"end": {"sounds": ["line_break.ogg"], "volume_db": VOLUME_DB - 5.0},
	},
	&"ice_lotus": {
		# The cut of the Sword Wave, higher for each layer; the steps are wider than PITCH_JITTER.
		&"layer_1": {"sounds": ["sword_wave.ogg"], "volume_db": VOLUME_DB - 6.0, "pitch": 0.85},
		&"layer_2": {"sounds": ["sword_wave.ogg"], "volume_db": VOLUME_DB - 5.0, "pitch": 1.05},
		&"layer_3": {"sounds": ["sword_wave.ogg"], "volume_db": VOLUME_DB - 4.0, "pitch": 1.3},
		&"full": {"sounds": ["ice_full.ogg"], "volume_db": VOLUME_DB - 5.0},
		&"shatter": {"sounds": ["ice_burst.ogg"], "volume_db": VOLUME_DB},
		&"crumble": {"sounds": ["ice_flake.ogg"], "volume_db": VOLUME_DB - 10.0},
	},
	&"star_shower": {
		# The rock smash of Ground Pound: light and short for the stars, ten a second, deep and whole for the last one.
		# The third piece has a tenth of a second of silence at its start.
		&"star": {"sounds": _numbered("ground_pound", GROUND_POUND_PIECES), "fit": 0.25, "volume_db": VOLUME_DB - 11.0,
			"offsets": {"ground_pound_3.ogg": 0.1}},
		&"final": {"sounds": ["ground_pound_3.ogg"], "volume_db": VOLUME_DB + 3.0, "pitch": 0.75,
			"offsets": {"ground_pound_3.ogg": 0.1}},
	},
	&"after_image": {
		# The burst of Ice Lotus, as that skill plays it.
		&"burst": {"sounds": ["ice_burst.ogg"], "volume_db": VOLUME_DB},
	},
	&"moon_beat": {
		&"tick": {"sounds": ["moon_beat.ogg"], "volume_db": VOLUME_DB - 5.0},
		&"bell": {"sounds": ["moon_mark.ogg"], "volume_db": VOLUME_DB - 6.0},
		&"wave": {"sounds": ["moon_hit.ogg"], "volume_db": VOLUME_DB - 1.0},
		&"miss": {"sounds": ["moon_miss.ogg"], "volume_db": VOLUME_DB - 6.0},
		&"end": {"sounds": ["moon_end.ogg"], "volume_db": VOLUME_DB - 6.0},
	},
	&"eclipse": {
		&"hold": {"stops": true},
		&"charged": {"sounds": ["eclipse_charged.ogg"], "volume_db": VOLUME_DB - 5.0},
		&"burst": {"sounds": ["eclipse_burst.ogg"], "volume_db": VOLUME_DB + 1.0},
		&"hit": {"sounds": ["eclipse_hit.ogg"], "volume_db": VOLUME_DB - 11.0},
	},
	&"soul_lantern": {
		&"hit": {"sounds": ["soul_hit_1.ogg", "soul_hit_2.ogg"], "volume_db": VOLUME_DB - 9.0},
	},
	&"fox_fire": {
		&"launch": {"sounds": ["sword_wave.ogg"], "fit": 0.3, "volume_db": VOLUME_DB - 8.0},
		&"hit": {"sounds": ["sword.ogg"], "fit": 0.12, "volume_db": VOLUME_DB - 7.0, "pitch": 1.1},
	},
}
## Fewest game seconds between two plays of one moment, so a piercing orb does not stack sounds.
const MOMENT_GAP := 0.06
## Blade Rain's own sounds: the swords in the air, by tier, and the great sword's landing.
const RAIN_SOUNDS: Array[String] = ["blade_rain.ogg", "blade_rain_high.ogg"]
const RAIN_LAND_SOUND := "blade_rain_land.ogg"
## Length of the two Blade Rain sounds at their own speed, low and high tier (tools/audio/make_skill_sfx.py), and the
## seconds the low tier's swords fly on after the chase.
const RAIN_SOUND_TIMES: Array[float] = [7.2, 9.2]
const RAIN_LAUNCH_TIME := 1.0
var _moment_times: Dictionary = {}
var _streams: Dictionary = {}  # file name -> AudioStream, null when missing
var _players: Array[AudioStreamPlayer] = []
## Player -> skill id it plays for a cue that stops on a cut.
var _cut_on: Dictionary = {}
## Cast number per skill and caster (_key): a cue still waiting for its time is dropped when the cast was cut.
var _cast_serial: Dictionary = {}
## Distinguish the rain loop from a later sound reusing its player.
var _play_count := 0
var _fades: Dictionary = {}
var _pending: Array[Tween] = []
## The Blade Rain being followed: its looping player, the commander, the strikes heard so far.
var _rain_player: AudioStreamPlayer
## Play id of the rain sound on _rain_player: once it has faded the player is handed to other
## sounds (the strikes), which must not be faded as if they were the rain.
var _rain_play_id := 0
var _rain_following := false
## The commander's dodge flag at the last frame, to catch it turning true.
var _was_dodging := false
var _rain_caster: Node3D
var _rain_seen := false
var _rain_cracks := 0
var _rain_landed := false


func _ready() -> void:
	# Gameplay sounds stop on Pause.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	add_to_group(&"skill_sfx")
	GameState.app_state_changed.connect(_on_app_state_changed)
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.skill_cast_interrupted.connect(_on_skill_cast_interrupted)
	EventBus.skill_moment.connect(_on_skill_moment)
	EventBus.bulwark_sfx.connect(_on_bulwark_sfx)
	EventBus.reward_picked.connect(func(id: StringName, _kind: StringName, _level: int) -> void: _on_skill_taken(id))
	EventBus.skill_granted.connect(func(id: StringName, _kind: StringName, _level: int, _slot: int) -> void: _on_skill_taken(id))


## On the web a sound is decoded in the frame it first plays, right as the skill goes off: those of a skill just taken are
## decoded before its first cast (SoundWarmup; a desktop browser did it behind the loading screen).
func _on_skill_taken(skill_id: StringName) -> void:
	if ScreenManager.sound_warmup != null:
		ScreenManager.sound_warmup.add_soon(sounds_of(skill_id))


## The sounds the cues of a skill can play, each once.
func sounds_of(skill_id: StringName) -> Array[AudioStream]:
	var list: Variant = cues.get(skill_id, [])
	if list is StringName:
		list = call(list, true)
	var found: Array[AudioStream] = []
	var files: Array = []
	for cue: Dictionary in list + moment_cues.get(skill_id, {}).values():
		files.append_array(cue.get("sounds", []))
	if skill_id == &"blade_rain":
		# Its sounds follow the swords (_start_rain, _follow_rain), not a cue.
		files = RAIN_SOUNDS + [RAIN_LAND_SOUND] + _numbered("ground_pound", GROUND_POUND_PIECES)
	for file: String in files:
		var sound := _stream(file)
		if sound != null and not sound in found:
			found.append(sound)
	return found


func _on_app_state_changed(state: int, _previous: int) -> void:
	if state not in [GameState.AppState.MAIN_MENU, GameState.AppState.RUN_LOADING, GameState.AppState.RUN_END]:
		return
	for pending in _pending:
		pending.kill()
	_pending.clear()
	_cast_serial.clear()
	_cut_on.clear()
	_rain_following = false
	_rain_player = null
	_rain_caster = null
	_was_dodging = false
	for player in _players:
		_cancel_fade(player)
		player.stop()


## Bulwark's own sounds (tools/audio/make_bulwark_sfx.py): each file already holds its layers.
func _on_bulwark_sfx(boss_id: int, action: StringName) -> void:
	# Only the interrupted boss's moving weapon fades. Impacts and defeat can ring out.
	var key := StringName("bulwark_%d" % boss_id)
	var charging := String(action).begins_with("break_charge")
	var burst := BREAK_CUES.has(action) and not charging
	if action == &"cancel" or action == &"impact" or burst:
		for player: AudioStreamPlayer in _cut_on.keys():
			if _cut_on[player] == key:
				_fade_out(player)
	if BREAK_CUES.has(action):
		_play_cue({"sounds": [BREAK_DIR + String(action) + ".ogg"], "volume_db": BREAK_CUES[action], "cut": charging}, key, 0.0)
		return
	if not BULWARK_CUES.has(action):
		return
	var cue: Dictionary = BULWARK_CUES[action]
	var sounds := []
	for file: String in cue.files:
		sounds.append(BULWARK_DIR + file + ".wav")
	_play_cue({"sounds": sounds, "volume_db": cue.db, "cut": cue.get("cut", false)}, key, 0.0)


static func _numbered(base: String, count: int) -> Array:
	var names := []
	for i in count:
		names.append("%s_%d.ogg" % [base, i + 1])
	return names


## In a co-op run the other players' skills tell their sounds as well, under SkillActor: theirs are kept apart from this
## player's and cut with their own sword.
func _on_skill_cast(skill_id: StringName, _slot: int, level: int, _origin: Vector3, _radius: float) -> void:
	if not cues.has(skill_id):
		return
	# Kept weakly: they may have left by the time of a later cue.
	var by: WeakRef = weakref(SkillActor.current) if SkillActor.current != null else null
	var key := _key(skill_id)
	var serial := int(_cast_serial.get(key, 0)) + 1
	_cast_serial[key] = serial
	var high := _is_high_tier(skill_id)
	if skill_id == &"blade_rain":
		_start_rain(high)
	var list: Variant = cues[skill_id]
	if list is StringName:
		list = call(list, high)
	for cue: Dictionary in list:
		var fit := _fit_of(cue, skill_id, level, high)
		var at := float(cue.get("at", 0.0))
		if at <= 0.0:
			_play_cue(cue, key, fit, by)
		else:
			var pending := create_tween()
			_pending.append(pending)
			pending.tween_interval(at)
			pending.tween_callback(func() -> void:
				_pending.erase(pending)
				if _cast_serial.get(key, 0) == serial:
					_play_cue(cue, key, fit, by))


func _on_skill_moment(skill_id: StringName, moment: StringName, _point: Vector3) -> void:
	var cue: Variant = moment_cues.get(skill_id, {}).get(moment)
	if cue == null or SkillActor.current != null and not SkillActor.is_heard(SkillActor.current):
		return
	var by: WeakRef = weakref(SkillActor.current) if SkillActor.current != null else null
	var key := StringName("%s:%s" % [_key(skill_id), moment])
	var now := TimeManager.real_time
	if now - float(_moment_times.get(key, -INF)) < MOMENT_GAP:
		return
	_moment_times[key] = now
	if cue.get("stops", false):
		_stop_cut_sounds(_key(skill_id))
		return
	_play_cue(cue, _key(skill_id), float(cue.get("fit", 0.0)), by)


## What the sounds of a skill of whoever acts now are kept under: the skill alone for this player's own.
func _key(skill_id: StringName) -> StringName:
	return skill_id if SkillActor.current == null else StringName("%s@%d" % [skill_id, SkillActor.current.get_instance_id()])


## Fades out the sounds of skill_id that stop on a cut, as when its cast is cut, but leaves its later cues alone.
func _stop_cut_sounds(skill_id: StringName) -> void:
	for player: AudioStreamPlayer in _cut_on.keys():
		if _cut_on[player] == skill_id:
			_fade_out(player)


func _on_skill_cast_interrupted(skill_id: StringName) -> void:
	_cast_serial[skill_id] = int(_cast_serial.get(skill_id, 0)) + 1
	for player: AudioStreamPlayer in _cut_on.keys():
		if _cut_on[player] == skill_id:
			_fade_out(player)


## by is the other player who casts, null for this player.
func _play_cue(cue: Dictionary, skill_id: StringName, fit: float, by: WeakRef = null) -> AudioStreamPlayer:
	var under := 0.0
	var sword := _sword_effects(by) if cue.get("blade", false) else null
	var swing := sword.swing_sound() if sword != null else null
	if swing != null:
		var own := _play(cue, skill_id, 0.0, swing, 0.0, float(cue.get("blade_pitch", 1.0)), sword.swing_volume())
		if cue.get("alone", false):
			return own
		under = UNDER_BLADE_DB
	var sounds: Array = cue.sounds
	var file: String = sounds[randi() % sounds.size()]
	var stream := _stream(file)
	if stream == null:
		return null
	return _play(cue, skill_id, fit, stream, float(cue.get("offsets", {}).get(file, 0.0)), float(cue.get("pitch", 1.0)),
			float(cue.get("volume_db", VOLUME_DB)) + under)


## The effects of the sword in the hand of who casts, when it has an element, else null. One who has left has none,
## never this player's.
func _sword_effects(by: WeakRef = null) -> SwordFx:
	var holder: Object = by.get_ref() if by != null else get_tree().get_first_node_in_group(&"commander")
	return holder.call(&"sword_effects") as SwordFx if holder != null and holder.has_method(&"sword_effects") else null


func _play(cue: Dictionary, skill_id: StringName, fit: float, stream: AudioStream, offset: float, pitch: float,
		volume: float) -> AudioStreamPlayer:
	var player := _free_player()
	_cancel_fade(player)
	var length := stream.get_length() - offset
	if fit > 0.0 and length > 0.0:
		pitch *= clampf(length / fit, PITCH_FIT_MIN, PITCH_FIT_MAX)
	pitch *= randf_range(1.0 - PITCH_JITTER, 1.0 + PITCH_JITTER)
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume
	player.play(offset)
	_play_count += 1
	player.set_meta(&"play_id", _play_count)
	if bool(cue.get("cut", false)):
		_cut_on[player] = skill_id
	else:
		_cut_on.erase(player)
	if fit > 0.0 and length / pitch > fit + 0.02:
		_fade_out(player, maxf(fit - FADE, 0.0))
	return player


func _cancel_fade(player: AudioStreamPlayer) -> void:
	if _fades.has(player):
		_fades[player].kill()
		_fades.erase(player)


func _fade_out(player: AudioStreamPlayer, delay := 0.0) -> void:
	_cancel_fade(player)
	if delay == 0.0:
		_cut_on.erase(player)
	if not player.playing:
		return
	var tween := player.create_tween()
	_fades[player] = tween
	tween.tween_property(player, ^"volume_db", -60.0, FADE).set_delay(delay)
	tween.tween_callback(func() -> void:
		_fades.erase(player)
		_cut_on.erase(player)
		player.stop())


func _free_player() -> AudioStreamPlayer:
	for player in _players:
		if not player.playing:
			return player
	if _players.size() < MAX_PLAYERS:
		var player := AudioStreamPlayer.new()
		player.bus = &"SFX"
		add_child(player)
		_players.append(player)
		return player
	var oldest: AudioStreamPlayer = _players.pop_front()
	_players.append(oldest)
	oldest.stop()
	return oldest


func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		var path := file if file.begins_with("res://") else DIR + file
		_streams[file] = load(path) as AudioStream if ResourceLoader.exists(path) else null
		if _streams[file] == null:
			push_warning("SkillSfx: no sound at %s" % path)
	return _streams[file]


func _fit_of(cue: Dictionary, skill_id: StringName, level: int, high: bool) -> float:
	var fit: Variant = cue.get("fit", 0.0)
	if fit is StringName:
		return float(call(fit, skill_id, level, high))
	return float(fit)


func _is_high_tier(skill_id: StringName) -> bool:
	var runner := _runner()
	return runner != null and runner.is_high_tier(skill_id)


func _runner() -> SkillRunner:
	for node in get_tree().get_nodes_in_group(&"commander"):
		var runner: Variant = node.get(&"skill_runner")
		if runner is SkillRunner:
			return runner
	return null


func _process(_delta: float) -> void:
	if _rain_following:
		_follow_rain()
	_watch_dodge()


## Only the dodge needs polling. Combo ribbons handle their own sweeps.
func _watch_dodge() -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander == null:
		_was_dodging = false
		return
	# Compared, not converted: a stand-in without is_dodging gives null, which bool() rejects.
	var dodging: bool = commander.get(&"is_dodging") == true
	if dodging and not _was_dodging:
		var stats: Variant = commander.get(&"stats")
		var length: float = stats.dodge_iframe if stats != null else 0.3
		_play_cue({"sounds": ["whirlwind.ogg"], "volume_db": DODGE_VOLUME_DB, "pitch": DODGE_PITCH}, &"dodge", length)
	_was_dodging = dodging


## The sound swells until the swords are done on that tier: the rise, the chase and the launch on the low tier, the rise
## and the chase on the high tier. It is played as slowly as it takes to last that long.
func _start_rain(high: bool) -> void:
	_stop_rain()
	var file := RAIN_SOUNDS[int(high)]
	_rain_caster = get_tree().get_first_node_in_group(&"commander") as Node3D
	_rain_seen = false
	_rain_cracks = 0
	_rain_landed = false
	var flight := BladeRainSkill.great_sword_call() if high else BladeRainSkill.held_time(false) + RAIN_LAUNCH_TIME
	_rain_player = _play_cue({"sounds": [file], "volume_db": RAIN_VOLUME_DB, "pitch": RAIN_SOUND_TIMES[int(high)] / flight}, &"blade_rain", 0.0)
	_rain_play_id = _play_count if _rain_player != null else 0
	_rain_following = _rain_player != null


## Keeps the rain sound while the swords fly; strikes play rock smashes and end the loop.
func _follow_rain() -> void:
	var fx := _area_fx()
	if fx == null or not is_instance_valid(_rain_caster):
		_stop_rain()
		return
	var state: Dictionary = fx.blade_rain_blades(_rain_caster)
	if state.phase == &"over":
		# The effect may show a frame after the cast.
		if _rain_seen:
			_stop_rain()
		return
	_rain_seen = true
	if state.phase != &"finale":
		return
	var cracks: Array = state.get("cracks", [])
	var struck: bool = cracks.size() > _rain_cracks or (state.get("landed", false) and not _rain_landed)
	while _rain_cracks < cracks.size():
		_rain_cracks += 1
		_impact()
	if state.get("landed", false) and not _rain_landed:
		_rain_landed = true
		_play_cue({"sounds": [RAIN_LAND_SOUND], "volume_db": LAND_VOLUME_DB}, &"blade_rain", 0.0)
	if struck:
		_fade_rain()


func _impact() -> void:
	_play_cue({"sounds": _numbered("ground_pound", GROUND_POUND_PIECES), "volume_db": IMPACT_VOLUME_DB},
		&"blade_rain", 0.6)


## Stops following the rain; its loop fades. Strikes still to come in the finale are followed on.
func _stop_rain() -> void:
	_fade_rain()
	_rain_following = false


## Fades the rain sound, only while its player still plays it.
func _fade_rain() -> void:
	if _rain_player != null and _rain_player.get_meta(&"play_id", 0) == _rain_play_id:
		_fade_out(_rain_player)
	_rain_player = null


func _area_fx() -> Node:
	var manager := get_tree().get_first_node_in_group(&"skill_fx")
	if manager == null or not manager.has_method(&"area_fx"):
		return null
	return manager.call(&"area_fx")


## One sword wave sound for each wave the sweep throws, as it throws it.
func tempest_cues(high: bool) -> Array:
	var turn_time := BladeTempestSkill.HIGH_TURN_TIME if high else BladeTempestSkill.TURN_TIME
	var gap := turn_time / BladeTempestSkill.waves_per_turn(high)
	var list := []
	for mark in BladeTempestSkill.wave_marks(high):
		list.append({"at": mark / TAU * turn_time, "sounds": ["sword_wave.ogg"], "fit": maxf(gap * 2.0, 0.2),
			"volume_db": VOLUME_DB - 3.0, "cut": true, "blade": true, "alone": true})
	return list


## A cut for each stroke of the X, timed with the commander's clip: the first stroke runs from the
## top of the leap (SkyLeap.TOP) to the end of the first cut (SkyLeap.CUT), the second from there to
## the backflip (SkyLeap.FLIP). The clip is played faster than its own speed by the same factor that
## turns SkyLeap.CUT into the commander's cut time. The strokes are closer together than the clip
## is long, so each plays whole (no fit) and the second rings over the first's tail.
func sky_blade_cues(_high: bool) -> Array:
	var cut := SkyBladeSkill.DEFAULT_CUT
	var commander := get_tree().get_first_node_in_group(&"commander")
	if commander != null and commander.has_method(&"get_sky_blade_cut_time"):
		cut = commander.call(&"get_sky_blade_cut_time")
	var scale := cut / SkyLeap.CUT
	return [
		{"at": SkyLeap.TOP * scale, "sounds": ["sword.ogg"], "fit": 0.0, "cut": true, "blade": true},
		{"at": SkyLeap.CUT * scale, "sounds": ["sword.ogg"], "fit": 0.0, "cut": true, "blade": true, "blade_pitch": 0.9},
	]


func firebomb_time(skill_id: StringName, level: int, high: bool) -> float:
	for data in SkillRunner.SKILLS:
		if data.id == skill_id:
			return data.get_tier_value(&"duration", level, high)
	return 4.0
