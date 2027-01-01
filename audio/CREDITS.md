# Audio credits

Every sound in `audio/` with its source and licence. The in-game Credits screen should list the
CC BY entries; CC0 entries need no credit but are listed here too.

## Music (`audio/music/`)

All five tracks were loudness-normalized to -14 LUFS (integrated, true peak -1 dBTP) and
re-encoded as Ogg Vorbis. Nothing else was changed. The web build plays AAC copies of the five tracks, in
`export_templates/music/`; a changed track needs a new copy, named by `WebMusicPlayer.copy_name`:

    ffmpeg -i "audio/music/Morning.ogg" -vn -c:a aac -b:a 112k -movflags +faststart export_templates/music/morning.m4a

| File | Title | Author | Licence | Source |
|---|---|---|---|---|
| `Skye Cuillin.ogg` | Skye Cuillin | Kevin MacLeod | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | [incompetech.com](https://incompetech.com) |
| `Morning.ogg` | Morning | Kevin MacLeod | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | [incompetech.com](https://incompetech.com) |
| `Crusade - Heavy Industry.ogg` | Crusade - Heavy Industry | Kevin MacLeod | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | [incompetech.com](https://incompetech.com) |
| `Killers.ogg` | Killers | Kevin MacLeod | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | [incompetech.com](https://incompetech.com) |
| `Silver Blue Light.ogg` | Silver Blue Light | Kevin MacLeod | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | [incompetech.com](https://incompetech.com) |
| `jingles_STEEL10.ogg` | Music Jingles (placeholder win sting) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/music-jingles](https://kenney.nl/assets/music-jingles) |
| `jingles_STEEL14.ogg` | Music Jingles (placeholder lose sting) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/music-jingles](https://kenney.nl/assets/music-jingles) |
| `jingles_STEEL07.ogg` | Music Jingles (victory sting) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/music-jingles](https://kenney.nl/assets/music-jingles) |
| `jingles_STEEL02.ogg` | Music Jingles (endless run end sting) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/music-jingles](https://kenney.nl/assets/music-jingles) |

Credit line for the Kevin MacLeod tracks, as the licence asks:

> "Skye Cuillin", "Morning", "Crusade - Heavy Industry", "Killers", "Silver Blue Light"
> Kevin MacLeod (incompetech.com)
> Licensed under Creative Commons: By Attribution 4.0 License
> http://creativecommons.org/licenses/by/4.0/
> Loudness-normalized to -14 LUFS.

## Sound effects (`audio/sfx/`)

Every effect is a 16-bit 44.1 kHz .wav, loudness-normalized toward -12 LUFS with the true peak
held at -1 dBTP (a limiter takes at most 6 dB off the peaks, so very short clicks and taps stay
a little under -12 rather than distort).

| File | Pack / title | Author | Licence | Source |
|---|---|---|---|---|
| `click_002.wav` | Interface Sounds | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/interface-sounds](https://kenney.nl/assets/interface-sounds) |
| `forceField_001.wav` | Sci-Fi Sounds (T1 alert siren) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/sci-fi-sounds](https://kenney.nl/assets/sci-fi-sounds) |
| `impactPunch_heavy_001.wav` | Impact Sounds (commander hit) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/impact-sounds](https://kenney.nl/assets/impact-sounds) |
| `impactWood_light_001.wav` | Impact Sounds (enemy hit) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/impact-sounds](https://kenney.nl/assets/impact-sounds) |
| `maximize_006.wav` | Interface Sounds (heal start) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/interface-sounds](https://kenney.nl/assets/interface-sounds) |
| `minimize_006.wav` | Interface Sounds (heal station drained) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/interface-sounds](https://kenney.nl/assets/interface-sounds) |
| `level_up.wav`, `skill_cards.wav` | Soft mallet chimes for a level up and the skill cards on the table, synthesized with `tools/audio/soft_chimes.py`; quieter than the other effects on purpose | Team | - | - |
| `reward_cards.wav` | Interface Sounds, `glass_004` (not played by itself; glass for `tools/audio/make_break_sfx.py`) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/interface-sounds](https://kenney.nl/assets/interface-sounds) |
| `tower_destroyed.wav` | Sci-Fi Sounds, `explosionCrunch_000` (tower destroyed) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/sci-fi-sounds](https://kenney.nl/assets/sci-fi-sounds) |
| `fortress_heavy_hit.wav` | Sci-Fi Sounds, `lowFrequency_explosion_001` (Fortress heavy hit) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [kenney.nl/assets/sci-fi-sounds](https://kenney.nl/assets/sci-fi-sounds) |
| `118649__pyzaist__bump.wav` | Bump (low HP heartbeat) | pyzaist | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [freesound.org/s/118649](https://freesound.org/s/118649/) |
| `394186__saturdaysoundguy__slingshot-fly-by-2.wav` | Slingshot Fly by 2 | saturdaysoundguy | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [freesound.org/s/394186](https://freesound.org/s/394186/) |
| `boss_stomp_windup.wav` | Placeholder made for this project | Team | - | - |
| `565954__algoto__monster-cry.wav` | Monster Cry (boss enrage cue) | Algoto | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | [freesound.org/s/565954](https://freesound.org/s/565954/) |
| `result_clash_left.wav`, `result_clash_right.wav` | Two metal strikes for the result screen, synthesized with `tools/audio/result_clashes.py` | Team | - | - |
| `wave_deck_draw.wav` | Wave deck draw: a riffle of cards and a soft rising shimmer, made with `tools/audio/wave_deck_sound.py` | Team | - | - |
| `film_*.wav` (11 files) | Placeholders for the intro film and the end of a run, AI-generated for this project | Team | - | - |

## Bulwark (`audio/sfx/bulwark/`)

Made by the team with `tools/audio/make_bulwark_sfx.py`: synthesized in Python (numpy), no licence
to credit, except that `charge.wav` and `death.wav` layer the CC0 monster cry listed above (565954,
Algoto), pitched down.

## Black Dragon (`audio/sfx/black_dragon/`)

Made by the team with `tools/audio/make_black_dragon_sfx.py`: synthesized in Python (numpy), no licence
to credit, except that `dark_roar_hit.wav`, `rage.wav` and `death_cry.wav` layer the CC0 monster cry listed
above (565954, Algoto), pitched down.

## Cave boss armour break (`audio/sfx/boss_break/`)

Made by the team with `tools/audio/make_break_sfx.py`: effects already in the project, slowed,
reversed, filtered and stacked; nothing new is synthesised. CC0: the Monster Cry (algoto, 565954);
from `skills/License.txt` Fear Riser (NickSamples), thunder blast (bajko), Flying Saucer fly-by
(CCW3505), Rock Smash (NeoSpica), Sword sound 1 (Merrick079), swosh-22 (qubodup) and Fire_Crackle_1
(KieranKeegan); Kenney's `reward_cards.wav` and `fortress_heavy_hit.wav`; and the `necromancer/`
mixes `phantom`, `summon`, `death` and `vortex`, listed below. The jailer's chains are links made
from the first instants of Sword sound 1, struck one after another.

## Campaign boss armour break (also `audio/sfx/boss_break/`)

Made by the team with `tools/audio/make_campaign_break_sfx.py`: sounds already in the project,
slowed, reversed, filtered, stacked and given a room (the echo is filtered noise). CC0: the Monster
Cry (algoto, 565954), `spray.mp3` (BernzSed, 53413), Kenney's `impactPunch_heavy_001` and
`fortress_heavy_hit`, and from `skills/License.txt` Sword sound 1 (Merrick079), swosh-22 (qubodup),
swoosh-1 (lesaucisson), Fear Riser (NickSamples) and Flying Saucer fly-by (CCW3505). The rest are the
team's own: `table_collapse`, `bulwark/`, `centipede/`, `combat/`, `defeat/wall_crumble` and the
`skills/` mixes (ground pound, mirror crack, torrent drip, moon beat, eclipse).

## Inferno boss phase changes (also `audio/sfx/boss_break/`)

Made by the team with `tools/audio/make_inferno_break_sfx.py`: sounds already in the project, slowed,
reversed, filtered, stacked and given a room (the echo is filtered noise). CC0: the Monster Cry
(algoto, 565954), `spray.mp3` (BernzSed, 53413), Kenney's `impactPunch_heavy_001` and
`fortress_heavy_hit`, and the skill effects of `skills/License.txt`. The rest are the team's own, from
`inferno/`, `black_dragon/`, `enemy/`, `bulwark/`, `centipede/`, `combat/`, `defeat/` and `table_collapse`.

## Combat and building (`audio/sfx/combat/`)

Made by the team with `tools/audio/make_combat_sfx.py`: synthesized in Python (numpy). Its arrow takes
replace the slingshot fly-by as the tower arrow shot. `swing.wav` and `swing_finisher.wav` put a low
layer under `skills/sword.ogg` and `skills/sword_long.ogg` (Merrick079, CC0, `skills/License.txt`);
`commander_hit_*.wav` put one under Kenney's `impactPunch_heavy_001.wav` (CC0, listed above). The
rest has no licence to credit.

The boss swords have their own: `fire_*.wav`, `frost_*.wav` (ice), `thunder_*.wav` (lightning),
`twin_*.wav` (the twin blades and their tornadoes) and `demon_*.wav` (Ma Kiếm). Made by the team with
`tools/audio/make_sword_sfx.gd`: noise and sine waves, laid over sounds already in the project. The
team's own: `swing.wav` and `skills/chain_zap_*`. CC0: Fire_Crackle_1 (KieranKeegan), Sword sound 1
(Merrick079) and sfx_thunder blast (bajko) from `skills/License.txt`, the Monster Cry (algoto, 565954) and Kenney's `fortress_heavy_hit.wav`.

The ice, the burning fire and the current of the lightning sword come from recordings, all
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The recordings themselves are not in the project;
the tool reads them from a folder:

| Title | Author | Used for | Source |
|---|---|---|---|
| Ice breaking/shattering | IgnasD | `frost_*` | [opengameart.org](https://opengameart.org/content/ice-breakingshattering) |
| Ice cracking | timbreknight | `frost_*` | [freesound.org/s/342546](https://freesound.org/s/342546/) |
| Break something (ice/glass/...) | Aurelon | `frost_*` | [freesound.org/s/422633](https://freesound.org/s/422633/) |
| Ice break | humanoide9000 | `frost_*` | [freesound.org/s/329744](https://freesound.org/s/329744/) |
| ice grinding cracking freezing designed.wav | kyles | `frost_*` | [freesound.org/s/452645](https://freesound.org/s/452645/) |
| campfire in the open field 3 | Selector | `fire_wave`, `fire_burn` | [freesound.org/s/410736](https://freesound.org/s/410736/) |
| Fire - Chimney / Stove | Vrymaa | `fire_wave`, `fire_burn` | [freesound.org/s/770108](https://freesound.org/s/770108/) |
| Jacobs Ladder Climbing Arc | Qvantor | `thunder_swing_*` | [freesound.org/s/881280](https://freesound.org/s/881280/) |
| Welding_Electric Sparks.wav | weaveofkev | `thunder_swing_*` | [freesound.org/s/396240](https://freesound.org/s/396240/) |

`fire_hit_1..3.wav` (the fire sword touching an enemy) and
`hero_kill_1..3.wav` (an enemy struck down by the commander) are made by the team with `tools/audio/make_sword_hit_sfx.py`: synthesized in Python (numpy), no recordings and no licence needed.

`gravity_pull.ogg` (the field of the Pháo Trọng Trường tower card drawing enemies in) is made by the team with
`tools/audio/make_tower_gravity_sfx.py`: synthesized in Python (numpy), no recordings and no licence needed.

`smoke_burst.ogg` (the smoke shell of the Đạn Khói tower card) is made by the team with
`tools/audio/make_after_image_sfx.py`: synthesized in Python (numpy), no recordings and no licence needed.

`parry_clash_1..2.wav` (two blades meeting, for the parry of the Riposte card) are made by the team with
`tools/audio/make_parry_sfx.py`: synthesized in Python (numpy, scipy), no recordings and no licence needed.

## Skills of the arena's enemies (`audio/sfx/enemy/`)

Made by the team with `tools/audio/make_enemy_skill_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Centipede and wave cues (`audio/sfx/centipede/`)

Made by the team with `tools/audio/make_boss_sfx.py`, which also writes `combat/wave_horn.wav`,
`combat/boss_horn.wav` and `combat/boss_defeated.wav`: synthesized in Python (numpy). `centipede/roar.wav`
and `centipede/death.wav` start from the Monster Cry (algoto, CC0) listed above, pitched down.

`make_boss_sfx.py` also writes `centipede/sizzle_loop.wav` (the poison pools), `combat/stomp_windup.wav`
and `combat/boss_enraged.wav`, the last starting from the same Monster Cry. `make_combat_sfx.py` also
writes `combat/enemy_hit_*`, `enemy_swing_*`, `enemy_bow_*` and `enemy_siege_*`.

## Inferno monsters (`audio/sfx/inferno/`)

Made by the team with `tools/audio/make_inferno_sfx.py`: each monster's blow, its skills, its steps
and how it dies. Low blows, dull noise and wing hum are synthesized in Python (numpy); the rest is cut,
pitched and layered from recordings listed on this page: the Monster Cry (565954, Algoto, CC0) for
every throat, the skill effects `ground_pound_*`, `firebomb`, `sword_long` and `whirlwind`
(`skills/License.txt`, CC0), Kenney's impact and sci-fi sounds (CC0), and the Necromancer mixes
`charge`, `phantom` and `poison` below (CC0).

## Siege engines (`audio/sfx/siege/`)

Made by the team with `tools/audio/make_siege_sfx.py`: the inferno's stone thrower and siege wagons.
Synthesized blows and ratchets under Kenney's impact and sci-fi sounds and the `ground_pound_*` and
`firebomb` skill effects, all CC0 (listed on this page and in `skills/License.txt`).

## Shadow Dragon (`audio/sfx/shadow_dragon/`)

Made by the team with `tools/audio/make_shadow_dragon_sfx.py`: synthesized in Python (numpy). `roar_short.wav`
and `roar_eclipse.wav` layer the CC0 monster cry listed above (565954, Algoto), pitched down.

## Brood Queen (`audio/sfx/brood_queen/`)

Made by the team with `tools/audio/make_brood_queen_sfx.py`: synthesized in Python (numpy) from filtered noise, struck
partials and a noise reverb. The roars and the whelps' cries (`call_roar`, `clutch_link`, `wrath_up`, `wrath_full`, `fall`,
`hatch`, `whelp_out`) layer the CC0 monster cry listed above (565954, Algoto), pitched down or up.

## Demon Lord (`audio/sfx/demon_lord/`)

Made by the team with `tools/audio/make_demon_lord_sfx.py`: synthesized in Python (numpy) from struck-metal partials,
filtered noise and a noise reverb. The roars (`armour_burst`, `plate_off`, `wings_out`, `ruin_start`, `ruin_last`,
`maw_throws`, `fall`) layer the CC0 monster cry listed above (565954, Algoto), pitched down.

## The fall of the fortress (`audio/sfx/defeat/`)

Made by the team with `tools/audio/defeat_sounds.py`: synthesized in Python (numpy) from filtered
noise, sine partials and a noise reverb. No licence to credit, except that `horde_roar.wav` layers the
CC0 monster cry listed above (565954, Algoto).

| File | Used for |
|---|---|
| `wall_crumble.wav` | Stone coming off the wall at half HP and below |
| `war_horn.wav` | The start of the defeat, only |
| `gate_ram.wav`, `gate_break.wav` | The two blows on the gate and the doors bursting |
| `horde_march.wav`, `horde_roar.wav` | The enemy running in |
| `defeat_drums.wav` | War drums and a low drone from the breach to the end |

## Spirit Talisman (`audio/sfx/skills/talisman_*.ogg`)

Made by the team with `tools/audio/make_talisman_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Chain Bolt (`audio/sfx/skills/chain_*.ogg`)

Made by the team with `tools/audio/make_chain_bolt_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## After Image (`audio/sfx/skills/after_*.ogg`)

Made by the team with `tools/audio/make_after_image_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Moon Beat (`audio/sfx/skills/moon_*.ogg`)

Made by the team with `tools/audio/make_moon_beat_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Ice Lotus (`audio/sfx/skills/ice_*.ogg`)

Made by the team with `tools/audio/make_ice_lotus_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Blood Pact and Spirit Line (`audio/sfx/skills/pact_*.ogg`, `line_*.ogg`)

Made by the team with `tools/audio/make_blood_pact_sfx.py` and `tools/audio/make_spirit_line_sfx.py`:
synthesized in Python (numpy), no recordings and no licence needed.

## Mirror Array and Star Shower (`audio/sfx/skills/mirror_*.ogg`, `star_*.ogg`)

Made by the team with `tools/audio/make_mirror_array_sfx.py` and `tools/audio/make_star_shower_sfx.py`:
synthesized in Python (numpy), no recordings and no licence needed.

## Nine Tails (`audio/sfx/skills/tails_*.ogg`)

Made by the team with `tools/audio/make_nine_tails_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Soul Lantern (`audio/sfx/skills/soul_*.ogg`)

Made by the team with `tools/audio/make_soul_lantern_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Chained Dragon (`audio/sfx/chained_dragon/rl_*.ogg`)

Made by the team with `tools/audio/make_chained_dragon_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Eclipse (`audio/sfx/skills/eclipse_*.ogg`)

Made by the team with `tools/audio/make_eclipse_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Star Chart (`audio/sfx/skills/chart_*.ogg`)

Made by the team with `tools/audio/make_star_chart_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed.

## Skill sounds (`audio/sfx/skills/`)

Cut, time-stretched and loudness-normalised from the originals by `tools/audio/make_skill_sfx.py`.
All CC0 1.0 (credit not required).

| File | Used for | Original | Author | Source |
|---|---|---|---|---|
| `whirlwind.ogg` | Whirlwind; the dodge whoosh | swosh-22 | qubodup | https://freesound.org/s/60009/ |
| `sword_wave.ogg` | Sword Wave; each Blade Tempest wave | swoosh-1 | lesaucisson | https://freesound.org/s/585257/ |
| `firebomb.ogg` | Firebomb fire zone | Fire_Crackle_1 | KieranKeegan | https://freesound.org/s/422742/ |
| `sword.ogg, sword_long.ogg` | Sky Blade cuts, Triple Dash, plain sword swings | Sword sound 1 | Merrick079 | https://freesound.org/s/568170/ |
| `ground_pound_1..3.ogg, blade_rain_land.ogg` | Ground Pound; Blade Rain strikes and the great sword's landing | Rock Smash | NeoSpica | https://freesound.org/s/512243/ |
| `torrent_fall.ogg, torrent_drip.ogg` | Torrent: the column of water landing, and a drip (not played by the skill now: the pool hits use `whirlwind.ogg`) | Team (`tools/audio/sfx_workbench.py`, sound `torrent_fall`, `torrent_drip`) | - | - |
| `vortex_pull.ogg` | Vortex Pull | Fear Riser 2_FX with Verb | NickSamples | https://freesound.org/s/792945/ |
| `gravity_well_hum.ogg` | Gravity Well pull | Flying Saucer fly-by_CCW3505 | CCW3505 | https://freesound.org/s/876891/ |
| `gravity_well_burst.ogg` | Gravity Well burst | sfx_thunder blast | bajko | https://freesound.org/s/399656/ |
| `blade_rain.ogg, blade_rain_high.ogg` | Blade Rain while the swords fly | Stingers and Stabs 004 | OverlookHotelRecords | https://freesound.org/s/840810/ |

## Necromancer (`audio/sfx/necromancer/`)

These 20 one-shots use [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) effects.
The mixes use trimmed and pitch-shifted layers, filters, short noise swells, reverb and fades.
They are mono 16-bit 44.1 kHz WAV files at approximately -13 to -14 LUFS before the lab volume controls.

| Author and source | Original samples | Mixes (without .wav) |
|---|---|---|
| qubodup, [3 Dark Magic Spells](https://opengameart.org/content/3-dark-magic-spells) | `fout-01.flac` to `fout-03.flac` | charge, big_charge, laser, big_laser, shield, star, summon, phantom, slash, teleport, vortex, revive, column, wave, death, glitch |
| qubodup, [Ghost Monster Voice Moaning & Growling](https://opengameart.org/content/ghost-monster-voice-moaning-growling) | `qubodup-GhostMoan01.wav` to `qubodup-GhostMoan05.wav` | big_charge, summon, phantom, slam, poison, teleport, vortex, revive, death |
| Ogrebane, [Teleport Spell](https://opengameart.org/content/teleport-spell) | `teleport.wav` | charge, big_charge, shield, meteor, summon, phantom, slash, teleport, revive, wave |
| Kenney, [Sci-Fi Sounds](https://opengameart.org/content/sci-fi-sounds) | `laserLarge_000/002`, `forceField_002`, `explosionCrunch_000–003`, `lowFrequency_explosion_000/001`, `thrusterFire_002`, `computerNoise_002` | laser, big_laser, shield, meteor, impact, slam, column, wave, death, glitch |
| rubberduck, [40 CC0 Water Splash Slime SFX](https://opengameart.org/content/40-cc0-water-splash-slime-sfx) | `slime_09.ogg`, `loop_bubbles_02.ogg` | poison |
| saturdaysoundguy, [Slingshot Fly by 2](https://freesound.org/s/394186/) | `394186__saturdaysoundguy__slingshot-fly-by-2.wav` from the project | star, slash |
| Kenney, [Impact Sounds](https://kenney.nl/assets/impact-sounds) | `impactPunch_heavy_001.wav` from the project | shield, impact, slam, column |

## Sacrifice Hierophant (`audio/sfx/hierophant/*.ogg`)

Made by the team with `tools/audio/make_hierophant_sfx.py`: synthesized in Python (numpy), no
recordings and no licence needed. The script also writes the list the boss reads, `audio/hierophant_sfx.tres`.

## Weather ambience (`audio/ambience/`)

Made by the team with `tools/audio/weather_ambience.py`: synthesized in Python (numpy) from filtered noise, sine partials and a noise
reverb, then encoded as Ogg Vorbis. No recordings and no third-party licence. Each loop is built on
a circular buffer, so it joins seamlessly; the four loops are imported with loop on.

| File | Used for | Author | Licence | Source |
|---|---|---|---|---|
| `rain_loop.ogg` | Rain: steady downpour (24 s loop) | Team | - | - |
| `fog_loop.ogg` | Fog: soft low wind, near silence (30 s loop) | Team | - | - |
| `sandstorm_loop.ogg` | Sandstorm: howling gusts with blown sand (24 s loop) | Team | - | - |
| `blood_moon_loop.ogg` | Blood moon: dark drone with a slow bell toll (32 s loop) | Team | - | - |
| `thunder_distant.ogg` | Rain: distant thunder a moment after each lightning flash | Team | - | - |
