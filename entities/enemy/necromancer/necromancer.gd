class_name Necromancer
extends BossEnemy
# TODO(Ender-Via): after the first playtest of WAVE ???, set the HP, damage and cooldowns in data/bosses/necromancer_boss.tres; they are placeholders at the Centipede's level.
# TODO(kimvux): paint ui/screens/bulwark_intro/necromancer.png and necromancer_title.png (renders of the model for now).

## The hidden boss after the last wave's victory. A ranged caster that only ever hunts the commander:
## staff laser, bubble shield, meteors from portals, star rain, a poison cloud, summons, Centipede and Bulwark phantoms,
## a black hole to slip away when crowded and a vortex to pull a commander that keeps away. Every move
## has a windup and a cooldown, and every area that hurts shows the game's warning first. Two stages
## and no armor: at 0 HP in stage 1 it sinks into a black hole, comes down at the map centre with full
## HP and opens stage 2 with a rain of laser columns. No Enrage timer; its only threat to the Fortress
## is the big laser, fired when it has not hurt the commander for a while. NecromancerBrain picks every
## move; the moves themselves live here. The looks of the spells are in art/vfx/necro/.

signal stage_changed(stage: int)
## Spell timing for the levels and lab. Playback is handled by the listener.
signal sound_cue(cue: StringName)

const CLIP_IDLE: StringName = &"general/Idle_A"
const CLIP_WALK: StringName = &"move/Walking_A"
const CLIP_SPAWN_GROUND: StringName = &"general/Spawn_Ground"
const CLIP_SPAWN_AIR: StringName = &"general/Spawn_Air"
const CLIP_CAST_SHOOT: StringName = &"ranged/Ranged_Magic_Shoot"
const CLIP_CAST: StringName = &"ranged/Ranged_Magic_Spellcasting"
const CLIP_CAST_LONG: StringName = &"ranged/Ranged_Magic_Spellcasting_Long"
const CLIP_SUMMON: StringName = &"ranged/Ranged_Magic_Summon"
const CLIP_RAISE: StringName = &"ranged/Ranged_Magic_Raise"
## The last stand: the boss falls over, lies still, then plays the fall backwards to get up.
const CLIP_COLLAPSE: StringName = &"general/Death_A"
const CLIP_COLLAPSED: StringName = &"general/Death_A_Pose"

## Phase name for the boss bar once the boss rose into stage 2.
const STAGE_2_PHASE: StringName = &"STAGE_2"
## Kind name of the warnings this boss sends to the telegraph effects.
const TELEGRAPH_KIND: StringName = &"necromancer"
## Metres the model sinks into the black hole at the end of stage 1.
const SINK_DEPTH := 3.0
## Collision layer mask of the level geometry the black hole's exit must keep clear of.
const WORLD_MASK := 1

## Steps of the stage change, in order.
enum ReviveStep { NONE, FALL, HIDDEN, DESCENT, HOVER, LANDING }

var stage: int = 1
## Game seconds since the boss appeared (its intro excluded: the battle is frozen then).
var time_alive: float = 0.0
## Seconds since the boss or one of its phantoms last hurt the commander.
var no_hit_time: float = 0.0
## Seconds in a row the commander has stayed in the Fortress quarter (0 outside).
var town_time: float = 0.0
var revive_step: ReviveStep = ReviveStep.NONE
var last_stand_used: bool = false
## Game seconds left of the last shield; the shock waves start when it reaches 0.
var last_stand_left: float = 0.0
## Shock waves of the last stand still to send, and seconds since the last one went out.
var waves_left: int = 0
var _wave_clock: float = 0.0
## Game seconds left of the bubble shield.
var shield_left: float = 0.0
## Cooldown left of every move, by brain action, plus PHANTOM_GAP for the gap between phantom moves.
var cooldowns: Dictionary = {}
## Move in progress (a brain action), &"" between moves.
var current_action: StringName = &""
## Off: the brain picks nothing and the boss only does what start_action asks (the boss lab).
var brain_enabled: bool = true
## Off: the brain never picks the step back or the chase and the boss does not wander (the boss lab's "attack only").
var ai_moves: bool = true

## Key in cooldowns of the shortest gap between two phantom moves.
const PHANTOM_GAP: StringName = &"phantom_gap"

var _action_time: float = 0.0
var _recent_damage: Array[Vector2] = []
var _spells: Array[NecroSpell] = []
## Warnings still filling on the ground: x, y, z of each and the time_alive it ends at.
var _warnings: Array[Vector4] = []
var _aura: NecroCastAura
## His robes and staff, one set for each stage.
var _look: NecromancerLook
## The bubble shield on screen, so a hit can flare it.
var _bubble: NecroOrb


func _ready() -> void:
	# Before the parts of the model are joined, so the crown keeps a colour of its own.
	_look = NecromancerLook.new(_model().get_child(0) as Node3D if _model() != null else null)
	_look.wear(BossLooks.NECROMANCERS[0])
	super._ready()
	var d := _nd()
	if d != null:
		var model := _model()
		if model != null:
			model.scale = Vector3.ONE * d.model_scale
	for action: StringName in NecromancerBrain.ACTIONS:
		cooldowns[action] = 0.0
	cooldowns[PHANTOM_GAP] = 0.0
	_aura = NecroCastAura.new()
	add_child(_aura)


## Samples of every effect the spells build later, so the shader warm-up compiles them on the meshes
## and instancing they are really drawn with. The caller frees them.
func get_warmup_nodes() -> Array[Node]:
	var d := _nd()
	var beam := NecroBeam.new()
	beam.setup(d.staff_laser_width, d.staff_laser_range, d.staff_laser_aim_time, d.staff_laser_lock_time, beam_fire_material)
	var meteor := NecroMeteor.new()
	meteor.setup(d.meteor_radius, d.meteor_windup, d.meteor_speed, d.meteor_portal_radius, black_hole_material, rock_material)
	var star := NecroStar.new()
	star.setup(null, d, Vector3.UP, 1.0, star_material)
	var core := NecroOrb.new()
	core.setup(0.6, 1.0, column_material)
	var shield := NecroOrb.new()
	shield.style = &"shield"
	shield.setup(d.shield_radius, 1.0, shield_material)
	var ring := NecroRing.new()
	ring.setup(PackedFloat32Array([1.4]), 1.0, black_hole_material)
	var wave := NecroWave.new()
	wave.setup(d.last_stand_blast_radius, d.last_stand_wave_speed, d.last_stand_wave_width, wave_material)
	var column := NecroColumn.new()
	column.setup(d.revive_column_fall_time, d.revive_column_splash_radius, column_material, telegraph_material)
	var pillar := NecroPillar.new()
	pillar.setup(d.revive_beam_height, d.revive_beam_radius, d.revive_beam_extend_time, d.revive_beam_hold_time, beam_fire_material)
	var cloud := NecroCloud.new()
	cloud.setup(null, 1.0, d.cloud_duration, d.cloud_pool_spacing, d.cloud_height, d.cloud_drip_time,
			d.cloud_radius, d.cloud_pool_radius, cloud_material, cloud_material)
	var trail := NecroPoisonTrail.new()
	trail.setup(d.cloud_pool_radius, d.cloud_tick_interval, d.cloud_trail_lifetime, poison_trail_material, poison_smoke_material)
	trail.build_sample()
	var claw := NecroPhantom.new()
	claw.setup(CENTIPEDE_MODEL, _centipede_scale(), phantom_material)
	var slammer := NecroPhantom.new()
	slammer.setup(BULWARK_MODEL, _bulwark_scale(), phantom_material)
	# Skinned models: without their skeletons the first phantom still stalls.
	claw.set_meta(ShaderWarmup.WHOLE_META, true)
	slammer.set_meta(ShaderWarmup.WHOLE_META, true)
	return [SoulFire.flame(), NecroCastAura.new(), beam, meteor, star, core, shield, ring, wave, column, pillar, cloud, trail,
			claw, slammer, NecroBurst.impact(d.meteor_radius, true), NecroBurst.impact(2.0, false),
			NecroBurst.pop(0.6), NecroBurst.eruption(1.0), NecroBurst.crown(d.slam_small_radius),
			NecroBurst.slash(3.0, 3.0, 1.2), NecroBurst.collapse(d.vortex_radius), NecroBurst.whirl(d.vortex_radius, 1.0),
			NecroBurst.mark(1.0, 1.0), NecroBurst.cage(2.0, 1.0), NecroBurst.soul_release(1.0)]


## The spells are its siblings and only it ticks them, so they go when it is removed without dying.
func _exit_tree() -> void:
	super._exit_tree()
	for spell in _spells:
		if is_instance_valid(spell):
			spell.queue_free()
	_spells.clear()


## The spells hurt over a bigger area too. What spreads them out grows with them, so the gaps to stand
## in stay; the distances it keeps and casts from do not.
func _sized_fields() -> Array[StringName]:
	return [&"staff_laser_width", &"staff_laser_overshoot", &"staff_laser_min_length", &"staff_laser_range",
		&"shield_radius", &"meteor_radius", &"meteor_scatter", &"meteor_portal_height", &"meteor_portal_spread",
		&"meteor_portal_spacing", &"meteor_portal_radius", &"star_hit_radius", &"star_orb_height",
		&"teleport_blast_radius", &"teleport_wave_width", &"vortex_radius", &"vortex_stop_distance",
		&"cloud_radius", &"cloud_pool_radius", &"phantom_scale_mult", &"slam_small_radius", &"slam_large_radius",
		&"last_stand_blast_radius", &"last_stand_wave_width", &"revive_portal_radius", &"revive_beam_radius", &"revive_beam_height",
		&"revive_strike_radius", &"revive_column_splash_radius", &"revive_column_spacing"]


func _nd() -> NecromancerBossData:
	return data as NecromancerBossData


func get_name_key() -> String:
	return BossLooks.look_name_key(BossLooks.NECROMANCERS[clampi(stage - 1, 0, 1)])


func _model() -> Node3D:
	return get_node_or_null(^"Model") as Node3D


## The boss effects give the other bosses a glowing core; this one has none.
func wants_core_fx() -> bool:
	return false


## No armor, whatever the wave: the whole health bar is one layer.
func _init_boss_stats() -> void:
	super._init_boss_stats()
	max_core_hp += max_armor_hp if (data as BossData).armor_hp > 0 else 0
	max_armor_hp = 0
	current_armor_hp = 0
	current_core_hp = max_core_hp
	armorless = true
	phase_broken = true
	current_phase = Enums.BossPhase.EXPOSED
	if health != null:
		health.max_hp = max_core_hp
		health.hp = max_core_hp
	_tell_hp(0, current_core_hp, _get_phase_name())
	_tell_phase(_get_phase_name())


