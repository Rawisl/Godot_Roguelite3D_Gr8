extends SceneTree
## Makes the sounds of the boss swords in audio/sfx/combat/: fire_*, frost_*, thunder_*, twin_*
## and demon_*.
##
## Usage: godot --headless --path . -s res://tools/audio/make_sword_sfx.gd -- <folder> [sword ...] [--recordings=<folder>]
## A sword is fire, frost, thunder, dragon (the roar of the lightning greatsword's), twin or demon; without one, all are made. Fire, ice and lightning
## need the folder with the recordings listed under RECORDINGS.
##
## Every sound is noise and sine waves made here, laid over sounds the project already has, the team's
## own or CC0 recordings, and over CC0 recordings of fire, ice and electricity (audio/CREDITS.md names
## them all).
## Nothing comes from a video. The random generator is seeded by the name of the sound, so a run always
## gives the same files. Godot does the work because it reads .ogg and .mp3 without ffmpeg or numpy.

const RATE := 44100
const TAU_F := TAU / RATE
const SFX := "res://audio/sfx/"
const SWING := "combat/swing.wav"
## CC0: Fire_Crackle_1 (KieranKeegan), Sword sound 1 (Merrick079), sfx_thunder blast (bajko),
## Monster Cry (algoto), lowFrequency_explosion_001 (Kenney).
const CRACKLE := "skills/firebomb.ogg"
const BLADE := "skills/sword.ogg"
const THUNDER := "skills/gravity_well_burst.ogg"
const CRY := "565954__algoto__monster-cry.wav"
const BLAST := "fortress_heavy_hit.wav"
## CC0 recordings, by the name of the file in the folder given with --recordings. They are not in the project:
## IceShatters.zip of IgnasD (https://opengameart.org/content/ice-breakingshattering), and from Freesound the
## previews of 342546 (timbreknight), 422633 (Aurelon), 329744 (humanoide9000), 452645 (kyles), 410736 (Selector),
## 770108 (Vrymaa), 881280 (Qvantor) and 396240 (weaveofkev).
const RECORDINGS := {
	&"shatter": "LedasLuzta33.ogg", &"shatter_long": "LedasLuzta4.ogg", &"shatter_late": "LedasLuzta5.ogg",
	&"cracking": "342546.mp3", &"snap": "422633.mp3", &"tray": "329744.mp3", &"freezing": "452645.mp3",
	&"campfire": "410736.mp3", &"stove": "770108.mp3", &"arc": "881280.mp3", &"welding": "396240.mp3",
}
## Highest sample written; louder peaks are rounded off below it.
const TOP := 0.885

enum Pass { LOW, BAND, HIGH }

var _rng := RandomNumberGenerator.new()
var _recordings := ""


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or not is_equal_approx(AudioServer.get_mix_rate(), RATE):
		push_error("Give an output folder, and run at a %d Hz mix rate." % RATE)
		quit(1)
		return
	var swords := PackedStringArray()
	for arg in args.slice(1):
		if arg.begins_with("--recordings="):
			_recordings = arg.trim_prefix("--recordings=")
		else:
			swords.append(arg)
	if swords.is_empty():
		swords = ["fire", "frost", "thunder", "dragon", "twin", "demon"]
	if (swords.has("fire") or swords.has("frost") or swords.has("thunder")) and not FileAccess.file_exists(_recordings.path_join(RECORDINGS[&"shatter"])):
		push_error("Fire, ice and lightning need their recordings: --recordings=<folder>.")
		quit(1)
		return
	for sword: String in swords:
		var sounds: Dictionary = call("_%s" % sword)
		for sound: String in sounds:
			_rng.seed = hash(sound)
			var made: Array = sounds[sound].call()
			_save(args[0].path_join(sound + ".wav"), made[0], made[1])
	quit()


# --- The swords. Each entry gives the samples and the loudness of the loudest 50 ms. ---

