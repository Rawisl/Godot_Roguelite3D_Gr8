class_name SkillAreaFx
extends Node
## Visuals of the area skills that reuse the slam and Whirlwind looks. SkillFxManager makes one as
## its child and hands it these casts:
## - Ground Pound: the Bulwark slam (contact flash, dust) round the commander in the colours of
##   the equipped sword, with cracks in darker shades of the floor under the stomp, and small
##   blocks of that floor thrown out round it, in its colour; the high tier adds the slam's air
##   rush, throws the blocks higher and farther and puffs thicker dust
## - Vortex Pull: a dark disc with a bold rim fades in on the floor growing out to the radius, and
##   a half-sphere field fades in growing out from its centre, both reaching full size together,
##   then fade out (the low tier only slows). The high tier pulls: wind streaks inside fly
##   straight in at the caster near the end, both shrink back to the centre as they fade out, and
##   a flash goes off at the centre when the pull ends
## - Gravity Well: the Arcane Singularity (SingularityFx), a black core with a white-violet event
##   horizon high over the cast point, ringed by accretion disks, orbital rings, rune circles, energy
##   ribbons, crystal shards and electric arcs, over the same disc as Vortex Pull, in violet whatever
##   the sword. Rubble of the floor rises, then it and everything else spirals in, faster and faster;
##   the rings contract, the core squeezes to a white point and shakes, and then it bursts: a white-violet
##   flash, layered shock rings, the slam's pressure wave on the floor and big dust clouds. The high tier
##   is bigger, with more of everything
## - Sky Blade: two Sword Wave crescents crossing in an X fall onto the cast point, cracking the
##   floor along the X with a flash; the high tier has a bigger flash
## - Triple Dash: a Whirlwind sweep across a cone after each dash and a full turn after the last, with
##   afterimages of the caster and a neon trail behind its body; the high tier adds an air rush
## - Blade Rain: ghost swords rise round the caster, line up on the circle, then chase the cursor
##   with some swing; the high tier ends with a big sword dropping onto a rune circle, a full
##   slam and an impact frame
## - Shockwave: the slam's air rush alone, for the high-tier Whirlwind
## Every effect runs on game time (follows x2 / x3, holds while paused), reduced flashing turns
## the flashes, white heads and the impact frame off, and dust, rocks and rubble are skipped over
## the particle budget while the effect itself still plays.

const SLAM_SCENE := preload("res://art/vfx/boss_slam.tscn")
## Shader colour parameters read, in this order, to find the colour of a floor material.
const FLOOR_COLOR_PARAMS: Array[StringName] = [&"albedo_color", &"albedo", &"base_color", &"color"]

@export_group("Materials")
## Lit cubes that take their colour from the particle colour.
@export var block_material: Material = preload("res://art/materials/skill_ground_block.tres")
@export var circle_material: ShaderMaterial = preload("res://art/materials/skill_pull_circle.tres")
@export var dome_material: ShaderMaterial = preload("res://art/materials/skill_pull_dome.tres")
@export var streak_material: Material = preload("res://art/materials/skill_wind_streak.tres")
## The colours of the well: the floor circle, the slam's pressure wave and its flash. The singularity
## itself is coloured by the materials of SingularityFx. Violet whatever sword is held.
@export var well_palette: SkillPalette = preload("res://art/vfx/styles/singularity_palette.tres")
## Billowing dust puffs of the burst (the slam's dust); their colour comes from the floor.
@export var well_dust_material: Material = preload("res://art/materials/boss_slam_dust.tres")
## Impact frame: the white screen, and the black every shape left on it is drawn in.
@export var impact_screen_material: ShaderMaterial = preload("res://art/materials/skill_impact_screen.tres")
@export var impact_silhouette_material: Material = preload("res://art/materials/skill_impact_silhouette.tres")

## Crescent of the falling blades (the Sword Wave look), recoloured per cast.
@export var blade_material: ShaderMaterial = preload("res://art/materials/skill_sword_wave.tres")

@export_group("Sky Blade")
## Cut marks of the blades on the floor; their colours come from the floor under the hit.
@export var slash_scar_material: ShaderMaterial = preload("res://art/materials/skill_slash_scar.tres")
## Two crescents in an X come down onto the cast point over this many metres in sky_fall_time
## seconds, each sky_blade_width wide tip to tip (sky_high_blade_width on the high tier), then
## fade over sky_blade_fade. They come at sky_fall_angle degrees from straight down, from the
## caster's side, as its cuts from the air go.
@export var sky_blade_height := 6.0
@export_range(0.0, 80.0) var sky_fall_angle := 45.0
@export var sky_blade_width := 5.0
@export var sky_high_blade_width := 7.5
@export var sky_fall_time := SkyBladeSkill.FALL_TIME
@export var sky_blade_fade := 0.15
## The second blade falls this many seconds after the first (the commander cuts twice).
## sky_fall_time and sky_blade_stagger default to SkyBladeSkill's, whose hits land with the blades:
## change them there.
@export var sky_blade_stagger := SkyBladeSkill.STAGGER
## Angle in degrees of each arm of the X from the camera's right, seen from above.
@export var sky_cross_angle := 45.0
## Each blade leaves a straight cut as long as it is wide, along its arm of the X: seconds it
## stays, and how much darker than the floor its core and the band round it are. Then the centre
## flash size per tier.
@export var sky_scar_hold := 2.0
@export_range(0.0, 1.0) var sky_scar_core_dark := 0.85
@export_range(0.0, 1.0) var sky_scar_halo_dark := 0.45
@export var sky_flash_diameter := 0.6
@export var sky_high_flash_diameter := 1.4

@export_group("Triple Dash")
## Trail look of the sweeps (the Whirlwind sweep) and of the afterimages.
@export var whirlwind_material: ShaderMaterial = preload("res://art/materials/skill_whirlwind.tres")
@export var ghost_material: ShaderMaterial = preload("res://art/materials/skill_ghost.tres")
## Dashes: how many, metres each, seconds each moves, and seconds from one start to the next.
@export var dash_count := 3
@export var dash_length := 2.0
@export var dash_time := 0.2
@export var dash_gap := TripleDashSkill.DASH_GAP
## Each dash but the last ends in a Whirlwind sweep across a cone ahead: its reach, the cone
## (degrees), its height, seconds the sweep takes to cross it and seconds it lives in all. The
## first sweeps from the caster's right to its left (counter-clockwise seen from above), as its
## forehand slash on the right-foot lunge goes, the next one back again.
@export var dash_slash_reach := 3.0
@export var dash_slash_cone := 90.0
@export var dash_slash_height := 0.6
@export var dash_slash_sweep_time := 0.12
@export var dash_slash_life := 0.2
## The last dash goes on dash_spin_time + dash_spin_pause longer than the others, and
## dash_last_length metres instead of dash_length (a long lunge, no stop before the spin); as it ends
## a sweep starts where the first one did and turns dash_ring_degrees round (a full turn and a bit,
## the way the first went, as the commander spins) in dash_ring_sweep_time, living dash_ring_life
## in all; the high tier adds the slam's air rush.
@export var dash_spin_time := 0.15
@export var dash_spin_pause := 0.1
@export var dash_last_length := 3.0
@export var dash_ring_radius := 3.0
@export var dash_ring_degrees := 390.0
@export var dash_ring_sweep_time := 0.3
@export var dash_ring_life := TripleDashSkill.RING_LIFE
## High tier: the slam's air rush comes TripleDashSkill.WAVE_DELAY after the last sweep starts,
## out to the skill's reach (where its hit and push end), like Whirlwind's.
## The sizes above are drawn for a skill reach of dash_slash_reach and a cone of dash_slash_cone;
## a cast passes the reach and cone of its tier (TripleDashSkill hits with them) and every sweep and
## the air rush scale with that reach.
## Over the last part of its turn (this many degrees) the last sweep closes into an even full
## ring, so its tail never breaks off as the head comes round again.
@export var dash_ring_close := 120.0
## Inner edge of the sweeps as a part of their radius, and room round them for the soft edge.
## The cone sweeps narrow towards the end of their trail by dash_sweep_taper (0 to 1), so they
## end in a point rather than a straight cut.
@export var dash_sweep_inner := 0.35
@export_range(0.0, 1.0) var dash_sweep_taper := 0.9
@export var dash_ring_margin := 0.3
## An afterimage of the caster is left dash_ghost_delay into each dash; only one shows at a time,
## so each new one takes the place of the last. The last one fades over dash_ghost_fade at the end.
@export var dash_ghost_delay := 0.1
@export var dash_ghost_fade := 0.2
## Neon trail behind the caster's body while it dashes, like Blade Rain's but wider and shorter:
## it follows the body's middle at dash_trail_height, dash_trail_width metres tall and
## dash_trail_thickness thin, reaching back dash_trail_time seconds; it ends as the dash does.
@export var dash_trail_height := 0.6
@export var dash_trail_width := 0.7
@export var dash_trail_thickness := 0.08
@export var dash_trail_time := 0.2

@export_group("Blade Rain")
@export var ghost_sword_material: ShaderMaterial = preload("res://art/materials/skill_ghost_sword.tres")
@export var rune_circle_material: ShaderMaterial = preload("res://art/materials/skill_rune_circle.tres")
## The swords' black outline in an impact frame.
@export var sword_ink_material: ShaderMaterial = preload("res://art/materials/skill_sword_ink.tres")
## Swords, and the time they are called one after another over (rain_rise_span / count seconds
## apart). Each takes rain_rise_time to come through its portal.
@export var rain_count := BladeRainSkill.SWORDS
## The high tier has rain_high_count small swords, rain_high_size times as big (their cracks too).
@export var rain_high_count := BladeRainSkill.HIGH_SWORDS
@export var rain_high_size := BladeRainSkill.HIGH_SWORD_SIZE
@export var rain_rise_span := 0.6
@export var rain_rise_time := 0.3
## Length of a sword in metres and its guard width as a part of that.
@export var rain_sword_length := 1.2
@export var rain_sword_width := 0.3
## Formation: the swords hang evenly spaced on a ring round the caster, rain_ring_radius metres
## out. They go round the three layers in turn, so each layer's swords sit between the others'.
## Per layer: metres further out than rain_ring_radius and height. Every sword keeps the same
## size. The summon circle on the floor reaches rain_ring_margin metres past the outermost layer.
## The high tier's swords stand further out and up by rain_form_growth of how much bigger they are.
@export var rain_ring_radius := 2.2
@export var rain_ring_margin := 0.8
@export var rain_layer_radius: Array[float] = [0.0, 0.35, 0.15]
@export var rain_layer_height: Array[float] = [1.5, 2.6, 2.0]
@export var rain_form_growth := 0.5
## Each sword leans out by about rain_idle_lean (a part of its height) and a random sideways
## rain_idle_scatter, so no two point the same way.
@export var rain_idle_lean := 0.3
@export var rain_idle_scatter := 0.25
## A hanging sword drifts rain_bob metres about its place (rain_bob_rate times a second) and sways
## rain_idle_sway of a turn.
@export var rain_bob := 0.14
@export var rain_bob_rate := 0.6
@export var rain_idle_sway := 0.08
## Each sword hangs upright with its point down, and comes out of a flat portal (parallel to the
## ground) rain_portal_gap metres over its hilt, point first, sliding down out of it.
@export var rain_portal_gap := 0.25
## The aura is a quad rain_aura_pad times the sword's own, over it.
@export var rain_aura_material: ShaderMaterial = preload("res://art/materials/skill_blade_aura.tres")
@export var rain_aura_pad := 1.5
## Fast swords (over rain_after_speed metres a second) leave two faint copies behind, rain_after_gap
## of a sword length apart, with these opacities.
@export var rain_after_speed := 12.0
@export var rain_after_gap := 0.35
@export var rain_after_alpha: Array[float] = [0.28, 0.12]
## The trail is as long as rain_trail_time at rain_speed, and shorter or longer with the sword's
## speed between these shares of it.
@export var rain_trail_min := 0.3
@export var rain_trail_max := 1.6
## A sword bursts as it reaches rain_boost_at of rain_speed, and may again once it is under
## rain_boost_rearm of it.
@export var rain_boost_at := 0.9
@export var rain_boost_rearm := 0.4
## No burst in the last rain_boost_quiet seconds before the swords go.
@export var rain_boost_quiet := 2.0
## Strength of the glow a sword holds while it chases and flies.
@export var rain_hold_charge := 0.85
## Specks drawn in to each sword while it charges: from rain_charge_lead seconds before the lift
## to rain_charge_tail after it.
@export var rain_charge_lead := 0.1
@export var rain_charge_tail := 0.3
## Seconds between one sword's launch and the next one's when the swords are let go.
@export var rain_launch_stagger := 0.03
## The whole arc slowly goes round the caster at rain_orbit_speed degrees a second.
@export var rain_orbit_speed := 35.0
## Between these two times (the lock) they rise rain_lift metres and turn their points to the
## cursor together, the energy filling each blade.
@export var rain_lift_start := 0.85
@export var rain_lift_end := 1.2
@export var rain_lift := 0.5
## Then they chase the cursor for rain_chase_time seconds (rain_high_chase_time on the high
## tier), in a ring rain_formation metres round it at rain_fly_height, at most rain_speed metres a
## second, speeding up and slowing down at most rain_accel and turning at most rain_turn_rate
## degrees a second. Within rain_arrive metres of their spot they slow down, so they swing out a
## little on quick turns but settle near the cursor. They fade over rain_fade after.
@export var rain_chase_time := BladeRainSkill.CHASE_TIME
@export var rain_high_chase_time := BladeRainSkill.HIGH_CHASE_TIME
@export var rain_fade := 0.3
@export var rain_fly_height := 1.6
@export var rain_formation := 1.4
@export var rain_speed := 22.0
@export var rain_accel := 50.0
@export var rain_arrive := 3.0
@export var rain_turn_rate := 540.0
## Neon trail behind each blade: a flattened tube following the middle of the blade, as wide as
## the sword's grip is long and rain_trail_thickness metres thin, reaching back rain_trail_time
## seconds and narrowing towards its end, with rain_trail_sides sides.
@export var neon_trail_material: ShaderMaterial = preload("res://art/materials/skill_neon_trail.tres")
@export var rain_trail_time := 0.45
@export var rain_trail_thickness := 0.07
@export var rain_trail_sides := 8
## A rune circle of the swords' radius shows round the caster while they are called, until they
## lift.
## Swords stop where a ray hits these layers (1 = world), never going through a wall.
@export_flags_3d_physics var rain_wall_mask := 1
## The farther a sword is from its spot by the cursor, the faster it may fly: up to
## rain_far_speed at rain_far_distance metres and beyond (its push grows the same way).
@export var rain_far_speed := 45.0
## Low tier cut short by a click: each sword shoots on along the way its point faces, speeding
## up by rain_launch_accel up to rain_launch_speed metres a second, stopping at walls; it flies
## rain_launch_hold seconds, then fades over rain_launch_time.
@export var rain_launch_speed := 60.0
@export var rain_launch_accel := 70.0
@export var rain_launch_hold := 1.0
@export var rain_launch_time := 0.4
@export var rain_far_distance := 15.0
## While chasing, each small sword goes for an enemy within rain_seek_radius metres of the cursor
## (the swords share the nearest ones out in turn) and flies through it at full speed, so it hits
## and swings back for the next pass; with no enemy there it keeps its spot round the cursor.
@export var rain_seek_radius := 3.0
## Height over an enemy's feet the swords aim at.
@export var rain_seek_height := 0.9
## High tier: for the last rain_high_seek_time seconds of the chase the swords go for the enemies
## nearest the caster instead (within rain_high_seek_range metres of it), and the great sword falls
## on the enemy nearest the caster when the chase ends (on the swords' middle when there is none).
@export var rain_high_seek_time := 1.5
@export var rain_high_seek_range := 12.0
## High tier finish: when the chase ends a rune circle of rain_circle_radius opens under the
## middle of the swords' ring, with a sword rain_big_scale times as big standing point down over
## it (point rain_big_hover metres up, its guard rain_big_guard metres wider than in proportion).
## The small swords fly in rain_finale_rise to random spots over the circle (at least
## rain_finale_clear metres from its middle) at the height of the big sword's guard, points down,
## then drop one after another rain_finale_gap apart, each in rain_small_fall_time, burying
## rain_small_bury of its blade and leaving a small crack of rain_small_crack metres. Then the big
## sword drops in rain_big_fall_time and buries all but rain_big_left of its blade: an impact frame
## of rain_impact_time starts rain_impact_lead before it lands, cracks cover the circle, and the
## slam's pressure wave, dust and rocks start rain_wave_delay into the frame. All stays
## rain_big_hold seconds after the landing, fading out over the last rain_fade.
## The small swords scan the circle as it opens: each takes a different enemy in it (as many as there
## are) and hovers over that enemy's spot as it was then, with no tracking, and drops on it. A sword
## with no enemy of its own hovers over its random spot, and when it drops it picks any enemy in the
## circle then and stabs at it on a slant (straight down when none is left).
@export var rain_circle_radius := 8.0
@export var rain_big_scale := 10.0
@export var rain_big_hover := 1.0
@export var rain_big_guard := 1.0
## The big sword is this many times as wide as a sword of its length would be.
@export var rain_big_width_scale := 2.0
@export var rain_finale_rise := 0.5
@export var rain_finale_clear := 1.8
@export var rain_finale_gap := 0.08
@export var rain_small_fall_time := 0.12
@export_range(0.0, 1.0) var rain_small_bury := 0.3
@export var rain_small_crack := 0.9
@export var rain_big_pause := 0.15
@export var rain_big_fall_time := 0.1
@export_range(0.0, 1.0) var rain_big_left := 0.25
@export var rain_impact_time := 0.25
@export var rain_impact_lead := 0.03
@export var rain_wave_delay := 0.1
@export var rain_big_hold := 1.0