func _get_phase_name() -> StringName:
	return STAGE_2_PHASE if stage >= 2 else &"EXPOSED"


#region No Enrage, no structures, no stuck ladder
func enter_enrage() -> void:
	pass


func _find_structure_target() -> Node3D:
	return null


func _push_on() -> void:
	pass


func _update_stuck_detection(_delta: float) -> void:
	pass


func _update_stuck_ladder(_delta: float) -> void:
	pass


## It walks its own short steps; the crowd avoidance of the walkers would hold them back.
func _steers_without_avoidance() -> bool:
	return true


func can_be_recycled() -> bool:
	return false


func can_be_culled() -> bool:
	return false


## Nothing can aim at it during the whole stage change: no hit counts until it lands.
func can_be_targeted() -> bool:
	return not is_revive_invulnerable() and super.can_be_targeted()


func is_hidden_from_towers() -> bool:
	return is_revive_invulnerable() or super.is_hidden_from_towers()
#endregion


#region Damage and stages
## True from the fall at the end of stage 1 until the boss lands for stage 2.
func is_revive_invulnerable() -> bool:
	return revive_step != ReviveStep.NONE


## Stage 1 ends in a rise, so the hit that empties it is not a kill.
func _will_revive() -> bool:
	return stage == 1 or super._will_revive()