func _fire() -> Dictionary:
	return {
		"fire_swing_1": _fire_swing.bind(0.58, 0.92, 0.18, 0.3),
		"fire_swing_2": _fire_swing.bind(0.54, 1.0, 0.15, 1.1),
		"fire_swing_3": _fire_swing.bind(0.48, 1.08, 0.13, 2.05),
		"fire_swing_4": _fire_swing.bind(0.62, 0.85, 0.2, 2.8),
		"fire_burst": func() -> Array:
			return [_soft(_mix([
				[_flame(0.95, 1100.0, 220.0, 0.07, 0.75), 0.0, 1.0],
				[_shape(_filter(_noise(0.35), Pass.LOW, 190.0, 70.0, 0.8), 0.01, 0.32, 2.0), 0.0, 0.7],
				[_embers(0.9, 0.4), 0.05, 0.16]]), 3200.0), 0.23],
		"fire_ignite": func() -> Array:
			return [_soft(_mix([
				[_flame(2.1, 220.0, 900.0, 0.95, 1.1), 0.0, 1.0],
				[_shape(_tone(1.7, 52.0, 84.0), 0.9, 0.7), 0.1, 0.4],
				[_shape(_embers(1.9, 1.5), 0.8, 0.6), 0.2, 0.2]]), 3000.0), 0.22],
		# Heard while the ground and the enemies on it burn: a warm roar that dies down, its sparks far back.
		"fire_wave": func() -> Array:
			return [_soft(_mix([
				[_flame(1.7, 1300.0, 200.0, 0.14, 1.45), 0.0, 1.0],
				[_shape(_filter(_noise(0.6), Pass.LOW, 170.0, 60.0, 0.8), 0.012, 0.55, 2.0), 0.03, 0.8],
				[_shape(_swing(0.72), 0.02, 0.15), 0.0, 0.35],
				[_shape(_burning(1.7, 9.0), 0.1, 0.7), 0.0, 0.7]]), 3400.0), 0.25],
		# Goes round while something burns (WeaponFxManager). Little of it is deep, so a phone's speaker plays it too.
		"fire_burn": func() -> Array:
			return [_loop(_soft(_mix([
				[_burning(5.0, 3.0), 0.0, 1.0],
				[_filter(_gust(5.0, 480.0, 1.2), Pass.HIGH, 220.0, 220.0, 0.7), 0.0, 0.25]]), 4200.0), 0.6), 0.24],
	}


func _fire_swing(length: float, speed: float, peak: float, crackle_from: float) -> Array:
	return [_mix([
		[_swing(speed), 0.02, 0.6],
		[_flame(length, 420.0, 1250.0, peak, length - peak), 0.0, 1.0],
		[_shape(_crackle(length * 0.8, crackle_from), 0.05, 0.2), 0.05, 0.3]]), 0.265]


## Real ice: it snaps and splinters. No gliding tones and no lone pieces that ring, which sound like drops of water.
func _frost() -> Dictionary:
	return {
		"frost_swing_1": _frost_swing.bind(0.46, 0.36),
		"frost_swing_2": _frost_swing.bind(0.5, 1.25),
		"frost_swing_3": _frost_swing.bind(0.43, 4.75),
		"frost_hit_1": _frost_hit.bind(0.42, &"shatter", 0.05, 0.85),
		"frost_hit_2": _frost_hit.bind(0.38, &"shatter_long", 0.27, 0.9),
		"frost_hit_3": _frost_hit.bind(0.32, &"snap", 0.27, 0.95),
		"frost_gather": func() -> Array:
			return [_soft(_mix([
				[_shape(_recorded(&"freezing", 4.9, 5.6, 1.15), 0.45, 0.06), 0.0, 1.0],
				[_shape(_recorded(&"tray", 5.68, 6.4, 1.2), 0.3, 0.05), 0.0, 0.7],
				[_shape(_recorded(&"cracking", 3.9, 4.3, 0.95), 0.1, 0.05), 0.2, 0.7]]), 4800.0), 0.2],
		"frost_burst": func() -> Array:
			return [_room(_soft(_mix([
				[_recorded(&"shatter", 0.05, 1.3, 0.72), 0.02, 1.0],
				[_recorded(&"shatter_late", 0.4, 0.84, 0.55), 0.03, 0.9],
				[_recorded(&"snap", 0.27, 0.9, 0.6), 0.02, 0.8],
				[_thump(0.7, 0.9), 0.02, 1.5],
				[_shape(_recorded(&"cracking", 4.0, 5.1, 0.9), 0.05, 0.8), 0.35, 0.35],
				[_shape(_recorded(&"tray", 6.4, 7.9, 1.0), 0.1, 1.0), 0.6, 0.25]]), 6500.0), 2.2, 0.16), 0.3],
	}