@export_group("Ground Pound")
## Seconds the cracks stay; the whole slam is timed to this.
@export var pound_lifetime := 2.0
## High tier: dust puff size multiplier.
@export var pound_high_dust_scale := 1.45

@export_group("Ground Blocks")
## Blocks of floor thrown out by Ground Pound, and their edge length range in metres.
@export var block_count := 40
@export var block_size_min := 0.12
@export var block_size_max := 0.3
## Seconds a block flies before it shrinks away.
@export var block_lifetime := 0.9
## How far the blocks land as a part of the radius, and how high they hop (metres), per tier.
@export var block_reach := 0.75
@export var block_hop := 0.9
@export var block_high_reach := 0.95
@export var block_high_hop := 1.5
## Shades round the floor colour: how much darker and lighter the blocks get.
@export_range(0.0, 1.0) var block_dark := 0.3
@export_range(0.0, 1.0) var block_light := 0.15
## Cracks of Ground Pound in shades of the floor: how much darker their edge, the halo round them
## and their core are than the floor colour.
@export_range(0.0, 1.0) var crack_edge_dark := 0.55
@export_range(0.0, 1.0) var crack_halo_dark := 0.7
@export_range(0.0, 1.0) var crack_core_dark := 0.88
## Used when no floor mesh with a colour is found under the stomp.
@export var block_fallback_color := Color(0.42, 0.38, 0.33)

@export_group("Vortex Pull")
## The circle grows out from circle_start_scale to full size over pull_grow_time while it fades
## in; the field starts growing pull_dome_delay later and reaches full size at the same moment.
@export var pull_grow_time := 1.0
@export var pull_dome_delay := 0.5
@export var pull_circle_start_scale := 0.3
## Seconds at full size, then the shrink: both go back to pull_end_scale of their size while they
## fade out, ending at pull_time from the cast.
@export var pull_hold_time := 1.5
@export var pull_time := 3.0
@export var pull_end_scale := 0.1
## Height of the field as a part of its radius.
@export var pull_dome_height := 0.6
## Height above the floor the circle lies at, and where on the caster the streaks fly to.
@export var pull_circle_lift := 0.03
@export var pull_target_height := 0.9
## Wind streaks: seconds from the cast when they start flying in (they stop at pull_time), how
## many are on screen, seconds each flies, its length and thickness in metres.
@export var pull_streak_start := 2.0
@export var pull_streak_count := 48
@export var pull_streak_lifetime := 0.28
@export var pull_streak_length := 0.8
@export var pull_streak_width := 0.03
## High tier: size of the centre flash in metres at radius 3.
@export var pull_flash_diameter := 0.9
## Specks drawn in along a spiral while the field is up: how many a second on each tier, how fast
## they turn (radians a second) and how fast they start and speed up, as parts of the field's
## radius a second. The high tier also draws in shards (this share of its specks).
@export var pull_mote_rate := 16.0
@export var pull_mote_rate_high := 44.0
@export var pull_mote_turn := 2.2
@export var pull_mote_speed := 0.3
@export var pull_mote_accel := 0.35
@export var pull_mote_accel_high := 1.1
@export_range(0.0, 1.0) var pull_shard_share := 0.3
@export var pull_mote_size := 0.17
## Rune glyphs that turn round the rim of the field: one every pull_glyph_gap seconds, each
## lasting pull_glyph_life seconds and pull_glyph_size metres wide, turning pull_glyph_turn radians a second.
@export var pull_glyph_gap := 0.3
@export var pull_glyph_life := 2.0
@export var pull_glyph_size := 0.38
@export var pull_glyph_turn := 0.9

@export_group("Gravity Well")
## Timeline of the well, in seconds from the cast. The whole effect ends at well_time.
@export var well_time := 3.0
## The well goes where the cursor is, at most this many metres (flat on the floor) from the caster.
@export var well_cast_range := 13.0
## The sphere: its full radius in metres and the height of its centre over the cast point.
@export var well_sphere_radius := 1.8
@export var well_height := 2.1
## High tier: the sphere, its height, the singularity round it and the rubble are this much bigger.
@export var well_high_scale := 1.3
## It pops in at well_pop_in from well_pop_scale of its size and reaches full size at well_full.
@export var well_pop_in := 0.25
@export var well_pop_scale := 0.15
@export var well_full := 0.5
## It squeezes down to well_squeeze_scale of its size between these two times, then shakes.
@export var well_squeeze_start := 1.5
@export var well_squeeze_end := 2.0
@export var well_squeeze_scale := 0.25
## How far the squeezed sphere shakes, in metres.
@export var well_shake := 0.22
## It bursts back out to well_burst_scale between these two times, then pops out over well_pop_out.
@export var well_burst_start := 2.5
@export var well_burst_end := 2.7
@export var well_burst_scale := 0.6
@export var well_pop_out := 0.1
## The circle on the floor: it fades in growing from well_circle_start_scale of its radius (a
## quarter of its area) to full by well_full, closes in between well_squeeze_end and
## well_circle_closed to the squeezed sphere plus well_circle_margin metres, and fades out from
## well_circle_fade.
@export var well_circle_start_scale := 0.5
@export var well_circle_closed := 2.3
@export var well_circle_margin := 1.0
@export var well_circle_fade := 2.75
## Colours of the circle on the floor: its rim, and its glow just inside.
@export var well_circle_rim := Color(0.8, 0.45, 1.0)
@export var well_circle_glow := Color(0.4, 0.1, 0.85)
## Rubble of the floor: how many pieces and their edge length range in metres.
@export var well_debris_count := 10
@export var well_high_debris_count := 20
@export var well_debris_size_min := 0.55
@export var well_debris_size_max := 1.0
## Each piece rises off the floor as the circle reaches it, by well_full, to a height between
## the bottom and the top of the sphere, never inside it (well_debris_clear of the sphere radius
## at least from its centre). Then it bobs up and down, well_hover_bob metres at well_hover_rate
## times a second, turning slowly, while it starts to fall in.
## Each piece then spirals in to the sphere on a curved path, slowly at first and faster and faster,
## turning quicker as it comes, and is swallowed (shrinks to nothing) at a time between
## well_swallow_first and well_swallow_last, a quarter turn a second or so round.
@export var well_debris_clear := 1.2
@export var well_hover_bob := 0.3
@export var well_hover_rate := 0.7
@export var well_hover_turn := 0.6
@export var well_swallow_first := 1.9
@export var well_swallow_last := 2.5
@export var well_spiral_turn_min := 0.7
@export var well_spiral_turn_max := 1.5
## The explosion when the sphere pops out: a flash and the slam's pressure wave in the well's violet.
@export var well_flash_diameter := 1.6
## Radius of the slam's pressure wave as a part of the skill's circle (1 = it ends on the circle the
## burst hits), and its lifetime: the whole slam timeline scales with that, so at 1.5 the wave
## reaches its radius about 0.28 s after the burst.
@export var well_wave_scale := 1.0
## Every skill shockwave (Whirlwind, Ground Pound, Triple Dash, Gravity Well) stays this long at its
## circle once it gets there, fading out instead of vanishing; slam timeline seconds (0.47 = the rush).
@export var shockwave_linger := 0.35
@export var well_wave_lifetime := 1.5
## Big dust clouds of the burst: how many, seconds they last, their size (part of the circle
## radius) and how far out they roll (part of the circle radius, reached after well_dust_roll s).
## Their colour is the floor colour lightened by well_dust_light, at most well_dust_alpha opaque.
@export var well_dust_count := 6
@export var well_dust_hold := 2.0
@export var well_dust_size := 2.0
@export var well_dust_reach := 0.8
@export var well_dust_roll := 0.6
@export_range(0.0, 1.0) var well_dust_light := 0.25
@export var well_dust_alpha := 0.7


var _effects: Array[Dictionary] = []
var _sprites: SkillSprites
var _floor_colors: Dictionary = {}  # Material -> Color, or null when it has none
var _flicker := 1.0


func _ready() -> void:
	add_to_group(ParticleBudget.GROUP)
	_sprites = SkillSprites.new()
	_sprites.name = "Sprites"
	add_child(_sprites)
	_flicker = 0.0 if GameState.get_setting(&"reduce_flash", false) == true else 1.0
	_sprites.flicker = _flicker
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.run_started.connect(clear)


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key != &"reduce_flash":
		return
	_flicker = 0.0 if value == true else 1.0
	_sprites.flicker = _flicker
	for fx in _effects:
		for slam: BossSlam in fx.slams:
			slam.set_flicker(_flicker)


#region Ground Pound
func play_ground_pound(origin: Vector3, radius: float, palette: SkillPalette, high_tier := false) -> void:
	var fx := _new_effect(&"ground_pound", high_tier)
	var floor_color := floor_color_at(origin)
	var slam := _spawn_slam(origin, radius, palette, _pound_setup.bind(high_tier))
	slam.set_crack_colors(floor_color.darkened(crack_edge_dark), floor_color.darkened(crack_halo_dark),
		floor_color.darkened(crack_core_dark))
	fx.slams.append(slam)
	var blocks := _ground_blocks(origin, radius, high_tier, floor_color)
	if blocks != null:
		fx.particles.append(blocks)
	_effects.append(fx)


## The floor blocks replace the slam's rock chips.
func _pound_setup(s: BossSlam, high_tier: bool) -> void:
	s.total_lifetime = pound_lifetime
	s.show_rocks = false
	# The low tier has no pressure wave; the high tier keeps it and puffs thicker dust.
	s.show_air = high_tier
	s.air_linger_time = shockwave_linger
	if high_tier:
		s.dust_size_scale = pound_high_dust_scale


## Blocks of the floor at origin thrown out in a ring and falling back, in shades of the floor colour.
func _ground_blocks(origin: Vector3, radius: float, high_tier: bool, floor_color: Color) -> CPUParticles3D:
	if block_count <= 0 or not ParticleBudget.has_room(get_tree(), block_count, true):
		return null
	var p := CPUParticles3D.new()
	p.name = "GroundBlocks"
	p.amount = block_count
	p.lifetime = block_lifetime
	p.one_shot = true
	p.explosiveness = 0.95
	p.local_coords = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	box.material = block_material
	p.mesh = box
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius * 0.25
	p.emission_ring_inner_radius = 0.0
	p.emission_ring_height = 0.0
	# Out and up: the flight time to land is about twice the time to the top of the hop.
	var hop := block_high_hop if high_tier else block_hop
	var reach := (block_high_reach if high_tier else block_reach) * radius
	var gravity := 2.0 * hop / pow(block_lifetime * 0.45, 2.0)
	var up_speed := sqrt(2.0 * gravity * hop)
	var flight := 2.0 * up_speed / gravity
	var out_speed := (reach - radius * 0.25) / maxf(flight, 0.001)
	p.direction = Vector3.UP
	p.spread = rad_to_deg(atan2(out_speed, up_speed))
	p.flatness = 0.0
	p.gravity = Vector3(0.0, -gravity, 0.0)
	var speed := Vector2(out_speed, up_speed).length()
	p.initial_velocity_min = speed * 0.7
	p.initial_velocity_max = speed
	p.particle_flag_rotate_y = true
	p.angle_max = 360.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.scale_amount_min = block_size_min
	p.scale_amount_max = block_size_max
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.75, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	var shades := Gradient.new()
	shades.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	shades.colors = PackedColorArray([floor_color.darkened(block_dark), floor_color,
		floor_color.lightened(block_light)])
	p.color_initial_ramp = shades
	add_child(p)
	p.global_position = origin + Vector3.UP * 0.1
	p.emitting = true
	return p


## Colour of the floor material under at: the top mesh below at whose material has an albedo
## colour (and an albedo texture, averaged), block_fallback_color when there is none.
func floor_color_at(at: Vector3) -> Color:
	var world := get_viewport().find_world_3d() if get_viewport() != null else null
	if world == null:
		return block_fallback_color
	var best: GeometryInstance3D = null
	var best_top := -INF
	for id in RenderingServer.instances_cull_ray(at + Vector3.UP * 2.0, at + Vector3.DOWN * 2.0, world.scenario):
		var node := instance_from_id(id) as MeshInstance3D
		if node == null or not node.is_visible_in_tree() or is_ancestor_of(node):
			continue
		var top := node.global_transform * node.get_aabb()
		var top_y := top.end.y
		# Units and props standing on the floor reach above the stomp point; the floor does not.
		if top_y > at.y + 0.2 or top_y <= best_top:
			continue
		best = node
		best_top = top_y
	if best == null:
		return block_fallback_color
	var material := _floor_material(best)
	if material == null:
		return block_fallback_color
	if not _floor_colors.has(material):
		_floor_colors[material] = _material_color(material)
	var color: Variant = _floor_colors[material]
	return color if color is Color else block_fallback_color


func _floor_material(node: GeometryInstance3D) -> Material:
	if node.material_override != null:
		return node.material_override
	var mesh_node := node as MeshInstance3D
	return mesh_node.get_active_material(0) if mesh_node != null else null


func _material_color(material: Material) -> Variant:
	if material is StandardMaterial3D:
		var std := material as StandardMaterial3D
		return std.albedo_color * _texture_average(std.albedo_texture)
	if material is ShaderMaterial:
		for param in FLOOR_COLOR_PARAMS:
			var value: Variant = (material as ShaderMaterial).get_shader_parameter(param)
			if value is Color:
				return value
	return null


func _texture_average(texture: Texture2D) -> Color:
	if texture == null:
		return Color.WHITE
	var image := texture.get_image()
	if image == null or image.is_empty():
		return Color.WHITE
	image = image.duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	return image.get_pixel(0, 0)
#endregion