func take_damage(damage_input: Variant, p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
	if net_link != null:
		return net_link.send_hit(damage_input as DamageInfo)
	if is_dead or is_revive_invulnerable():
		return 0
	var info: DamageInfo = damage_input if damage_input is DamageInfo else null
	if info == null and damage_input is int:
		info = DamageInfo.new(damage_input, p_damage_type)
	if info == null:
		return 0
	var dealt := super.take_damage(info)
	if dealt > 0 and not is_dead:
		_recent_damage.append(Vector2(time_alive, float(dealt)))
		if (shield_left > 0.0 or last_stand_left > 0.0) and is_instance_valid(_bubble):
			_bubble.flash()
		_check_last_stand()
	return dealt


## Every hit is cut while the bubble or the last shield is up.
func get_taken_mult(info: DamageInfo = null) -> float:
	var mult := super.get_taken_mult(info)
	if shield_left > 0.0:
		mult *= 1.0 - _nd().shield_damage_reduction
	if last_stand_left > 0.0:
		mult *= 1.0 - _nd().last_stand_damage_reduction
	return mult


func _cut_moves() -> void:
	cancel_all_moves()
	_release_souls()


func _on_died() -> void:
	if is_dead:
		return
	if stage == 1:
		_begin_revive()
		return
	cancel_all_moves()
	sound_cue.emit(&"death")
	_release_souls()
	super._on_died()


## The death effect stands on its own: the boss no longer ticks anything and soon goes.
func _release_souls() -> void:
	var host := get_parent()
	if host == null:
		return
	var burst := NecroBurst.soul_release(scale.x * _nd().model_scale)
	burst.self_timed = true
	host.add_child(burst)
	burst.global_position = global_position
	NecroFx.shake(0.6)


func _check_last_stand() -> void:
	var d := _nd()
	if stage < 2 or last_stand_used or revive_step != ReviveStep.NONE or get_hp_fraction() > d.last_stand_hp_share:
		return
	last_stand_used = true
	cancel_all_moves()
	last_stand_left = d.last_stand_duration
	sound_cue.emit(&"shield")
	velocity = Vector3.ZERO
	_play(CLIP_COLLAPSE)
	var radius := d.shield_radius * d.model_scale / 1.5
	var dome := NecroOrb.new()
	dome.style = &"shield"
	dome.setup(radius, d.last_stand_duration, shield_material)
	dome.follow_fn = func() -> Vector3: return global_position + Vector3.UP * 0.4 * scale.x
	_add_spell(dome, global_position)
	_bubble = dome
	_add_spell(NecroBurst.cage(radius * 0.95, d.last_stand_duration), global_position)


## Sends one shock wave of the last stand out from the boss; its band hurts the commander as it passes.
func _send_wave() -> void:
	var d := _nd()
	sound_cue.emit(&"wave")
	waves_left -= 1
	_wave_clock = 0.0
	_report_ring(&"last_stand", global_position, d.last_stand_blast_radius)
	_add_spell(NecroBurst.pop(1.4 * scale.x), global_position + Vector3.UP)
	_spawn_wave(global_position, d.last_stand_blast_radius, d.last_stand_wave_speed, d.last_stand_wave_width,
			d.last_stand_blast_damage, d.last_stand_wave_knockback)


## A shock wave from centre out to radius at speed; its band (width) hurts the commander once as it
## passes, pushing it away by knockback.
func _spawn_wave(centre: Vector3, radius: float, speed: float, width: float, damage: int, knockback: float) -> void:
	var wave := NecroWave.new()
	wave.setup(radius, speed, width, wave_material)
	wave.on_sweep = func(from: float, to: float) -> bool:
		var cmd := _get_valid_commander()
		if cmd == null:
			return false
		var dist := _flat(cmd.global_position, centre)
		if dist < from - width * 0.5 or dist > to + width * 0.5:
			return false
		deal_commander_damage(cmd, DamageInfo.new(_scale_attack_damage(damage),
				Enums.DamageType.MAGIC, self, knockback, _away_from(centre, cmd)))
		return true
	_add_spell(wave, centre)


## A spell that flies, falls or shines from where the boss stands.
static func _from_afar(info: DamageInfo) -> DamageInfo:
	info.is_ranged = true
	return info


## Hurts the commander and resets the no-hit clock when its HP really went down (a dodge, an
## iframe or the commander being down do not count). Every hit of the boss and its phantoms on the
## commander goes through here.
func deal_commander_damage(cmd: Node3D, info: DamageInfo) -> bool:
	if cmd == null or not is_instance_valid(cmd) or not cmd.has_method(&"take_damage"):
		return false
	var hp_node := cmd.get(&"health") as HealthComponent
	var before := hp_node.hp if hp_node != null else 0
	cmd.take_damage(info)
	if hp_node != null and hp_node.hp < before:
		no_hit_time = 0.0
		return true
	return false
#endregion


#region Stage change
var _revive_left: float = 0.0
var _saved_layer: int = 0
## Where each column of the rain fell, by column; null for one skipped (the commander was in town).
var _column_spots: Array = []
var _columns_started: int = 0
var _column_hit_at: float = -INF
## Seconds left before the portal's pillar fires; negative when there is none to come.
var _revive_beam_left: float = -1.0
## Seconds since the boss appeared in the portal; the columns are timed from it.
var _revive_clock: float = 0.0
## Height the model sinks from in the last part of the stage change.
var _land_from: float = 0.0


## Stage 1 is over: the boss sinks into a black hole (the ground spawn clip played backwards), stays
## gone, comes down where it fell out of a portal with full HP (the portal's pillar fires on the way),
## then raises its staff for the column rain.
func _begin_revive() -> void:
	var d := _nd()
	cancel_all_moves()
	stage = 2
	current_core_hp = max_core_hp
	if health != null:
		health.hp = health.max_hp
	velocity = Vector3.ZERO
	revive_step = ReviveStep.FALL
	sound_cue.emit(&"teleport")
	_revive_left = d.revive_fall_time
	var hole := NecroRing.new()
	hole.setup(PackedFloat32Array([1.6 * scale.x]), d.revive_fall_time + 0.3, black_hole_material)
	_add_spell(hole, global_position)
	_add_spell(NecroBurst.soul_release(0.8 * scale.x), global_position)
	_play_fit(CLIP_SPAWN_GROUND, d.revive_fall_time, true)
	stage_changed.emit(stage)
	_tell_phase(_get_phase_name())
	_tell_hp(0, current_core_hp, _get_phase_name())


func _tick_revive(delta: float) -> void:
	var d := _nd()
	_revive_left -= delta
	_tick_revive_beam(delta)
	var model := _model()
	var half := d.revive_descent_height * 0.5
	match revive_step:
		ReviveStep.FALL:
			if model != null:
				model.position.y = -SINK_DEPTH * clampf(1.0 - _revive_left / maxf(0.01, d.revive_fall_time), 0.0, 1.0)
			if _revive_left <= 0.0:
				revive_step = ReviveStep.HIDDEN
				_revive_left = d.revive_hidden_time
				_set_model_visible(false)
				_look.wear(BossLooks.NECROMANCERS[1])
				_saved_layer = collision_layer
				collision_layer = 0
		ReviveStep.HIDDEN:
			if _revive_left <= 0.0:
				revive_step = ReviveStep.DESCENT
				_revive_left = d.revive_descent_time
				_revive_clock = 0.0
				if model != null:
					model.position.y = d.revive_descent_height
				_set_model_visible(true)
				# Back from the portal: the Knight's undying glow until it stands on the ground.
				_set_model_flag(&"set_invulnerable", true)
				_play(CLIP_CAST_LONG)
				_open_revive_portal()
				_column_spots.clear()
				_columns_started = 0
		ReviveStep.DESCENT, ReviveStep.HOVER:
			_revive_clock += delta
			_keep_casting()
			if revive_step == ReviveStep.DESCENT:
				if model != null:
					model.position.y = lerpf(half, d.revive_descent_height, clampf(_revive_left / maxf(0.01, d.revive_descent_time), 0.0, 1.0))
				if _revive_left <= 0.0:
					revive_step = ReviveStep.HOVER
			elif model != null:
				# Keeps sinking slowly while the rain falls, never standing still in the air.
				var span := maxf(0.01, _land_start_time() - d.revive_descent_time)
				var k := clampf((_revive_clock - d.revive_descent_time) / span, 0.0, 1.0)
				model.position.y = lerpf(half, d.revive_descent_height * d.revive_hover_low_share, k)
			_tick_revive_columns()
			if _columns_started >= ceili(float(d.revive_column_count) * d.revive_land_share):
				revive_step = ReviveStep.LANDING
				_revive_left = d.revive_land_time
				_land_from = model.position.y if model != null else half
		ReviveStep.LANDING:
			_revive_clock += delta
			_keep_casting()
			_tick_revive_columns()
			if model != null:
				model.position.y = _land_from * clampf(_revive_left / maxf(0.01, d.revive_land_time), 0.0, 1.0)
			if _revive_left <= 0.0 and _columns_done():
				if model != null:
					model.position.y = 0.0
				collision_layer = _saved_layer
				revive_step = ReviveStep.NONE
				_set_model_flag(&"set_invulnerable", false)
				_play(CLIP_IDLE)
				_add_spell(NecroBurst.landing(4.0 * scale.x), global_position)
				NecroFx.shake(0.3)


## The casting clip runs over and over while the boss comes down.
func _keep_casting() -> void:
	if anim_player != null and not anim_player.is_playing():
		_play(CLIP_CAST_LONG)


## Seconds from the boss appearing to the start of the last stretch down: when revive_land_share of
## the columns have started.
func _land_start_time() -> float:
	var d := _nd()
	var count := ceili(float(d.revive_column_count) * d.revive_land_share)
	return _first_column_time() + float(maxi(0, count - 1)) * d.revive_column_interval


## Seconds from the boss appearing to the first column: the pillar's windup, its drop and the delay.
func _first_column_time() -> float:
	var d := _nd()
	return d.revive_beam_windup + d.revive_beam_extend_time + d.revive_column_delay


func _tick_revive_columns() -> void:
	var d := _nd()
	var t := _revive_clock - _first_column_time()
	while _columns_started < d.revive_column_count and t >= float(_columns_started) * d.revive_column_interval:
		_column_spots.append(_next_column_spot())
		if _column_spots.back() != null:
			_drop_column(_column_spots.back())
		_columns_started += 1


## Where the next column falls: on the commander every revive_aimed_column_every seconds, at random
## around it otherwise, clear of the columns still falling; null while it is in town (or gone).
func _next_column_spot() -> Variant:
	var d := _nd()
	var cmd := _get_valid_commander()
	if cmd == null:
		return null
	var i := _columns_started
	var aim_step := maxi(1, roundi(d.revive_aimed_column_every / maxf(0.01, d.revive_column_interval)))
	if i % aim_step == 0:
		return cmd.global_position
	var in_air: Array = []
	for j in _column_spots.size():
		if _column_spots[j] != null and float(i - j) * d.revive_column_interval < d.revive_column_fall_time:
			in_air.append(_column_spots[j])
	return NecromancerRules.column_spot(cmd.global_position, d.revive_strike_radius, in_air, d.revive_column_spacing, _ai_roll)


## True once every column has started and the last one has splashed.
func _columns_done() -> bool:
	var d := _nd()
	if _columns_started < d.revive_column_count:
		return false
	var end := _first_column_time() + float(maxi(0, d.revive_column_count - 1)) * d.revive_column_interval \
			+ d.revive_column_fall_time + NecroColumn.SPLASH_TIME
	return _revive_clock >= end


## Columns started so far in the stage change.
func columns_started() -> int:
	return _columns_started


func _drop_column(spot: Vector3) -> void:
	var d := _nd()
	spot.y = global_position.y
	var column := NecroColumn.new()
	column.size = scale.x
	column.setup(d.revive_column_fall_time, d.revive_column_splash_radius, column_material, telegraph_material)
	column.on_land = func(centre: Vector3, radius: float) -> void:
		sound_cue.emit(&"column")
		_report_ring(&"column", centre, radius)
		_add_spell(NecroBurst.impact(radius, false), centre)
		var cmd := _get_valid_commander()
		if cmd == null or time_alive - _column_hit_at < d.revive_column_hit_gap:
			return
		if Vector2(cmd.global_position.x - centre.x, cmd.global_position.z - centre.z).length() > radius:
			return
		if deal_commander_damage(cmd, DamageInfo.new(_scale_attack_damage(d.revive_column_damage), Enums.DamageType.MAGIC, self)):
			_column_hit_at = time_alive
	_add_spell(column, spot)
	_warn_ring(spot, d.revive_column_splash_radius, d.revive_column_fall_time)


## A portal opens high over the spot, the boss drops out of it, and the pillar's warning ring shows on
## the ground.
func _open_revive_portal() -> void:
	sound_cue.emit(&"revive")
	var d := _nd()
	var portal := NecroRing.new()
	portal.setup(PackedFloat32Array([d.revive_portal_radius]), maxf(d.revive_descent_time, d.revive_beam_windup) + 0.6, black_hole_material)
	_add_spell(portal, global_position + Vector3.UP * (d.revive_descent_height + 2.0))
	_warn_ring(global_position, d.revive_beam_radius, d.revive_beam_windup)
	_revive_beam_left = d.revive_beam_windup


## Counts down to the pillar, then makes it burst up out of the ground under the boss.
func _tick_revive_beam(delta: float) -> void:
	if _revive_beam_left < 0.0:
		return
	_revive_beam_left -= delta
	if _revive_beam_left > 0.0:
		return
	_revive_beam_left = -1.0
	var d := _nd()
	var pillar := NecroPillar.new()
	sound_cue.emit(&"big_laser")
	pillar.setup(d.revive_beam_height, d.revive_beam_radius, d.revive_beam_extend_time, d.revive_beam_hold_time, beam_fire_material)
	pillar.on_land = func(centre: Vector3, radius: float) -> void:
		_report_ring(&"revive_beam", centre, radius)
		_add_spell(NecroBurst.eruption_ring(radius), centre)
		NecroFx.shake(0.7)
		var cmd := _get_valid_commander()
		if cmd != null and _flat(cmd.global_position, centre) <= radius:
			deal_commander_damage(cmd, _from_afar(DamageInfo.new(_scale_attack_damage(d.revive_beam_damage), Enums.DamageType.MAGIC, self)))
	_add_spell(pillar, global_position)
#endregion


#region Brain
## True while the boss changes stage or holds its last shield: it casts nothing and does not move.
func is_holding() -> bool:
	return revive_step != ReviveStep.NONE or last_stand_left > 0.0 or waves_left > 0


func build_situation() -> NecromancerBrain.Situation:
	var s := NecromancerBrain.Situation.new()
	s.phase = stage
	s.time_alive = time_alive
	s.no_hit_time = no_hit_time
	s.town_time = town_time
	s.holding = is_holding()
	s.summons_alive = summons_alive()
	var recent := 0.0
	for e: Vector2 in _recent_damage:
		recent += e.y
	s.recent_damage_taken = recent / maxf(1.0, float(health.max_hp if health != null else 1))
	s.cd_staff_laser = cooldowns.get(NecromancerBrain.STAFF_LASER, 0.0)
	s.cd_big_laser = cooldowns.get(NecromancerBrain.BIG_LASER, 0.0)
	s.cd_shield = cooldowns.get(NecromancerBrain.SHIELD, 0.0)
	s.cd_meteor = cooldowns.get(NecromancerBrain.METEOR, 0.0)
	s.cd_star_rain = cooldowns.get(NecromancerBrain.STAR_RAIN, 0.0)
	s.cd_summon = cooldowns.get(NecromancerBrain.SUMMON, 0.0)
	s.cd_phantom = cooldowns.get(PHANTOM_GAP, 0.0)
	s.cd_combo = cooldowns.get(NecromancerBrain.PHANTOM_COMBO, 0.0)
	s.cd_cloud = cooldowns.get(NecromancerBrain.POISON_CLOUD, 0.0)
	s.cd_slam = cooldowns.get(NecromancerBrain.PHANTOM_SLAM, 0.0)
	s.cd_teleport = cooldowns.get(NecromancerBrain.TELEPORT, 0.0)
	s.cd_vortex = cooldowns.get(NecromancerBrain.VORTEX, 0.0)
	s.cd_reposition = cooldowns.get(NecromancerBrain.REPOSITION, 0.0)
	s.cd_chase = cooldowns.get(NecromancerBrain.CHASE, 0.0)
	var cmd := _get_valid_commander()
	s.commander_valid = cmd != null
	if cmd != null:
		s.dist = _flat_distance(cmd.global_position)
	return s


## The brain's pick right now; remembers the scores for the debug scenes.
func choose_action() -> StringName:
	var d := _nd()
	if d == null:
		return &""
	last_scores = NecromancerBrain.score_all(build_situation(), d)
	if not ai_moves:
		last_scores[NecromancerBrain.REPOSITION] = 0.0
		last_scores[NecromancerBrain.CHASE] = 0.0
	last_decision = NecromancerBrain.pick(last_scores, d, _ai_roll)
	return last_decision


## Live summons of this boss on the map.
func summons_alive() -> int:
	var n := 0
	for unit in get_tree().get_nodes_in_group(&"necro_summon"):
		if is_instance_valid(unit) and not bool(unit.get(&"is_dead")):
			n += 1
	return n
#endregion


#region Update
## The elite column goes where the model goes: into the ground, away, and down from the portal.
## Both sides of a co-op run make the clips of every form at once, for a clip travels by its place in the list.
func make_all_clips() -> void:
	if anim_player == null:
		return
	for form: StringName in NecromancerPosture.POSES:
		for base: StringName in NecromancerPosture.POSES[form]:
			NecromancerPosture.clip(anim_player, base, form)


func _process(_delta: float) -> void:
	if not is_elite or _markers == null:
		return
	var model := _model()
	if model == null:
		return
	_markers.visible = model.visible
	if not is_equal_approx(_markers.position.y, model.position.y):
		_markers.position.y = model.position.y


func _update_state(delta: float) -> void:
	if current_state == Enums.EnemyState.SPAWN:
		spawn_grace = false
		is_in_spawn_zone = false
		change_state(Enums.EnemyState.ADVANCE)
	var d := _nd()
	if d == null:
		return
	time_alive += delta
	no_hit_time += delta
	_tick_clocks(delta)
	_tick_spells(delta)
	velocity.x = 0.0
	velocity.z = 0.0
	if revive_step != ReviveStep.NONE:
		_tick_revive(delta)
		return
	if last_stand_left > 0.0:
		last_stand_left = maxf(0.0, last_stand_left - delta)
		if anim_player != null and not anim_player.is_playing():
			_play(CLIP_COLLAPSED)
		if last_stand_left <= 0.0:
			_play_fit(CLIP_COLLAPSE, d.last_stand_rise_time, true)
			waves_left = d.last_stand_wave_count
			_send_wave()
		return
	if waves_left > 0:
		_wave_clock += delta
		if _wave_clock >= d.last_stand_wave_interval:
			_send_wave()
		if waves_left <= 0:
			_play(CLIP_IDLE)
		return
	if current_action != &"":
		_action_time += delta
		_tick_action(delta)
		return
	_face_commander(delta, d.ai_turn_rate_deg)
	if not brain_enabled:
		return
	_think_timer -= delta
	if _think_timer > 0.0:
		if not _wander(delta):
			_idle()
		return
	_think_timer = d.ai_think_interval
	var action := choose_action()
	if action != &"":
		start_action(action)
	elif not _wander(delta):
		_idle()


func _idle() -> void:
	if anim_player != null and anim_player.current_animation != _clip(CLIP_IDLE):
		_play(CLIP_IDLE)


## Between moves the boss circles the commander to one side, drifting toward _wander_range (both
## picked after each move), still facing it; a commander out of chase_range is walked after instead.
## Returns false when it does not move.
func _wander(_delta: float) -> bool:
	var d := _nd()
	var cmd := _get_valid_commander()
	if not ai_moves or cmd == null or d.wander_speed_mult <= 0.0:
		return false
	var to_cmd := cmd.global_position - global_position
	to_cmd.y = 0.0
	var dist := to_cmd.length()
	if dist < 0.1:
		return false
	if dist > d.chase_range:
		_walk_to(cmd.global_position, d.chase_speed_mult)
		return true
	var radial := to_cmd / dist
	var drift := clampf((dist - _wander_range) / WANDER_EASE, -1.0, 1.0)
	if drift < 0.0:
		drift *= d.wander_back_share
	var dir := (radial.cross(Vector3.UP) * _wander_side + radial * drift).normalized()
	_walk_to(global_position + dir * 2.0, d.wander_speed_mult)
	return true


## Walks toward goal along the navmesh at speed_mult of the run speed, the clip in step with it.
func _walk_to(goal: Vector3, speed_mult: float) -> void:
	var dir := _way_to(goal)
	var speed := _move_speed() * speed_mult
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	var pace := maxf(1.0, speed_mult)
	if anim_player != null and (anim_player.current_animation != _clip(CLIP_WALK)
			or not is_equal_approx(anim_player.get_playing_speed(), pace)):
		_play(CLIP_WALK, pace)


## Flat direction of the next step toward goal, along the navmesh when there is one; zero at the goal.
func _way_to(goal: Vector3) -> Vector3:
	var way := goal - global_position
	if nav != null and _has_navmesh():
		nav.target_position = goal
		var next := nav.get_next_path_position() - global_position
		next.y = 0.0
		if next.length_squared() > 0.0001:
			way = next
	way.y = 0.0
	return way.normalized() if way.length_squared() > 0.0001 else Vector3.ZERO


func _tick_clocks(delta: float) -> void:
	var heroes := Heroes.all(get_tree())
	if not heroes.is_empty() and heroes.all(_is_in_town):
		town_time += delta
	else:
		town_time = 0.0
	for action in cooldowns:
		cooldowns[action] = maxf(0.0, float(cooldowns[action]) - delta)
	if shield_left > 0.0:
		shield_left = maxf(0.0, shield_left - delta)
	while not _recent_damage.is_empty() and _recent_damage[0].x < time_alive - _nd().shield_recent_window:
		_recent_damage.pop_front()


func _is_in_town(hero: Node) -> bool:
	return hero.has_method(&"is_in_town") and hero.is_in_town()


## Starts a brain action by name: its cooldown starts now and its windup runs first.
func start_action(action: StringName) -> void:
	var d := _nd()
	current_action = action
	_action_time = 0.0
	match action:
		NecromancerBrain.REPOSITION:
			cooldowns[action] = d.reposition_cooldown
			_walked = 0.0
			_play(CLIP_WALK)
		NecromancerBrain.CHASE:
			cooldowns[action] = d.chase_cooldown
		NecromancerBrain.STAFF_LASER:
			cooldowns[action] = d.staff_laser_cooldown
			_start_staff_laser()
		NecromancerBrain.BIG_LASER:
			cooldowns[action] = d.big_laser_cooldown
			_start_big_laser()
		NecromancerBrain.SHIELD:
			cooldowns[action] = d.shield_cooldown
			_start_shield()
		NecromancerBrain.METEOR:
			cooldowns[action] = d.meteor_cooldown
			_start_meteor()
		NecromancerBrain.STAR_RAIN:
			cooldowns[action] = d.star_cooldown
			_start_star_rain()
		NecromancerBrain.SUMMON:
			cooldowns[action] = d.summon_cooldown
			_start_summon()
		NecromancerBrain.PHANTOM_COMBO, NecromancerBrain.PHANTOM_SLAM:
			cooldowns[PHANTOM_GAP] = d.phantom_cooldown_phase2 if stage >= 2 else d.phantom_cooldown_phase1
			cooldowns[action] = d.combo_cooldown if action == NecromancerBrain.PHANTOM_COMBO else d.slam_cooldown
			_start_phantom(action)
		NecromancerBrain.POISON_CLOUD:
			cooldowns[action] = d.cloud_cooldown
			_start_poison_cloud()
		NecromancerBrain.TELEPORT:
			cooldowns[action] = d.teleport_cooldown * (d.teleport_cooldown_phase2_mult if stage >= 2 else 1.0)
			_start_teleport()
		NecromancerBrain.VORTEX:
			cooldowns[action] = d.vortex_cooldown
			_start_vortex()
		_:
			current_action = &""
	# A move that could not start has already ended; the black hole and the walks have their own look.
	if _aura != null and current_action == action and action != NecromancerBrain.REPOSITION \
			and action != NecromancerBrain.CHASE and action != NecromancerBrain.TELEPORT:
		_aura.begin(_cast_left)


## Runs the move in progress; a move ends when its cast is over (_finish_action).
func _tick_action(delta: float) -> void:
	match current_action:
		NecromancerBrain.REPOSITION:
			_tick_reposition(delta)
			return
		NecromancerBrain.CHASE:
			_tick_chase(delta)
			return
		NecromancerBrain.PHANTOM_COMBO, NecromancerBrain.PHANTOM_SLAM:
			_tick_phantom(delta)
			# The move lasts as long as its last phantom does.
			if _cast_released and _phantom_pending.is_empty() and not _phantoms_left():
				_finish_action()
				return
		NecromancerBrain.STAR_RAIN:
			_tick_star_rain(delta)
		NecromancerBrain.TELEPORT:
			_tick_teleport()
		NecromancerBrain.VORTEX:
			if _tick_vortex(delta):
				return
		NecromancerBrain.STAFF_LASER:
			# Goes on turning with the commander between the beams of stage 2.
			if _cast_released:
				_face_commander(delta, _nd().ai_turn_rate_deg)
	_tick_cast(delta)


## The move is over: the boss waits action_gap_min to action_gap_max seconds before the next one
## (the _phase2 pair in stage 2).
func _finish_action() -> void:
	current_action = &""
	if _aura != null:
		_aura.end()
	velocity.x = 0.0
	velocity.z = 0.0
	var d := _nd()
	if d == null:
		_think_timer = 0.0
	elif stage >= 2 or is_ally:
		_think_timer = lerpf(d.action_gap_min_phase2, d.action_gap_max_phase2, _ai_roll())
	else:
		_think_timer = lerpf(d.action_gap_min, d.action_gap_max, _ai_roll())
	_wander_side = 1.0 if _ai_roll() < 0.5 else -1.0
	if d != null:
		_wander_range = lerpf(d.wander_range_min, d.wander_range_max, _ai_roll())


## Stops whatever runs: the move, its hit zones, phantoms, stars and meteors still on their way.
func cancel_all_moves() -> void:
	sound_cue.emit(&"cancel")
	current_action = &""
	_action_time = 0.0
	shield_left = 0.0
	if _aura != null:
		_aura.end()
	_cancel_cast()
	_cancel_warnings()
	_vortex_wait = -1.0
	_force_wide_slam = false
	_revive_beam_left = -1.0
	waves_left = 0
	_set_model_visible(true)
	# A black hole cut short leaves the model sunk.
	if _model() != null:
		_model().position.y = 0.0
	_phantom_pending.clear()
	_phantom_live.clear()
	for spell in _spells:
		if is_instance_valid(spell):
			spell.vanish()
	_spells.clear()
	for group: StringName in [&"necro_phantom", &"necro_hitzone", &"necro_projectile"]:
		for node in get_tree().get_nodes_in_group(group):
			if not is_instance_valid(node):
				continue
			if node.get(&"owner_boss") != null and node.get(&"owner_boss") != self:
				continue
			if node.has_method(&"vanish"):
				node.vanish()
			else:
				node.queue_free()
#endregion


#region Cast (windup, release, follow-through)
var _cast_left: float = 0.0
var _cast_after: float = 0.0
var _cast_release: Callable = Callable()
var _cast_face: bool = true
var _cast_released: bool = false


## Every move runs through here: windup seconds with clip playing (facing the commander when face),
## then release runs once, then after seconds pass before the boss thinks again.
func _begin_cast(windup: float, clip: StringName, release: Callable, after: float, face: bool = true) -> void:
	_cast_left = windup
	_cast_after = after
	_cast_release = release
	_cast_face = face
	_cast_released = false
	_play(clip)
	if windup <= 0.0:
		_release_cast()


func _tick_cast(delta: float) -> void:
	if not _cast_released:
		_cast_left -= delta
		if _cast_face:
			_face_commander(delta, _nd().ai_turn_rate_deg)
		if _cast_left <= 0.0:
			_release_cast()
		return
	_cast_after -= delta
	if _cast_after <= 0.0:
		_finish_action()


func _release_cast() -> void:
	_cast_released = true
	var release := _cast_release
	_cast_release = Callable()
	if release.is_valid():
		release.call()


## True once the move's windup is over.
func is_cast_released() -> bool:
	return _cast_released


func _cancel_cast() -> void:
	_cast_left = 0.0
	_cast_after = 0.0
	_cast_release = Callable()
	_cast_released = false
#endregion


#region Reposition and chase
var _walked: float = 0.0
## Side the boss circles to between moves: 1 or -1.
var _wander_side: float = 1.0
## Distance to the commander the boss drifts toward between moves.
var _wander_range: float = 8.0
## Metres off _wander_range at which the drift is at its strongest.
const WANDER_EASE := 3.0


## A short step back into the keep band: at most reposition_max_distance, then the boss stops.
func _tick_reposition(delta: float) -> void:
	var d := _nd()
	var cmd := _get_valid_commander()
	if cmd == null or _action_time >= d.reposition_max_time or _walked >= d.reposition_max_distance:
		_finish_action()
		return
	var dist := _flat_distance(cmd.global_position)
	if dist >= d.keep_range_min + 0.5 and dist <= d.keep_range_max - 0.5:
		_finish_action()
		return
	var away := global_position - cmd.global_position
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = -_facing()
	var goal := cmd.global_position + away.normalized() * (d.keep_range_min + d.keep_range_max) * 0.5
	goal.y = global_position.y
	var dir := _way_to(goal)
	if dir == Vector3.ZERO:
		_finish_action()
		return
	var speed := minf(_move_speed(), (d.reposition_max_distance - _walked) / maxf(0.0001, delta))
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	_walked += speed * delta
	# Walks backwards while it keeps facing the commander, so its casts never point away.
	_face_commander(delta, d.ai_turn_rate_deg)


## Walks after a commander that keeps away, until it is within chase_stop_range or time is up.
func _tick_chase(delta: float) -> void:
	var d := _nd()
	var cmd := _get_valid_commander()
	if cmd == null or _action_time >= d.chase_max_time or _flat_distance(cmd.global_position) <= d.chase_stop_range:
		_finish_action()
		return
	_walk_to(cmd.global_position, d.chase_speed_mult)
	_face_commander(delta, d.ai_turn_rate_deg)


## Metres the current step has covered.
func walked_distance() -> float:
	return _walked
#endregion


#region Spell nodes and helpers
@export_group("Spell Materials")
@export var beam_fire_material: Material = preload("res://art/materials/necro_beam_fire.tres")
@export var telegraph_material: Material = preload("res://art/materials/necro_telegraph.tres")
@export var rock_material: Material = preload("res://art/materials/necro_rock.tres")
@export var star_material: Material = preload("res://art/materials/necro_star.tres")
@export var shield_material: Material = preload("res://art/materials/necro_shield.tres")
@export var black_hole_material: Material = preload("res://art/materials/necro_black_hole.tres")
@export var column_material: Material = preload("res://art/materials/necro_column.tres")
@export var wave_material: Material = preload("res://art/materials/necro_wave.tres")
@export var cloud_material: Material = preload("res://art/materials/necro_cloud.tres")
@export var poison_trail_material: Material = preload("res://art/materials/necro_poison_trail.tres")
@export var poison_smoke_material: Material = preload("res://art/materials/necro_poison_smoke.tres")
@export var phantom_material: ShaderMaterial = preload("res://art/materials/necro_phantom.tres")


func _add_spell(spell: NecroSpell, at: Vector3) -> NecroSpell:
	spell.owner_boss = self
	var host := get_parent() if get_parent() != null else self
	host.add_child(spell)
	spell.global_position = at
	_spells.append(spell)
	if spell is NecroBurst:
		_tell_burst.call_deferred(spell)
	return spell


## A burst may still be turned by whoever asked for it in this tick.
func _tell_burst(burst: Variant) -> void:
	if is_instance_valid(burst) and (burst as Node).is_inside_tree():
		CoopMode.tell(["necro", burst.recipe, burst.global_position, burst.rotation.y])


func _tick_spells(delta: float) -> void:
	var i := 0
	while i < _spells.size():
		var node: Variant = _spells[i]
		if not is_instance_valid(node) or (node as Node).is_queued_for_deletion():
			_spells.remove_at(i)
			continue
		var spell := node as NecroSpell
		if not spell.tick(delta):
			spell.vanish()
			_spells.remove_at(i)
			continue
		i += 1


## The game's warning ring on the ground for duration seconds.
func _warn_ring(pos: Vector3, radius: float, duration: float) -> void:
	send_area_warning(TELEGRAPH_KIND, pos, radius, duration)
	_remember_warning(pos, duration)


## The game's warning box (width > 0) or sector (arc_deg > 0) laid from origin along forward.
func _warn_shape(origin: Vector3, forward: Vector3, reach: float, arc_deg: float, width: float, duration: float) -> void:
	send_swing_warning(TELEGRAPH_KIND, origin, forward, reach, arc_deg, width, duration)
	_remember_warning(origin, duration)


func _remember_warning(pos: Vector3, duration: float) -> void:
	_warnings = _warnings.filter(func(w: Vector4) -> bool: return w.w > time_alive)
	_warnings.append(Vector4(pos.x, pos.y, pos.z, time_alive + duration))


## Takes the warnings of the moves that were cut short off the ground.
func _cancel_warnings() -> void:
	for w in _warnings:
		if w.w > time_alive:
			EventBus.telegraph_cancelled.emit(TELEGRAPH_KIND, Vector3(w.x, w.y, w.z))
	_warnings.clear()


func _flat_distance(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()


func _away_from(centre: Vector3, target: Node3D) -> Vector3:
	var dir := target.global_position - centre
	dir.y = 0.0
	return dir.normalized() if dir.length_squared() > 0.0001 else -_facing()


func _face_commander(delta: float, rate_deg: float) -> void:
	var cmd := _get_valid_commander()
	if cmd == null:
		return
	var to := cmd.global_position - global_position
	if Vector2(to.x, to.z).length_squared() < 0.0001:
		return
	var want := atan2(to.x, to.z)
	var step := deg_to_rad(rate_deg) * delta
	rotation.y = rotation.y + clampf(wrapf(want - rotation.y, -PI, PI), -step, step)


## The clip as the form he wears carries it.
func _clip(base: StringName) -> StringName:
	if anim_player == null or _look == null:
		return base
	return NecromancerPosture.clip(anim_player, base, _look.worn)


func _play(clip: StringName, speed: float = 1.0) -> void:
	clip = _clip(clip)
	if anim_player == null or not anim_player.has_animation(clip):
		return
	anim_player.play(clip, 0.15, speed)


## Plays clip stretched to last seconds; backwards plays it from its end to its start.
func _play_fit(clip: StringName, seconds: float, backwards: bool = false) -> void:
	clip = _clip(clip)
	if anim_player == null or not anim_player.has_animation(clip):
		return
	var speed := anim_player.get_animation(clip).length / maxf(0.05, seconds)
	if backwards:
		anim_player.play(clip, 0.1, -speed, true)
	else:
		anim_player.play(clip, 0.1, speed)


func _set_model_visible(on: bool) -> void:
	var model := _model()
	if model != null:
		model.visible = on


func _fortress() -> Node3D:
	return get_tree().get_first_node_in_group(&"fortress") as Node3D


## A point in front of the boss at chest height, where its lasers start.
func _cast_point() -> Vector3:
	var sc := _nd().model_scale / 1.5 * scale.x
	return global_position + _facing() * 1.2 * sc + Vector3.UP * 1.5 * sc


## Where a staff beam starts: on the commander's side of the boss wherever the boss faces, and short of
## a commander standing closer than that, so the beam never runs back through the boss.
func _staff_beam_origin() -> Vector3:
	var cmd := _get_valid_commander()
	if cmd == null:
		return _cast_point()
	var to_cmd := cmd.global_position - global_position
	to_cmd.y = 0.0
	if to_cmd.length_squared() < 0.0001:
		return _cast_point()
	var sc := _nd().model_scale / 1.5 * scale.x
	return global_position + to_cmd.limit_length(minf(1.2 * sc, to_cmd.length() * 0.5)) + Vector3.UP * 1.5 * sc


func _commander_aim() -> Vector3:
	var cmd := _get_valid_commander()
	return (cmd.global_position + Vector3.UP) if cmd != null else _cast_point() + _facing()
#endregion


#region Lasers
## One beam in stage 1; in stage 2 staff_laser_phase2_beams of them, each aiming on its own and firing
## staff_laser_phase2_gap after the one before.
func _start_staff_laser() -> void:
	var d := _nd()
	sound_cue.emit(&"charge")
	var beams := d.staff_laser_phase2_beams if stage >= 2 else 1
	for i in beams:
		_add_staff_beam(d.staff_laser_aim_time + float(i) * d.staff_laser_phase2_gap)
	_begin_cast(d.staff_laser_aim_time, CLIP_CAST, Callable(),
			float(beams - 1) * d.staff_laser_phase2_gap + d.staff_laser_lock_time + d.staff_laser_extend_time + 0.3)


func _add_staff_beam(aim_time: float) -> void:
	var d := _nd()
	var beam := NecroBeam.new()
	beam.setup(d.staff_laser_width, d.staff_laser_range, aim_time, d.staff_laser_lock_time,
			beam_fire_material)
	beam.min_length = d.staff_laser_min_length
	beam.overshoot = d.staff_laser_overshoot
	beam.extend_time = d.staff_laser_extend_time
	beam.fired.connect(func() -> void: sound_cue.emit(&"laser"))
	beam.origin_fn = _staff_beam_origin
	beam.aim_fn = _commander_aim
	beam.targets_fn = func() -> Array:
		var cmd := _get_valid_commander()
		return [cmd] if cmd != null else []
	beam.on_hit = func(t: Node3D) -> void:
		deal_commander_damage(t, _from_afar(DamageInfo.new(_scale_attack_damage(d.staff_laser_damage), Enums.DamageType.MAGIC, self)))
	beam.on_lock = func(origin: Vector3, forward: Vector3, reach: float, duration: float) -> void:
		_warn_shape(origin, forward, reach, 0.0, d.staff_laser_width, duration)
		_report_box(&"staff_laser", origin, forward, reach, d.staff_laser_width)
		_play(CLIP_CAST_SHOOT)
	_add_spell(beam, global_position)


## A wide laser always at the Fortress: a quarter of its max HP as true damage, and a hit on a
## commander standing in its path.
func _start_big_laser() -> void:
	var d := _nd()
	var fortress := _fortress()
	if fortress == null:
		_finish_action()
		return
	# Turns to the Fortress first, so the beam leaves from its front and the box never covers the boss.
	var to_fortress := fortress.global_position - global_position
	if Vector2(to_fortress.x, to_fortress.z).length_squared() > 0.0001:
		rotation.y = atan2(to_fortress.x, to_fortress.z)
	var width := d.staff_laser_width * d.big_laser_width_mult
	sound_cue.emit(&"big_charge")
	var beam := NecroBeam.new()
	beam.setup(width, d.big_laser_range, d.big_laser_charge_time, d.staff_laser_lock_time,
			beam_fire_material)
	beam.extend_time = d.big_laser_extend_time
	beam.fired.connect(func() -> void:
		sound_cue.emit(&"big_laser")
		NecroFx.shake(0.6))
	beam.origin_fn = _cast_point
	beam.aim_fn = func() -> Vector3:
		return fortress.global_position + Vector3.UP * 2.0 if is_instance_valid(fortress) else _cast_point() + _facing()
	beam.targets_fn = func() -> Array:
		var out: Array = [fortress] if is_instance_valid(fortress) else []
		var cmd := _get_valid_commander()
		if cmd != null:
			out.append(cmd)
		return out
	beam.on_hit = func(t: Node3D) -> void:
		if _is_hero(t):
			deal_commander_damage(t, _from_afar(DamageInfo.new(_scale_attack_damage(d.big_laser_commander_damage), Enums.DamageType.MAGIC, self)))
			return
		var hp_node := t.get(&"health") as HealthComponent
		if hp_node == null or not t.has_method(&"take_damage"):
			return
		t.take_damage(DamageInfo.true_damage(ceili(hp_node.max_hp * d.big_laser_fortress_share), self))
	beam.on_lock = func(origin: Vector3, forward: Vector3, reach: float, duration: float) -> void:
		_warn_shape(origin, forward, reach, 0.0, width, duration)
		_report_box(&"big_laser", origin, forward, reach, width)
		_play(CLIP_CAST_SHOOT)
	_add_spell(beam, global_position)
	_begin_cast(d.big_laser_charge_time, CLIP_CAST_LONG, Callable(), d.staff_laser_lock_time + d.big_laser_extend_time + 0.3, false)
#endregion


#region Shield
## A bubble around the boss: for shield_duration every hit, from any side, does half its damage. The
## boss goes on fighting inside it.
func _start_shield() -> void:
	var d := _nd()
	_begin_cast(d.shield_windup, CLIP_RAISE, func() -> void:
		shield_left = d.shield_duration
		sound_cue.emit(&"shield")
		var bubble := NecroOrb.new()
		bubble.style = &"shield"
		_bubble = bubble
		bubble.setup(d.shield_radius * d.model_scale / 1.5, d.shield_duration, shield_material)
		bubble.follow_fn = func() -> Vector3: return global_position + Vector3.UP * 1.3 * scale.x * d.model_scale / 1.5
		_add_spell(bubble, global_position), 0.3, false)
#endregion


#region Meteors and stars
## Portals open upright at random over the boss's head; after the windup the rocks fly one after another,
## meteor_interval apart. Each rock picks its ring only as it leaves: the commander's spot then (the
## later rocks scattered around it), and its warning ring shows from that moment until it lands.
## A commander that hides in the Fortress quarter past meteor_town_delay gets the rocks on the Fortress.
func _start_meteor() -> void:
	var d := _nd()
	var fortress: Node3D = null
	if _get_valid_commander() == null:
		fortress = _fortress() if town_time >= d.meteor_town_delay else null
		if fortress == null:
			_finish_action()
			return
		var to_fortress := fortress.global_position - global_position
		if Vector2(to_fortress.x, to_fortress.z).length_squared() > 0.0001:
			rotation.y = atan2(to_fortress.x, to_fortress.z)
	var count := d.meteor_count_phase2 if stage >= 2 else d.meteor_count
	var interval := d.meteor_interval_phase2 if stage >= 2 else d.meteor_interval
	var portals: Array = []
	for i in count:
		var portal := NecromancerRules.column_spot(global_position, d.meteor_portal_spread, portals, d.meteor_portal_spacing, _ai_roll) \
				+ Vector3.UP * d.meteor_portal_height
		portals.append(Vector3(portal.x, global_position.y, portal.z))
		var scatter := i > 0
		var meteor := NecroMeteor.new()
		meteor.size = scale.x
		meteor.setup(d.meteor_radius, d.meteor_windup + interval * float(i), d.meteor_speed, d.meteor_portal_radius,
				black_hole_material, rock_material)
		meteor.grow_distance = d.meteor_grow_distance
		meteor.aim_fn = func() -> Vector3:
			var t: Node3D = fortress if fortress != null and is_instance_valid(fortress) else _get_valid_commander()
			var at := t.global_position if t != null else global_position + _facing() * d.keep_range_min
			at.y = global_position.y
			return at
		meteor.on_launch = func(start: Vector3) -> Vector3:
			sound_cue.emit(&"meteor")
			var target: Vector3 = meteor.aim_fn.call()
			if scatter:
				var ang := _ai_roll() * TAU
				target += Vector3(cos(ang), 0.0, sin(ang)) * d.meteor_scatter * sqrt(_ai_roll())
			_warn_ring(target, d.meteor_radius, start.distance_to(target) / maxf(0.1, d.meteor_speed))
			return target
		meteor.on_land = func(centre: Vector3, radius: float) -> void:
			sound_cue.emit(&"impact")
			_report_ring(&"meteor", centre, radius)
			_add_spell(NecroBurst.impact(radius, true), centre)
			if fortress != null:
				if is_instance_valid(fortress) and fortress.has_method(&"take_damage"):
					fortress.take_damage(DamageInfo.new(_scale_attack_damage(d.meteor_damage), Enums.DamageType.MAGIC, self))
				return
			var t := _get_valid_commander()
			if t != null and Vector2(t.global_position.x - centre.x, t.global_position.z - centre.z).length() <= radius:
				deal_commander_damage(t, _from_afar(DamageInfo.new(_scale_attack_damage(d.meteor_damage), Enums.DamageType.MAGIC, self)))
		_add_spell(meteor, portal)
	_begin_cast(d.meteor_windup, CLIP_CAST, Callable(), interval * float(maxi(0, count - 1)) + 0.5)


var _stars_thrown: int = 0
var _star_clock: float = 0.0


## The boss points up, a big orb gathers over it, then throws a star every star_interval for the rest
## of the cast (star_count at most). Stars fly at star_speed_mult of the commander's run speed.
func _start_star_rain() -> void:
	var d := _nd()
	_stars_thrown = 0
	_star_clock = 0.0
	var orb := NecroOrb.new()
	orb.setup(0.6 * scale.x, d.star_windup + _star_channel(), column_material)
	orb.follow_fn = func() -> Vector3: return global_position + Vector3.UP * d.star_orb_height
	_add_spell(orb, global_position + Vector3.UP * d.star_orb_height)
	_begin_cast(d.star_windup, CLIP_RAISE, Callable(), _star_channel())


## The star rain's cast and its number of stars, longer and more in stage 2.
func _star_channel() -> float:
	var d := _nd()
	return d.star_channel_time * (d.star_phase2_duration_mult if stage >= 2 else 1.0)


func star_count() -> int:
	var d := _nd()
	return ceili(float(d.star_count) * (d.star_phase2_duration_mult if stage >= 2 else 1.0))


func _tick_star_rain(delta: float) -> void:
	var d := _nd()
	var total := star_count()
	if not _cast_released or _stars_thrown >= total:
		return
	_star_clock += delta
	var cmd := _get_valid_commander()
	while _stars_thrown < total and _star_clock >= float(_stars_thrown) * d.star_interval:
		_stars_thrown += 1
		if cmd == null:
			continue
		var speed := d.star_fallback_speed
		if cmd.has_method(&"get_move_speed"):
			speed = float(cmd.call(&"get_move_speed"))
		var ang := _ai_roll() * TAU
		var dir := (Vector3(cos(ang), 1.2, sin(ang))).normalized()
		var star := NecroStar.new()
		star.size = scale.x
		star.setup(cmd, d, dir, speed * d.star_speed_mult, star_material)
		star.on_hit = func(t: Node3D) -> void:
			_add_spell(NecroBurst.pop(0.6 * scale.x), t.global_position + Vector3.UP)
			deal_commander_damage(t, _from_afar(DamageInfo.new(_scale_attack_damage(d.star_damage), Enums.DamageType.MAGIC, self)))
		_add_spell(star, global_position + Vector3.UP * d.star_orb_height)
		sound_cue.emit(&"star")


## Stars thrown in the current cast.
func stars_thrown() -> int:
	return _stars_thrown
#endregion


#region Black hole and vortex
var _teleport_from: Vector3 = Vector3.ZERO


## Crowded: the boss sinks into a black hole (as when stage 1 ends), with no warning ring; it rises
## out of another hole in the keep band away from the old spot, and a thin shock wave rolls out from
## the old spot (it hurts, it does not push).
func _start_teleport() -> void:
	var d := _nd()
	sound_cue.emit(&"teleport")
	_teleport_from = global_position
	var hole := NecroRing.new()
	hole.setup(PackedFloat32Array([1.4 * scale.x]), d.teleport_windup + 0.2, black_hole_material)
	_add_spell(hole, global_position)
	_add_spell(NecroBurst.pop(1.1 * scale.x), global_position + Vector3.UP)
	_begin_cast(d.teleport_windup, CLIP_IDLE, func() -> void:
		global_position = teleport_destination()
		_add_spell(NecroBurst.pop(1.4 * scale.x), global_position + Vector3.UP)
		var exit := NecroRing.new()
		exit.setup(PackedFloat32Array([1.4 * scale.x]), d.teleport_rise_time + 0.2, black_hole_material)
		_add_spell(exit, global_position)
		_play_fit(CLIP_SPAWN_GROUND, d.teleport_rise_time)
		_teleport_blast(_teleport_from), d.teleport_rise_time + 0.2, false)
	_play_fit(CLIP_SPAWN_GROUND, d.teleport_windup, true)


## Sinks the model over the windup and brings it back up over the rise.
func _tick_teleport() -> void:
	var model := _model()
	if model == null:
		return
	var d := _nd()
	var k := 0.0
	if not _cast_released:
		k = clampf(_action_time / maxf(0.01, d.teleport_windup), 0.0, 1.0)
	else:
		k = clampf(1.0 - (_action_time - d.teleport_windup) / maxf(0.01, d.teleport_rise_time), 0.0, 1.0)
	model.position.y = -SINK_DEPTH * k


## A spot in the keep band around the commander, at least teleport_min_distance from where the boss
## left. Each try is clamped by a ray from the commander so it stops short of walls, snapped to the
## navmesh, and dropped when the boss's body would overlap the level there or the commander could not
## walk to it. Stays put when no try fits.
func teleport_destination() -> Vector3:
	var d := _nd()
	var cmd := _get_valid_commander()
	if cmd == null:
		return global_position
	var r := (d.keep_range_min + d.keep_range_max) * 0.5
	var start := _ai_roll() * TAU
	var space := get_world_3d().direct_space_state
	var best := global_position
	var best_gap := -1.0
	for i in 12:
		var ang := start + TAU * float(i) / 12.0
		var spot := _clamp_by_ray(space, cmd.global_position, cmd.global_position + Vector3(cos(ang), 0.0, sin(ang)) * r)
		if _flat(spot, cmd.global_position) < d.teleport_trigger_range + 1.0:
			continue
		if _has_navmesh():
			var snapped := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, spot)
			if _flat(snapped, spot) > 1.0:
				continue
			spot = snapped
		spot.y = global_position.y
		if not _body_fits(space, spot) or not commander_can_reach(spot):
			continue
		var gap := _flat(spot, _teleport_from)
		if gap >= d.teleport_min_distance:
			return spot
		if gap > best_gap:
			best_gap = gap
			best = spot
	return best


## to, pulled back toward from so the boss's body clears the first wall the ray from from meets.
func _clamp_by_ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Vector3:
	var lift := Vector3.UP * 1.0
	var query := PhysicsRayQueryParameters3D.create(from + lift, to + lift, WORLD_MASK, [get_rid()])
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return to
	var dir := (to - from)
	dir.y = 0.0
	var back := dir.normalized() * (_body_radius() + 0.3)
	var at: Vector3 = hit.position - back
	return Vector3(at.x, to.y, at.z)


## True when the commander could walk to spot: a ray from it to the spot meets nothing that blocks
## the commander (its own collision mask), there is ground under the spot, and the spot is outside
## every spawn zone closed to the commander.
func commander_can_reach(spot: Vector3) -> bool:
	var cmd := _get_valid_commander()
	if cmd == null:
		return false
	var space := get_world_3d().direct_space_state
	var mask := WORLD_MASK
	var exclude: Array[RID] = [get_rid()]
	if cmd is CollisionObject3D:
		mask = (cmd as CollisionObject3D).collision_mask
		exclude.append((cmd as CollisionObject3D).get_rid())
	var lift := Vector3.UP * 1.0
	var to := Vector3(spot.x, cmd.global_position.y, spot.z)
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(cmd.global_position + lift, to + lift, mask, exclude)).is_empty():
		return false
	var down := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 3.0, WORLD_MASK, exclude)
	if space.intersect_ray(down).is_empty():
		return false
	for zone in get_tree().get_nodes_in_group(&"spawn_zone"):
		if zone.get_meta(&"commander_may_enter", false):
			continue
		if zone is Area3D and WaveManager.is_in_zone(zone as Area3D, spot):
			return false
	return true