## Not the plain sword's swing, whose pitch runs up: a heavy blade through cold air, and rime coming off it.
func _frost_swing(length: float, from: float) -> Array:
	return [_soft(_mix([
		[_shape(_filter(_noise(length), Pass.BAND, 330.0, 620.0, 0.9), 0.07, length * 0.7, 1.5), 0.0, 1.0],
		[_shape(_take(BLADE, 0.0, 0.4, 0.75), 0.01, 0.25), 0.01, 0.35],
		[_shape(_recorded(&"cracking", from, from + 0.36, 0.9), 0.02, 0.2), 0.05, 0.55]]), 6500.0), 0.23]


func _frost_hit(length: float, piece: StringName, from: float, speed: float) -> Array:
	return [_soft(_mix([
		[_shape(_recorded(piece, from, from + length * speed, speed), 0.0, length * 0.7), 0.0, 1.0],
		[_shape(_recorded(&"tray", 6.5, 6.5 + length * 0.7, 0.8), 0.0, length * 0.5), 0.02, 0.35],
		[_thump(0.2, 1.0), 0.0, 1.0]]), 6500.0), 0.26]


func _thunder() -> Dictionary:
	return {
		"thunder_swing_1": _thunder_swing.bind(1.05, 0.12, 1.9, 3),
		"thunder_swing_2": _thunder_swing.bind(0.95, 0.62, 2.5, 4),
		"thunder_swing_3": _thunder_swing.bind(1.18, 1.35, 3.3, 2),
		"thunder_hit_1": _thunder_hit.bind(0.5, 0.9),
		"thunder_hit_2": _thunder_hit.bind(0.46, 1.0),
		"thunder_hit_3": _thunder_hit.bind(0.43, 1.12),
		"thunder_charge": func() -> Array:
			return [_soft(_mix([
				[_shape(_sparks(0.5, 60.0, 190.0), 0.44, 0.03), 0.0, 1.0],
				[_shape(_filter(_noise(0.5), Pass.BAND, 160.0, 420.0, 2.0), 0.45, 0.04), 0.0, 0.8]]), 3200.0), 0.2],
		"thunder_strike": func() -> Array:
			return [_soft(_mix([
				[_shape(_filter(_noise(0.2), Pass.LOW, 3400.0, 600.0, 0.8), 0.004, 0.19, 2.0), 0.03, 0.6],
				[_shape(_take(THUNDER, 0.28, 1.25, 0.85), 0.015, 0.6), 0.05, 1.0],
				[_thump(0.9, 1.0), 0.04, 1.1],
				[_shape(_sparks(0.8, 150.0, 60.0), 0.02, 0.75, 1.6), 0.08, 0.6]]), 4000.0), 0.27],
	}


## The clap of the bolts that come down where the dragon goes (_thunder_hit), and current that jumps along the blade
## after it; no steel. arc_from and sparks_from are where in the recordings the current is taken.
func _thunder_swing(clap: float, arc_from: float, sparks_from: float, zap: int) -> Array:
	return [_soft(_mix([
		[_thunder_hit(0.42, clap)[0], 0.0, 1.0],
		[_shape(_filter(_recorded(&"arc", arc_from, arc_from + 0.44, 1.15), Pass.HIGH, 700.0, 700.0, 0.7), 0.006, 0.26, 1.3), 0.0, 0.7],
		[_shape(_recorded(&"welding", sparks_from, sparks_from + 0.4, 1.0), 0.01, 0.3, 1.4), 0.01, 0.6],
		[_take("skills/chain_zap_%d.ogg" % zap, 0.0, 0.2, 1.1), 0.02, 0.3]]), 6000.0), 0.29]


## A bolt that lands: a round clap with a rumble under it, the buzz of the sparks well behind.
func _thunder_hit(length: float, speed: float) -> Array:
	return [_soft(_mix([
		[_shape(_filter(_noise(length), Pass.LOW, 2300.0 * speed, 260.0, 0.8), 0.004, length * 0.9, 2.2), 0.02, 1.0],
		[_shape(_take(THUNDER, 0.3, 0.3 + length, speed), 0.01, length * 0.6), 0.02, 0.6],
		[_thump(length * 0.8, speed), 0.02, 0.9],
		[_shape(_sparks(length, 200.0, 70.0), 0.02, length * 0.85, 1.6), 0.03, 0.6]]), 4000.0), 0.23]


