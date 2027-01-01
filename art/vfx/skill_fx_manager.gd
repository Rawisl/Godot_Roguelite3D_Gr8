class_name SkillFxManager
extends Node
## Visuals for the commander's active skills, one effect per EventBus.skill_cast:
## - Whirlwind: one sweep of the sword, a ring-shaped trail a little inside the skill radius that
##   follows the commander's sword for one quick full turn, closing into a ring as the turn ends,
##   and fades; sparks fly in from the edge. The
##   high tier is wider and sends the slam's air rush out when the turn ends
## - Sword Wave: a wide shallow crescent drawn like one Whirlwind sweep, a bright blade with a
##   trail fading behind it and sparks streaming back from the blade; it flies from the commander
##   along its aim a little past its range, and stops early at a wall. The high tier flies farther
##   and throws a second, upright crescent a moment later on the same path (a plus sign)
## - Firebomb: a bomb arcs from the commander to the cast point, then the burn area and its
##   embers stay for the burn time. The high tier's burn area is wider
## - Tempest Blade: the Whirlwind sweep turns once (low tier) or twice (high tier) and 30 degrees
##   more, throwing Sword Waves out from its ring at even steps of the turn
## What skill_cast carries: origin is the commander's position for Whirlwind and Sword Wave and
## the landing point for Firebomb; radius is the Whirlwind radius and the Firebomb burn radius.
## Sword Wave takes its direction from the commander's aim_dir.
## Other sizes come from the skill's SkillData in data/skills/ when it has the value, otherwise
## from the fallbacks here. Runs on game time: follows x2 / x3 and holds while paused.
## The skills that slash (Whirlwind, Sword Wave, Blade Tempest, Sky Blade, Triple Dash, Blade Rain, Phantom Echo) look
## like the sword in hand: one with an element cuts them with its own cuts and bits (SkillRing, SkillWave) in its own
## colours (SwordFx.skill_palette); the plain sword leaves them silver (palette), as the other skills always are.
## Only their looks: what a skill does stays the same whichever sword is held.
## Whirlwind and Sword Wave lie flat; when the camera looks at one flatter than min_view_angle it
## tilts up towards the camera, each at most its own max tilt. Sword Wave also rises so no corner
## dips into the floor. Whirlwind sits at the middle of the commander and turns about its centre
## only a few degrees, little enough that its edge never reaches the floor.
## Blade Tempest: the Whirlwind sweep turns once (twice on the high tier) and throws its own Sword
## Waves from the ring edge (play_tempest_blade), with the turns and waves of BladeTempestSkill, whose
## hits land with them. play_blade_tempest still draws the old channelled spin for tools.
## Ground Pound, Vortex Pull, Gravity Well, Sky Blade, Triple Dash and Blade Rain are drawn by a
## SkillAreaFx made as a child here, in the same palette. Blade Rain chases the mouse
## cursor on the floor, on a phone an enemy they pick themselves (_rain_aim);
## EventBus.skill_release_requested would send its swords off early. Triple
## Dash aims each dash where the commander aims. Sky Blade's blades set off from the commander's
## sword when its first cut ends (get_sky_blade_cut_time), not at the cast. Nothing is added to the commander scene. A
## gathering skill cut during its cast (EventBus.skill_cast_interrupted) loses its effect at once.
## The manager is in the skill_fx group: Blade Rain's skill logic reads its swords from area_fx().

const PARTICLE_MATERIAL := preload("res://art/materials/skill_fx_particle.tres")
const COMMANDER := preload("res://entities/commander/commander.gd")
const SKILL_DIR := "res://data/skills/%s.tres"
const LEAP_SLAM: SkillData = preload("res://data/allies/skills/leap_slam.tres")
const METEOR: SkillData = preload("res://data/allies/skills/element_meteor.tres")
## Points along the crescent where Sword Wave sparks start.
const WAVE_SPARK_POINTS := 12
## How far across the arc the spark points reach, as a part of its half width.
const WAVE_SPARK_SPAN := 0.9
## The effect of each skill that draws itself from its logic node.
var _cast_fx := {
	&"spirit_talisman": SpiritTalismanFx,
	&"nine_tails": NineTailsFx,
	&"soul_lantern": SoulLanternFx,
	&"blood_pact": BloodPactFx,
	&"eclipse": EclipseFx,
	&"spirit_line": SpiritLineFx,
	&"mirror_array": MirrorArrayFx,
	&"ice_lotus": IceLotusFx,
	&"chain_bolt": ChainBoltFx,
	&"star_shower": StarShowerFx,
	&"after_image": AfterImageFx,
	&"moon_beat": MoonBeatFx,
	&"star_chart": StarChartFx,
}
## The ones whose setup also takes the radius of the cast.
const SIZED_FX: Array[StringName] = [&"spirit_talisman", &"blood_pact", &"eclipse"]
## skill_cast comes before the commander marks itself as using the skill, so its swing is not
## checked for this long after the cast.
const SWING_GRACE := 0.05
## Rounds of tilt-then-lift; each round works the tilt out again from the last lifted spot.
const TILT_PASSES := 6

@export_group("Palette")
## Colours of the skills that do not slash, and of those that do while the sword in hand has no element.
@export var palette: SkillPalette = preload("res://art/materials/palettes/skill_palette.tres")

@export_group("Whirlwind")
## Trail shape is tuned in this material, its colours come from palette;
## radius, sweep, fade and flicker are set per sweep.
@export var whirlwind_material: ShaderMaterial = preload("res://art/materials/skill_whirlwind.tres")
## Height of the blades above the floor: the middle of the commander (its capsule centre).
@export var whirlwind_height := 0.9
## The most the blades tilt towards a low camera, in degrees (see min_view_angle). The disc turns
## about its centre, so its edge moves about radius x sin(this) up or down; keep that under
## whirlwind_height so it never cuts into the floor.
@export_range(0.0, 90.0) var whirlwind_max_tilt := 5.0
## Sparks thrown in from the edge, how long they live, and their speed in metres per second.
@export var whirlwind_spark_count := 15
@export var whirlwind_spark_lifetime := 0.18
@export var whirlwind_spark_speed_min := 0.8
@export var whirlwind_spark_speed_max := 1.6
## How much the sparks swirl along the spin instead of flying straight at the commander, 0..1.
@export var whirlwind_spark_swirl := 0.6
## The sweeps, one value per sweep in each list (the shorter list sets how many): seconds after
## the cast it starts, where the sword is at that moment, and its size as a part of the skill
## radius.
@export var whirlwind_sweep_delays := PackedFloat32Array([0.0])
@export var whirlwind_sweep_scales := PackedFloat32Array([1.0])
## Whirlwind turns once and fades. Its ring is this many metres inside the skill radius of its tier;
## the high tier's air rush runs out over the whole skill radius when the turn ends.
## These and the swing time default to WhirlwindSkill's, whose high tier pushes enemies out of the
## air rush: change them there.
@export var whirlwind_shrink := WhirlwindSkill.SHRINK
## Degrees over which the Whirlwind trail closes into an even ring as its turn ends, so the end
## of the trail meets the head where the turn started.
@export var whirlwind_ring_close := 90.0
## Seconds a new sweep takes to grow to full size, and the size it starts at as a part of it.
@export var whirlwind_form_time := 0.15
@export var whirlwind_start_scale := 0.35
## Seconds the sweeps take to fade once the commander's swing ends; the high tier's shockwave
## plays when they are gone, as WhirlwindSkill's air rush hits. Change it there.
@export var whirlwind_fade_time := WhirlwindSkill.SPIN_FADE
## Without a sword to follow (or a commander to say when the swing ends): how long the swing
## lasts (Whirlwind turns once in it) and how fast the Blade Tempest channel turns, clockwise
## seen from above, in degrees per second.
@export var whirlwind_swing_time := WhirlwindSkill.SWING_TIME
@export var whirlwind_spin_speed := 1800.0
## Metres along the sword from the hand to the point the sweeps follow.
@export var whirlwind_blade_reach := 1.0

@export_group("Sky Blade cross")
## The high tier's third hit, SkyBladeSkill.WAVE_DELAY after the first blade lands: a glowing arch
## stands up out of each of the two cuts the blades left in the floor, so the two cross in an X. Each
## grows from its cut to sky_cross_height metres over sky_cross_rise seconds, stays until
## sky_cross_life seconds and fades over the last sky_cross_fade. The light, brightest on the cut,
## and the haze above it are tuned in the material.
@export var sky_cross_material: ShaderMaterial = preload("res://art/materials/skill_sky_cross.tres")
@export var sky_cross_height := 3.0
@export var sky_cross_rise := 0.25
@export var sky_cross_life := 0.8
@export var sky_cross_fade := 0.35