#region Sky Blade
## Two crescents of sword energy crossing in an X fall onto origin, the second sky_blade_stagger
## after the first; where each lands it leaves a straight cut in the floor along its arm, as long
## as the blade, and a flash goes off. The high tier has longer blades and a bigger flash. They
## come down slanting from caster_at's side (straight down when it is on origin or not given), or
## from from_at (the caster's sword at the top of its leap) straight to origin when that is given.
func play_sky_blade(origin: Vector3, radius: float, palette: SkillPalette, high_tier := false,
		caster_at := Vector3.INF, from_at := Vector3.INF) -> void:
	var fx := _new_effect(&"sky_blade", high_tier)
	fx["origin"] = origin
	fx["radius"] = radius
	fx["palette"] = palette
	fx["scars"] = []
	var width := sky_high_blade_width if high_tier else sky_blade_width
	fx["width"] = width
	var right := _camera_flat_right()
	var arms: Array[Vector3] = []
	for sign_ in [1.0, -1.0]:
		arms.append(right.rotated(Vector3.UP, deg_to_rad(sky_cross_angle) * sign_))
	var fall := Vector3.DOWN
	if caster_at != Vector3.INF:
		var flat := Vector3(origin.x - caster_at.x, 0.0, origin.z - caster_at.z)
		if flat.length_squared() > 0.01:
			var a := deg_to_rad(sky_fall_angle)
			fall = (Vector3.DOWN * cos(a) + flat.normalized() * sin(a)).normalized()
	var path := sky_blade_height
	if from_at != Vector3.INF and from_at.distance_to(origin) > 0.1:
		fall = (origin - from_at).normalized()
		path = from_at.distance_to(origin)
	fx["fall"] = fall
	fx["path"] = path
	var blades: Array[Dictionary] = []
	for i in arms.size():
		# The blade lies across its fall, along its arm of the X as far as that allows.
		var across := (arms[i] - fall * arms[i].dot(fall)).normalized()
		var blade := _make_blade(palette, width, origin - fall * path, fall, across)
		blade["delay"] = float(i) * sky_blade_stagger
		blade["arm"] = arms[i]
		blade["landed"] = false
		blade["scar"] = null
		blades.append(blade)
	fx["blades"] = blades
	_effects.append(fx)


func _update_sky_blade(fx: Dictionary) -> bool:
	var alive := false
	for blade: Dictionary in fx.blades:
		var t: float = fx.elapsed - float(blade.delay)
		var mesh: MeshInstance3D = blade.mesh
		mesh.visible = t >= 0.0
		var k := clampf(t / maxf(sky_fall_time, 0.001), 0.0, 1.0)
		var left := float(fx.path) * (1.0 - k * k)
		var fade := 1.0 - clampf((t - sky_fall_time) / maxf(sky_blade_fade, 0.001), 0.0, 1.0)
		_place_blade(blade, (fx.origin as Vector3) - (fx.fall as Vector3) * left, float(fx.path) - left, fade,
			maxf(t, 0.0))
		if not blade.landed and k >= 1.0:
			blade.landed = true
			fx.slams.append(_spawn_slam(fx.origin, fx.radius, fx.palette, _sky_slam_setup.bind(fx.high_tier)))
			blade.scar = _make_scar(fx.origin, blade.arm, float(fx.width), floor_color_at(fx.origin))
			fx.scars.append(blade.scar)
		var scar_age := t - sky_fall_time
		if blade.scar != null:
			ShaderParams.set_param(blade.scar, &"age", scar_age)
		alive = alive or fade > 0.0 or scar_age < sky_scar_hold
	return alive


## Only the flash; the cuts are drawn by the scars.
func _sky_slam_setup(s: BossSlam, high_tier: bool) -> void:
	s.show_cracks = false
	s.show_air = false
	s.show_dust = false
	s.show_rocks = false
	s.total_lifetime = 0.8
	s.flash_diameter = sky_high_flash_diameter if high_tier else sky_flash_diameter


## A straight cut length metres long along arm through at, in darker shades of the floor.
func _make_scar(at: Vector3, arm: Vector3, length: float, floor_color: Color) -> MeshInstance3D:
	var material := slash_scar_material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"core_color", floor_color.darkened(sky_scar_core_dark))
	material.set_shader_parameter(&"halo_color", floor_color.darkened(sky_scar_halo_dark))
	material.set_shader_parameter(&"half_length", length * 0.5)
	material.set_shader_parameter(&"hold_time", sky_scar_hold)
	material.set_shader_parameter(&"seed", randf() * 100.0)
	material.set_shader_parameter(&"age", 0.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(length + 0.2, 1.0)
	var mesh := MeshInstance3D.new()
	mesh.name = "SlashScar"
	mesh.mesh = plane
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	mesh.global_basis = Basis(Vector3.UP, atan2(-arm.z, arm.x))
	mesh.global_position = at + Vector3.UP * 0.02
	return mesh


## The camera's right turned flat, or +X without a camera.
func _camera_flat_right() -> Vector3:
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam == null:
		return Vector3.RIGHT
	var right := cam.global_basis.x
	right.y = 0.0
	return right.normalized() if right.length_squared() > 0.0001 else Vector3.RIGHT
#endregion


#region Blades
## A crescent of the Sword Wave look standing on its own plane: it flies along dir (the arc bulges
## that way and its trail streams behind), spread across `across`, width metres tip to tip.
## Returned as {mesh, tail}; _place_blade moves it.
func _make_blade(palette: SkillPalette, width: float, at: Vector3, dir: Vector3, across: Vector3) -> Dictionary:
	var material := blade_material.duplicate() as ShaderMaterial
	if palette != null:
		palette.apply_to(material)
	var arc_half: float = blade_material.get_shader_parameter(&"arc_half")
	var scale_m := width * 0.5 / maxf(arc_half, 0.001)
	var side: float = blade_material.get_shader_parameter(&"side_extent") * scale_m
	var front: float = blade_material.get_shader_parameter(&"front_margin") * scale_m
	var tail: float = blade_material.get_shader_parameter(&"tail_extent") * scale_m
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0 * side, front + tail)
	plane.center_offset = Vector3(0.0, 0.0, (tail - front) * 0.5)
	var mesh := MeshInstance3D.new()
	mesh.name = "Blade"
	mesh.mesh = plane
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	add_child(mesh)
	# Local -Z is the flight direction and local X runs across the blade.
	var x := across.normalized()
	var z := -dir.normalized()
	mesh.global_basis = Basis(x, z.cross(x).normalized(), z)
	mesh.global_position = at
	ShaderParams.set_param(mesh, &"half_width", width * 0.5)
	ShaderParams.set_param(mesh, &"tail_scale", 0.0)
	ShaderParams.set_param(mesh, &"fade", 1.0)
	ShaderParams.set_param(mesh, &"game_time", 0.0)
	ShaderParams.set_param(mesh, &"flicker", _flicker)
	return {"mesh": mesh, "tail": tail}


## Moves a blade to at; travelled (metres since it set off) grows its trail.
func _place_blade(blade: Dictionary, at: Vector3, travelled: float, fade: float, t: float) -> void:
	var mesh: MeshInstance3D = blade.mesh
	mesh.global_position = at
	ShaderParams.set_param(mesh, &"tail_scale", clampf(travelled / maxf(float(blade.tail), 0.001), 0.0, 1.0))
	ShaderParams.set_param(mesh, &"fade", fade)
	ShaderParams.set_param(mesh, &"game_time", t)
	ShaderParams.set_param(mesh, &"flicker", _flicker)
#endregion


#region Triple Dash
## Three dashes of dash_length from origin. Each one heads for the point aim gives (the cursor on
## the floor) as it starts, so every dash can go its own way; without aim they all follow dir.
## Every dash but the last ends in a sweep across a cone ahead, each one the other way round; the
## last ends in a quick spin and a sweep a little over a full turn round the caster (the high tier
## adds an air rush). With a caster, the effects follow where it really is, an afterimage of it in
## the sword's colours is left on each dash, and a neon trail streams behind its body while it
## dashes; without one, the dashes are laid out from origin.
func play_triple_dash(origin: Vector3, dir: Vector3, palette: SkillPalette, caster: Node3D = null,
		high_tier := false, aim: Callable = Callable(), reach := -1.0, cone := -1.0) -> void:
	var fx := _new_effect(&"triple_dash", high_tier)
	fx["reach_scale"] = reach / dash_slash_reach if reach > 0.0 and dash_slash_reach > 0.0 else 1.0
	fx["cone"] = cone if cone > 0.0 else dash_slash_cone
	var flat := Vector3(dir.x, 0.0, dir.z)
	fx["dir"] = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	fx["aim"] = aim
	fx["dirs"] = []
	fx["first_start"] = 0.0
	fx["origin"] = origin
	fx["palette"] = palette
	fx["caster"] = caster if caster != null and is_instance_valid(caster) else null
	fx["done"] = 0
	fx["ghosted"] = 0
	fx["slashes"] = []
	fx["ghosts"] = []
	fx["ring"] = null
	fx["trail"] = _make_trail(palette) if fx.caster != null else null
	fx["history"] = []
	_effects.append(fx)


func _dash_end_time() -> float:
	var last := maxi(dash_count, 1) - 1
	return float(last) * dash_gap + dash_duration(last)


## Seconds dash i moves: the last one runs on to the ring.
func dash_duration(i: int) -> float:
	if i >= maxi(dash_count, 1) - 1:
		return dash_time + dash_spin_time + dash_spin_pause
	return dash_time


## Metres dash i goes.
func dash_distance(i: int) -> float:
	return dash_last_length if i >= maxi(dash_count, 1) - 1 else dash_length


func _update_triple_dash(fx: Dictionary) -> bool:
	var t: float = fx.elapsed
	var count := maxi(dash_count, 1)
	var dirs: Array = fx.dirs
	var dashing := false
	for i in count:
		var start := float(i) * dash_gap
		if t >= start and dirs.size() == i:
			dirs.append(_dash_dir(fx, i))
		if t >= start and t < start + dash_duration(i):
			dashing = true
	if fx.ghosted < count and t >= float(fx.ghosted) * dash_gap + dash_ghost_delay:
		_leave_ghost(fx)
		fx.ghosted += 1
	var cone: float = fx.get("cone", dash_slash_cone)
	var reach_scale: float = fx.get("reach_scale", 1.0)
	var half := deg_to_rad(cone) * 0.5
	while fx.done < count - 1 and t >= float(fx.done) * dash_gap + dash_time:
		var dir: Vector3 = dirs[int(fx.done)]
		var aim := atan2(-dir.z, dir.x)
		var clockwise := int(fx.done) % 2 == 1
		var start := aim + half if clockwise else aim - half
		if fx.done == 0:
			fx.first_start = start
		fx.slashes.append(_dash_sweep(fx, _dash_at(fx, int(fx.done)), dash_slash_reach * reach_scale, start,
			deg_to_rad(cone), clockwise, dash_slash_sweep_time, dash_slash_life))
		fx.done += 1
	var ring_at := _dash_end_time()
	if fx.ring == null and t >= ring_at:
		var at := _dash_at(fx, count - 1)
		fx.ring = _dash_sweep(fx, at, dash_ring_radius * reach_scale, float(fx.first_start), deg_to_rad(dash_ring_degrees), false,
			dash_ring_sweep_time, dash_ring_life)
		fx.slashes.append(fx.ring)
		fx["ring_at"] = at
		fx["waved"] = false
	if fx.high_tier and fx.ring != null and not fx.waved and t >= ring_at + TripleDashSkill.WAVE_DELAY:
		fx.waved = true
		fx.slams.append(_spawn_slam(fx.ring_at, dash_slash_reach * reach_scale, fx.palette, _air_only))
	if fx.trail != null:
		var caster: Node3D = fx.caster
		if dashing and caster != null and is_instance_valid(caster):
			(fx.history as Array).append([t, caster.global_position + Vector3.UP * dash_trail_height, Vector3.UP])
		_draw_tube(fx.trail, fx.history, t, dash_trail_time, dash_trail_width, dash_trail_thickness, 1.0)
	for sweep: Dictionary in fx.slashes:
		_turn_sweep(sweep, t)
	var end := ring_at + dash_ring_life
	var ghost_fade := 1.0 - clampf((t - end) / maxf(dash_ghost_fade, 0.001), 0.0, 1.0)
	for ghost: Node3D in fx.ghosts:
		for mesh: MeshInstance3D in ghost.find_children("*", "MeshInstance3D", true, false):
			ShaderParams.set_param(mesh, &"fade", ghost_fade)
			ShaderParams.set_param(mesh, &"flicker", _flicker)
	return t < end + dash_ghost_fade


## Where the caster is at the end of dash i: its real position with a caster, else laid out.
func _dash_at(fx: Dictionary, i: int) -> Vector3:
	var caster: Node3D = fx.caster
	if caster != null and is_instance_valid(caster):
		return caster.global_position
	var at: Vector3 = fx.origin
	var dirs: Array = fx.dirs
	for j in mini(i + 1, dirs.size()):
		at += (dirs[j] as Vector3) * dash_distance(j)
	return at


## Way dash i goes: towards the aim point from where the caster is as it starts, else fx.dir.
func _dash_dir(fx: Dictionary, i: int) -> Vector3:
	var aim: Callable = fx.aim
	if not aim.is_valid():
		return fx.dir
	var from := _dash_at(fx, i - 1) if i > 0 else (fx.origin as Vector3)
	var caster: Node3D = fx.caster
	if caster != null and is_instance_valid(caster):
		from = caster.global_position
	var to: Variant = aim.call()
	if not to is Vector3:
		return fx.dir
	var flat := Vector3((to as Vector3).x - from.x, 0.0, (to as Vector3).z - from.z)
	return flat.normalized() if flat.length_squared() > 0.01 else fx.dir


## A Whirlwind sweep round at: its head starts at angle start (radians from +X, counter-clockwise
## seen from above) and turns span radians, clockwise or not, in sweep_time; it lives life.
func _dash_sweep(fx: Dictionary, at: Vector3, radius: float, start: float, span: float, clockwise: bool,
		sweep_time: float, life: float) -> Dictionary:
	var material := whirlwind_material.duplicate() as ShaderMaterial
	var palette: SkillPalette = fx.palette
	if palette != null:
		palette.apply_to(material)
	var reach: float = whirlwind_material.get_shader_parameter(&"outer_reach")
	var mesh := _ground_plane(material, radius * reach + dash_ring_margin)
	mesh.name = "DashSweep"
	mesh.global_position = at + Vector3.UP * dash_slash_height
	ShaderParams.set_param(mesh, &"radius", radius)
	ShaderParams.set_param(mesh, &"inner_edge", dash_sweep_inner)
	if span <= TAU:
		ShaderParams.set_param(mesh, &"tail_taper", dash_sweep_taper)
	ShaderParams.set_param(mesh, &"sweep", 0.0)
	var sweep := {"mesh": mesh, "born": fx.elapsed, "start": start, "span": span, "clockwise": clockwise,
		"sweep_time": sweep_time, "life": life, "full": span > TAU}
	_turn_sweep(sweep, fx.elapsed)
	return sweep