## The dragon of the greatsword's last blow, as it falls out of the storm: one deep throat with a second, deeper one under it
## and an edge over it, all shaken like a growl, current crackling in it, and the sky giving it back.
func _dragon() -> Dictionary:
	return {
		"thunder_roar": func() -> Array:
			var voice := _mix([
				[_shape(_take(CRY, 0.12, 1.2, 0.62), 0.05, 0.9), 0.0, 1.0],
				[_shape(_take(CRY, 0.12, 1.0, 0.44), 0.09, 1.1), 0.03, 0.9],
				[_shape(_filter(_take(CRY, 0.12, 1.2, 0.95), Pass.HIGH, 900.0, 700.0, 0.7), 0.04, 0.7), 0.0, 0.35],
				[_shape(_filter(_noise(1.7), Pass.BAND, 420.0, 190.0, 1.1), 0.1, 1.2), 0.0, 0.55]])
			return [_soft(_room(_mix([
				[_growl(voice, 34.0, 17.0, 0.45), 0.0, 1.0],
				[_shape(_tone(1.6, 78.0, 38.0), 0.06, 1.3), 0.0, 0.5],
				[_shape(_sparks(1.3, 160.0, 50.0), 0.12, 1.0, 1.4), 0.05, 0.28]]), 2.3, 0.22), 5200.0), 0.3],
	}


## A throat that shakes so many times a second, slower towards the end; deep is how much of the sound each shake takes away.
func _growl(samples: PackedFloat32Array, from_hz: float, to_hz: float, deep: float) -> PackedFloat32Array:
	var out := samples.duplicate()
	var phase := 0.0
	for i in out.size():
		phase += lerpf(from_hz, to_hz, float(i) / out.size()) * TAU_F
		out[i] *= 1.0 - deep * (0.5 + 0.5 * sin(phase))
	return out


func _twin() -> Dictionary:
	return {
		"twin_swing_1": _twin_swing.bind(0.46, 330.0, 620.0),
		"twin_swing_2": _twin_swing.bind(0.42, 420.0, 760.0),
		"twin_swing_3": _twin_swing.bind(0.48, 560.0, 340.0),
		"twin_swing_4": _twin_swing.bind(0.44, 700.0, 430.0),
		"twin_hit_1": _twin_hit.bind(1.0),
		"twin_hit_2": _twin_hit.bind(1.15),
		"twin_hit_3": _twin_hit.bind(0.9),
		"twin_spin": func() -> Array:
			return [_soft(_mix([
				[_shape(_filter(_noise(0.8), Pass.BAND, 340.0, 780.0, 1.0), 0.28, 0.45, 1.5), 0.0, 1.0],
				[_shape(_gust(0.8, 260.0, 1.2), 0.2, 0.5), 0.0, 0.6],
				[_shape(_swing(0.85), 0.05, 0.2), 0.05, 0.25]]), 2600.0), 0.24],
		"twin_wind": func() -> Array:
			return [_loop(_mix([
				[_filter(_gust(2.9, 95.0, 1.6), Pass.LOW, 500.0, 500.0, 0.7), 0.0, 1.0],
				[_filter(_gust(2.9, 330.0, 4.0), Pass.LOW, 900.0, 900.0, 0.7), 0.0, 0.35]]), 0.5), 0.192],
		"twin_howl": func() -> Array:
			return [_mix([
				[_shape(_filter(_noise(1.2), Pass.BAND, 330.0, 560.0, 14.0), 0.14, 0.75), 0.0, 1.0],
				[_shape(_filter(_noise(1.2), Pass.BAND, 690.0, 1050.0, 18.0), 0.25, 0.7), 0.0, 0.4],
				[_shape(_gust(1.2, 120.0, 1.6), 0.1, 0.8), 0.0, 0.9]]), 0.155],
		"twin_boom": func() -> Array:
			return [_mix([
				[_shape(_take(BLAST, 0.02, 1.0, 1.1), 0.0, 0.3), 0.0, 1.0],
				[_shape(_filter(_noise(1.5), Pass.LOW, 2400.0, 170.0, 0.8), 0.03, 1.4, 2.0), 0.02, 0.9],
				[_shape(_filter(_noise(1.2), Pass.BAND, 900.0, 300.0, 2.0), 0.12, 1.0, 1.4), 0.1, 0.5],
				[_shape(_tone(0.7, 88.0, 32.0), 0.004, 0.65, 1.8), 0.02, 0.8]]), 0.305],
	}