## True when the boss's body at spot overlaps nothing of the level.
func _body_fits(space: PhysicsDirectSpaceState3D, spot: Vector3) -> bool:
	var body := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if body == null or body.shape == null:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.transform = Transform3D(Basis.from_scale(scale), spot + body.position * scale + Vector3.UP * 0.05)
	query.collision_mask = WORLD_MASK
	query.exclude = [get_rid()]
	return space.intersect_shape(query, 1).is_empty()


func _body_radius() -> float:
	var body := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if body != null and body.shape is CapsuleShape3D:
		return (body.shape as CapsuleShape3D).radius * scale.x
	return 0.6


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _teleport_blast(centre: Vector3) -> void:
	var d := _nd()
	sound_cue.emit(&"impact")
	_report_ring(&"teleport_blast", centre, d.teleport_blast_radius)
	_spawn_wave(centre, d.teleport_blast_radius, teleport_wave_speed(), d.teleport_wave_width, d.teleport_blast_damage, 0.0)


## Speed of the black hole's wave: faster than the commander even with the speed boost after a dodge.
func teleport_wave_speed() -> float:
	var d := _nd()
	var run := _commander_base_speed(_get_valid_commander()) * GameConfig.dodge_recovery_speed_mult
	return maxf(d.teleport_wave_speed, run * d.teleport_wave_outrun)