## Moves a sweep's head and grows its trail; it fades once the head has stopped.
func _turn_sweep(sweep: Dictionary, t: float) -> void:
	var mesh: MeshInstance3D = sweep.mesh
	var age := t - float(sweep.born)
	var k := clampf(age / maxf(float(sweep.sweep_time), 0.001), 0.0, 1.0)
	var drawn := float(sweep.span) * (1.0 - pow(1.0 - k, 2.0))
	var head := float(sweep.start) - drawn if sweep.clockwise else float(sweep.start) + drawn
	# The trail lies counter-clockwise behind +X; mirrored, it lies clockwise behind a head that
	# turns counter-clockwise.
	var basis := Basis(Vector3.UP, head)
	if not sweep.clockwise:
		basis = basis * Basis.from_scale(Vector3(1.0, 1.0, -1.0))
	mesh.global_basis = basis
	var fade_len := maxf(float(sweep.life) - float(sweep.sweep_time), 0.001)
	ShaderParams.set_param(mesh, &"sweep", drawn)
	if sweep.full:
		var close := deg_to_rad(dash_ring_close)
		ShaderParams.set_param(mesh, &"full_ring", clampf((drawn - (float(sweep.span) - close)) / maxf(close, 0.001), 0.0, 1.0))
	ShaderParams.set_param(mesh, &"fade", 1.0 - clampf((age - float(sweep.sweep_time)) / fade_len, 0.0, 1.0))
	ShaderParams.set_param(mesh, &"flicker", _flicker)


func _air_only(s: BossSlam) -> void:
	s.show_cracks = false
	s.show_flash = false
	s.show_dust = false
	s.show_rocks = false
	s.air_linger_time = shockwave_linger


## A frozen copy of the caster's model where it stands, in the ghost look.
func _leave_ghost(fx: Dictionary) -> void:
	var caster: Node3D = fx.caster
	if caster == null or not is_instance_valid(caster):
		return
	var model := caster.find_child("Model", true, false) as Node3D
	if model == null:
		return
	# No scripts, groups or signals: only the meshes and the skeleton. Players and skeleton
	# modifiers go before it enters the tree, so nothing poses it back to idle, and every bone
	# takes the caster's pose of this moment.
	var ghost := model.duplicate(0) as Node3D
	ghost.name = "DashGhost"
	ghost.process_mode = Node.PROCESS_MODE_DISABLED
	for node: Node in ghost.find_children("*", "AnimationMixer", true, false) 			+ ghost.find_children("*", "SkeletonModifier3D", true, false):
		node.get_parent().remove_child(node)
		node.free()
	add_child(ghost)
	ghost.global_transform = model.global_transform
	_copy_pose(model, ghost)
	var material := ghost_material.duplicate() as ShaderMaterial
	var palette: SkillPalette = fx.palette
	if palette != null:
		material.set_shader_parameter(&"fill_color", palette.mid)
		material.set_shader_parameter(&"rim_color", palette.rim)
	for mesh: MeshInstance3D in ghost.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
		mesh.material_overlay = null
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for old: Node in fx.ghosts:
		old.queue_free()
	(fx.ghosts as Array).clear()
	fx.ghosts.append(ghost)


## Gives every skeleton under to the bone poses of the matching skeleton under from.
func _copy_pose(from: Node, to: Node) -> void:
	var sources := from.find_children("*", "Skeleton3D", true, false)
	var copies := to.find_children("*", "Skeleton3D", true, false)
	for i in mini(sources.size(), copies.size()):
		var a := sources[i] as Skeleton3D
		var b := copies[i] as Skeleton3D
		# A skeleton only skins its meshes to new poses while it processes.
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		for bone in mini(a.get_bone_count(), b.get_bone_count()):
			b.set_bone_pose_position(bone, a.get_bone_pose_position(bone))
			b.set_bone_pose_rotation(bone, a.get_bone_pose_rotation(bone))
			b.set_bone_pose_scale(bone, a.get_bone_pose_scale(bone))


#endregion


#region Blade Rain
## Ghost swords rise out of the floor round origin in groups, line up turning on the rim of a
## radius circle, lift and point at the cursor (target gives its position on the floor), then
## chase it with some swing until they fade. The high tier ends with a big sword dropping onto a
## rune circle at the cursor with a full slam and an impact frame. caster is clamped against for
## that circle and turns black in the frame; without one, origin stands for it.
func play_blade_rain(origin: Vector3, radius: float, palette: SkillPalette, target: Callable,
		caster: Node3D = null, high_tier := false) -> void:
	var fx := _new_effect(&"blade_rain", high_tier)
	fx["origin"] = origin
	fx["radius"] = radius
	fx["palette"] = palette
	fx["target"] = target
	fx["caster"] = caster
	fx["big"] = null
	fx["rune"] = null
	fx["landed"] = false
	fx["impact"] = null
	fx["impact_done"] = false
	fx["wave"] = false
	fx["finale"] = high_tier
	fx["released"] = false
	_time_finale(fx, rain_lift_end + (rain_high_chase_time if high_tier else rain_chase_time))
	fx["impact_at"] = origin
	fx["impact_size"] = 0.0
	fx["saved"] = []
	fx["sword_size"] = rain_high_size if high_tier else 1.0
	fx["pool"] = _make_rain_pool(palette)
	fx["after_materials"] = _make_after_materials(palette)
	var swords: Array[Dictionary] = []
	var count := _rain_count(high_tier)
	var form := 1.0 + (float(fx.sword_size) - 1.0) * rain_form_growth
	var layers := mini(rain_layer_radius.size(), rain_layer_height.size())
	for i in count:
		var layer := i % maxi(layers, 1)
		var dir := Vector3.RIGHT.rotated(Vector3.UP, float(i) / float(count) * TAU)
		var rel := dir * ((rain_ring_radius + rain_layer_radius[layer]) * form) \
			+ Vector3.UP * (rain_layer_height[layer] * form + randf_range(-0.12, 0.12))
		var idle_tip := (dir * rain_idle_lean * randf_range(0.5, 1.3) + Vector3.DOWN
			+ dir.cross(Vector3.UP) * randf_range(-1.0, 1.0) * rain_idle_scatter).normalized()
		var at := _wall_clamp(origin + Vector3.UP, origin + rel)
		var sword_mesh := _make_sword(palette, fx.sword_size, origin.y)
		swords.append({
			"mesh": sword_mesh,
			"aura": _make_aura(sword_mesh, palette, float(i) * 0.37),
			"after": _make_afterimages(sword_mesh, fx.after_materials),
			"portal_ref": {},
			"start": float(i) * rain_rise_span / float(count),
			"rel": rel,
			"idle_tip": idle_tip,
			"offset": Vector2.from_angle(float(i) / float(count) * TAU) * rain_formation,
			"phase": randf() * TAU,
			"pos": at,
			"vel": Vector3.ZERO,
			"tip": idle_tip,
			"trail": _make_trail(palette),
			"history": [],
			"index": i,
			"portal": false,
			"launch_at": INF,
			"launched": false,
			"boosted": false,
			"dissolving": false,
		})
	fx["swords"] = swords
	fx["summon"] = _make_rune(origin, (rain_ring_radius + _max_layer_radius() + rain_ring_margin) * form, palette)
	_effects.append(fx)


## Middle of the small swords of the Blade Rain cast by caster (where the caster should face while
## it steers them), Vector3.INF when it has none showing.
func blade_rain_centre(caster: Node3D) -> Vector3:
	for fx in _effects:
		if fx.kind != &"blade_rain" or fx.caster != caster or fx.swords.is_empty():
			continue
		var sum := Vector3.ZERO
		for sword: Dictionary in fx.swords:
			sum += sword.pos
		return sum / float(fx.swords.size())
	return Vector3.INF


## Ends the chase of every Blade Rain still chasing, now (the cast cut short by a click): the
## high tier goes straight into its finish, the low tier's swords shoot straight on the way they
## point and fade. Returns the seconds until the last one cut short has faded (0 when none was
## chasing), so the caster can be freed then.
func release_blade_rain() -> float:
	var left := 0.0
	for fx in _effects:
		if fx.kind != &"blade_rain" or fx.released:
			continue
		var t: float = fx.elapsed
		if t < rain_lift_end or t >= float(fx.end):
			continue
		fx.released = true
		_time_finale(fx, t)
		if fx.high_tier:
			left = maxf(left, float(fx.land) + rain_big_hold - t)
		else:
			_launch_swords(fx, rain_launch_stagger)
			left = maxf(left, rain_launch_hold + rain_launch_time + rain_launch_stagger * float(fx.swords.size()))
	return left


## Where the Blade Rain cast by caster stands, for its skill logic: "phase" is lift (rising, no
## harm yet), chase (following the cursor), launch (flying on after a click or a cut cast, for
## rain_launch_hold), finale (the high tier's finish) or over (gone or fading). "blades" holds the
## middle and the tip direction of each small sword, [Vector3, Vector3], and "length" their length.
## In the finale "cracks" holds the spots where small swords have struck the floor so far, each
## cracking the floor crack_radius round it, "landed" is true once the great sword has struck the
## floor big_radius round "centre", and "wave" once its air rush has gone out to big_radius.
func blade_rain_blades(caster: Node3D) -> Dictionary:
	var phase := &"over"
	var blades: Array = []
	var result := {"length": rain_sword_length, "crack_radius": rain_small_crack, "big_radius": rain_circle_radius}
	for fx in _effects:
		if fx.kind != &"blade_rain" or fx.caster != caster:
			continue
		var t: float = fx.elapsed
		result["size"] = fx.sword_size
		result["length"] = rain_sword_length * float(fx.sword_size)
		result["crack_radius"] = rain_small_crack * float(fx.sword_size)
		if t < rain_lift_end:
			phase = &"lift"
		elif t < float(fx.end) and not fx.released:
			phase = &"chase"
		elif fx.get("launched", false) and t < float(fx.end) + rain_launch_hold:
			phase = &"launch"
		elif fx.finale and t >= float(fx.end) and t < float(fx.land) + rain_big_hold:
			phase = &"finale"
			var cracks: Array = []
			for sword: Dictionary in fx.swords:
				if sword.get("cracked", false):
					cracks.append(sword.finale_spot)
			result["cracks"] = cracks
			result["landed"] = fx.landed
			result["wave"] = fx.wave
			result["centre"] = fx.get("finish_at", fx.origin)
			break
		else:
			continue
		for sword: Dictionary in fx.swords:
			blades.append([sword.pos, (sword.tip as Vector3).normalized()])
		break
	result["phase"] = phase
	result["blades"] = blades
	return result


## A cut cast (a dodge) on the Blade Rain cast by caster, before its great sword is called: while
## the swords still rise they go at once; while they chase they fly straight on as after a click,
## with no great sword. One already in its finish, or already launched, plays on.
func cut_blade_rain(caster: Node3D) -> void:
	for i in range(_effects.size() - 1, -1, -1):
		var fx: Dictionary = _effects[i]
		if fx.kind != &"blade_rain" or fx.caster != caster or fx.released:
			continue
		var t: float = fx.elapsed
		if t >= float(fx.end):
			continue
		if t < rain_lift_end:
			_free_effect(fx)
			_effects.remove_at(i)
			continue
		fx.released = true
		fx.finale = false
		_time_finale(fx, t)
		_launch_swords(fx, 0.0)


## Sparks and an energy burst at `at`, where a sword of the Blade Rain cast by caster hit something
## moving along dir.
func blade_rain_impact(caster: Node3D, at: Vector3, dir: Vector3) -> void:
	for fx in _effects:
		if fx.kind == &"blade_rain" and fx.caster == caster:
			(fx.pool as BladeRainFx).spawn_impact(at, dir)
			return


## Seconds a Blade Rain shows when nothing cuts it short: the low tier until its swords have
## faded, the high tier until its finish has faded.
func blade_rain_length(high_tier: bool) -> float:
	var end := rain_lift_end + (rain_high_chase_time if high_tier else rain_chase_time)
	if not high_tier:
		return end + rain_fade
	var drop := end + rain_finale_rise + float(_rain_count(true)) * rain_finale_gap + rain_small_fall_time + rain_big_pause
	return drop + rain_big_fall_time + rain_big_hold


## Lets the swords of fx go, from its end time on: one after another, rain_launch_stagger apart
## in a random order (the staggered launch), each flying on straight at the speed it had.
func _launch_swords(fx: Dictionary, stagger: float) -> void:
	fx["launched"] = true
	var swords: Array = fx.swords
	var order := range(swords.size())
	order.shuffle()
	for i in swords.size():
		var sword: Dictionary = swords[i]
		sword["speed"] = (sword.vel as Vector3).length()
		sword["launch_at"] = float(fx.end) + float(order[i]) * stagger


## Furthest a layer stands out past rain_ring_radius.
func _max_layer_radius() -> float:
	var most := 0.0
	for extra in rain_layer_radius:
		most = maxf(most, extra)
	return most


## The sprites of one cast: portals, charge specks, launch bursts and fragments.
func _make_rain_pool(palette: SkillPalette) -> BladeRainFx:
	var pool := BladeRainFx.new()
	pool.name = "BladeRainSprites"
	pool.flicker = _flicker
	add_child(pool)
	pool.build(palette)
	return pool


## Small swords a Blade Rain shows on that tier.
func _rain_count(high_tier: bool) -> int:
	return maxi(rain_high_count if high_tier else rain_count, 1)


## Sets when the chase ends and, from that, the times of the finish.
func _time_finale(fx: Dictionary, end: float) -> void:
	fx["end"] = end
	var drop := end + rain_finale_rise + float(_rain_count(fx.finale)) * rain_finale_gap + rain_small_fall_time + rain_big_pause
	fx["drop"] = drop
	fx["land"] = drop + rain_big_fall_time
	fx["impact_start"] = drop + rain_big_fall_time - rain_impact_lead
	fx["impact_end"] = drop + rain_big_fall_time - rain_impact_lead + rain_impact_time