@export_group("Sword Wave")
@export var wave_material: ShaderMaterial = preload("res://art/materials/skill_sword_wave.tres")
## The most the wave tilts towards a low camera, in degrees, even when the camera looks up at it.
@export_range(0.0, 90.0) var wave_max_tilt := 45.0
## Used while data/skills/sword_wave.tres has no width or range, or GameConfig no speed.
@export var fallback_wave_width := 3.0
@export var fallback_wave_distance := 4.0
@export var fallback_wave_speed := 20.0
## High tier: seconds after the flat blade that the upright one leaves, time for the commander's
## second, overhead chop.
@export var wave_cross_delay := SwordWaveSkill.CROSS_DELAY
## Every wave flies this many metres past the range of its tier. These three default to
## SwordWaveSkill's, whose hit box and second strike follow them: change them there.
@export var wave_extra_distance := SwordWaveSkill.EXTRA_DISTANCE
## The wave appears this far in front of the commander.
@export var wave_start_offset := SwordWaveSkill.START_OFFSET
## Height of the wave above the floor.
@export var wave_height := 0.6
## The wave stops where a ray at this height hits something on these layers (1 = world).
@export_flags_3d_physics var wave_stop_mask := 1
## Sparks per metre of wave width, and how long and how fast they fly back from the wave.
@export var wave_spark_density := 6.0
@export var wave_spark_lifetime := 0.25
@export var wave_spark_speed_min := 2.0
@export var wave_spark_speed_max := 4.5

@export_group("Blade Tempest")
## Seconds the sweeps take to fade when the channel is cut short.
@export var channel_cut_time := 0.15
## Used while data/skills/blade_tempest.tres has no such value.
@export var fallback_tempest_radius := 3.0
@export var fallback_tempest_duration := 3.0
## Seconds between two bursts of sparks while the channel runs.
@export var tempest_spark_gap := 0.5
## Tempest Blade: seconds per turn, turns on the high tier (the low tier turns once), and degrees
## it sweeps on past the last full turn. These and the wave counts default to BladeTempestSkill's,
## whose hits land with the drawn turns and waves: change them there.
@export var tempest_turn_time := BladeTempestSkill.TURN_TIME
## Seconds per turn on the high tier, close to a Whirlwind swing so its two turns take about as
## long as the low tier's one.
@export var tempest_high_turn_time := BladeTempestSkill.HIGH_TURN_TIME
@export var tempest_high_turns := BladeTempestSkill.HIGH_TURNS
@export var tempest_overshoot := BladeTempestSkill.OVERSHOOT
## Sword Waves thrown per turn on each tier, at even steps; the second turn's sit between the first's.
@export var tempest_waves := BladeTempestSkill.WAVES
@export var tempest_high_waves := BladeTempestSkill.HIGH_WAVES
## Degrees over which the trail closes into a full ring as the sweep comes round past a full turn.
@export var tempest_ring_close := 120.0

@export_group("Firebomb")
@export var fire_material: ShaderMaterial = preload("res://art/materials/skill_fire_zone.tres")
@export var bomb_material: Material = preload("res://art/materials/skill_firebomb.tres")
## Used while data/skills/firebomb.tres has no duration.
@export var fallback_burn_time := 4.0
## Seconds the bomb is in the air, and how high its arc goes.
@export var throw_time := 0.3
@export var throw_height := 2.0
@export var bomb_radius := 0.18
## Height of the commander's hand, where the bomb starts.
@export var hand_height := 1.2
@export var ember_color := Color("#FFB347")
## Embers per square metre of burn area.
@export var ember_density := 2.5

@export_group("Shared")
## Seconds to fade out at the end of every effect. Fades, never blinks.
@export var fade_time := 0.2
## Height above the floor for flat effects.
@export var ground_lift := 0.05
## The flat disc the single tier skills show until they get their own effects.
@export var zone_material: ShaderMaterial = preload("res://art/materials/skill_zone_placeholder.tres")
## Whirlwind and Sword Wave tilt up towards the camera when it looks at them flatter than this
## many degrees, so a low chase camera still sees them. 0 keeps them flat.
@export_range(0.0, 90.0) var min_view_angle := 25.0
## Room outside the radius for the soft edge.
@export var ring_margin := 0.3
## The shared particle limit (ParticleBudget). Over it, dust, embers and sparks are skipped; the
## effects themselves always play.
var particle_budget: int:
	get: return ParticleBudget.limit
	set(value): ParticleBudget.limit = value

var _effects: Array[Dictionary] = []
var _skill_data: Dictionary = {}  # StringName -> SkillData, or null when there is no file
var _commander: Node3D
## The enemy Blade Rain's swords go for by themselves on a phone.
var _rain_mark: Node3D
var _particle_mesh: SphereMesh
var _spark_mesh: SphereMesh
var _flicker := 1.0
var _material_cache: Dictionary[StringName, ShaderMaterial] = {}
var _area: SkillAreaFx
## Hit feedback of the single tier skills (light flash, shake, bolt).
var _feel: SkillFeelFx
var _wind: WindStepFx
var _torrent: TorrentFx
var _mirror: MirrorFoxFx
var _shield: SpiritShieldFx
var _echo: PhantomEchoFx
var _lance: ArcaneLanceFx
var _rupture: CelestialRuptureFx
## The waiting stars of Star Chart, while the skill sits in a slot.
var _motes: StarChartMotesFx
## Pictures of single casts that free themselves when they are over. Untyped: some may be gone already.
var _cast_nodes: Array = []
## Bumped by every Sky Blade cast and every cut one, so a cast waiting for its cut knows it is stale.
var _sky_blade_cast := 0


func _ready() -> void:
	add_to_group(ParticleBudget.GROUP)
	add_to_group(&"skill_fx")
	# A small sphere like the SwordHit dust. Billboard particles draw a black square at the
	# emitter on the Compatibility renderer.
	_particle_mesh = SphereMesh.new()
	_particle_mesh.radius = 0.06
	_particle_mesh.height = 0.12
	_particle_mesh.radial_segments = 6
	_particle_mesh.rings = 3
	var mat := PARTICLE_MATERIAL.duplicate() as StandardMaterial3D
	_particle_mesh.material = mat
	# A long thin sphere, turned along the flight so each spark leaves a streak.
	_spark_mesh = SphereMesh.new()
	_spark_mesh.radius = 0.03
	_spark_mesh.height = 0.3
	_spark_mesh.radial_segments = 6
	_spark_mesh.rings = 3
	_spark_mesh.material = mat
	_set_reduce_flash(GameState.get_setting(&"reduce_flash", false) == true)
	_area = SkillAreaFx.new()
	_area.name = "SkillAreaFx"
	add_child(_area)
	_feel = SkillFeelFx.new()
	_feel.name = "SkillFeelFx"
	add_child(_feel)
	_wind = WindStepFx.new()
	_wind.name = "WindStepFx"
	add_child(_wind)
	_wind.setup(_feel)
	_torrent = TorrentFx.new()
	_torrent.name = "TorrentFx"
	add_child(_torrent)
	_torrent.setup(_feel)
	_mirror = MirrorFoxFx.new()
	_mirror.name = "MirrorFoxFx"
	add_child(_mirror)
	_mirror.setup(_feel)
	_shield = SpiritShieldFx.new()
	_shield.name = "SpiritShieldFx"
	add_child(_shield)
	_shield.setup(_feel)
	_echo = PhantomEchoFx.new()
	_echo.name = "PhantomEchoFx"
	add_child(_echo)
	_echo.setup(_feel)
	_lance = ArcaneLanceFx.new()
	_lance.name = "ArcaneLanceFx"
	add_child(_lance)
	_lance.setup(_feel)
	_rupture = CelestialRuptureFx.new()
	_rupture.name = "CelestialRuptureFx"
	add_child(_rupture)
	_rupture.setup(_feel)
	EventBus.star_chart_recorder_changed.connect(_on_star_chart_recorder_changed)
	for recorder in get_tree().get_nodes_in_group(&"star_chart_recorder"):
		_on_star_chart_recorder_changed(recorder)
	EventBus.skill_cast.connect(_on_skill_cast)
	EventBus.ally_skill_cast.connect(_on_ally_skill_cast)
	EventBus.skill_moment.connect(_on_skill_moment)
	EventBus.skill_cast_interrupted.connect(_on_skill_cast_interrupted)
	EventBus.skill_release_requested.connect(_on_skill_release_requested)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.run_started.connect(clear)
	EventBus.commander_died.connect(clear)


## The leap of the Tanker and the meteor of the Mage come down with the slam of Ground Pound.
func _on_skill_moment(skill_id: StringName, moment: StringName, point: Vector3) -> void:
	if skill_id == LEAP_SLAM.id and moment == &"land":
		_area.play_ground_pound(point, LEAP_SLAM.get_value(&"radius", 1), palette, true)
	elif skill_id == METEOR.id and moment in [&"burst", &"burst_ice"]:
		_area.play_ground_pound(point, METEOR.get_value(&"radius", 1), palette, true)


## An ally casts at the low tier. Whatever is made now looks for the ally in the place of the commander, whose sword
## would lend it its colours and its turn.
func _on_ally_skill_cast(caster: Node3D, skill_id: StringName, level: int, dir: Vector3) -> void:
	var own := _get_commander()
	_commander = caster
	match skill_id:
		&"whirlwind":
			play_whirlwind(caster.global_position, _value(skill_id, &"radius", level, 5.0), dir)
			_effects.back()["alone"] = true
		&"sword_wave":
			play_sword_wave(caster.global_position, dir, _value(skill_id, &"width", level, fallback_wave_width),
				wave_distance(_value(skill_id, &"range", level, fallback_wave_distance)), _wave_speed())
		&"spirit_shield":
			_shield.play(caster, roundi(_value(skill_id, &"hits", level, 3.0)), _value(skill_id, &"burst_radius", level, 6.0),
				SpiritShieldSkill.DURATION, SkillRunner.REWARD_CONFIG.tier_of(skill_id))
	_commander = own