## Light blades: a breath of wind that swells and is gone, and thin steel that sings in it. They cut fast, so the steel
## stays well behind the wind and has no click at its start: whatever is sharp here would tire the ear.
func _twin_swing(length: float, from_hz: float, to_hz: float) -> Array:
	var steel := _filter(_take(BLADE, 0.0, 0.42, 1.0 + from_hz / 3000.0), Pass.HIGH, 1100.0, 1100.0, 0.7)
	var wind := _soft(_mix([
		[_shape(_filter(_noise(length), Pass.BAND, from_hz, to_hz, 0.9), 0.12, length * 0.65, 1.5), 0.0, 1.0],
		[_shape(_gust(length, 280.0, 1.2), 0.1, length * 0.7), 0.0, 0.5],
		[_shape(_filter(_noise(length), Pass.BAND, from_hz * 2.6, to_hz * 2.6, 1.4), 0.14, length * 0.6, 1.8), 0.0, 0.22],
		[_shape(_swing(1.1), 0.03, 0.15), 0.02, 0.2]]), 2400.0)
	return [_mix([[wind, 0.0, 1.0], [_soft(_shape(steel, 0.035, 0.25), 7000.0), 0.03, 0.42]]), 0.2]


## Where they hit: a soft cut, no steel.
func _twin_hit(speed: float) -> Array:
	return [_soft(_mix([
		[_shape(_filter(_noise(0.16), Pass.BAND, 1300.0 * speed, 520.0 * speed, 0.9), 0.012, 0.14, 1.8), 0.0, 1.0],
		[_thump(0.16, speed), 0.0, 0.7]]), 2400.0), 0.2]


func _demon() -> Dictionary:
	return {
		"demon_swing_1": _demon_swing.bind(0.9, 0.51, 560.0),
		"demon_swing_2": _demon_swing.bind(0.82, 0.5, 480.0),
		"demon_swing_3": _demon_swing.bind(1.05, 0.45, 640.0),
		"demon_hit_1": _demon_hit.bind(0.23, 0.72),
		"demon_hit_2": _demon_hit.bind(0.2, 0.84),
		"demon_hit_3": _demon_hit.bind(0.25, 0.64),
		"demon_blow": func() -> Array:
			return [_room(_mix([
				[_shape(_tone(0.8, 92.0, 29.0), 0.004, 0.76, 1.8), 0.0, 1.0],
				[_shape(_filter(_noise(0.9), Pass.LOW, 1900.0, 130.0, 0.9), 0.003, 0.85, 2.0), 0.0, 0.9],
				[_shape(_take(BLADE, 0.0, 0.3, 0.55), 0.0, 0.2), 0.0, 0.4],
				[_shape(_filter(_take(CRY, 0.15, 0.9, 0.5), Pass.LOW, 900.0, 350.0, 0.8), 0.05, 0.9), 0.06, 0.5]]), 1.3, 0.3), 0.305],
		"demon_call": func() -> Array:
			return [_room(_mix([
				[_back(_shape(_filter(_noise(0.75), Pass.LOW, 1500.0, 160.0, 0.9), 0.02, 0.7, 1.6)), 0.0, 0.8],
				[_shape(_filter(_take(CRY, 0.15, 1.1, 0.55), Pass.LOW, 1100.0, 420.0, 0.8), 0.25, 0.8), 0.35, 0.8],
				[_shape(_tone(1.5, 49.0, 41.0), 0.6, 0.8), 0.2, 0.7],
				[_shape(_breath(1.2, 520.0), 0.3, 0.8), 0.4, 0.45]]), 2.08, 0.35), 0.242],
		# A unit that was called up bursts when its time is over; many do at once, so it is short and dark.
		"demon_burst": func() -> Array:
			return [_soft(_mix([
				[_back(_shape(_filter(_noise(0.1), Pass.LOW, 900.0, 200.0, 0.8), 0.0, 0.1)), 0.0, 0.4],
				[_shape(_filter(_noise(0.7), Pass.LOW, 1500.0, 110.0, 0.8), 0.006, 0.66, 2.0), 0.09, 1.0],
				[_thump(0.6, 0.85), 0.09, 1.2],
				[_shape(_breath(0.55, 420.0), 0.03, 0.5), 0.12, 0.35]]), 2600.0), 0.25],
		"demon_turn": func() -> Array:
			return [_mix([
				[_back(_shape(_filter(_noise(0.34), Pass.LOW, 2200.0, 260.0, 0.9), 0.01, 0.32, 1.4)), 0.0, 0.9],
				[_shape(_breath(0.5, 430.0), 0.05, 0.42), 0.26, 0.6],
				[_shape(_tone(0.45, 105.0, 44.0), 0.006, 0.42, 1.4), 0.3, 0.9]]), 0.21],
	}