## The vortex: over the windup a commander inside the ring is drawn in at vortex_windup_pull_share of
## its run speed; at the release it is snapped in, a dodge or not. In stage 2, if it is still inside
## the ring the boss follows with the wide Bulwark phantom slam vortex_slam_delay later, whatever the
## slam's cooldown.
func _start_vortex() -> void:
	var d := _nd()
	sound_cue.emit(&"vortex")
	_warn_ring(global_position, d.vortex_radius, d.vortex_windup)
	_add_spell(NecroBurst.whirl(d.vortex_radius, d.vortex_windup), global_position)
	_vortex_wait = -1.0
	_begin_cast(d.vortex_windup, CLIP_CAST_LONG, _release_vortex, 0.6)


func _release_vortex() -> void:
	var d := _nd()
	var cmd := _get_valid_commander()
	sound_cue.emit(&"impact")
	_report_ring(&"vortex", global_position, d.vortex_radius)
	_add_spell(NecroBurst.collapse(d.vortex_radius), global_position)
	if cmd == null or _flat_distance(cmd.global_position) > d.vortex_radius:
		return
	var travel := maxf(0.0, _flat_distance(cmd.global_position) - d.vortex_stop_distance)
	# The pull fades linearly to nothing, so it covers half speed x time: twice the time for the travel.
	var time := 2.0 * travel / maxf(0.1, d.vortex_pull_speed)
	if cmd.has_method(&"apply_strong_pull"):
		cmd.apply_strong_pull(global_position, d.vortex_pull_speed, time, d.vortex_stop_distance)
	elif cmd.has_method(&"apply_pull"):
		cmd.apply_pull(global_position, d.vortex_pull_speed, time)
	_vortex_wait = time + d.vortex_slam_delay
	_cast_after = _vortex_wait + 0.1