func _on_skill_cast(skill_id: StringName, _slot: int, level: int, origin: Vector3, radius: float) -> void:
	var high := _is_high_tier(skill_id)
	match skill_id:
		&"whirlwind":
			play_whirlwind(origin, radius, _aim_dir(), high)
		&"sword_wave":
			play_sword_wave(origin, _aim_dir(),
				_value(skill_id, &"width", level, fallback_wave_width, high),
				wave_distance(_value(skill_id, &"range", level, fallback_wave_distance, high)),
				_wave_speed(), wave_start_offset, high)
		&"firebomb":
			var c := _get_commander()
			var from := c.global_position if c != null else origin
			play_firebomb(from, origin, radius, _value(skill_id, &"duration", level, fallback_burn_time, high), high)
		&"blade_tempest":
			play_tempest_blade(origin, _aim_dir(), level, high)
		&"ground_pound":
			_area.play_ground_pound(origin, radius, palette, high)
		&"vortex_pull":
			_area.play_vortex_pull(origin, radius, palette, high)
		&"gravity_well":
			_area.play_gravity_well(origin, radius, palette, _get_commander(), high, _feel,
				SkillRunner.REWARD_CONFIG.tier_of(skill_id))
		&"sky_blade":
			_play_sky_blade_at_cut(origin, radius, high)
		&"triple_dash":
			_area.play_triple_dash(origin, _aim_dir(), slash_palette(), _get_commander(), high,
				_commander_aim.bind(origin.y), _value(skill_id, &"reach", level, -1.0, high),
				_value(skill_id, &"cone", level, -1.0, high), held_sword())
		&"blade_rain":
			_area.play_blade_rain(origin, radius, slash_palette(), _rain_aim.bind(origin.y),
				_get_commander(), high, _sword_effects())
		&"lightning_strike":
			play_zone(origin, radius, 0.5)
			_feel.play_bolt(skill_id, origin, SkillRunner.REWARD_CONFIG.tier_of(skill_id))
		&"spirit_shield":
			_shield.play(_get_commander(), roundi(_value(skill_id, &"hits", level, 3.0)),
					_value(skill_id, &"burst_radius", level, 6.0), SpiritShieldSkill.DURATION,
					SkillRunner.REWARD_CONFIG.tier_of(skill_id))
		&"phantom_echo":
			_echo.play(_get_commander(), _value(skill_id, &"duration", level, 8.0))
		&"celestial_rupture":
			_rupture.play(origin, radius, CelestialRuptureSkill.DELAY, SkillRunner.REWARD_CONFIG.tier_of(skill_id))
		&"arcane_lance":
			_lance.play(_get_commander(), SkillRunner.REWARD_CONFIG.tier_of(skill_id), _value(skill_id, &"range", level, 12.0))
		&"mirror_fox":
			_mirror.play(origin, radius, MirrorFoxSkill.DURATION, SkillRunner.REWARD_CONFIG.tier_of(skill_id))
		&"torrent":
			_torrent.play(origin, radius, _value(skill_id, &"pool_time", level, 2.0),
					SkillRunner.REWARD_CONFIG.tier_of(skill_id))
		&"fox_fire":
			_play_fox_fire(skill_id)
		_:
			if _cast_fx.has(skill_id):
				_play_cast_fx(skill_id, radius)


## The orbs of Fox Fire, drawn from the skill the runner has just spawned beside the commander.
func _play_fox_fire(skill_id: StringName) -> void:
	var c := _get_commander()
	var skill := _newest_fox_fire(c)
	if skill == null:
		return
	var fx := FoxFireFx.new()
	fx.name = "FoxFireFx"
	_add_cast_node(fx)
	fx.setup(skill, _feel, SkillRunner.REWARD_CONFIG.tier_of(skill_id), _flicker)


## The latest FoxFireSkill beside the commander that has no effect yet. An older one may still be on
## the field (waiting orbs), so it cannot be found by name.
func _newest_fox_fire(c: Node3D) -> FoxFireSkill:
	if c == null or c.get_parent() == null:
		return null
	var siblings := c.get_parent().get_children()
	siblings.reverse()
	for node in siblings:
		if node is FoxFireSkill and not node.has_meta(&"fox_fire_fx"):
			node.set_meta(&"fox_fire_fx", true)
			return node
	return null


## The effect of _cast_fx for skill_id, drawn from the skill the runner has just spawned.
func _play_cast_fx(skill_id: StringName, radius: float) -> void:
	var skill := _newest_cast(_get_commander(), skill_id)
	if skill == null:
		return
	var fx: Node = _cast_fx[skill_id].new()
	fx.name = String(skill_id).to_pascal_case() + "Fx"
	_add_cast_node(fx)
	var args: Array = [skill, _feel, SkillRunner.REWARD_CONFIG.tier_of(skill_id)]
	if skill_id in SIZED_FX:
		args.append(radius)
	args.append(_flicker)
	fx.callv(&"setup", args)


## Keeps the picture of one cast, so clear() can take it away. The ones that freed themselves are dropped.
func _add_cast_node(fx: Node) -> void:
	_cast_nodes = _cast_nodes.filter(func(node: Variant) -> bool: return is_instance_valid(node))
	_cast_nodes.append(fx)
	add_child(fx)


## The waiting stars of Star Chart: drawn for as long as the recorder lives, one node for all of them.
func _on_star_chart_recorder_changed(recorder: Node) -> void:
	if is_instance_valid(_motes):
		_motes.queue_free()
		_motes = null
	var held := recorder as StarChartRecorder
	if held == null or held.is_queued_for_deletion():
		return
	_motes = StarChartMotesFx.new()
	_motes.name = "StarChartMotesFx"
	add_child(_motes)
	_motes.setup(held, _flicker)


## The latest skill node of skill_id beside the commander that no effect has claimed yet; it is marked as
## claimed so the next cast finds its own.
func _newest_cast(c: Node3D, skill_id: StringName) -> TimedSkill:
	if c == null or c.get_parent() == null:
		return null
	var siblings := c.get_parent().get_children()
	siblings.reverse()
	for node in siblings:
		var skill := node as TimedSkill
		if skill == null or skill.data == null or skill.data.id != skill_id or skill.has_meta(&"fx_claimed"):
			continue
		skill.set_meta(&"fx_claimed", true)
		return skill
	return null


## True when the commander's SkillRunner shows skill_id at its high rarity tier.
func _is_high_tier(skill_id: StringName) -> bool:
	var c := _get_commander()
	var runner: Variant = c.get(&"skill_runner") if c != null else null
	return runner != null and runner.has_method(&"is_high_tier") and runner.is_high_tier(skill_id)


## A gathering skill cut during its cast: its effect goes at once.
## A skill cut after its SkillRunner.keep_after mark keeps its effect; Blade Rain's small swords fly
## on (SkillAreaFx.cut_blade_rain).
func _on_skill_cast_interrupted(skill_id: StringName) -> void:
	if skill_id == &"sky_blade":
		_sky_blade_cast += 1
	if skill_id == &"blade_rain":
		_area.cut_blade_rain(_get_commander())
		return
	if skill_id == &"blade_tempest":
		_cut_tempest()
		return
	var keep := SkillRunner.keep_after(skill_id, _is_high_tier(skill_id))
	_area.cancel(skill_id, keep)


## Furthest the sword may be from the top of the leap at the cut for the blades to leave from it, in metres.
const SKY_SWORD_TOLERANCE := 2.5


## Waits for the commander's first cut, then drops the blades from its sword onto origin. A newer
## cast or a cut cast in the meantime drops this one.
func _play_sky_blade_at_cut(origin: Vector3, radius: float, high_tier := false) -> void:
	_sky_blade_cast += 1
	var cast_id := _sky_blade_cast
	var c := _get_commander()
	var cut := SkyBladeSkill.DEFAULT_CUT
	if c != null and c.has_method(&"get_sky_blade_cut_time"):
		cut = float(c.call(&"get_sky_blade_cut_time"))
	await TimeManager.wait_game(cut)
	if cast_id != _sky_blade_cast or not is_inside_tree():
		return
	c = _get_commander()
	var caster_at := c.global_position if c != null else Vector3.INF
	var sword_at: Vector3 = c.call(&"get_sword_middle") if c != null and c.has_method(&"get_sword_middle") else Vector3.INF
	# A model that has not reached the top of its leap (it lags the clip) would send the blades from
	# beside the body: they leave from the top of the leap instead.
	var top: Vector3 = c.call(&"get_sky_blade_top") if c != null and c.has_method(&"get_sky_blade_top") else Vector3.INF
	if top != Vector3.INF and (sword_at == Vector3.INF or sword_at.distance_to(top) > SKY_SWORD_TOLERANCE):
		sword_at = top
	# The blades land where the leaping model cuts down, like SkyBladeSkill's hits.
	var strike: Vector3 = c.call(&"get_sky_blade_strike_point") if c != null and c.has_method(&"get_sky_blade_strike_point") else Vector3.INF
	if strike != Vector3.INF:
		origin = strike
	_area.play_sky_blade(origin, radius, slash_palette(), high_tier, caster_at, sword_at, held_sword())
	if not high_tier:
		return
	await TimeManager.wait_game(SkyBladeSkill.FALL_TIME + SkyBladeSkill.WAVE_DELAY)
	if cast_id != _sky_blade_cast or not is_inside_tree():
		return
	play_sky_pillar(origin)