func _demon_swing(speed: float, length: float, voice: float) -> Array:
	return [_mix([
		[_back(_shape(_breath(0.12, voice * 1.4), 0.0, 0.1)), 0.0, 0.45],
		[_swing(speed), 0.06, 0.8],
		[_shape(_breath(length - 0.05, voice), 0.08, length * 0.6), 0.05, 0.8]]), 0.232]


func _demon_hit(length: float, speed: float) -> Array:
	return [_mix([
		[_shape(_take(BLADE, 0.0, length * speed, speed), 0.0, length * 0.7), 0.0, 0.7],
		[_shape(_filter(_noise(length), Pass.LOW, 2600.0, 300.0, 0.9), 0.002, length * 0.95, 1.8), 0.0, 1.0],
		[_shape(_tone(length, 170.0, 58.0), 0.002, length * 0.9, 1.4), 0.0, 0.9]]), 0.21]


# --- Layers. ---

## The plain sword's swing, faster and higher (speed over 1) or slower and lower.
func _swing(speed: float) -> PackedFloat32Array:
	return _take(SWING, 0.0, 0.45, speed)


## Flames rushing past: noise whose brightness glides, with the flutter of a fire over a low roar.
func _flame(length: float, from_hz: float, to_hz: float, rise: float, fall: float) -> PackedFloat32Array:
	var body := _even(_filter(_noise(length), Pass.LOW, from_hz, to_hz, 0.9))
	var roar := _even(_filter(_noise(length), Pass.LOW, 210.0, 130.0, 0.8))
	var flutter := _even(_filter(_noise(length), Pass.LOW, 13.0, 9.0, 0.8))
	for i in body.size():
		body[i] = (body[i] + roar[i] * 0.55) * clampf(0.85 + flutter[i] * 0.28, 0.35, 1.4)
	return _shape(body, rise, fall, 1.3)


## A piece of the CC0 fire recording, without its rumble.
func _crackle(length: float, from: float) -> PackedFloat32Array:
	return _shape(_filter(_take(CRACKLE, from, from + length, 1.0), Pass.HIGH, 700.0, 700.0, 0.7), 0.01, 0.05)


## A real fire: wood that snaps, and behind it the roar of a campfire. The wind in the recordings is cut off.
func _burning(length: float, from: float) -> PackedFloat32Array:
	var roar := _recorded(&"campfire", from, from + length, 1.0)
	var stove := _recorded(&"stove", from, from + length, 1.0)
	for step in 2:
		roar = _filter(roar, Pass.HIGH, 260.0, 260.0, 0.7)
		stove = _filter(stove, Pass.HIGH, 420.0, 420.0, 0.7)
	var wood := PackedFloat32Array()
	while wood.size() < length * RATE:
		wood.append_array(_take(CRACKLE, 0.3, 2.2, _rng.randf_range(0.75, 0.95)))
	wood.resize(int(length * RATE))
	return _mix([[_snaps(stove), 0.0, 1.0], [_snaps(wood), 0.0, 0.7], [roar, 0.0, 0.32]])


## Keeps what is sudden in a recording and holds down the hiss between.
func _snaps(samples: PackedFloat32Array) -> PackedFloat32Array:
	var out := samples.duplicate()
	var quick := 0.0
	var slow := 0.0
	for i in out.size():
		var loud := absf(out[i])
		quick = maxf(loud, quick * 0.9985)
		slow += (loud - slow) * 0.0001
		out[i] *= clampf((quick / maxf(slow, 0.00001) - 5.0) / 7.0, 0.04, 1.0)
	return out