## Seconds left before the caught check after the strong pull; negative when there is none.
var _vortex_wait: float = -1.0
## Set when the vortex hands over to the slam: the slam is the wide one.
var _force_wide_slam: bool = false


## Windup: draw in a commander inside the ring. After the pull: the caught check. Returns
## true when it started the slam (the vortex is over).
func _tick_vortex(delta: float) -> bool:
	var d := _nd()
	var cmd := _get_valid_commander()
	if not _cast_released:
		if cmd == null or _flat_distance(cmd.global_position) > d.vortex_radius:
			return false
		if cmd.has_method(&"apply_pull"):
			cmd.apply_pull(global_position, _commander_base_speed(cmd) * d.vortex_windup_pull_share, 0.2)
		return false
	if _vortex_wait < 0.0:
		return false
	_vortex_wait -= delta
	if _vortex_wait > 0.0:
		return false
	_vortex_wait = -1.0
	if stage < 2 or cmd == null or _flat_distance(cmd.global_position) > d.vortex_radius:
		return false
	_force_wide_slam = true
	start_action(NecromancerBrain.PHANTOM_SLAM)
	return true
#endregion


#region Summons
## The summon rings show for the windup, then the units come out on them.
func _start_summon() -> void:
	var d := _nd()
	var count := 0 if is_ally else NecromancerRules.summon_count(summons_alive(), d)
	var ids := NecromancerRules.pick_summons(stage, count, d, _ai_roll)
	if ids.is_empty():
		_finish_action()
		return
	var spots: Array[Vector3] = []
	for i in ids.size():
		var ang := TAU * (float(i) + _ai_roll() * 0.5) / float(ids.size())
		var r := lerpf(d.summon_ring_min, d.summon_ring_max, _ai_roll())
		var spot := global_position + Vector3(cos(ang), 0.0, sin(ang)) * r
		if _has_navmesh():
			spot = NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, spot)
		spots.append(spot)
		_warn_ring(spot, 1.0, d.summon_windup)
		_add_spell(NecroBurst.mark(1.0, d.summon_windup), spot)
	_begin_cast(d.summon_windup, CLIP_SUMMON, func() -> void:
		sound_cue.emit(&"summon")
		for spot in spots:
			_add_spell(NecroBurst.eruption(1.0), spot)
		EventBus.boss_summon_requested.emit(ids, spots), 0.4)