func _update_blade_rain(fx: Dictionary, delta: float) -> bool:
	var t: float = fx.elapsed
	var target := _rain_target(fx)
	var prey := _rain_prey(fx, t, target)
	var fade := 1.0 - clampf((t - float(fx.end)) / maxf(rain_fade, 0.001), 0.0, 1.0)
	if fx.finale:
		fade = _finale_fade(fx, t)
	elif fx.get("launched", false):
		fade = 1.0 - clampf((t - float(fx.end) - rain_launch_hold) / maxf(rain_launch_time, 0.001), 0.0, 1.0)
	var summon: MeshInstance3D = fx.summon
	var summon_fade := clampf(t / 0.15, 0.0, 1.0) * (1.0 - clampf((t - rain_lift_end) / maxf(rain_fade, 0.001), 0.0, 1.0))
	summon.visible = summon_fade > 0.0
	ShaderParams.set_param(summon, &"fade", summon_fade)
	ShaderParams.set_param(summon, &"game_time", t)
	ShaderParams.set_param(summon, &"flicker", _flicker)
	if fx.finale and t >= float(fx.end) and fx.rune == null:
		_open_rune(fx)
	var pool: BladeRainFx = fx.pool
	pool.flicker = _flicker
	for sword: Dictionary in fx.swords:
		var start: float = sword.start
		var length := rain_sword_length * float(fx.sword_size)
		var presence := lerpf(1.0, float(fx.sword_size), 0.6)
		if t >= start and not sword.portal:
			sword.portal = true
			sword.portal_ref = pool.spawn_portal(_portal_top(fx, sword, t, length), presence)
		if fx.finale and t >= float(fx.end):
			_finale_sword(fx, sword, t)
		elif fx.get("launched", false) and t >= float(sword.launch_at):
			var tip: Vector3 = sword.tip
			if not sword.launched:
				sword.launched = true
				pool.spawn_burst(sword.pos, tip, presence)
			sword.speed = minf(float(sword.speed) + rain_launch_accel * delta, rain_launch_speed)
			sword.pos = _wall_clamp(sword.pos,
					_clamp_to_rain_range(fx, (sword.pos as Vector3) + tip * float(sword.speed) * delta))
		else:
			var mark: Variant = prey[(sword.index as int) % prey.size()] if not prey.is_empty() else null
			_move_rain_sword(fx, sword, t, delta, target, mark)
			# A burst where a sword reaches its top speed, again after it has slowed down and sped up.
			var pace := (sword.vel as Vector3).length()
			if not sword.boosted and pace >= rain_speed * rain_boost_at and t < float(fx.end) - rain_boost_quiet:
				sword.boosted = true
				pool.spawn_burst(sword.pos, sword.tip, presence)
			elif sword.boosted and pace < rain_speed * rain_boost_rearm:
				sword.boosted = false
		var mesh: MeshInstance3D = sword.mesh
		mesh.visible = t >= start and fade > 0.0
		_aim_sword(mesh, sword.pos, sword.tip, length)
		var portal: Dictionary = sword.portal_ref
		if not portal.is_empty() and t - start < pool.portal_life:
			portal["pos"] = _portal_top(fx, sword, t, length)
		var clip := _portal_top(fx, sword, t, length).y if t - start < rain_rise_time + 0.02 else 100000.0
		var speed := _sword_velocity(sword).length()
		_set_sword_look(fx, sword, t, fade, speed)
		# Energy fills the blade as it is called and again at the lock, then holds a glow.
		var charge := 1.0 - clampf((t - start) / 0.25, 0.0, 1.0)
		var lock := smoothstep(rain_lift_start - 0.05, rain_lift_end, t)
		charge = maxf(charge, lock * (1.0 if t < rain_lift_end else rain_hold_charge))
		if fade < 1.0:
			charge = 1.0
		ShaderParams.set_param(mesh, &"fade", 1.0 if fade > 0.0 else 0.0)
		ShaderParams.set_param(mesh, &"dissolve", 1.0 - fade)
		ShaderParams.set_param(mesh, &"charge", charge)
		ShaderParams.set_param(mesh, &"clip_y", clip)
		ShaderParams.set_param(sword.aura, &"charge", charge)
		ShaderParams.set_param(sword.aura, &"clip_y", clip)
		if mesh.visible and t >= rain_lift_start - rain_charge_lead and t < rain_lift_end + rain_charge_tail \
				and not fx.get("launched", false):
			pool.charge_blade(sword.pos, sword.tip, length, delta, presence)
		if mesh.visible and fade >= 1.0 and not fx.get("launched", false) and t >= start + rain_rise_time:
			pool.float_blade(sword.pos, sword.tip, length, delta)
		if fade < 1.0 and mesh.visible and not fx.finale:
			pool.dissolve_blade(sword.pos, sword.tip, length, _sword_velocity(sword), delta,
				not sword.dissolving, presence)
			sword.dissolving = true
		_draw_trail(sword, t, fade if mesh.visible else 0.0, float(fx.sword_size))
		ShaderParams.set_param(mesh, &"flicker", _flicker)
	pool.advance(delta)
	if fx.finale:
		return _rain_finish(fx, t) or fade > 0.0 or pool.busy()
	return fade > 0.0 or pool.busy()


## Enemies the chasing swords go for, nearest first: round the cursor, or round the caster in the
## high tier's last rain_high_seek_time seconds of the chase. Empty outside the chase.
func _rain_prey(fx: Dictionary, t: float, cursor: Vector3) -> Array[Node3D]:
	if t < rain_lift_end or t >= float(fx.end) or fx.released:
		return []
	var caster: Node3D = fx.caster if fx.caster != null and is_instance_valid(fx.caster) else null
	if fx.high_tier and caster != null and t >= float(fx.end) - rain_high_seek_time:
		return _enemies_near(caster.global_position, rain_high_seek_range)
	return _enemies_near(cursor, rain_seek_radius)


## Live enemies within reach metres (flat) of at, nearest first.
func _enemies_near(at: Vector3, reach: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if not is_inside_tree():
		return found
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy) or enemy.get(&"is_dead") == true:
			continue
		var flat := Vector2(enemy.global_position.x - at.x, enemy.global_position.z - at.z)
		if flat.length() <= reach:
			found.append(enemy)
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	return found


## Where the flat portal of a sword stands: over the place it hangs in, a little above its hilt.
func _portal_top(fx: Dictionary, sword: Dictionary, t: float, length: float) -> Vector3:
	return (fx.origin as Vector3) + (sword.rel as Vector3).rotated(Vector3.UP,
		deg_to_rad(rain_orbit_speed) * t) + Vector3.UP * (length * 0.5 + rain_portal_gap)


## The aura, afterimages and glow of a sword now: they follow its fade, speed and the cast's colours.
func _set_sword_look(fx: Dictionary, sword: Dictionary, t: float, fade: float, speed: float) -> void:
	var aura: MeshInstance3D = sword.aura
	var shown: bool = fade > 0.0 and not (fx.finale and t >= float(fx.end))
	aura.visible = shown and (sword.mesh as MeshInstance3D).visible
	ShaderParams.set_param(aura, &"game_time", t)
	ShaderParams.set_param(aura, &"fade", fade)
	ShaderParams.set_param(aura, &"flicker", _flicker)
	var copies: Array = sword.after
	var trailing: bool = shown and fade >= 1.0 and speed > rain_after_speed and aura.visible
	for copy: MeshInstance3D in copies:
		copy.visible = trailing


## The quad of a sword's aura, rain_aura_pad times its size, in the palette's colours.
func _make_aura(sword_mesh: MeshInstance3D, palette: SkillPalette, seed_value: float) -> MeshInstance3D:
	var material := rain_aura_material.duplicate() as ShaderMaterial
	if palette != null:
		material.set_shader_parameter(&"glow_color", palette.rim)
		material.set_shader_parameter(&"core_color", palette.core)
	material.set_shader_parameter(&"pad", rain_aura_pad)
	material.set_shader_parameter(&"seed", seed_value)
	var quad := QuadMesh.new()
	quad.size = (sword_mesh.mesh as QuadMesh).size * rain_aura_pad
	var aura := MeshInstance3D.new()
	aura.name = "Aura"
	aura.mesh = quad
	aura.material_override = material
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sword_mesh.add_child(aura)
	return aura


## Faint copies of the ghost sword, one per opacity in rain_after_alpha, shared by a cast's swords.
func _make_after_materials(palette: SkillPalette) -> Array[ShaderMaterial]:
	var result: Array[ShaderMaterial] = []
	for alpha in rain_after_alpha:
		var material := ghost_sword_material.duplicate() as ShaderMaterial
		if palette != null:
			material.set_shader_parameter(&"fill_color", palette.mid)
			material.set_shader_parameter(&"edge_color", palette.rim)
			material.set_shader_parameter(&"core_color", palette.core)
		material.set_shader_parameter(&"fade", alpha)
		result.append(material)
	return result


## The afterimages of a sword: copies of its quad set back along its flight (the quad's +Y runs
## to the hilt), hidden until it flies fast.
func _make_afterimages(sword_mesh: MeshInstance3D, materials: Array[ShaderMaterial]) -> Array[MeshInstance3D]:
	var copies: Array[MeshInstance3D] = []
	var length := (sword_mesh.mesh as QuadMesh).size.y
	for i in materials.size():
		var copy := MeshInstance3D.new()
		copy.name = "Afterimage%d" % i
		copy.mesh = sword_mesh.mesh
		copy.material_override = materials[i]
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.position = Vector3(0.0, length * rain_after_gap * float(i + 1), -0.001 * float(i + 1))
		copy.visible = false
		sword_mesh.add_child(copy)
		copies.append(copy)
	return copies


## How a sword moves now, metres a second: its steering speed while it chases, its launch speed after.
func _sword_velocity(sword: Dictionary) -> Vector3:
	if sword.launched:
		return (sword.tip as Vector3) * float(sword.speed)
	return sword.vel


func _rain_target(fx: Dictionary) -> Vector3:
	var target: Callable = fx.target
	if target.is_valid():
		var at: Variant = target.call()
		if at is Vector3:
			return _clamp_to_rain_range(fx, at)
	return fx.origin


## point pulled in (flat) to skill_blade_rain_range from the caster, or from the cast's origin
## without one. Height is kept.
func _clamp_to_rain_range(fx: Dictionary, point: Vector3) -> Vector3:
	var caster: Variant = fx.get("caster")
	var centre: Vector3 = (caster as Node3D).global_position if caster != null and is_instance_valid(caster) else fx.origin
	var flat := Vector2(point.x - centre.x, point.z - centre.z)
	if flat.length() <= GameConfig.skill_blade_rain_range:
		return point
	flat = flat.normalized() * GameConfig.skill_blade_rain_range
	return Vector3(centre.x + flat.x, point.y, centre.z + flat.y)


func _move_rain_sword(fx: Dictionary, sword: Dictionary, t: float, delta: float, target: Vector3,
		mark: Variant = null) -> void:
	var start: float = sword.start
	if t < start:
		return
	var origin: Vector3 = fx.origin
	var since := t - start
	var phase: float = sword.phase
	# The arc goes slowly round the caster; each sword drifts and sways a little on its own.
	var rel := (sword.rel as Vector3).rotated(Vector3.UP, deg_to_rad(rain_orbit_speed) * t)
	var drift := Vector3(sin(since * 0.7 + phase * 1.3), sin(since * TAU * rain_bob_rate + phase),
		cos(since * 0.9 + phase * 0.7)) * rain_bob
	var base := _wall_clamp(origin + Vector3.UP, origin + rel + drift)
	var idle: Vector3 = sword.idle_tip
	var sway := Vector3(sin(since * 1.1 + phase * 2.0), 0.0, cos(since * 0.8 + phase)) * rain_idle_sway
	var hang := (idle + sway).normalized()
	var length := rain_sword_length * float(fx.sword_size)
	if since < rain_rise_time:
		# Slides down out of its portal, point first.
		var k := since / maxf(rain_rise_time, 0.001)
		var ease := 1.0 - pow(1.0 - k, 3.0)
		sword.pos = base + Vector3.UP * (length + rain_portal_gap) * (1.0 - ease)
		sword.tip = hang
		return
	if t < rain_lift_start:
		sword.pos = base
		sword.tip = hang
		return
	if t < rain_lift_end:
		# The lock: every sword rises and turns its point to the cursor together.
		var k := (t - rain_lift_start) / maxf(rain_lift_end - rain_lift_start, 0.001)
		var at := base + Vector3.UP * (rain_lift * k * k * (3.0 - 2.0 * k))
		sword.pos = _wall_clamp(sword.pos, at)
		var aim: Vector3 = (target + Vector3.UP * rain_fly_height) - at
		sword.tip = hang.slerp(aim.normalized() if aim.length() > 0.01 else hang, k * k * (3.0 - 2.0 * k)).normalized()
		return
	# Chase: steer towards its own spot in a ring round the cursor with limited speed, push and turn;
	# a sword with an enemy to go for flies at it at full speed instead, through it and back.
	var offset: Vector2 = sword.offset
	var goal := target + Vector3(offset.x, rain_fly_height, offset.y)
	var striking := mark is Node3D and is_instance_valid(mark)
	if striking:
		goal = (mark as Node3D).global_position + Vector3.UP * rain_seek_height
	var to_goal: Vector3 = goal - sword.pos
	var dist := to_goal.length()
	var far := clampf(dist / maxf(rain_far_distance, 0.001), 0.0, 1.0)
	var top := lerpf(rain_speed, maxf(rain_far_speed, rain_speed), far)
	var slow := 1.0 if striking else clampf(dist / maxf(rain_arrive, 0.001), 0.0, 1.0)
	var want := to_goal / maxf(dist, 0.001) * top * slow
	var vel: Vector3 = sword.vel
	var change := want - vel
	vel += change.limit_length(rain_accel * top / maxf(rain_speed, 0.001) * delta)
	sword.vel = vel
	sword.pos = _wall_clamp(sword.pos, sword.pos + vel * delta, sword)
	if vel.length() > 0.5:
		var max_turn := deg_to_rad(rain_turn_rate) * delta
		var tip: Vector3 = sword.tip
		var turn := tip.angle_to(vel.normalized())
		sword.tip = tip.slerp(vel.normalized(), minf(max_turn / maxf(turn, 0.001), 1.0)).normalized()


## Where a sword moving from `from` to `to` may go: stopped half its length short of any wall on
## rain_wall_mask, sliding along it (its velocity loses the part into the wall).
func _wall_clamp(from: Vector3, to: Vector3, sword: Dictionary = {}) -> Vector3:
	var world := get_viewport().find_world_3d() if get_viewport() != null else null
	if world == null:
		return to
	var move := to - from
	if move.length() < 0.0001:
		return to
	var dir := move.normalized()
	var reach := rain_sword_length * 0.5
	var query := PhysicsRayQueryParameters3D.create(from, to + dir * reach, rain_wall_mask)
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return to
	var normal: Vector3 = hit.normal
	if not sword.is_empty():
		var vel: Vector3 = sword.vel
		sword.vel = vel - normal * minf(vel.dot(normal), 0.0)
	var stop: Vector3 = hit.position - dir * reach
	return stop if (stop - from).dot(dir) > 0.0 else from


## A ghost sword quad, size times the plain sword and width_scale times as wide again;
## extra_guard metres widen its guard only. floor_y is the floor it may stick into.
func _make_sword(palette: SkillPalette, size: float, floor_y: float, extra_guard := 0.0,
		width_scale := 1.0) -> MeshInstance3D:
	var material := ghost_sword_material.duplicate() as ShaderMaterial
	if palette != null:
		material.set_shader_parameter(&"fill_color", palette.mid)
		material.set_shader_parameter(&"edge_color", palette.rim)
		material.set_shader_parameter(&"core_color", palette.core)
	var quad := QuadMesh.new()
	var length := rain_sword_length * size
	var width := length * rain_sword_width * width_scale
	quad.size = Vector2(width + extra_guard, length)
	var ink := sword_ink_material.duplicate() as ShaderMaterial
	ink.set_shader_parameter(&"floor_y", floor_y)
	if extra_guard > 0.0:
		# The shape is drawn in parts of the quad width: keep everything but the guard as wide.
		var keep := width / (width + extra_guard)
		for key in [&"blade_half", &"grip_half", &"pommel_r"]:
			var value := float(ghost_sword_material.get_shader_parameter(key)) * keep
			material.set_shader_parameter(key, value)
			ink.set_shader_parameter(key, value)
	var mesh := MeshInstance3D.new()
	mesh.name = "GhostSword"
	mesh.mesh = quad
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visible = false
	# Worn in an impact frame instead of the plain black, which would fill the whole quad.
	mesh.set_meta(&"impact_material", ink)
	add_child(mesh)
	return mesh


## Stands a sword quad with its middle at `at` and its point along tip, turned about its own axis
## to face the camera.
func _aim_sword(mesh: MeshInstance3D, at: Vector3, tip: Vector3, _length: float) -> void:
	var y := -tip.normalized()
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	var to_cam := (cam.global_position - at) if cam != null else Vector3.BACK
	var z := to_cam - y * to_cam.dot(y)
	if z.length_squared() < 0.0001:
		z = y.cross(Vector3.RIGHT) if absf(y.x) < 0.9 else y.cross(Vector3.FORWARD)
	z = z.normalized()
	mesh.global_basis = Basis(y.cross(z).normalized(), y, z)
	mesh.global_position = at


## Fade of everything in the high tier finish: whole until rain_big_hold after the landing.
func _finale_fade(fx: Dictionary, t: float) -> float:
	var land: float = fx.land
	return 1.0 - clampf((t - (land + rain_big_hold - rain_fade)) / maxf(rain_fade, 0.001), 0.0, 1.0)