func _on_skill_release_requested(skill_id: StringName) -> void:
	if skill_id == &"blade_rain":
		_area.release_blade_rain()


## Where the commander aims on the floor (what Triple Dash's logic dashes at), the cursor on the
## floor at height y when it has no aim point.
func _commander_aim(y: float) -> Variant:
	var c := _get_commander()
	if c != null:
		var at: Variant = c.get(&"aim_point")
		if at is Vector3 and at != Vector3.INF:
			return at
	return _cursor_on_floor(y)


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_set_reduce_flash(value == true)


## base cloned and coloured for a slashing skill with the sword in hand, made once per skill and palette.
func _skill_material(skill_id: StringName, base: ShaderMaterial) -> ShaderMaterial:
	var colours := slash_palette()
	if colours == null:
		return base
	var key := StringName("%s:%d" % [skill_id, colours.get_instance_id()])
	if not _material_cache.has(key):
		var material := base.duplicate() as ShaderMaterial
		colours.apply_to(material)
		_material_cache[key] = material
	return _material_cache[key]


func _spark_color() -> Color:
	var colours := slash_palette()
	return colours.spark if colours != null else Color.WHITE


## The effects of the sword in the commander's hand when it has an element, else null. With "Reduce flashing" it cuts
## nothing of its own, so the skills only take its colours.
func held_sword() -> SwordFx:
	var sword := _sword_effects()
	return sword if sword != null and sword.visible else null


func _sword_effects() -> SwordFx:
	var c := _get_commander()
	return c.call(&"sword_effects") as SwordFx if c != null and c.has_method(&"sword_effects") else null


## The colours of a slashing skill now: those of the sword in hand when it has an element.
func slash_palette() -> SkillPalette:
	var sword := _sword_effects()
	return sword.skill_palette if sword != null and sword.skill_palette != null else palette


## The colours of the sword in hand when it has an element, else null: for a skill with colours of its own.
func sword_palette() -> SkillPalette:
	var sword := _sword_effects()
	return sword.skill_palette if sword != null else null


func _set_reduce_flash(on: bool) -> void:
	_flicker = 0.0 if on else 1.0


#region Whirlwind
## start_dir is where the sword starts when there is no sword to follow; the sweeps turn
## clockwise from there.
func play_whirlwind(origin: Vector3, radius: float, start_dir := Vector3.RIGHT, high_tier := false) -> void:
	var fx := _make_whirlwind(&"whirlwind", origin, whirlwind_size(radius), start_dir)
	fx.turn_limit = TAU
	fx.spin_speed = TAU / maxf(whirlwind_swing_time, 0.001)
	fx.close = deg_to_rad(whirlwind_ring_close)
	fx["wave"] = high_tier
	fx["wave_radius"] = radius
	_effects.append(fx)


## Ring radius of a Whirlwind on a skill radius (of the tier it is cast at): whirlwind_shrink inside it.
func whirlwind_size(radius: float) -> float:
	return maxf(radius - whirlwind_shrink, 0.5)


## The sweeps, sparks and bookkeeping of a Whirlwind-looking effect of the given kind, not yet in
## _effects. spin_time is how long the sweeps turn on their own when there is no sword to follow.
func _make_whirlwind(kind: StringName, origin: Vector3, radius: float, start_dir: Vector3,
		spin_time := whirlwind_swing_time) -> Dictionary:
	var sword := held_sword()
	var rings: Array[MeshInstance3D] = []
	var start_head := atan2(-start_dir.z, start_dir.x)
	var fx := {"kind": kind, "mesh": null, "rings": rings, "elapsed": 0.0, "radius": radius,
		"at": origin + Vector3.UP * whirlwind_height, "start_head": start_head, "head": start_head,
		"sweeps": [], "fade_from": -1.0, "fade_len": whirlwind_fade_time, "spin_time": spin_time,
		"sword": _sword_of_commander(), "turned": 0.0, "turn_limit": INF,
		"spin_speed": deg_to_rad(whirlwind_spin_speed), "close": 0.0, "palette": slash_palette()}
	fx.head = _whirlwind_head(fx)
	if sword != null and kind != &"blade_tempest":
		fx["held"] = sword
		return fx
	_spawn_due_sweeps(fx)
	if _has_room(whirlwind_spark_count):
		fx["particles"] = _whirlwind_sparks(whirlwind_spark_count, radius, origin)
	return fx


## Number of sweeps: the shorter of the two sweep lists.
func whirlwind_sweep_count() -> int:
	return mini(whirlwind_sweep_delays.size(), whirlwind_sweep_scales.size())


## Longest a Whirlwind lasts when nothing says the swing ended earlier: the swing plus the fade.
func whirlwind_time() -> float:
	return whirlwind_swing_time + whirlwind_fade_time


## The node holding the commander's sword, null when there is none to follow.
func _sword_of_commander() -> Node3D:
	var c := _get_commander()
	if c == null:
		return null
	for node in get_tree().get_nodes_in_group(&"weapon_mount"):
		if node is Node3D and c.is_ancestor_of(node):
			return node
	return null


## Angle round the centre, counter-clockwise from +X seen from above, of the point on the sword
## the sweeps follow; without a sword, the start angle turned clockwise at the effect's spin speed.
func _whirlwind_head(fx: Dictionary) -> float:
	var sword: Node3D = fx.sword
	if sword != null and is_instance_valid(sword):
		var tip := sword.global_position + sword.global_basis.y.normalized() * whirlwind_blade_reach
		var rel: Vector3 = tip - fx.at
		if Vector2(rel.x, rel.z).length_squared() > 0.0001:
			return atan2(-rel.z, rel.x)
	var spun: float = fx.spin_speed * minf(fx.elapsed, fx.spin_time)
	return fx.start_head - spun


## True once the commander's swing is over, so the sweeps start to fade. Blade Tempest fades out
## over the end of its channel instead, so it is gone when the channel ends.
func _swing_over(fx: Dictionary) -> bool:
	if fx.kind == &"blade_tempest":
		return fx.elapsed >= fx.duration - fx.fade_len
	if fx.turned >= fx.turn_limit - 0.001 or fx.elapsed >= fx.spin_time * 2.0:
		return true
	if fx.kind == &"tempest_blade":
		return false
	# An ally's turns on its own: what the commander is doing says nothing about it.
	var c := _get_commander() if not fx.has("alone") else null
	if c == null or not ("is_using_skill" in c):
		return fx.elapsed >= fx.spin_time
	return fx.elapsed > SWING_GRACE and not c.is_using_skill


## The turn drawn with the cuts of the sword in hand instead of the sweeps, begun where the sword is. fx knows by now
## how far it turns.
func _start_ring(fx: Dictionary) -> void:
	var sword: SwordFx = fx.held
	var inner: float = whirlwind_material.get_shader_parameter(&"inner_edge")
	var ring := SkillRing.of(sword, fx.radius * inner, fx.radius, -float(fx.turn_limit), whirlwind_height)
	add_child(ring)
	fx["ring"] = ring
	fx["ring_from"] = fx.head
	fx.erase("held")


func _place_ring(fx: Dictionary) -> bool:
	var ring: SkillRing = fx.ring
	var flat := _view_tilt(fx.at, whirlwind_max_tilt) * Basis(Vector3.UP, fx.ring_from)
	# The swing of a Whirlwind always goes all the way round: what slow frames left of it is laid down at its end.
	var share: float = 1.0 if fx.kind == &"whirlwind" and fx.fade_from >= 0.0 else fx.turned / fx.turn_limit
	ring.turn(share, Transform3D(flat, fx.at))
	if fx.fade_from >= 0.0:
		ring.end()
	return not ring.is_done()


## Starts every sweep whose delay has passed, at the sword.
func _spawn_due_sweeps(fx: Dictionary) -> void:
	if fx.has("ring"):
		return
	var sweeps: Array = fx.sweeps
	while sweeps.size() < whirlwind_sweep_count() and fx.elapsed >= whirlwind_sweep_delays[sweeps.size()]:
		var i := sweeps.size()
		var reach: float = whirlwind_material.get_shader_parameter(&"outer_reach")
		var mesh := _flat_mesh(_skill_material(&"whirlwind", whirlwind_material), fx.radius * reach + ring_margin)
		mesh.global_position = fx.at
		ShaderParams.set_param(mesh, &"radius", fx.radius)
		ShaderParams.set_param(mesh, &"sweep", 0.0)
		ShaderParams.set_param(mesh, &"flicker", _flicker)
		sweeps.append({"mesh": mesh, "born": whirlwind_sweep_delays[i], "size": whirlwind_sweep_scales[i], "sweep": 0.0})
		if fx.mesh == null:
			fx.mesh = mesh
		else:
			fx.rings.append(mesh)
		_place_sweep(fx, sweeps[i])