#endregion


#region Phantoms (see necro_phantom.gd)
const CENTIPEDE_MODEL: PackedScene = preload("res://contents/assets/characters/enemy and boss/skeletal_centipede/skeletal_centipede_model.tscn")
const BULWARK_MODEL: PackedScene = preload("res://contents/assets/characters/enemy and boss/boss_bulwark_model.tscn")
const CENTIPEDE_DATA: CentipedeBossData = preload("res://data/bosses/skeletal_centipede_boss.tres")
const BULWARK_DATA: BossData = preload("res://data/bosses/bulwark_boss.tres")
const CLIP_SLAM: StringName = &"melee/Melee_2H_Slam"
## Most seconds a phantom move waits after its last phantom came out for it to finish its swing; the
## move ends as soon as the last phantom is gone.
const PHANTOM_TAIL_MAX := 3.0
## Below this run speed (m/s) the commander counts as standing still.
const STILL_SPEED := 0.5
## Height above the commander's feet tested against the claw boxes.
const BODY_MID_HEIGHT := 0.9

## Phantom hits still to come and the ones on screen ({phantom, window, kind, damage, done, ...}).
var _phantom_pending: Array[Dictionary] = []
var _phantom_live: Array[Dictionary] = []
var _phantom_target: Vector3 = Vector3.ZERO
var _phantom_fwd: Vector3 = Vector3.FORWARD
var _combo_base_angle: float = 0.0


func _centipede_scale() -> float:
	return CENTIPEDE_DATA.model_scale * _nd().phantom_scale_mult


func _bulwark_scale() -> float:
	return _nd().phantom_scale_mult


func _start_phantom(action: StringName) -> void:
	var d := _nd()
	var cmd := _get_valid_commander()
	if cmd == null:
		_finish_action()
		return
	_phantom_pending.clear()
	_phantom_live.clear()
	sound_cue.emit(&"phantom")
	_phantom_target = cmd.global_position
	_phantom_fwd = _phantom_target - global_position
	_phantom_fwd.y = 0.0
	_phantom_fwd = _phantom_fwd.normalized() if _phantom_fwd.length_squared() > 0.0001 else _facing()
	match action:
		NecromancerBrain.PHANTOM_COMBO:
			_combo_base_angle = _ai_roll() * TAU
			var last := 0.0
			for step in NecromancerRules.combo_schedule(d):
				step["kind"] = &"claw"
				step["start"] = float(step.appear)
				step["lead"] = d.combo_hit_lead
				_phantom_pending.append(step)
				last = maxf(last, float(step.appear) + d.combo_hit_lead)
			_begin_cast(last, CLIP_SUMMON, Callable(), PHANTOM_TAIL_MAX, false)
			# The summon pose fills the whole windup, so the phantoms come right as it ends.
			_play_fit(CLIP_SUMMON, d.combo_windup)
		NecromancerBrain.PHANTOM_SLAM:
			# Stage 1 slams small and quick, stage 2 wide and slow.
			var small := stage < 2 and not _force_wide_slam
			_force_wide_slam = false
			var windup := d.slam_small_windup if small else d.slam_large_windup
			var radius := d.slam_small_radius if small else d.slam_large_radius
			_phantom_pending.append({"start": 0.0, "clip": CLIP_SLAM, "speed": d.phantom_slam_impact_time / maxf(0.05, windup),
					"damage": d.slam_small_damage if small else d.slam_large_damage,
					"window": Vector2(d.phantom_slam_impact_time, d.phantom_slam_impact_time + 0.05),
					"kind": &"slam", "radius": radius, "windup": windup})
			_warn_ring(_phantom_target, radius, windup)
			_begin_cast(windup, CLIP_SUMMON, Callable(), PHANTOM_TAIL_MAX, false)