## A small sword in the high tier finish: up to its spot over the circle, then its drop.
func _finale_sword(fx: Dictionary, sword: Dictionary, t: float) -> void:
	var end: float = fx.end
	if not sword.has("finale_from"):
		sword["finale_from"] = sword.pos
		sword["finale_tip"] = sword.tip
		sword["hover_spot"] = sword.finale_spot
	var drop: float = sword.finale_drop
	if t >= drop and not sword.has("slant"):
		_pick_slant_target(fx, sword)
	var spot: Vector3 = sword.finale_spot
	var high := (sword.hover_spot as Vector3) + Vector3.UP * _big_guard_height()
	var length := rain_sword_length * float(fx.sword_size)
	var blade := length * _blade_part()
	var buried := spot + Vector3.UP * (length * 0.5 - blade * rain_small_bury)
	var rise := clampf((t - end) / maxf(rain_finale_rise, 0.001), 0.0, 1.0)
	var ease := rise * rise * (3.0 - 2.0 * rise)
	sword.tip = (sword.finale_tip as Vector3).slerp(Vector3.DOWN, ease).normalized()
	if t < drop:
		sword.pos = (sword.finale_from as Vector3).lerp(high, ease)
		return
	var k := clampf((t - drop) / maxf(rain_small_fall_time, 0.001), 0.0, 1.0)
	sword.pos = high.lerp(buried, k * k)
	if sword.slant:
		# Stabbing from its own spot at the enemy it picked: the point turns along the way down.
		sword.tip = Vector3.DOWN.slerp((buried - high).normalized(), clampf(k * 4.0, 0.0, 1.0)).normalized()
	if k >= 1.0 and not sword.get("cracked", false):
		sword["cracked"] = true
		var floor_color := floor_color_at(spot)
		var slam := _spawn_slam(spot, rain_small_crack * float(fx.sword_size), fx.palette, _cracks_only)
		slam.set_crack_colors(floor_color.darkened(crack_edge_dark), floor_color.darkened(crack_halo_dark),
			floor_color.darkened(crack_core_dark))
		fx.slams.append(slam)


## Scans the circle round centre: each sword takes a different enemy in it, up to as many as there are,
## and its finale spot becomes where that enemy stands now. The others keep their random spots.
func _mark_enemies(swords: Array, centre: Vector3) -> void:
	var marks := _enemies_near(centre, rain_circle_radius)
	marks.shuffle()
	for i in mini(swords.size(), marks.size()):
		var at := marks[i].global_position
		swords[i]["finale_spot"] = Vector3(at.x, centre.y, at.z)
		swords[i]["finale_marked"] = true


## A small sword with no enemy marked when the circle opened picks any enemy in it as it drops and
## stabs at it on a slant; with none there it drops straight down onto its own spot.
func _pick_slant_target(fx: Dictionary, sword: Dictionary) -> void:
	sword["slant"] = false
	if sword.get("finale_marked", false):
		return
	var centre: Vector3 = fx.finish_at
	var pool := _enemies_near(centre, rain_circle_radius)
	if pool.is_empty():
		return
	var at := pool[randi() % pool.size()].global_position
	sword["finale_spot"] = Vector3(at.x, centre.y, at.z)
	sword["slant"] = true


## Part of a sword's length that is blade, from the ghost sword material.
func _blade_part() -> float:
	return float(ghost_sword_material.get_shader_parameter(&"blade_end"))


## Height of the big sword's guard over the floor while it waits.
func _big_guard_height() -> float:
	return rain_big_hover + rain_sword_length * rain_big_scale * _blade_part()


## High tier finish: the big sword and the rune circle; true while it still shows.
func _rain_finish(fx: Dictionary, t: float) -> bool:
	if t < float(fx.end):
		return true
	var centre: Vector3 = fx.finish_at
	var big: MeshInstance3D = fx.big
	var length := rain_sword_length * rain_big_scale
	var drop: float = fx.drop
	var land: float = fx.land
	var tip_y := rain_big_hover
	if t >= drop:
		var k := clampf((t - drop) / maxf(rain_big_fall_time, 0.001), 0.0, 1.0)
		var buried := -length * _blade_part() * (1.0 - rain_big_left)
		tip_y = lerpf(rain_big_hover, buried, k * k)
	_aim_sword(big, centre + Vector3.UP * (tip_y + length * 0.5), Vector3.DOWN, length)
	var appear := clampf((t - float(fx.end)) / 0.15, 0.0, 1.0)
	var fade := appear * _finale_fade(fx, t)
	big.visible = fade > 0.0
	ShaderParams.set_param(big, &"fade", fade)
	ShaderParams.set_param(big, &"flicker", _flicker)
	var rune: MeshInstance3D = fx.rune
	ShaderParams.set_param(rune, &"fade", fade)
	ShaderParams.set_param(rune, &"game_time", t)
	ShaderParams.set_param(rune, &"flicker", _flicker)
	var floor_color := floor_color_at(centre)
	if not fx.landed and t >= land:
		fx.landed = true
		var slam := _spawn_slam(centre, rain_circle_radius, fx.palette, _big_cracks)
		slam.set_crack_colors(floor_color.darkened(crack_edge_dark), floor_color.darkened(crack_halo_dark),
			floor_color.darkened(crack_core_dark))
		fx.slams.append(slam)
	if not fx.wave and t >= float(fx.impact_start) + rain_wave_delay:
		fx.wave = true
		fx.slams.append(_spawn_slam(centre, rain_circle_radius, fx.palette, _wave_only))
	fx.impact_at = centre
	fx.impact_size = 0.4
	var shapes: Array = [big]
	for sword: Dictionary in fx.swords:
		shapes.append(sword.mesh)
	_run_impact(fx, t, shapes, [rune])
	return fade > 0.0


func _cracks_only(s: BossSlam) -> void:
	s.show_flash = false
	s.show_air = false
	s.show_dust = false
	s.show_rocks = false


## Cracks over the whole circle and the centre flash.
func _big_cracks(s: BossSlam) -> void:
	s.show_air = false
	s.show_dust = false
	s.show_rocks = false
	s.crack_min_reach_ratio = 0.85
	s.crack_max_reach_ratio = 1.0


## The pressure wave, dust and rocks.
func _wave_only(s: BossSlam) -> void:
	s.show_cracks = false
	s.show_flash = false


## A rune circle of radius round at on the floor in the palette's colours, not shown yet.
func _make_rune(at: Vector3, radius: float, palette: SkillPalette) -> MeshInstance3D:
	var material := rune_circle_material.duplicate() as ShaderMaterial
	if palette != null:
		material.set_shader_parameter(&"ring_color", palette.rim)
		material.set_shader_parameter(&"glyph_color", palette.band)
		material.set_shader_parameter(&"glow_color", palette.mid)
	material.set_shader_parameter(&"radius", radius)
	material.set_shader_parameter(&"seed", randf() * 100.0)
	var rune := _ground_plane(material, radius + 0.1)
	rune.name = "RuneCircle"
	rune.global_position = at + Vector3.UP * pull_circle_lift
	ShaderParams.set_param(rune, &"fade", 0.0)
	return rune


## A mesh drawn in world space behind a sword, in the palette's neon colours.
func _make_trail(palette: SkillPalette) -> MeshInstance3D:
	var trail := MeshInstance3D.new()
	trail.name = "SwordTrail"
	trail.mesh = ImmediateMesh.new()
	var material := neon_trail_material.duplicate() as ShaderMaterial
	if palette != null:
		material.set_shader_parameter(&"glow_color", palette.rim)
		material.set_shader_parameter(&"core_color", palette.core)
	trail.material_override = material
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	return trail


## Keeps the last rain_trail_time seconds of where the blade was and draws a flattened tube over
## them through the middle of the blade, as wide as the grip is long along the blade and thin
## across it, narrowing and fading towards its end.
func _draw_trail(sword: Dictionary, t: float, fade: float, size := 1.0) -> void:
	var history: Array = sword.history
	var tip: Vector3 = sword.tip
	var length := rain_sword_length * size
	var blade := length * _blade_part()
	var middle: Vector3 = (sword.pos as Vector3) + tip * (length * 0.5 - blade * 0.5)
	history.append([t, middle, tip])
	var grip := length * (float(ghost_sword_material.get_shader_parameter(&"grip_end"))
		- float(ghost_sword_material.get_shader_parameter(&"guard_end")))
	var speed := _sword_velocity(sword).length()
	var time := rain_trail_time * clampf(speed / maxf(rain_speed, 0.001), rain_trail_min, rain_trail_max)
	_draw_tube(sword.trail, history, t, time, grip, rain_trail_thickness, fade)


## Drops points older than time from history ([time, point, wide direction] each) and draws a
## flattened tube through the rest on trail: wide metres along each point's wide direction, thin
## metres across, narrowing and fading towards the oldest point.
func _draw_tube(trail: MeshInstance3D, history: Array, t: float, time: float, wide_size: float,
		thin_size: float, fade: float) -> void:
	while history.size() > 0 and t - float(history[0][0]) > time:
		history.pop_front()
	ShaderParams.set_param(trail, &"fade", fade)
	ShaderParams.set_param(trail, &"flicker", _flicker)
	var mesh: ImmediateMesh = trail.mesh
	mesh.clear_surfaces()
	var count := history.size()
	if count < 2 or fade <= 0.0:
		return
	var sides := maxi(rain_trail_sides, 3)
	var rings: Array = []
	for i in count:
		var at: Vector3 = history[i][1]
		var along: Vector3 = (history[mini(i + 1, count - 1)][1] as Vector3) - (history[maxi(i - 1, 0)][1] as Vector3)
		if along.length_squared() < 0.000001:
			along = Vector3.UP
		along = along.normalized()
		var wide: Vector3 = history[i][2]
		wide = (wide - along * wide.dot(along))
		if wide.length_squared() < 0.000001:
			wide = along.cross(Vector3.UP) if absf(along.y) < 0.9 else along.cross(Vector3.RIGHT)
		wide = wide.normalized()
		var thin := along.cross(wide).normalized()
		var age := clampf((t - float(history[i][0])) / maxf(time, 0.001), 0.0, 1.0)
		var shrink := 1.0 - age * 0.8
		var ring: Array = []
		for j in sides:
			var a := TAU * float(j) / float(sides)
			var normal := wide * cos(a) + thin * sin(a)
			var point := at + wide * cos(a) * wide_size * 0.5 * shrink + thin * sin(a) * thin_size * shrink
			ring.append([point, normal])
		rings.append([ring, 1.0 - age])
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count - 1:
		var r0: Array = rings[i][0]
		var r1: Array = rings[i + 1][0]
		var s0: float = rings[i][1]
		var s1: float = rings[i + 1][1]
		for j in sides:
			var j2 := (j + 1) % sides
			for v: Array in [[r0[j], s0], [r1[j], s1], [r1[j2], s1], [r0[j], s0], [r1[j2], s1], [r0[j2], s0]]:
				var corner: Array = v[0]
				mesh.surface_set_color(Color(1.0, 1.0, 1.0, float(v[1])))
				mesh.surface_set_normal(corner[1])
				mesh.surface_add_vertex(corner[0])
	mesh.surface_end()


## The rune circle and the big sword under the middle of the swords' ring as they vanish.
func _open_rune(fx: Dictionary) -> void:
	var middle := Vector3.ZERO
	for sword: Dictionary in fx.swords:
		middle += sword.pos as Vector3
	middle /= float(maxi((fx.swords as Array).size(), 1))
	# The great sword falls on the enemy nearest the caster, else on the swords' middle.
	var caster: Node3D = fx.caster if fx.caster != null and is_instance_valid(fx.caster) else null
	var nearest: Array[Node3D] = _enemies_near(caster.global_position, rain_high_seek_range) if caster != null else []
	if not nearest.is_empty():
		middle = nearest[0].global_position
	var centre := Vector3(middle.x, (fx.origin as Vector3).y, middle.z)
	var swords: Array = fx.swords
	var order := range(swords.size())
	order.shuffle()
	var first := float(fx.end) + rain_finale_rise
	for i in swords.size():
		var sword: Dictionary = swords[i]
		var r := lerpf(rain_finale_clear, rain_circle_radius * 0.9, sqrt(randf()))
		var a := randf() * TAU
		sword["finale_spot"] = centre + Vector3(cos(a) * r, 0.0, sin(a) * r)
		sword["finale_drop"] = first + float(order[i]) * rain_finale_gap
	_mark_enemies(swords, centre)
	fx["finish_at"] = centre
	fx.rune = _make_rune(centre, rain_circle_radius, fx.palette)
	var big := _make_sword(fx.palette, rain_big_scale, centre.y, rain_big_guard, rain_big_width_scale)
	big.name = "BigSword"
	fx.big = big
#endregion


#region Vortex Pull
func play_vortex_pull(origin: Vector3, radius: float, palette: SkillPalette, high_tier := false) -> void:
	var fx := _new_effect(&"vortex_pull", high_tier)
	fx["origin"] = origin
	fx["radius"] = radius
	fx["palette"] = palette
	fx["end_time"] = pull_time
	fx["flashed"] = false
	fx["circle"] = _make_circle(origin, radius, palette)
	fx["dome"] = null
	fx["mote_debt"] = 0.0
	fx["glyph_clock"] = 0.0
	_effects.append(fx)
	var rim := palette.rim if palette != null else Color.WHITE
	_sprites.spawn(SkillSprites.KIND_RING, origin + Vector3.UP * (pull_circle_lift + 0.02), Vector3.ZERO,
		radius * 2.3, pull_grow_time, rim)


func _update_vortex_pull(fx: Dictionary, delta: float) -> bool:
	var t: float = fx.elapsed
	var circle: MeshInstance3D = fx.circle
	var size := _pull_size(t, 0.0, fx.high_tier)
	circle.scale = Vector3.ONE * maxf(size.x, 0.001)
	ShaderParams.set_param(circle, &"fade", size.y)
	ShaderParams.set_param(circle, &"flicker", _flicker)
	if t >= pull_dome_delay and fx.dome == null:
		_raise_field(fx)
	if fx.dome != null:
		_shape_field(fx, t)
	_pull_sprites(fx, t, delta, size.x)
	if fx.high_tier and not fx.flashed and t >= pull_time:
		fx.flashed = true
		_pull_finish_sprites(fx)
		fx.slams.append(_spawn_slam(fx.origin, fx.radius, fx.palette, _centre_flash_only))
	return t < pull_time


## The vortex's sprites while the field is up: specks (and on the high tier shards) turn in along a
## spiral towards the caster, speeding up, and rune glyphs turn slowly round the rim. At the end a
## ring and a soft light mark the spot.
func _pull_sprites(fx: Dictionary, t: float, delta: float, scale: float) -> void:
	var palette: SkillPalette = fx.palette
	var rim := palette.rim if palette != null else Color.WHITE
	var spark := palette.spark if palette != null else Color.WHITE
	var origin: Vector3 = fx.origin
	var high: bool = fx.high_tier
	if t < pull_dome_delay or t >= pull_time - 0.3:
		return
	var reach: float = fx.radius * maxf(scale, 0.05)
	fx.mote_debt += (pull_mote_rate_high if high else pull_mote_rate) * delta * clampf(scale, 0.2, 1.0)
	var accel := (pull_mote_accel_high if high else pull_mote_accel) * reach
	while fx.mote_debt >= 1.0:
		fx.mote_debt -= 1.0
		var r := reach * randf_range(0.55, 1.0)
		var shard := high and randf() < pull_shard_share
		var height := randf_range(0.1, 0.45) * reach * pull_dome_height
		_sprites.spawn_spiral(SkillSprites.KIND_FRAGMENT if shard else SkillSprites.KIND_SPARK, origin, null, r,
			randf() * TAU, pull_mote_turn * randf_range(0.8, 1.2), -pull_mote_speed * reach, -accel, height,
			(pull_target_height - height) * 0.9, pull_mote_size * (1.3 if shard else randf_range(0.8, 1.4)),
			2.2, rim if shard or randf() < 0.5 else spark, pull_target_height * 0.3)
	fx.glyph_clock += delta
	if float(fx.glyph_clock) >= pull_glyph_gap:
		fx.glyph_clock = 0.0
		_sprites.spawn_spiral(SkillSprites.KIND_GLYPH, origin, null, reach * 0.94, randf() * TAU, pull_glyph_turn, 0.0, 0.0,
			0.45, 0.0, pull_glyph_size, pull_glyph_life, rim)