## Sparks start on a ring just inside the radius and fly in towards the commander, swirling the
## way the sword turns.
func _whirlwind_sparks(count: int, radius: float, origin: Vector3) -> CPUParticles3D:
	var sparks := _particles(count, whirlwind_spark_lifetime, _spark_color())
	sparks.mesh = _spark_mesh
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in count:
		var angle := (float(i) + randf_range(-0.3, 0.3)) / float(count) * TAU
		var radial := Vector3(cos(angle), 0.0, -sin(angle))
		# Clockwise seen from above, like the sword.
		var tangent := Vector3(sin(angle), 0.0, cos(angle))
		points.append(radial * radius * randf_range(0.9, 1.0))
		normals.append((-radial + tangent * whirlwind_spark_swirl).normalized())
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_DIRECTED_POINTS
	sparks.emission_points = points
	sparks.emission_normals = normals
	sparks.one_shot = true
	sparks.explosiveness = 0.8
	sparks.direction = Vector3(0.0, 0.0, 1.0)
	sparks.spread = 10.0
	sparks.initial_velocity_min = whirlwind_spark_speed_min
	sparks.initial_velocity_max = whirlwind_spark_speed_max
	sparks.gravity = Vector3.ZERO
	sparks.lifetime_randomness = 0.33
	sparks.particle_flag_align_y = true
	sparks.global_position = origin + Vector3.UP * whirlwind_height
	sparks.emitting = true
	return sparks


## Each sweep follows the sword and draws more of its trail as the sword turns clockwise; all
## fade together once the swing is over. The head stops once it has turned turn_limit.
func _update_whirlwind(fx: Dictionary) -> bool:
	if fx.has("held"):
		_start_ring(fx)
	_follow_sword_holder(fx)
	var turned := 0.0
	if fx.turned < fx.turn_limit:
		turned = minf(wrapf(fx.head - _whirlwind_head(fx), -PI, PI), fx.turn_limit - fx.turned)
		fx.turned = maxf(fx.turned + turned, 0.0)
		fx.head -= turned
	for sweep: Dictionary in fx.sweeps:
		sweep.sweep = maxf(sweep.sweep + turned, 0.0)
	_spawn_due_sweeps(fx)
	if fx.fade_from < 0.0 and _swing_over(fx):
		fx.fade_from = fx.elapsed
	for sweep: Dictionary in fx.sweeps:
		_place_sweep(fx, sweep)
	var alive: bool = fx.fade_from < 0.0 or fx.elapsed - fx.fade_from < fx.fade_len
	# The high tier's shockwave comes once the spin has faded out.
	if not alive and fx.get("wave", false):
		fx.wave = false
		_area.play_shockwave(fx.at - Vector3.UP * whirlwind_height, float(fx.get("wave_radius", fx.radius)),
			fx.palette)
	if fx.has("ring"):
		alive = _place_ring(fx) or alive
	return alive


## Keeps the sweeps centred on the commander while it holds the sword they follow, and Blade
## Tempest on the commander for its whole channel. The commander can run during the swing; left
## at the cast point, the sword would only wobble round the centre and the trail would stay a
## short head.
func _follow_sword_holder(fx: Dictionary) -> void:
	var c := _get_commander()
	if c == null:
		return
	if fx.kind != &"blade_tempest" and fx.kind != &"tempest_blade" and not _holds_sword(c, fx.sword):
		return
	fx.at = c.global_position + Vector3.UP * whirlwind_height


func _holds_sword(c: Node3D, sword: Node3D) -> bool:
	return sword != null and is_instance_valid(sword) and c.is_ancestor_of(sword)


## Turns a sweep so its head is on the sword, grows it in, fades it and tilts it to the camera.
func _place_sweep(fx: Dictionary, sweep: Dictionary) -> void:
	var mesh: MeshInstance3D = sweep.mesh
	var grow := clampf((fx.elapsed - sweep.born) / maxf(whirlwind_form_time, 0.001), 0.0, 1.0)
	var size: float = lerpf(whirlwind_start_scale, 1.0, grow) * sweep.size
	var fade := 1.0
	if fx.fade_from >= 0.0:
		fade = 1.0 - clampf((fx.elapsed - fx.fade_from) / maxf(fx.fade_len, 0.001), 0.0, 1.0)
	ShaderParams.set_param(mesh, &"sweep", sweep.sweep)
	ShaderParams.set_param(mesh, &"fade", fade)
	if fx.close > 0.0:
		var closing: float = (sweep.sweep - (fx.turn_limit - fx.close)) / fx.close
		ShaderParams.set_param(mesh, &"full_ring", clampf(closing, 0.0, 1.0))
	ShaderParams.set_param(mesh, &"flicker", _flicker)
	var flat := Basis(Vector3.UP, fx.head) * Basis.from_scale(Vector3.ONE * size)
	mesh.global_basis = _view_tilt(fx.at, whirlwind_max_tilt) * flat
	mesh.global_position = fx.at
#endregion


#region Blade Tempest
## The Whirlwind sweeps kept up for duration seconds on the commander. The commander loops its
## spinning swing for the whole channel, so the sweeps keep turning with the sword; they fade out
## over the last fade seconds, or faster when the channel is cut short.
func play_blade_tempest(origin: Vector3, radius: float, duration: float) -> void:
	var fx := _make_whirlwind(&"blade_tempest", origin, radius, Vector3.RIGHT, duration)
	fx["duration"] = duration
	fx["spark_at"] = 0.0
	_effects.append(fx)


## Fades every running Tempest out over channel_cut_time, unless it is already fading.
func _cut_tempest() -> void:
	for fx in _effects:
		if (fx.kind != &"blade_tempest" and fx.kind != &"tempest_blade") or fx.fade_from >= 0.0:
			continue
		fx.fade_from = fx.elapsed
		fx.fade_len = channel_cut_time


## Tempest Blade: the Whirlwind sweep turns once (twice on the high tier) and tempest_overshoot
## degrees more from start_dir, clockwise, and throws Sword Waves out from its ring at even steps
## of the turn. The ring is a Whirlwind ring of the skill's radius (its high tier's on the high tier);
## the waves are Sword Waves of the skill's width and range on that tier, flying their distance on
## from the ring.
func play_tempest_blade(origin: Vector3, start_dir: Vector3, level: int, high_tier := false) -> void:
	var ring := whirlwind_size(_value(&"blade_tempest", &"radius", level, fallback_tempest_radius, high_tier))
	var turns := maxi(tempest_high_turns, 1) if high_tier else 1
	var limit := TAU * turns + deg_to_rad(tempest_overshoot)
	var speed := TAU / maxf(_tempest_turn(high_tier), 0.001)
	var fx := _make_whirlwind(&"tempest_blade", origin, ring, start_dir, limit / speed)
	# Drawn on its own turns, not on the sword's, so the count of turns is always right.
	fx.sword = null
	fx.head = fx.start_head
	fx.turn_limit = limit
	fx.spin_speed = speed
	fx.close = deg_to_rad(tempest_ring_close)
	var per_turn := maxi(tempest_high_waves if high_tier else tempest_waves, 1)
	var marks: Array[float] = []
	for turn in turns:
		for k in per_turn:
			marks.append(TAU * (turn + (float(k) + 0.5 * turn) / per_turn))
	fx["marks"] = marks
	fx["fired"] = 0
	fx["wave_width"] = _value(&"blade_tempest", &"width", level, fallback_wave_width, high_tier)
	fx["hit_radius"] = _value(&"blade_tempest", &"radius", level, fallback_tempest_radius, high_tier)
	fx["wave_distance"] = wave_distance(_value(&"blade_tempest", &"range", level, fallback_wave_distance, high_tier))
	_effects.append(fx)
	_throw_tempest_waves(fx)


## Seconds a Tempest Blade lasts on that tier: its turns, then the fade.
func tempest_blade_time(high_tier := false) -> float:
	var turns := maxi(tempest_high_turns, 1) if high_tier else 1
	return (turns + tempest_overshoot / 360.0) * _tempest_turn(high_tier) + whirlwind_fade_time


func _tempest_turn(high_tier: bool) -> float:
	return tempest_high_turn_time if high_tier else tempest_turn_time


func _update_tempest_blade(fx: Dictionary) -> bool:
	var alive := _update_whirlwind(fx)
	_throw_tempest_waves(fx)
	return alive


## Throws every wave whose step of the turn the head has reached, along the head.
func _throw_tempest_waves(fx: Dictionary) -> void:
	var marks: Array = fx.marks
	while fx.fired < marks.size() and fx.turned >= float(marks[fx.fired]) - 0.001:
		var angle: float = fx.start_head - float(marks[fx.fired])
		var dir := Vector3(cos(angle), 0.0, -sin(angle))
		# Each wave leaves narrow close to the caster and widens until it clears the ring, as it hits.
		play_sword_wave(fx.at - Vector3.UP * whirlwind_height, dir, fx.wave_width,
			fx.wave_distance, _wave_speed(), BladeTempestSkill.WAVE_START, false,
			BladeTempestSkill.WAVE_START_WIDTH, float(fx.hit_radius))
		fx.fired += 1