## True while a phantom of the move in progress is still on screen.
func _phantoms_left() -> bool:
	for hit in _phantom_live:
		var node: Variant = hit.phantom
		if is_instance_valid(node) and not (node as Node).is_queued_for_deletion():
			return true
	return false


func _tick_phantom(_delta: float) -> void:
	var d := _nd()
	while not _phantom_pending.is_empty() and float(_phantom_pending[0].start) <= _action_time:
		_spawn_phantom_hit(_phantom_pending.pop_front())
	var cmd := _get_valid_commander()
	for hit in _phantom_live:
		# A phantom frees itself when its clip ends; check it is still there before casting it.
		var node: Variant = hit.phantom
		if hit.done or not is_instance_valid(node):
			hit.done = true
			continue
		var phantom := node as NecroPhantom
		var t := phantom.clip_time()
		var window: Vector2 = hit.window
		if t < window.x:
			continue
		if not hit.get("reported", false):
			hit["reported"] = true
			_report_phantom_hit(hit, phantom)
		if t > window.y + 0.05:
			hit.done = true
			continue
		if cmd == null:
			continue
		if _phantom_hits(hit, phantom, cmd, d):
			hit.done = true
			var info := DamageInfo.new(_scale_attack_damage(int(hit.damage)), Enums.DamageType.PHYSICAL, self)
			if hit.kind == &"slam":
				info.knockback_force = float(hit.radius)
				info.hit_direction = _away_from(_phantom_target, cmd)
			deal_commander_damage(cmd, info)


func _spawn_phantom_hit(step: Dictionary) -> void:
	var d := _nd()
	var phantom := NecroPhantom.new()
	var at := _phantom_target
	var speed := float(step.get("speed", 1.0))
	var look := _phantom_fwd
	match step.kind:
		&"claw":
			# Each combo phantom stands at its own side of the commander, where its claw box covers it.
			var cmd := _get_valid_commander()
			var centre := cmd.global_position if cmd != null else _phantom_target
			var ang := _combo_base_angle + TAU * float(step.ghost) / 5.0 * 2.0
			look = -Vector3(cos(ang), 0.0, sin(ang))
			if step.get("block_run", false):
				look = _facing_run(cmd, look)
			var box := _claw_box(step.clip)
			at = centre - look * box.center.z * _centipede_scale()
			# The first pair plays slower, so it strikes later after it appears.
			speed = NecromancerRules.clip_speed_for(step.window, float(step.lead)) * float(step.get("speed_mult", 1.0))
			phantom.setup(CENTIPEDE_MODEL, _centipede_scale(), phantom_material)
		&"slam":
			phantom.setup(BULWARK_MODEL, _bulwark_scale(), phantom_material)
			at += -_phantom_fwd * BULWARK_DATA.stomp_forward_offset_heights * BULWARK_DATA.fallback_model_height * _bulwark_scale()
	at.y = global_position.y
	_add_spell(phantom, at)
	phantom.rotation.y = atan2(look.x, look.z)
	phantom.play(step.clip, speed, d.phantom_fade_time, d.phantom_fade_time)
	var window: Vector2 = step.window
	var lead := window.x / maxf(0.05, speed)
	match step.kind:
		&"claw":
			var box := _claw_box(step.clip)
			var sc := _centipede_scale()
			var side := look.cross(Vector3.UP).normalized()
			var origin := at + look * (box.center.z - box.size.z * 0.5) * sc - side * box.center.x * sc
			_warn_shape(origin, look, box.size.z * sc, 0.0, box.size.x * sc, lead)
	var hit := step.duplicate()
	hit["phantom"] = phantom
	hit["speed"] = speed
	hit["done"] = false
	_phantom_live.append(hit)


## Tells the lab where a phantom's strike really hurts, as its hit window opens.
func _report_phantom_hit(hit: Dictionary, phantom: NecroPhantom) -> void:
	match hit.kind:
		&"claw":
			sound_cue.emit(&"slash")
			var box := _claw_box(hit.clip)
			var sc := _centipede_scale()
			var xf := phantom.global_transform * box.local_transform(sc)
			var sweep := NecroBurst.slash(box.size.z * sc, box.size.x * sc, BODY_MID_HEIGHT)
			_add_spell(sweep, Vector3(xf.origin.x, global_position.y, xf.origin.z))
			sweep.rotation.y = phantom.rotation.y
			_report_hit_area(&"claw", box.size.z * sc, box.size.x * sc, Transform3D(xf.basis.orthonormalized(), Vector3(xf.origin.x, global_position.y, xf.origin.z)))
		&"slam":
			sound_cue.emit(&"slam")
			var reach := float(hit.radius)
			_add_spell(NecroBurst.crown(reach), Vector3(_phantom_target.x, global_position.y, _phantom_target.z))
			_report_ring(&"slam", _phantom_target, float(hit.radius))


## A blocking phantom (the second of each pair, the heavy one) stands ahead of a running commander,
## facing back at it, so the long side of its wide claw box lies square across the way it runs. A
## commander standing still keeps fallback.
func _facing_run(cmd: Node3D, fallback: Vector3) -> Vector3:
	var body := cmd as CharacterBody3D
	if body == null:
		return fallback
	var run := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if run.length() < STILL_SPEED:
		return fallback
	return -run.normalized()


func _claw_box(clip: StringName) -> HitShape:
	if clip == NecromancerRules.CLIP_LA1:
		return CENTIPEDE_DATA.claw_box_right
	if clip == NecromancerRules.CLIP_LA2:
		return CENTIPEDE_DATA.claw_box_left
	return CENTIPEDE_DATA.claw_box_both


func _phantom_hits(hit: Dictionary, phantom: NecroPhantom, cmd: Node3D, d: NecromancerBossData) -> bool:
	var p := cmd.global_position + Vector3.UP * BODY_MID_HEIGHT
	match hit.kind:
		&"claw":
			var box := _claw_box(hit.clip)
			var sc := _centipede_scale()
			var local := (phantom.global_transform * box.local_transform(sc)).affine_inverse() * p
			var half := box.size * sc * 0.5
			return absf(local.x) <= half.x + 0.4 and absf(local.z) <= half.z + 0.4 and absf(local.y) <= half.y + 1.0
		&"slam":
			return _flat(cmd.global_position, _phantom_target) <= float(hit.radius)
	return false


#endregion


#region Poison cloud
## A cloud gathers high over the commander's spot over the windup, growing from nothing while its ring
## shows on the ground, then floats cloud_height up after the commander at cloud_speed_mult of its base run speed for cloud_duration,
## with its warning ring following on the ground under it. It drips poison along its path into one
## trail that hurts like a burn.
func _start_poison_cloud() -> void:
	var d := _nd()
	var target := _get_valid_commander()
	var spot := target.global_position if target != null else global_position + _facing() * d.keep_range_min
	spot.y = global_position.y
	var radius := d.cloud_radius
	var pool := d.cloud_pool_radius
	var speed_mult := d.cloud_speed_mult_phase2 if stage >= 2 else d.cloud_speed_mult
	_warn_ring(spot, pool, d.cloud_windup)
	# The cloud shows and grows over the windup, then starts after the commander.
	var trail := NecroPoisonTrail.new()
	trail.setup(pool, d.cloud_tick_interval, d.cloud_trail_lifetime, poison_trail_material, poison_smoke_material)
	trail.hold_time = d.cloud_windup + d.cloud_duration + d.cloud_drip_time
	trail.target_fn = _get_valid_commander
	trail.on_tick = func(t: Node3D) -> void:
		deal_commander_damage(t, DamageInfo.outgoing(float(_scale_attack_damage(d.cloud_tick_damage)), 1.0,
				Enums.DamageType.MAGIC, self, 0.0, Vector3.ZERO, true))
		if t.has_method(&"apply_slow_status"):
			t.call(&"apply_slow_status")
	_add_spell(trail, Vector3(global_position.x, global_position.y, global_position.z))
	var cloud := NecroCloud.new()
	cloud.size = scale.x
	cloud.setup(target, _commander_base_speed(target) * speed_mult, d.cloud_duration, d.cloud_pool_spacing,
			d.cloud_height, d.cloud_drip_time, radius, pool, cloud_material, cloud_material)
	cloud.gather_time = d.cloud_windup
	cloud.on_drop = func(at: Vector3) -> void:
		if is_instance_valid(trail):
			trail.add_spot(Vector3(at.x, global_position.y, at.z))
			_add_spell(NecroBurst.splash(pool), Vector3(at.x, global_position.y, at.z))
			_report_ring(&"poison", at, pool)
	_add_spell(cloud, spot)
	_begin_cast(d.cloud_windup, CLIP_CAST, func() -> void: sound_cue.emit(&"poison"), 0.3)


## The commander's run speed before slows and buffs; cloud_fallback_speed when it gives none.
func _commander_base_speed(cmd: Node3D) -> float:
	if cmd != null and cmd.has_method(&"get_stat"):
		return float(cmd.call(&"get_stat", &"move_speed", _nd().cloud_fallback_speed))
	if cmd != null and cmd.has_method(&"get_move_speed"):
		return float(cmd.call(&"get_move_speed"))
	return _nd().cloud_fallback_speed
#endregion


#region Hit areas for the lab
## Called with every area the boss really hurts in, when set (the boss lab draws them): kind, the
## radius (a ring or disc) or the length (a box), the box's width (0 for a disc) and where it lies.
static var hit_observer: Callable = Callable()


func _report_hit_area(kind: StringName, size: float, width: float, xform: Transform3D) -> void:
	if hit_observer.is_valid():
		hit_observer.call(kind, size, width, xform)


## A flat box from origin along forward, length long and width wide.
func _report_box(kind: StringName, origin: Vector3, forward: Vector3, length: float, width: float) -> void:
	if not hit_observer.is_valid() or forward.length_squared() < 0.0001:
		return
	var f := Vector3(forward.x, 0.0, forward.z).normalized()
	_report_hit_area(kind, length, width, Transform3D(Basis.looking_at(f, Vector3.UP), Vector3(origin.x, global_position.y, origin.z) + f * length * 0.5))


func _report_ring(kind: StringName, centre: Vector3, radius: float) -> void:
	_report_hit_area(kind, radius, 0.0, Transform3D(Basis.IDENTITY, Vector3(centre.x, global_position.y, centre.z)))
#endregion