## The high tier's end: a burst and a ring at the spot the specks were drawn to.
func _pull_finish_sprites(fx: Dictionary) -> void:
	var palette: SkillPalette = fx.palette
	var rim := palette.rim if palette != null else Color.WHITE
	var core := palette.core if palette != null else Color.WHITE
	var at: Vector3 = fx.origin
	_sprites.spawn(SkillSprites.KIND_BURST, at + Vector3.UP * pull_target_height, Vector3.ZERO, pull_flash_diameter * 2.2, 0.4, rim)
	_sprites.spawn(SkillSprites.KIND_RING, at + Vector3.UP * (pull_circle_lift + 0.02), Vector3.ZERO, fx.radius * 1.2, 0.5, core)
	for i in 14:
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.0, 1.0), randf_range(-1.0, 1.0)).normalized()
		_sprites.spawn(SkillSprites.KIND_SPARK, at + Vector3.UP * pull_target_height, dir * randf_range(2.0, 5.0),
			pull_mote_size * randf_range(1.0, 1.8), randf_range(0.3, 0.6), rim if randf() < 0.5 else core, 3.0, 2.0)


## Size (x, part of full) and opacity (y) at time t of a part that starts growing at start: it
## fades in while it grows to full size at pull_grow_time, holds, then fades out by pull_time,
## shrinking too when shrink is set. The circle starts at pull_circle_start_scale, the field from
## nothing.
func _pull_size(t: float, start: float, shrink: bool) -> Vector2:
	var from := pull_circle_start_scale if start <= 0.0 else 0.0
	var shrink_from := pull_grow_time + pull_hold_time
	if t < pull_grow_time:
		var k := clampf((t - start) / maxf(pull_grow_time - start, 0.001), 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - k, 3.0)
		return Vector2(lerpf(from, 1.0, eased), k)
	if t < shrink_from:
		return Vector2(1.0, 1.0)
	var u := clampf((t - shrink_from) / maxf(pull_time - shrink_from, 0.001), 0.0, 1.0)
	# The low tier only slows: it fades out at full size instead of drawing in.
	return Vector2(lerpf(1.0, pull_end_scale, u * u) if shrink else 1.0, 1.0 - u)


## The half-sphere field and, on the high tier, its wind streaks.
func _raise_field(fx: Dictionary) -> void:
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 1.0
	dome_mesh.height = 2.0
	dome_mesh.is_hemisphere = true
	dome_mesh.radial_segments = 48
	dome_mesh.rings = 16
	var dome := MeshInstance3D.new()
	dome.name = "PullField"
	dome.mesh = dome_mesh
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := dome_material.duplicate() as ShaderMaterial
	var palette: SkillPalette = fx.palette
	if palette != null:
		material.set_shader_parameter(&"rim_color", palette.rim)
		material.set_shader_parameter(&"fill_color", palette.mid)
		material.set_shader_parameter(&"band_color", palette.band)
	dome.material_override = material
	add_child(dome)
	dome.global_position = fx.origin
	fx.dome = dome
	# Only the high tier pulls, so only it has the wind streaks flying in.
	var streaks := _wind_streaks(fx.origin, palette) if fx.high_tier else null
	if streaks != null:
		fx.particles.append(streaks)
		fx["streaks"] = streaks


## Grows the field out from the centre, holds it, then shrinks it back; the streaks fly from
## pull_streak_start to the end, starting on its shell.
func _shape_field(fx: Dictionary, t: float) -> void:
	var size := _pull_size(t, pull_dome_delay, fx.high_tier)
	var r: float = fx.radius * maxf(size.x, 0.001)
	var dome: MeshInstance3D = fx.dome
	dome.scale = Vector3(r, r * pull_dome_height, r)
	ShaderParams.set_param(dome, &"fade", size.y)
	ShaderParams.set_param(dome, &"flicker", _flicker)
	ShaderParams.set_param(dome, &"game_time", t)
	var streaks: CPUParticles3D = fx.get("streaks")
	if streaks != null:
		_aim_streaks(streaks, r)
		streaks.emitting = t >= pull_streak_start and t < pull_time


## Thin bright streaks starting on the field's shell and flying straight in at the caster.
func _wind_streaks(origin: Vector3, palette: SkillPalette) -> CPUParticles3D:
	var count := pull_streak_count
	if count <= 0 or not ParticleBudget.has_room(get_tree(), count, true):
		return null
	var p := CPUParticles3D.new()
	p.name = "WindStreaks"
	p.amount = count
	p.lifetime = pull_streak_lifetime
	p.local_coords = true
	var streak := SphereMesh.new()
	streak.radius = pull_streak_width
	streak.height = pull_streak_length
	streak.radial_segments = 6
	streak.rings = 3
	streak.material = streak_material
	p.mesh = streak
	p.particle_flag_align_y = true
	p.gravity = Vector3.ZERO
	p.spread = 0.0
	p.direction = Vector3(0.0, 0.0, 1.0)
	var spark := palette.spark if palette != null else Color.WHITE
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.colors = PackedColorArray([Color(spark, 0.0), Color(spark, 0.9), Color(spark, 0.0)])
	p.color_ramp = ramp
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	add_child(p)
	p.global_position = origin
	p.set_meta(&"dirs", _shell_dirs(count))
	_aim_streaks(p, 0.001)
	p.emitting = true
	return p


## Random directions over the upper half, a little above the floor.
func _shell_dirs(count: int) -> PackedVector3Array:
	var dirs := PackedVector3Array()
	for i in count:
		var a := randf() * TAU
		var e := asin(randf_range(0.08, 0.95))
		dirs.append(Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)))
	return dirs


## Puts the streak starts on a shell of radius r and points each one at the caster.
func _aim_streaks(p: CPUParticles3D, r: float) -> void:
	var dirs: PackedVector3Array = p.get_meta(&"dirs")
	var target := Vector3.UP * pull_target_height
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for d in dirs:
		var start := Vector3(d.x * r, d.y * r * pull_dome_height, d.z * r)
		points.append(start)
		normals.append((target - start).normalized())
	p.emission_points = points
	p.emission_normals = normals
	var speed := r * 0.9 / maxf(pull_streak_lifetime, 0.001)
	p.initial_velocity_min = speed * 0.8
	p.initial_velocity_max = speed


## The disc on the floor, its rim in the palette's colours, not shown yet.
func _make_circle(origin: Vector3, radius: float, palette: SkillPalette) -> MeshInstance3D:
	var material := circle_material.duplicate() as ShaderMaterial
	if palette != null:
		material.set_shader_parameter(&"rim_color", palette.rim)
		material.set_shader_parameter(&"glow_color", palette.band)
	material.set_shader_parameter(&"radius", radius)
	var reach: float = circle_material.get_shader_parameter(&"outer_reach")
	var mesh := _ground_plane(material, radius * reach)
	mesh.name = "PullCircle"
	mesh.global_position = origin + Vector3.UP * pull_circle_lift
	mesh.scale = Vector3.ONE * maxf(pull_circle_start_scale, 0.001)
	ShaderParams.set_param(mesh, &"fade", 0.0)
	return mesh


func _ground_plane(material: Material, half_size: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * half_size
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	add_child(mesh)
	return mesh


func _centre_flash_only(s: BossSlam) -> void:
	s.show_cracks = false
	s.show_air = false
	s.show_dust = false
	s.show_rocks = false
	s.flash_diameter = pull_flash_diameter
	s.total_lifetime = 0.6
#endregion


## Where a Gravity Well cast at cursor goes: the cursor's spot, pulled in to well_cast_range from
## caster_at when it is farther.
func well_point(caster_at: Vector3, cursor: Vector3) -> Vector3:
	var flat := Vector3(cursor.x - caster_at.x, 0.0, cursor.z - caster_at.z)
	if flat.length() <= well_cast_range:
		return cursor
	return Vector3(caster_at.x, cursor.y, caster_at.z) + flat.normalized() * well_cast_range


#region Gravity Well
## The Arcane Singularity over origin: a black core with a violet event horizon in a composition of
## disks, rings, rune circles, ribbons, shards and arcs (SingularityFx). Rubble of the floor under it
## rises and then spirals in with the rest while the core squeezes down and shakes; then it bursts in a
## short white-violet flash, shock rings run out and it pops out. feel and tier give the burst its camera shake and flash
## light (the tier is the skill's rarity tier); without feel there are none.
func play_gravity_well(origin: Vector3, radius: float, palette: SkillPalette, caster: Node3D = null,
		high_tier := false, feel: SkillFeelFx = null, tier := 0) -> void:
	var fx := _new_effect(&"gravity_well", high_tier)
	var violet := well_palette if well_palette != null else palette
	fx["origin"] = origin
	fx["radius"] = radius
	fx["palette"] = violet
	fx["caster"] = caster
	fx["feel"] = feel
	fx["tier"] = tier
	var grow := well_high_scale if high_tier else 1.0
	fx["sphere_r"] = well_sphere_radius * grow
	fx["grow"] = grow
	fx["centre"] = Vector3.UP * well_height * grow
	fx["impact"] = null
	fx["burst"] = false
	var circle := _make_circle(origin, radius, violet)
	circle.scale = Vector3.ONE
	ShaderParams.set_param(circle, &"rim_color", well_circle_rim)
	ShaderParams.set_param(circle, &"glow_color", well_circle_glow)
	fx["circle"] = circle
	var sing := SingularityFx.new()
	sing.name = "Singularity"
	add_child(sing)
	sing.global_position = origin + (fx.centre as Vector3)
	sing.build(fx.sphere_r, radius, (fx.centre as Vector3).y, high_tier)
	fx["sing"] = sing
	for p in sing.particles():
		fx.particles.append(p)
	fx["debris"] = _make_debris(fx)
	_effects.append(fx)


func _update_gravity_well(fx: Dictionary, delta: float) -> bool:
	var t: float = fx.elapsed
	var sing: SingularityFx = fx.sing
	_shape_well_circle(fx, t)
	_shape_well_sphere(fx, t, delta)
	if fx.debris != null:
		_place_debris(fx, t)
	if not fx.burst and t >= well_burst_end:
		fx.burst = true
		sing.burst()
		var feel: SkillFeelFx = fx.feel
		if feel != null:
			feel.play_impact_shake(int(fx.tier))
			feel.play_flash(&"gravity_well", sing.global_position, int(fx.tier))
		fx.slams.append(_spawn_slam(fx.origin, float(fx.radius) * well_wave_scale, fx.palette, _well_burst_setup))
		var dust := _burst_dust(fx)
		if dust != null:
			fx.particles.append(dust)
	return t < maxf(well_time, well_burst_end + well_dust_hold)


## Size of the sphere at time t, as a part of well_sphere_radius.
func _well_scale(t: float) -> float:
	if t < well_pop_in:
		return 0.0
	if t < well_full:
		var k := (t - well_pop_in) / maxf(well_full - well_pop_in, 0.001)
		return lerpf(well_pop_scale, 1.0, _ease_out_back(k))
	if t < well_squeeze_start:
		return 1.0
	if t < well_squeeze_end:
		var k := (t - well_squeeze_start) / maxf(well_squeeze_end - well_squeeze_start, 0.001)
		return lerpf(1.0, well_squeeze_scale, k * k)
	if t < well_burst_start:
		return well_squeeze_scale
	if t < well_burst_end:
		var k := (t - well_burst_start) / maxf(well_burst_end - well_burst_start, 0.001)
		return lerpf(well_squeeze_scale, well_burst_scale, 1.0 - pow(1.0 - k, 3.0))
	var k := clampf((t - well_burst_end) / maxf(well_pop_out, 0.001), 0.0, 1.0)
	return lerpf(well_burst_scale, 0.0, k * k)


func _ease_out_back(k: float) -> float:
	var c := 1.4
	var u := k - 1.0
	return 1.0 + (c + 1.0) * u * u * u + c * u * u


## Radius of the circle once it has closed round the squeezed sphere.
func _closed_circle_radius(fx: Dictionary) -> float:
	return float(fx.sphere_r) * well_squeeze_scale + well_circle_margin


func _shape_well_circle(fx: Dictionary, t: float) -> void:
	var circle: MeshInstance3D = fx.circle
	var full: float = fx.radius
	var r := full
	var fade := 1.0
	if t < well_full:
		var k := t / maxf(well_full, 0.001)
		r = full * lerpf(well_circle_start_scale, 1.0, 1.0 - pow(1.0 - k, 3.0))
		fade = k
	elif t >= well_squeeze_end:
		var k := clampf((t - well_squeeze_end) / maxf(well_circle_closed - well_squeeze_end, 0.001), 0.0, 1.0)
		r = lerpf(full, minf(_closed_circle_radius(fx), full), k * k * (3.0 - 2.0 * k))
		fade = 1.0 - clampf((t - well_circle_fade) / maxf(well_time - well_circle_fade, 0.001), 0.0, 1.0)
	ShaderParams.set_param(circle, &"radius", r)
	ShaderParams.set_param(circle, &"fade", fade)
	ShaderParams.set_param(circle, &"flicker", _flicker)


func _shape_well_sphere(fx: Dictionary, t: float, delta: float) -> void:
	var sing: SingularityFx = fx.sing
	var s := _well_scale(t)
	sing.flicker = _flicker
	sing.set_body_allowed(s > 0.001)
	sing.body.position = _well_shake(t)
	var appear := clampf((t - well_pop_in) / maxf(well_full - well_pop_in, 0.001), 0.0, 1.0)
	var gather := clampf((t - well_squeeze_start) / maxf(well_squeeze_end - well_squeeze_start, 0.001), 0.0, 1.0)
	var charge := clampf((t - well_squeeze_start) / maxf(well_burst_end - well_squeeze_start, 0.001), 0.0, 1.0)
	sing.advance(t, delta, appear, gather, charge, s, t - well_burst_end)


## Shake of the squeezed sphere, from well_squeeze_end until it bursts.
func _well_shake(t: float) -> Vector3:
	if t < well_squeeze_end or t >= well_burst_start:
		return Vector3.ZERO
	var k := (t - well_squeeze_end) / maxf(well_burst_start - well_squeeze_end, 0.001)
	var amount := well_shake * lerpf(0.6, 1.0, k)
	return Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * amount


## Rubble of the floor under the well, one multimesh instance a piece. Each piece starts in the
## circle as it grows (inner pieces first).
func _make_debris(fx: Dictionary) -> MultiMeshInstance3D:
	var count := well_high_debris_count if fx.high_tier else well_debris_count
	if count <= 0 or not ParticleBudget.has_room(get_tree(), count, true):
		return null
	var floor_color := floor_color_at(fx.origin)
	var radius: float = fx.radius
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = count
	var grow: float = fx.grow
	var sphere_r: float = fx.sphere_r
	var centre_y: float = (fx.centre as Vector3).y
	var reach := maxf(radius, sphere_r * 4.0) + well_debris_size_max * grow * 2.0
	var top := centre_y + sphere_r * 2.0 + well_debris_size_max * grow * 2.0
	mm.custom_aabb = AABB(Vector3(-reach, -1.0, -reach), Vector3(reach * 2.0, top + 1.0, reach * 2.0))
	var node := MultiMeshInstance3D.new()
	node.name = "GravityDebris"
	node.multimesh = mm
	node.material_override = block_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = fx.origin
	var dark := floor_color.darkened(block_dark)
	var light := floor_color.lightened(block_light)
	var pieces: Array[Dictionary] = []
	for i in count:
		var spot := sqrt((float(i) + 0.5) / float(count))
		var spawn := spot * well_full * 0.8
		var circle_r := radius * lerpf(well_circle_start_scale, 1.0, spot) * 0.92
		var angle := float(i) * 2.39996 + randf_range(-0.3, 0.3)
		var ground := Vector3(cos(angle), 0.0, sin(angle)) * circle_r * spot
		var hang := Vector3(ground.x, maxf(centre_y + randf_range(-sphere_r, sphere_r), 0.5), ground.z)
		var off := hang - Vector3.UP * centre_y
		if off.length() < sphere_r * well_debris_clear:
			var side := Vector3(cos(angle), 0.0, sin(angle))
			off = (off if off.length() > 0.05 else side).normalized() * sphere_r * well_debris_clear
			hang = Vector3(off.x, maxf(centre_y + off.y, 0.5), off.z)
		pieces.append({
			"spawn": spawn,
			"ground": Vector3(hang.x, 0.0, hang.z),
			"hang": hang,
			"phase": randf() * TAU,
			"size": randf_range(well_debris_size_min, well_debris_size_max) * grow,
			"rot": Basis(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized(),
				randf() * TAU),
			"tumble": Vector3(randf_range(-1.0, 1.0), 1.0, randf_range(-1.0, 1.0)).normalized(),
			"swallow": randf_range(well_swallow_first, well_swallow_last),
			"omega": randf_range(well_spiral_turn_min, well_spiral_turn_max),
		})
		mm.set_instance_color(i, dark.lerp(light, randf()))
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), ground))
	fx["pieces"] = pieces
	return node