func _update_tempest(fx: Dictionary) -> bool:
	var alive := _update_whirlwind(fx)
	var sparks: CPUParticles3D = fx.get("particles")
	if sparks == null:
		return alive
	sparks.global_position = fx.at
	# A fresh burst of sparks every tempest_spark_gap while the channel runs.
	if fx.fade_from < 0.0 and fx.elapsed - fx.spark_at >= tempest_spark_gap:
		sparks.restart()
		fx.spark_at = fx.elapsed
	return alive
#endregion


#region Sword Wave
## Flies from origin along dir for distance metres at speed m/s, stopping early at a wall. It
## appears start_offset in front of origin, or at the wall when that is nearer. The high tier
## adds an upright crescent wave_cross_delay later along the same path, which would cross the
## flat one in a plus sign; both are raised so the upright one clears the floor. With a
## start_width of 0 or more it appears that wide and widens to width by the time it is grow_end
## metres from origin (Blade Tempest's waves, as SwordWaveSkill's sweep hits).
func play_sword_wave(origin: Vector3, dir: Vector3, width: float, distance: float, speed: float,
		start_offset := wave_start_offset, high_tier := false, start_width := -1.0, grow_end := 0.0) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length_squared() > 0.0001 else Vector3.FORWARD
	var clear: float
	var offset: float
	if is_equal_approx(start_offset, wave_start_offset):
		# The plain Sword Wave: the ray starts where the wave does.
		offset = wave_start_offset
		clear = offset + _clear_distance(origin + flat * offset, flat, maxf(distance - offset, 0.0))
	else:
		# The ray runs from origin, so a wall between origin and a far start_offset still stops the wave.
		clear = _clear_distance(origin, flat, maxf(distance, 0.0))
		offset = minf(start_offset, clear)
	var start := origin + flat * offset
	var travel := maxf(clear - offset, 0.0)
	# The shader works in wave space, where half the arc width is arc_half; s turns it into metres.
	var arc_half: float = wave_material.get_shader_parameter(&"arc_half")
	var scale_m := width * 0.5 / maxf(arc_half, 0.001)
	var side: float = wave_material.get_shader_parameter(&"side_extent") * scale_m
	var front: float = wave_material.get_shader_parameter(&"front_margin") * scale_m
	var tail: float = wave_material.get_shader_parameter(&"tail_extent") * scale_m
	var height := maxf(wave_height, width * 0.5 + ground_lift) if high_tier else wave_height
	var mesh := _wave_mesh(width, side, front, tail, origin.y)
	mesh.global_basis = Basis.looking_at(flat, Vector3.UP)
	mesh.global_position = start + Vector3.UP * height
	var fx := {"kind": &"sword_wave", "mesh": mesh, "elapsed": 0.0, "tail": tail, "offset": offset,
		"start": mesh.global_position, "dir": flat, "fly_time": travel / maxf(speed, 0.001), "speed": speed,
		"flat": mesh.global_basis, "floor": origin.y, "high_tier": high_tier,
		"size": [width, side, front, tail, scale_m]}
	if start_width >= 0.0 and grow_end > offset and width > 0.0:
		fx["grow"] = [start_width / width, grow_end - offset]
	_face_camera(mesh, fx.flat, mesh.global_position, fx.floor, wave_max_tilt)
	var count := clampi(roundi(width * wave_spark_density), 8, 28)
	if not mesh is SkillWave and _has_room(count):
		fx["particles"] = _wave_sparks(count, scale_m, mesh)
	_effects.append(fx)


## The high tier's upright crescent, turned a quarter about the flight so its arc stands across
## the flat one's path.
func _launch_cross(fx: Dictionary) -> void:
	var size: Array = fx.size
	var cross := _wave_mesh(size[0], size[1], size[2], size[3], fx.floor)
	cross.global_basis = Basis.looking_at(fx.dir, Vector3.UP) * Basis(Vector3.BACK, PI * 0.5)
	cross.global_position = fx.start
	fx["cross"] = cross
	var count := clampi(roundi(float(size[0]) * wave_spark_density), 8, 28)
	if not cross is SkillWave and _has_room(count):
		fx["cross_particles"] = _wave_sparks(count, size[4], cross)


## The glowing X of the high tier Sky Blade: an upright arch on each of the blades' cuts at origin
## (the same arms as SkillAreaFx draws them), growing up from the cut (see the Sky Blade cross
## exports). They do not fly.
func play_sky_pillar(origin: Vector3) -> void:
	var half := _area.sky_high_blade_width * 0.5
	var right := Vector3.RIGHT
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var flat := Vector3(cam.global_basis.x.x, 0.0, cam.global_basis.x.z)
		if flat.length_squared() > 0.0001:
			right = flat.normalized()
	var arches: Array[MeshInstance3D] = []
	for sign_ in [1.0, -1.0]:
		var arm := right.rotated(Vector3.UP, deg_to_rad(_area.sky_cross_angle) * sign_)
		var quad := QuadMesh.new()
		# Room past the cut's ends and over the arch for the glow and the blurred top.
		quad.size = Vector2(2.0 * half + 0.4, sky_cross_height + 0.4)
		quad.center_offset = Vector3(0.0, quad.size.y * 0.5, 0.0)
		var mesh := MeshInstance3D.new()
		mesh.name = "SkyCross"
		mesh.mesh = quad
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.material_override = _skill_material(&"sky_cross", sky_cross_material)
		add_child(mesh)
		mesh.global_basis = Basis(arm, Vector3.UP, arm.cross(Vector3.UP))
		mesh.global_position = origin + Vector3.UP * ground_lift
		ShaderParams.set_param(mesh, &"half_length", half)
		ShaderParams.set_param(mesh, &"height", sky_cross_height)
		ShaderParams.set_param(mesh, &"seed", randf() * 100.0)
		arches.append(mesh)
	var fx := {"kind": &"sky_pillar", "mesh": arches[0], "cross": arches[1], "elapsed": 0.0}
	_effects.append(fx)
	_update_sky_pillar(fx)


func _update_sky_pillar(fx: Dictionary) -> bool:
	var t: float = fx.elapsed
	var k := clampf(t / maxf(sky_cross_rise, 0.001), 0.0, 1.0)
	var rise := 1.0 - pow(1.0 - k, 3.0)
	var fade := 1.0 - clampf((t - (sky_cross_life - sky_cross_fade)) / maxf(sky_cross_fade, 0.001), 0.0, 1.0)
	for key in [&"mesh", &"cross"]:
		var arch: MeshInstance3D = fx.get(key)
		ShaderParams.set_param(arch, &"rise", rise)
		ShaderParams.set_param(arch, &"fade", fade)
		ShaderParams.set_param(arch, &"game_time", t)
		ShaderParams.set_param(arch, &"flicker", _flicker)
	return fade > 0.0


## One Sword Wave crescent, its node on the front edge of the blade: a cut of the sword in hand when it has an element.
func _wave_mesh(width: float, side: float, front: float, tail: float, floor_y: float) -> MeshInstance3D:
	var sword := held_sword()
	if sword != null:
		var wave := SkillWave.of(sword, width, floor_y)
		add_child(wave)
		return wave
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0 * side, front + tail)
	# Local -Z is forward: the node sits on the front edge, the plane reaches front ahead of it
	# and the tail behind it.
	plane.center_offset = Vector3(0.0, 0.0, (tail - front) * 0.5)
	var mesh := MeshInstance3D.new()
	mesh.name = "SwordWave"
	mesh.mesh = plane
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = _skill_material(&"sword_wave", wave_material)
	ShaderParams.set_param(mesh, &"half_width", width * 0.5)
	ShaderParams.set_param(mesh, &"tail_scale", 0.0)
	ShaderParams.set_param(mesh, &"fade", 1.0)
	ShaderParams.set_param(mesh, &"game_time", 0.0)
	ShaderParams.set_param(mesh, &"flicker", _flicker)
	add_child(mesh)
	return mesh


## How far a Sword Wave of that range flies: wave_extra_distance past it.
func wave_distance(range_m: float) -> float:
	return range_m + wave_extra_distance


## Streaks leave the blade of the crescent and fall back through its trail, following the wave.
func _wave_sparks(count: int, scale_m: float, mesh: MeshInstance3D) -> CPUParticles3D:
	var radius: float = wave_material.get_shader_parameter(&"arc_radius")
	var origin_y: float = wave_material.get_shader_parameter(&"arc_origin")
	var half: float = wave_material.get_shader_parameter(&"arc_half")
	var sparks := _particles(count, wave_spark_lifetime, _spark_color())
	# The same front arc as the shader. Points are measured back from the middle of the front
	# edge, which sits at local z = 0.
	var points := PackedVector3Array()
	for i in WAVE_SPARK_POINTS:
		var u := lerpf(-WAVE_SPARK_SPAN, WAVE_SPARK_SPAN, float(i) / float(WAVE_SPARK_POINTS - 1))
		var qx := u * half
		var front_y := origin_y + sqrt(maxf(radius * radius - qx * qx, 0.0))
		points.append(Vector3(qx * scale_m, 0.0, (origin_y + radius - front_y) * scale_m))
	sparks.mesh = _spark_mesh
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	sparks.emission_points = points
	sparks.direction = Vector3(0.0, 0.0, 1.0)
	sparks.spread = 20.0
	sparks.initial_velocity_min = wave_spark_speed_min
	sparks.initial_velocity_max = wave_spark_speed_max
	sparks.gravity = Vector3.ZERO
	sparks.lifetime_randomness = 0.6
	sparks.particle_flag_align_y = true
	sparks.global_basis = mesh.global_basis
	sparks.global_position = mesh.global_position
	sparks.emitting = true
	return sparks