## The same fire heard from a few steps away: its snaps rounded off.
func _embers(length: float, from: float) -> PackedFloat32Array:
	return _soft(_shape(_take(CRACKLE, from, from + length * 0.8, 0.8), 0.05, 0.3), 1500.0)


## A deep blow without a pitch: noise that closes down fast.
func _thump(length: float, speed: float) -> PackedFloat32Array:
	return _shape(_filter(_filter(_noise(length), Pass.LOW, 420.0 * speed, 55.0, 0.9), Pass.LOW, 300.0, 90.0, 0.8), 0.003, length * 0.95, 2.2)


## Electricity: bright noise broken up by a buzz whose beats come unevenly.
func _sparks(length: float, from_rate: float, to_rate: float) -> PackedFloat32Array:
	var out := _even(_filter(_noise(length), Pass.BAND, 2900.0, 1700.0, 0.6))
	var level := 0.0
	var next := 0.0
	for i in out.size():
		if i >= next:
			var rate := lerpf(from_rate, to_rate, float(i) / out.size())
			next = i + RATE / rate * _rng.randf_range(0.35, 1.9)
			level = _rng.randf_range(0.5, 1.6)
		level *= 0.9965
		out[i] *= level
	return out


## Wind: noise in a narrow band that wanders slowly around a pitch.
func _gust(length: float, pitch: float, focus: float) -> PackedFloat32Array:
	var wander := _even(_filter(_noise(length), Pass.LOW, 1.6, 1.6, 0.7))
	return _even(_filter(_noise(length), Pass.BAND, pitch, pitch, focus, wander))


## A voiceless breath: noise through two bands, the way a mouth shapes it.
func _breath(length: float, pitch: float) -> PackedFloat32Array:
	return _mix([
		[_filter(_noise(length), Pass.BAND, pitch * 1.15, pitch * 0.8, 4.0), 0.0, 1.0],
		[_filter(_noise(length), Pass.BAND, pitch * 2.5, pitch * 1.9, 5.0), 0.0, 0.6]])


# --- Building blocks. ---

## Part of a sound of the project in seconds, played speed times as fast.
func _take(path: String, from: float, to: float, speed: float) -> PackedFloat32Array:
	return _part(load(SFX + path) as AudioStream, from, to, speed)


## Part of a recording (RECORDINGS).
func _recorded(piece: StringName, from: float, to: float, speed: float) -> PackedFloat32Array:
	var path := _recordings.path_join(RECORDINGS[piece])
	if path.ends_with(".mp3"):
		return _part(AudioStreamMP3.load_from_file(path), from, to, speed)
	return _part(AudioStreamOggVorbis.load_from_file(path), from, to, speed)


func _part(stream: AudioStream, from: float, to: float, speed: float) -> PackedFloat32Array:
	var playback := stream.instantiate_playback()
	playback.start(from)
	var length := (minf(to, stream.get_length()) - from) / speed
	var out := PackedFloat32Array()
	for frame: Vector2 in playback.mix_audio(speed, int(length * RATE)):
		out.append((frame.x + frame.y) * 0.5)
	return out