func _place_debris(fx: Dictionary, t: float) -> void:
	var mm: MultiMesh = (fx.debris as MultiMeshInstance3D).multimesh
	var pieces: Array = fx.pieces
	for i in pieces.size():
		mm.set_instance_transform(i, _piece_transform(fx, pieces[i], t))


## Where piece p is at time t: rising off the floor, then spiralling in to the sphere's centre on a
## curved path, slowly at first and faster and faster, shrinking away as it is swallowed.
func _piece_transform(fx: Dictionary, p: Dictionary, t: float) -> Transform3D:
	var size: float = p.size
	var rot: Basis = p.rot
	var ground: Vector3 = p.ground
	var hang: Vector3 = p.hang
	if t < p.spawn:
		return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), ground)
	if t < well_full:
		var k := clampf((t - p.spawn) / maxf(well_full - p.spawn, 0.001), 0.0, 1.0)
		var rise := ground.lerp(hang, 1.0 - pow(1.0 - k, 3.0))
		return Transform3D(rot.scaled(Vector3.ONE * size), rise)
	var centre: Vector3 = fx.centre
	var from_centre := hang - centre
	var swallow: float = p.swallow
	var bob := sin((t - well_full) * well_hover_rate * TAU + float(p.phase)) * well_hover_bob \
		* minf((t - well_full) / 0.3, 1.0)
	var offset := SingularityFx.spiral(Vector2(from_centre.x, from_centre.z).length(),
		atan2(from_centre.z, from_centre.x), from_centre.y, p.omega, well_full, swallow, t, bob)
	var q := SingularityFx.swallow_q(well_full, swallow, t)
	var piece_size := size * (1.0 - smoothstep(0.7, 1.0, q))
	var turned := rot.rotated(p.tumble, (t - well_full) * well_hover_turn * (1.0 + 4.0 * q))
	return Transform3D(turned.scaled(Vector3.ONE * maxf(piece_size, 0.001)), centre + offset)


## Impact frame: a white screen with a ring of sharp black spikes and ink rays bursting from
## fx.impact_at (a hole fx.impact_size metres wide stays white there), the shapes drawn in black
## over it, and the caster's meshes too; the nodes in hide are hidden under the white. It lasts
## from fx.impact_start to fx.impact_end. Skipped when flashing is reduced.
## One frame at a time: a frame still on ends first. Otherwise this one would save that frame's
## black overlay as what the caster had before, and hand it back for good.
func _start_impact(fx: Dictionary, shapes: Array, hide: Array) -> void:
	if _flicker <= 0.0:
		return
	for other in _effects:
		if other.get("impact") != null:
			_end_impact(other)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var screen := MeshInstance3D.new()
	screen.name = "ImpactScreen"
	screen.mesh = quad
	screen.material_override = impact_screen_material
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The quad is moved onto the view by its shader, so it must never be culled where it stands.
	screen.extra_cull_margin = 16384.0
	add_child(screen)
	screen.global_position = fx.impact_at
	fx.impact = screen
	ShaderParams.set_param(screen, &"seed", randf() * 100.0)
	_aim_impact(fx, fx.elapsed)
	var saved: Array = fx.saved
	for node: Node3D in hide:
		if node != null and is_instance_valid(node):
			saved.append([node, &"visible", node.visible])
			node.visible = false
	for shape: GeometryInstance3D in shapes:
		if shape != null and is_instance_valid(shape):
			saved.append([shape, &"material_override", shape.material_override])
			shape.material_override = shape.get_meta(&"impact_material", impact_silhouette_material)
	var caster: Node3D = fx.get("caster")
	if caster != null and is_instance_valid(caster):
		# Cut at the caster's floor: a sword driven into it shows only what sticks out.
		var silhouette := impact_silhouette_material.duplicate() as Material
		if silhouette is ShaderMaterial:
			(silhouette as ShaderMaterial).set_shader_parameter(&"floor_y", caster.global_position.y)
		for node: Node in HitReactionManager.body_meshes(caster):
			if not node is MeshInstance3D:
				continue
			var mesh := node as MeshInstance3D
			saved.append([mesh, &"material_overlay", mesh.material_overlay])
			mesh.material_overlay = silhouette


## Puts the start of the ink rays on fx.impact_at as the camera sees it and shoots them out over
## the frame: most of the way in its first third.
func _aim_impact(fx: Dictionary, t: float) -> void:
	var screen: MeshInstance3D = fx.impact
	var start: float = fx.impact_start
	var k := clampf((t - start) / maxf(float(fx.impact_end) - start, 0.001), 0.0, 1.0)
	ShaderParams.set_param(screen, &"grow", 1.0 - pow(1.0 - k, 3.0))
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var at: Vector3 = fx.impact_at
	if camera.is_position_behind(at):
		return
	var size := get_viewport().get_visible_rect().size
	var centre := camera.unproject_position(at)
	var side := camera.unproject_position(at + camera.global_basis.x * float(fx.impact_size))
	ShaderParams.set_param(screen, &"burst_center", centre / size)
	ShaderParams.set_param(screen, &"inner_radius", centre.distance_to(side) / maxf(size.y, 1.0))


## Runs the impact frame of fx at time t: starts it, aims it, and ends it at fx.impact_end.
func _run_impact(fx: Dictionary, t: float, shapes: Array, hide: Array) -> void:
	if not fx.impact_done and t >= float(fx.impact_start):
		fx.impact_done = true
		_start_impact(fx, shapes, hide)
	if fx.impact != null and t >= float(fx.impact_end):
		_end_impact(fx)
	if fx.impact != null:
		_aim_impact(fx, t)


func _end_impact(fx: Dictionary) -> void:
	for entry: Array in fx.saved:
		if is_instance_valid(entry[0]):
			(entry[0] as Object).set(entry[1], entry[2])
	(fx.saved as Array).clear()
	if fx.impact != null and is_instance_valid(fx.impact):
		(fx.impact as Node).queue_free()
	fx.impact = null


## Big dust clouds rolling out from the cast point to near the edge of the circle at its fullest,
## growing and thinning out, in the floor's colour.
func _burst_dust(fx: Dictionary) -> CPUParticles3D:
	var count := well_dust_count
	if count <= 0 or not ParticleBudget.has_room(get_tree(), count, true):
		return null
	var radius: float = fx.radius
	var p := CPUParticles3D.new()
	p.name = "BurstDust"
	p.amount = count
	p.lifetime = well_dust_hold
	p.one_shot = true
	p.explosiveness = 1.0
	# Local: the dust shader billboards round the particle position, which the Compatibility
	# renderer only gets right in the emitter's own space. The emitter never moves.
	p.local_coords = true
	var quad := QuadMesh.new()
	quad.material = well_dust_material
	p.mesh = quad
	var start := radius * 0.15
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in count:
		var angle := (float(i) + randf_range(-0.3, 0.3)) / float(count) * TAU
		var out := Vector3(cos(angle), 0.0, sin(angle))
		points.append(out * start)
		normals.append(out)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	p.emission_points = points
	p.emission_normals = normals
	p.direction = Vector3(0.0, 0.0, 1.0)
	p.spread = 0.0
	# Slowed to a stop well_dust_roll seconds in, at well_dust_reach of the radius.
	var roll := maxf(well_dust_roll, 0.05)
	var distance := maxf(radius * well_dust_reach - start, 0.0)
	var speed := 2.0 * distance / roll
	p.initial_velocity_min = speed * 0.85
	p.initial_velocity_max = speed
	p.damping_min = speed / roll
	p.damping_max = speed / roll
	p.gravity = Vector3(0.0, 0.4, 0.0)
	p.angle_max = 360.0
	p.angular_velocity_min = -12.0
	p.angular_velocity_max = 12.0
	var size := radius * well_dust_size
	p.scale_amount_min = size * 0.8
	p.scale_amount_max = size
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.6))
	grow.add_point(Vector2(0.3, 0.85))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var tint := floor_color_at(fx.origin).lightened(well_dust_light)
	var ramp := Gradient.new()
	# Fully there from the first frame of the burst, thinning out after.
	ramp.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(tint, well_dust_alpha), Color(tint, well_dust_alpha * 0.6),
		Color(tint, 0.0)])
	p.color_ramp = ramp
	add_child(p)
	p.global_position = (fx.origin as Vector3) + Vector3.UP * size * 0.3
	p.emitting = true
	return p


## The explosion as the sphere pops out: the slam's flash and its pressure wave rushing out on the
## floor to the full circle, no cracks.
func _well_burst_setup(s: BossSlam) -> void:
	s.show_cracks = false
	s.show_dust = false
	s.show_rocks = false
	s.flash_diameter = well_flash_diameter
	s.total_lifetime = well_wave_lifetime
	s.air_linger_time = shockwave_linger
#endregion


#region Slams
## Only the slam's air rush, out to radius round origin: the high-tier Whirlwind's push.
func play_shockwave(origin: Vector3, radius: float, palette: SkillPalette) -> void:
	var fx := _new_effect(&"shockwave", true)
	fx.slams.append(_spawn_slam(origin, radius, palette, _air_only))
	_effects.append(fx)


## A slam at origin in the palette's colours; setup changes its exports before it plays.
func _spawn_slam(origin: Vector3, radius: float, palette: SkillPalette, setup: Callable) -> BossSlam:
	var slam := SLAM_SCENE.instantiate() as BossSlam
	if setup.is_valid():
		setup.call(slam)
	add_child(slam)
	slam.apply_palette(palette)
	slam.play(origin, radius, false, _flicker)
	return slam


func _advance_slams(fx: Dictionary, delta: float) -> bool:
	var playing := false
	for slam: BossSlam in fx.slams:
		if not slam.is_playing():
			continue
		slam.advance(delta)
		if slam.wants_rocks():
			slam.start_rocks(ParticleBudget.has_room(get_tree(), slam.get_rock_budget_cost(), true))
		if slam.wants_dust():
			slam.start_dust(ParticleBudget.has_room(get_tree(), slam.get_dust_budget_cost(), true))
		playing = playing or slam.is_playing()
	return playing
#endregion


func _new_effect(kind: StringName, high_tier: bool) -> Dictionary:
	var slams: Array[BossSlam] = []
	var particles: Array[CPUParticles3D] = []
	return {"kind": kind, "high_tier": high_tier, "elapsed": 0.0, "spin": 0.0, "slams": slams,
		"particles": particles}


func _process(delta: float) -> void:
	_sprites.advance(delta)
	# Backwards, so remove_at never skips an effect.
	for i in range(_effects.size() - 1, -1, -1):
		var fx := _effects[i]
		fx.elapsed += delta
		var alive := false
		match fx.kind:
			&"vortex_pull":
				alive = _update_vortex_pull(fx, delta)
			&"gravity_well":
				alive = _update_gravity_well(fx, delta)
			&"sky_blade":
				alive = _update_sky_blade(fx)
			&"blade_rain":
				alive = _update_blade_rain(fx, delta)
			&"triple_dash":
				alive = _update_triple_dash(fx)
		alive = _advance_slams(fx, delta) or alive
		for p: CPUParticles3D in fx.particles:
			alive = alive or p.emitting
		if not alive:
			_free_effect(fx)
			_effects.remove_at(i)


## Removes every effect of that kind at once, as when its cast is cut short.
## Removes every effect of kind at once, except those already keep_after seconds old (a cut cast
## that no longer takes the skill's effect away, SkillRunner.keep_after).
func cancel(kind: StringName, keep_after := INF) -> void:
	for i in range(_effects.size() - 1, -1, -1):
		if _effects[i].kind == kind and float(_effects[i].elapsed) < keep_after:
			_free_effect(_effects[i])
			_effects.remove_at(i)


## Ends every impact frame on screen now, as when the game is paused under a cutscene and
## _process would never reach their end. The impact frames still to come are dropped too: once the
## cutscene lets the game run again (the Hazard exit opens on the arena) they would start over it
## and paint the commander black where it was moved to.
func end_impacts() -> void:
	for fx in _effects:
		if fx.get("impact") != null:
			_end_impact(fx)
		if fx.has("impact_done"):
			fx.impact_done = true


## Removes every effect at once, at the start of a run.
func clear() -> void:
	for fx in _effects:
		_free_effect(fx)
	_effects.clear()
	_sprites.clear()


func _free_effect(fx: Dictionary) -> void:
	var nodes: Array = []
	nodes.append_array(fx.slams)
	nodes.append_array(fx.particles)
	if fx.get("impact") != null:
		_end_impact(fx)
	for blade: Dictionary in fx.get("blades", []):
		nodes.append(blade.mesh)
	for sword: Dictionary in fx.get("swords", []):
		nodes.append(sword.mesh)
		nodes.append(sword.trail)
	nodes.append_array(fx.get("scars", []))
	for slash: Dictionary in fx.get("slashes", []):
		nodes.append(slash.mesh)
	nodes.append_array(fx.get("ghosts", []))
	for key in [&"big", &"rune", &"summon", &"trail", &"pool"]:
		if fx.get(key) != null:
			nodes.append(fx[key])
	for key in [&"circle", &"dome", &"sphere", &"debris", &"sing"]:
		if fx.get(key) != null:
			nodes.append(fx[key])
	for node: Node in nodes:
		if is_instance_valid(node):
			node.queue_free()


## Live particles of the effects: emitting streaks and blocks, the slams' rocks and dust, and rubble.
func active_particles() -> int:
	var total := 0
	for fx in _effects:
		for p: CPUParticles3D in fx.particles:
			if p.emitting:
				total += p.amount
		for slam: BossSlam in fx.slams:
			total += slam.active_particles()
		if fx.get("debris") != null:
			total += (fx.debris as MultiMeshInstance3D).multimesh.instance_count
	return total


## Effects still on screen, fading ones included. For tests.
func get_active_count(kind: StringName = &"") -> int:
	if kind == &"":
		return _effects.size()
	return _effects.filter(func(fx: Dictionary) -> bool: return fx.kind == kind).size()


## The newest effect of that kind, empty when there is none. For tests.
func get_effect(kind: StringName) -> Dictionary:
	for i in range(_effects.size() - 1, -1, -1):
		if _effects[i].kind == kind:
			return _effects[i]
	return {}