func _update_sword_wave(fx: Dictionary) -> bool:
	var mesh: MeshInstance3D = fx.mesh
	var t: float = minf(fx.elapsed, fx.fly_time)
	var travelled: float = fx.speed * t
	var at: Vector3 = fx.start + fx.dir * travelled
	_face_camera(mesh, fx.flat, at, fx.floor, wave_max_tilt)
	if fx.has("grow"):
		var grow: Array = fx.grow
		var across := lerpf(float(grow[0]), 1.0, clampf(travelled / maxf(float(grow[1]), 0.001), 0.0, 1.0))
		mesh.basis = mesh.basis * Basis.from_scale(Vector3(across, 1.0, 1.0))
	if mesh is SkillWave:
		mesh.basis = mesh.basis * Basis.from_scale(Vector3.ONE * SkillWave.size_at(fx.elapsed))
	var fade := _fade_after(fx.elapsed, fx.fly_time)
	_set_wave(fx, mesh, travelled, fade, fx.elapsed)
	var sparks: CPUParticles3D = fx.get("particles")
	if sparks != null and sparks.emitting:
		sparks.global_position = mesh.global_position
		sparks.emitting = fx.elapsed < fx.fly_time
	var falling := mesh is SkillWave and not (mesh as SkillWave).is_done()
	if not fx.high_tier:
		return fade > 0.0 or falling
	var late: float = fx.elapsed - wave_cross_delay
	if late < 0.0:
		return true
	if fx.get("cross") == null:
		_launch_cross(fx)
	var cross: MeshInstance3D = fx.cross
	var cross_at: Vector3 = fx.start + fx.dir * fx.speed * minf(late, fx.fly_time)
	cross.global_position = cross_at
	var cross_fade := _fade_after(late, fx.fly_time)
	_set_wave(fx, cross, fx.speed * minf(late, fx.fly_time), cross_fade, late)
	var cross_sparks: CPUParticles3D = fx.get("cross_particles")
	if cross_sparks != null and cross_sparks.emitting:
		cross_sparks.global_position = cross_at
		cross_sparks.emitting = late < fx.fly_time
	falling = falling or cross is SkillWave and not (cross as SkillWave).is_done()
	return fade > 0.0 or cross_fade > 0.0 or falling


## Shader values of one crescent that has flown travelled metres, t seconds into its flight.
func _set_wave(fx: Dictionary, blade: MeshInstance3D, travelled: float, fade: float, t: float) -> void:
	if blade is SkillWave:
		(blade as SkillWave).fly(t, fade)
		return
	# The tail grows as the wave leaves, so it never reaches back past the commander.
	ShaderParams.set_param(blade, &"tail_scale", clampf((travelled + fx.offset) / maxf(fx.tail, 0.001), 0.0, 1.0))
	ShaderParams.set_param(blade, &"fade", fade)
	ShaderParams.set_param(blade, &"game_time", t)
	ShaderParams.set_param(blade, &"flicker", _flicker)


## How far the wave gets before a ray at wave_height hits something on wave_stop_mask.
func _clear_distance(start: Vector3, dir: Vector3, distance: float) -> float:
	var world := get_viewport().find_world_3d() if get_viewport() != null else null
	if world == null or distance <= 0.0:
		return distance
	var from := start + Vector3.UP * wave_height
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * distance, wave_stop_mask)
	var hit := world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return distance
	return from.distance_to(hit.position)
#endregion


#region Firebomb
## The bomb flies from from to target, then the burn area (the radius of the cast's tier, as
## FirebombSkill burns it) stays burn_time seconds.
func play_firebomb(from: Vector3, target: Vector3, radius: float, burn_time: float, high_tier := false) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = bomb_radius
	sphere.height = bomb_radius * 2.0
	var bomb := MeshInstance3D.new()
	bomb.name = "Firebomb"
	bomb.mesh = sphere
	bomb.material_override = bomb_material
	bomb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bomb)
	bomb.global_position = from + Vector3.UP * hand_height
	var zone := _flat_mesh(fire_material, radius + ring_margin)
	zone.global_position = target + Vector3.UP * ground_lift
	ShaderParams.set_param(zone, &"radius", radius)
	ShaderParams.set_param(zone, &"fade", 0.0)
	zone.visible = false
	_effects.append({"kind": &"firebomb", "mesh": zone, "bomb": bomb, "elapsed": 0.0,
		"from": bomb.global_position, "target": target, "radius": radius, "burn_time": burn_time,
		"high_tier": high_tier})


## A flat disc of the given radius at origin for life seconds of game time, then fading over fade_time.
## With follow it moves with that node. The placeholder of the single tier skills.
func play_zone(origin: Vector3, radius: float, life: float, follow: Node3D = null) -> void:
	var mesh := _flat_mesh(zone_material, radius + ring_margin)
	mesh.name = "SkillZone"
	mesh.global_position = origin + Vector3.UP * ground_lift
	ShaderParams.set_param(mesh, &"radius", radius)
	_effects.append({"kind": &"zone", "mesh": mesh, "elapsed": 0.0, "life": life, "follow": follow,
		"lift": ground_lift})


func _update_zone(fx: Dictionary) -> bool:
	var mesh: MeshInstance3D = fx.mesh
	# Read as a Variant: the followed node may have freed itself already.
	var follow: Variant = fx.get("follow")
	if follow != null and is_instance_valid(follow) and (follow as Node3D).is_inside_tree():
		mesh.global_position = (follow as Node3D).global_position + Vector3.UP * float(fx.lift)
	ShaderParams.set_param(mesh, &"fade", _fade_after(fx.elapsed, fx.life))
	return fx.elapsed < float(fx.life) + fade_time


func _update_firebomb(fx: Dictionary, _delta: float) -> bool:
	var t: float = fx.elapsed
	var bomb: MeshInstance3D = fx.bomb
	if t < throw_time:
		var k := t / maxf(throw_time, 0.001)
		bomb.global_position = (fx.from as Vector3).lerp(fx.target, k) + Vector3.UP * throw_height * 4.0 * k * (1.0 - k)
		return true
	if bomb.visible:
		bomb.visible = false
		_land(fx)
		_feel_bomb(fx)
	var zone: MeshInstance3D = fx.mesh
	var burning := t - throw_time
	var fade := minf(burning / maxf(fade_time * 0.5, 0.001), 1.0) * _fade_after(burning, fx.burn_time)
	ShaderParams.set_param(zone, &"fade", fade)
	ShaderParams.set_param(zone, &"game_time", burning)
	ShaderParams.set_param(zone, &"flicker", _flicker)
	var embers: CPUParticles3D = fx.get("particles")
	if embers != null and burning >= fx.burn_time:
		embers.emitting = false
	return fade > 0.0 or burning < fx.burn_time or (embers != null and embers.emitting)


## The bomb goes off. Its fire only hurts by ticks, so this moment is felt here and not off its hits; it holds the game
## only when an enemy stands in it.
func _feel_bomb(fx: Dictionary) -> void:
	var tier := SkillRunner.REWARD_CONFIG.tier_of(&"firebomb")
	_feel.play_hit(&"firebomb", fx.target, tier)
	if not SkillGeometry.enemies_in_circle(_get_commander(), fx.target, fx.radius, SkillData.DEFAULT_HIT_HEIGHT, &"firebomb").is_empty():
		_feel.play_hit_stop(tier)


func _land(fx: Dictionary) -> void:
	var zone: MeshInstance3D = fx.mesh
	zone.visible = true
	var radius: float = fx.radius
	var count := clampi(roundi(PI * radius * radius * ember_density), 6, 64)
	if not _has_room(count):
		return
	var embers := _particles(count, 0.9, ember_color)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	embers.emission_ring_axis = Vector3.UP
	embers.emission_ring_radius = radius * 0.9
	embers.emission_ring_inner_radius = 0.0
	embers.emission_ring_height = 0.0
	embers.direction = Vector3.UP
	embers.spread = 15.0
	embers.initial_velocity_min = 0.4
	embers.initial_velocity_max = 1.0
	embers.gravity = Vector3.UP * 0.8
	embers.global_position = (fx.target as Vector3) + Vector3.UP * ground_lift
	embers.emitting = true
	fx["particles"] = embers
#endregion


func _process(delta: float) -> void:
	# Backwards, so remove_at never skips an effect.
	for i in range(_effects.size() - 1, -1, -1):
		var fx := _effects[i]
		fx.elapsed += delta
		var alive := false
		match fx.kind:
			&"whirlwind":
				alive = _update_whirlwind(fx)
			&"blade_tempest":
				alive = _update_tempest(fx)
			&"tempest_blade":
				alive = _update_tempest_blade(fx)
			&"sword_wave":
				alive = _update_sword_wave(fx)
			&"sky_pillar":
				alive = _update_sky_pillar(fx)
			&"firebomb":
				alive = _update_firebomb(fx, delta)
			&"zone":
				alive = _update_zone(fx)
		var particles: CPUParticles3D = fx.get("particles")
		if particles != null and particles.emitting:
			alive = true
		if not alive:
			_free_effect(fx)
			_effects.remove_at(i)