func _noise(length: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	for i in out.size():
		out[i] = _rng.randf_range(-1.0, 1.0)
	return out


## A sine gliding between two pitches.
func _tone(length: float, from_hz: float, to_hz: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(length * RATE))
	var phase := 0.0
	var step := from_hz * TAU_F
	var glide := pow(to_hz / from_hz, 1.0 / out.size())
	for i in out.size():
		out[i] = sin(phase)
		phase += step
		step *= glide
	return out


## State variable filter whose pitch glides; a higher focus rings more. With wander, the pitch also
## follows that signal, by about a third of an octave.
func _filter(samples: PackedFloat32Array, kind: Pass, from_hz: float, to_hz: float, focus: float,
		wander := PackedFloat32Array()) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(samples.size())
	var damping := 1.0 / focus
	var a := 0.0
	var b := 0.0
	var g := 0.0
	var scale := 0.0
	for i in samples.size():
		if i % 32 == 0:
			var hz := from_hz * pow(to_hz / from_hz, float(i) / samples.size())
			if not wander.is_empty():
				hz *= pow(2.0, wander[i] * 0.35)
			g = tan(PI * minf(hz, RATE * 0.45) / RATE)
			scale = 1.0 / (1.0 + g * (g + damping))
		var high := (samples[i] - (g + damping) * a - b) * scale
		var band := g * high + a
		a = g * high + band
		var low := g * band + b
		b = g * band + low
		out[i] = low if kind == Pass.LOW else (band if kind == Pass.BAND else high)
	return out


## Takes the edge off: everything above a pitch falls away steeply.
func _soft(samples: PackedFloat32Array, above: float) -> PackedFloat32Array:
	return _filter(_filter(samples, Pass.LOW, above, above, 0.54), Pass.LOW, above, above, 1.3)


## Fades the start and the end; a higher curve makes the end drop faster.
func _shape(samples: PackedFloat32Array, rise: float, fall: float, curve := 1.0) -> PackedFloat32Array:
	var out := samples.duplicate()
	var last := out.size() - 1
	for i in out.size():
		var level := minf(1.0, i / (rise * RATE)) if rise > 0.0 else 1.0
		if fall > 0.0:
			level *= pow(minf(1.0, (last - i) / (fall * RATE)), curve)
		out[i] *= level
	return out


func _back(samples: PackedFloat32Array) -> PackedFloat32Array:
	var out := samples.duplicate()
	out.reverse()
	return out


## Lays samples over each other: every layer is [samples, start in seconds, level]. Each layer is
## first brought to the same loudness.
func _mix(layers: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for layer: Array in layers:
		var samples: PackedFloat32Array = _even(layer[0])
		var at := int(layer[1] * RATE)
		if out.size() < at + samples.size():
			out.resize(at + samples.size())
		for i in samples.size():
			out[at + i] += samples[i] * layer[2]
	return out


## Turns a sound into a loop: its last seconds fade into its start.
func _loop(samples: PackedFloat32Array, over: float) -> PackedFloat32Array:
	var fade := int(over * RATE)
	var out := samples.slice(0, samples.size() - fade)
	for i in fade:
		var share := float(i) / fade
		out[i] = out[i] * sqrt(share) + samples[out.size() + i] * sqrt(1.0 - share)
	return out


## Puts a sound in a large dark room, and makes it length seconds long.
func _room(samples: PackedFloat32Array, length: float, wet: float) -> PackedFloat32Array:
	var dry := _even(samples)
	dry.resize(int(length * RATE))
	var out := dry.duplicate()
	for delay: float in [0.0297, 0.0371, 0.0411, 0.0437]:
		var line := PackedFloat32Array()
		line.resize(int(delay * RATE))
		var soft := 0.0
		for i in dry.size():
			var k := i % line.size()
			var echo := line[k]
			soft += (echo - soft) * 0.35
			line[k] = dry[i] + soft * 0.78
			out[i] += echo * wet
	return _shape(out, 0.0, length * 0.35)


## Loudness of the loudest 50 ms.
func _loudest(samples: PackedFloat32Array) -> float:
	var hop := mini(int(0.05 * RATE), samples.size())
	var top := 0.0
	for start in range(0, samples.size() - hop + 1, maxi(hop, 1)):
		var sum := 0.0
		for i in range(start, start + hop):
			sum += samples[i] * samples[i]
		top = maxf(top, sum / hop)
	return maxf(sqrt(top), 0.00001)


func _even(samples: PackedFloat32Array) -> PackedFloat32Array:
	var out := samples.duplicate()
	var gain := 1.0 / _loudest(out)
	for i in out.size():
		out[i] *= gain
	return out


## Writes a mono 16-bit .wav whose loudest 50 ms have the given loudness.
func _save(path: String, samples: PackedFloat32Array, loudness: float) -> void:
	# A loop has no fade: its end runs into its start.
	var even := _even(_shape(samples, 0.0, 0.0 if path.get_file() in ["twin_wind.wav", "fire_burn.wav"] else 0.01))
	var out := even
	var gain := loudness
	# Rounding the peaks takes a little loudness away, so the gain is found in a few steps.
	for step in 3:
		out = even.duplicate()
		for i in out.size():
			out[i] = TOP * tanh(out[i] * gain / TOP)
		gain *= loudness / _loudest(out)
	var data := PackedByteArray()
	data.resize(out.size() * 2)
	for i in out.size():
		data.encode_s16(i * 2, int(out[i] * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	var error := wav.save_to_wav(path)
	print("%s %.2f s%s" % [path.get_file(), float(out.size()) / RATE, "" if error == OK else " NOT SAVED"])