## Removes every effect at once, at the start of a run and when the commander dies.
func clear() -> void:
	_sky_blade_cast += 1
	for fx in _cast_nodes:
		if is_instance_valid(fx):
			fx.queue_free()
	_cast_nodes.clear()
	for fx in _effects:
		_free_effect(fx)
	_effects.clear()
	if _area != null:
		_area.clear()
	if _feel != null:
		_feel.clear()
	if _wind != null:
		_wind.clear()
	if _torrent != null:
		_torrent.clear()
	if _mirror != null:
		_mirror.clear()
	if _shield != null:
		_shield.clear()
	if _echo != null:
		_echo.clear()
	if _lance != null:
		_lance.clear()
	if _rupture != null:
		_rupture.clear()


## The node drawing Ground Pound, Vortex Pull, Gravity Well and the other area skills.
func area_fx() -> SkillAreaFx:
	return _area


func _free_effect(fx: Dictionary) -> void:
	for key in [&"mesh", &"bomb", &"particles", &"cross", &"cross_particles", &"ring"]:
		var node: Node = fx.get(key)
		if node != null and is_instance_valid(node):
			node.queue_free()
	for ring: MeshInstance3D in fx.get("rings", []):
		if is_instance_valid(ring):
			ring.queue_free()


## Puts a flat effect mesh at `at`, tilted towards the camera (at most max_tilt degrees) and lifted
## clear of the floor when the view grazes it. flat is its lying-flat basis, floor_y the height of
## the floor under it. The tilt is worked out again from the lifted spot, since lifting changes how
## the camera sees it.
func _face_camera(mesh: MeshInstance3D, flat: Basis, at: Vector3, floor_y: float, max_tilt: float) -> void:
	var lift := 0.0
	var basis := flat
	for _round in TILT_PASSES:
		basis = _view_tilt(at + Vector3.UP * lift, max_tilt) * flat
		lift = _floor_lift(mesh, basis, at, floor_y)
	mesh.global_basis = basis
	mesh.global_position = at + Vector3.UP * lift


## The turn that leans a flat effect at `at` towards the camera until the camera sees it at
## min_view_angle, at most max_tilt degrees; identity when it already does, or with no camera.
func _view_tilt(at: Vector3, max_tilt: float) -> Basis:
	if min_view_angle <= 0.0:
		return Basis.IDENTITY
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	if cam == null:
		return Basis.IDENTITY
	var to_cam := cam.global_position - at
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		to_cam = cam.global_basis.z
	var across := Vector3(to_cam.x, 0.0, to_cam.z)
	if across.length_squared() < 0.000001:
		return Basis.IDENTITY
	var need := minf(deg_to_rad(min_view_angle) - atan2(to_cam.y, across.length()), deg_to_rad(max_tilt))
	if need <= 0.0:
		return Basis.IDENTITY
	# Turning about this axis leans the plane's up towards the camera.
	return Basis(Vector3.UP.cross(across.normalized()), need)


## How far to raise a mesh at `at` with this basis so its lowest corner stays ground_lift above
## floor_y. 0 when it is already clear.
func _floor_lift(mesh: MeshInstance3D, basis: Basis, at: Vector3, floor_y: float) -> float:
	var box := mesh.get_aabb()
	var low := INF
	for i in 8:
		low = minf(low, (basis * box.get_endpoint(i)).y)
	return maxf(floor_y + ground_lift - (at.y + low), 0.0)


## 1 until hold seconds have passed, then down to 0 over fade_time.
func _fade_after(t: float, hold: float) -> float:
	return 1.0 - clampf((t - hold) / maxf(fade_time, 0.001), 0.0, 1.0)


func _flat_mesh(material: Material, half_size: float) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 2.0 * half_size
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = material
	ShaderParams.set_param(mesh, &"fade", 1.0)
	add_child(mesh)
	return mesh


func _particles(count: int, lifetime: float, color: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = lifetime
	p.mesh = _particle_mesh
	p.local_coords = false
	p.emitting = false
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	add_child(p)
	return p


func _has_room(count: int) -> bool:
	return ParticleBudget.has_room(get_tree(), count, true)


## Particles of the effects still emitting. For the budget and for tests.
func active_particles() -> int:
	var total := 0
	for fx in _effects:
		var p: CPUParticles3D = fx.get("particles")
		if p != null and p.emitting:
			total += p.amount
		for key in [&"mesh", &"cross", &"ring"]:
			var cut: Node = fx.get(key)
			if cut is SkillWave or cut is SkillRing:
				total += int(cut.call(&"active_particles"))
	return total


func _value(skill_id: StringName, key: StringName, level: int, fallback: float, high_tier := false) -> float:
	if not _skill_data.has(skill_id):
		var path := SKILL_DIR % skill_id
		_skill_data[skill_id] = load(path) as SkillData if ResourceLoader.exists(path) else null
	var data: SkillData = _skill_data[skill_id]
	if data == null or not data.values.has(key):
		return fallback
	return data.get_tier_value(key, level, high_tier) * _meta_scale(skill_id, key)


## Growth of an area or a duration of the skill from its meta level (SkillRunner.meta_scale), so the
## effect is drawn as big as the skill hits.
func _meta_scale(skill_id: StringName, key: StringName) -> float:
	var runner := get_tree().get_first_node_in_group(&"skill_runner") as SkillRunner
	return runner.meta_scale(skill_id, key) if runner != null else 1.0


func _wave_speed() -> float:
	var speed: Variant = GameConfig.get(&"skill_sword_wave_speed")
	return float(speed) if speed != null else fallback_wave_speed


func _aim_dir() -> Vector3:
	var c := _get_commander()
	if c == null:
		return Vector3.FORWARD
	var aim: Variant = c.get(&"aim_dir")
	return aim if aim is Vector3 else -c.global_basis.z


## Where Blade Rain's swords chase: the cursor on the floor at height y. On a phone they go for an enemy in range by
## themselves; a finger on the open field (Commander.tap_point) only leads them to another one near it, so a thumb that
## rests beside the stick does not hold them still. With no enemy in range they follow the finger, else the commander.
func _rain_aim(y: float) -> Variant:
	if not PhoneInput.enabled:
		return _cursor_on_floor(y)
	var c := _get_commander() as COMMANDER
	if c == null:
		return null
	var led := c.field_held and c.tap_point.is_finite()
	if not (led and _area.has_rain_prey(c, c.tap_point)):
		var mark := _find_rain_mark(c)
		if mark != null:
			return Vector3(mark.global_position.x, y, mark.global_position.z)
	return c.tap_point if led else Vector3(c.global_position.x, y, c.global_position.z)


## The enemy Blade Rain goes for by itself, picked as the auto_target setting says and kept until it falls or
## leaves the range, so the swords do not waver between two.
func _find_rain_mark(c: COMMANDER) -> Node3D:
	var seek := SkillAim.new()
	seek.reach = GameConfig.skill_blade_rain_range
	var near := seek.in_reach(c)
	if not is_instance_valid(_rain_mark) or not near.has(_rain_mark):
		_rain_mark = SkillAim.pick_among(near, c.global_position, Vector3.ZERO)
	return _rain_mark


## Where the mouse cursor points on the floor at height y, or the commander when it cannot tell.
func _cursor_on_floor(y: float) -> Vector3:
	var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
	var c := _get_commander()
	var fallback := c.global_position if c != null else Vector3(0.0, y, 0.0)
	if cam == null:
		return fallback
	var mouse := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mouse)
	var ray := cam.project_ray_normal(mouse)
	if absf(ray.y) < 0.0001:
		return fallback
	var hit := from + ray * ((y - from.y) / ray.y)
	return hit if (hit - from).dot(ray) > 0.0 else fallback


func _get_commander() -> Node3D:
	if _commander == null or not is_instance_valid(_commander):
		_commander = get_tree().get_first_node_in_group(&"commander") as Node3D
	return _commander


## Effects still on screen, fading ones included. For tests.
func get_active_count(kind: StringName = &"") -> int:
	if kind == &"":
		return _effects.size()
	return _effects.filter(func(fx: Dictionary) -> bool: return fx.kind == kind).size()


## The mesh of the newest effect of that kind, null when there is none. For tests.
func get_effect_mesh(kind: StringName) -> MeshInstance3D:
	for i in range(_effects.size() - 1, -1, -1):
		if _effects[i].kind == kind:
			return _effects[i].mesh
	return null


## The sweeps after the first of the newest Whirlwind, empty when there is none. For tests.
func get_whirlwind_sweeps() -> Array[MeshInstance3D]:
	for i in range(_effects.size() - 1, -1, -1):
		if _effects[i].kind == &"whirlwind":
			return _effects[i].rings
	return []


## The particle emitter of the newest effect of that kind, null when there is none. For tests.
func get_effect_particles(kind: StringName) -> CPUParticles3D:
	for i in range(_effects.size() - 1, -1, -1):
		if _effects[i].kind == kind:
			return _effects[i].get("particles")
	return null
