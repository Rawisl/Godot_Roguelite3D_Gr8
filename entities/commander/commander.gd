extends CharacterBody3D

@export var stats: CharacterStats
@export var debug_aim_marker: Node3D
@export var debug_print_speed: bool = false
@export var _anim_player: AnimationPlayer
@export var stat_cards: StatCardTable
## Speed of the spinning clip while a channelled skill runs.
@export var channel_spin_anim_speed: float = 2.2
## The part of the spinning clip that repeats while a channelled skill runs, in seconds inside the clip; one full turn so the body never jumps.
@export var channel_spin_loop_start: float = 0.48
@export var channel_spin_loop_end: float = 0.96

# Combat & hit constants
const WEAPON_DATA_PATH := "res://data/weapons/%s.tres"
const WEAPON_SOURCE: StringName = &"weapon"
const COMBO_HIT3_ARC_DEG: float = 90.0
## How fast the model turns to where it goes. It speeds up and slows down on the way, so a turn never starts with a jerk.
const TURN_RATE: float = 21.0
## Seconds the idle and run clips blend into each other.
const RUN_BLEND: float = 0.2

# Animation clips
const ANIM_IDLE: StringName = &"general/Idle_A"
const ANIM_RUN: StringName = &"move/Running_A"
const ANIM_HIT: StringName = &"general/Hit_A"
const ANIM_DEATH: StringName = &"general/Death_A"
const ANIM_LAND: StringName = &"general/Spawn_Air"
const ANIM_CAST: StringName = &"ranged/Ranged_Magic_Raise"
const ANIM_SPAWN_GROUND: StringName = &"general/Spawn_Ground"
## A dash of a skill, and the ways to dodge: a roll ahead, over the hands backwards, a leap to a side.
const ANIM_DASH: StringName = &"advance/Dodge_Forward"
const ANIM_ROLL: StringName = &"advance/Dodge_Roll"
## The roll ahead takes a little longer than the other dodges, over the same way.
const ROLL_TIME := 1.17
const ANIM_FLIP: StringName = &"advance/Dodge_Flip"
const ANIM_LEAP_LEFT: StringName = &"advance/Dodge_Left"
const ANIM_LEAP_RIGHT: StringName = &"advance/Dodge_Right"
## Degrees either side of the way the commander faces that count as ahead, and of its back as behind.
const DODGE_AHEAD := 45.0
const DODGE_BEHIND := 45.0
## Share of a leap to a side after which the body comes round, to land facing the way it went.
const LEAP_TURN_FROM := 0.4
## A leap to a side starts this share faster than it goes on average and comes to rest that much slower.
const LEAP_EASE := 0.45
## Degrees a second the body still rocks with as it lands from one.
const LEAP_ROCK := 190.0
const ANIM_SKILL: StringName = &"simulation/Cheering"
const ANIM_CAST_RAISE: StringName = &"skill/Ranged_Magic_Raise"
const ANIM_CAST_CHOP: StringName = &"skill/Melee_1H_Attack_Chop"
## Seconds into the chop clip where the sword is at its highest, before it comes down.
const CAST_CHOP_RAISED := 0.47
## Seconds into the raise where the sword points straight up, held there before it comes down.
const CAST_RAISE_UP := 0.9
const ANIM_SKY_BLADE: StringName = &"skill/Skill_SkyBlade"
## Seconds a finished gathering cast takes to blend from its held pose back into idle, so the sword
## comes back to the idle stance instead of snapping there.
const CAST_RETURN_BLEND := 0.35

## Skills with a clip of their own instead of the spinning swing. The skill's effect and damage start
## at the cast, so the clip starts at from seconds and plays fast enough that its hit (the blade
## passing in front, the bomb leaving the paw, at hit seconds into the clip) comes lead seconds
## after the cast, then plays out at that speed. The Skill_* clips are built slow, to be sped up.
const SKILL_CLIPS := {
	&"sword_wave": {"clip": &"skill/Skill_SwordWave_C", "from": 0.5, "hit": 0.93, "lead": 0.1},
	# The high tier's slash, then its overhead chop SwordWaveSkill.CROSS_DELAY later.
	&"sword_wave_high": {"clip": &"skill/Skill_SwordWave_B", "from": 0.53, "hit": 0.93, "lead": 0.1},
	&"firebomb": {"clip": &"skill/Skill_Throw_Left", "from": 0.45, "hit": 0.75, "lead": 0.1},
	&"chain_bolt": {"clip": &"skill/Skill_Throw_Left", "from": 0.45, "hit": 0.75, "lead": 0.1},
	&"ground_pound": {"clip": &"skill/Melee_2H_Attack_Chop", "from": 0.67, "hit": 0.87, "lead": 0.1},
}

## Skills that hold the commander rooted while their logic plays out, for this many seconds: Triple
## Dash moves it itself (skill_dash), Blade Rain holds it while its swords rise; then the swords
## chase on their own. A stun or death cuts them like a cast.
const HELD_SKILLS := {
	&"triple_dash": TripleDashSkill.BUSY_TIME,
	&"blade_rain": BladeRainSkill.LIFT_TIME,
}
## Skills whose effect goes when a dodge cuts the cast; a dodge cuts any other skill's cast and
## leaves its effect playing.
const DODGE_TAKES_EFFECT: Array[StringName] = [&"triple_dash", &"sky_blade"]
## Triple Dash clips, one per dash. The first two are played so the blade passes in front
## (DASH_CLIP_HIT into the clip) as the dash ends; the last lunges in its first DASH_SPIN_FROM
## seconds over the long dash, then spins to DASH_SPIN_TO as the ring sweeps.
const DASH_CLIPS: Array[StringName] = [&"skill/Skill_TripleDash_Right", &"skill/Skill_TripleDash_Left",
	&"skill/Skill_TripleDash_Spin"]
const DASH_CLIP_HIT := 1.13
const DASH_SPIN_FROM := 1.0
const DASH_SPIN_TO := 2.25
## Seconds the last sweep of Triple Dash turns (SkillAreaFx.dash_ring_sweep_time).
const DASH_RING_TIME := 0.3
## Blade Rain clips: the summon over the swords' rise, the point held while they chase, and the
## swing out after them (photo mode shows it), played BLADE_RAIN_LAUNCH_SPEED times as fast.
const ANIM_RAIN_SUMMON: StringName = &"skill/Skill_BladeRain_Summon"
const ANIM_RAIN_POINT: StringName = &"skill/Skill_BladeRain_Point"
const ANIM_RAIN_LAUNCH: StringName = &"skill/Skill_BladeRain_Launch"
const BLADE_RAIN_LAUNCH_SPEED := 3.0

## Skills that gather power before they go off. clip plays at the cast and holds on its last frame
## until the cast ends, with the commander rooted; time is the cast length while the skill's data
## has no cast_time, clip_time the seconds the clip takes (else fitted into the cast), clip_to the
## second of the clip it stops and holds on (else its last frame). iframe: nothing hurts, stuns or
## pushes the commander while it casts (it leaps out of reach). leap: the cast needs a target
## (pulled into SkyLeap's reach) and the model leaps there and back along SkyLeap while the body
## stays. Each stage
## [seconds into the cast, clip, seconds into the clip to start from, seconds it takes, ends] plays
## a clip then and holds it the same way (the last three may be left out: from its start, fitted
## into the time left, holding); with ends true the cast is over when that clip has played, and the
## commander is free while the skill's effect plays on. high_stages are the high tier's. Dodging, a stun, death or
## switching to Commander mode cuts the cast, the clip for that reason plays instead and
## EventBus.skill_cast_interrupted removes the skill's effect at once. A dodge that cuts a cast with
## no move key held rolls forward away from the aim, facing the way it goes, not a backstep.
const CAST_SKILLS := {
	# Cast until the sphere is full size; it plays on after that.
	&"gravity_well": {"clip": ANIM_CAST_RAISE, "time": GravityWellSkill.FULL_TIME},
	&"vortex_pull": {"clip": ANIM_CAST_RAISE, "clip_time": 0.5, "clip_to": CAST_RAISE_UP, "time": 0.5},
	&"ice_lotus": {"clip": ANIM_CAST_RAISE, "clip_time": 0.5, "clip_to": CAST_RAISE_UP, "time": 0.5},
	# The hand goes up and stays up for the cast; a stun ends the marking, a dodge lets every star fall.
	&"star_shower": {"clip": ANIM_CAST_RAISE, "clip_time": 0.5, "clip_to": CAST_RAISE_UP, "time": StarShowerSkill.CAST_TIME},
	&"lightning_strike": {"clip": ANIM_CAST_RAISE, "clip_time": 0.5, "clip_to": CAST_RAISE_UP, "time": 0.5},
	&"torrent": {"clip": ANIM_CAST_RAISE, "clip_time": 0.5, "clip_to": CAST_RAISE_UP, "time": 0.5},
	&"mirror_fox": {"clip": ANIM_CAST_RAISE, "clip_time": 0.5, "clip_to": CAST_RAISE_UP, "time": 0.5},
	# The hand goes up and holds (the circle shows), comes down just before the first burst, and the caster
	# stays rooted RECOVERY after it (the other bursts play on without it).
	&"celestial_rupture": {"clip": ANIM_CAST_RAISE, "clip_time": 0.3, "clip_to": CAST_RAISE_UP,
			"time": CelestialRuptureSkill.FIRST_HIT + CelestialRuptureSkill.RECOVERY,
			"stages": [[CelestialRuptureSkill.FIRST_HIT - 0.1, ANIM_CAST_RAISE, CAST_RAISE_UP, 0.2]]},
	# A short gathering, then the lance leaves (ArcaneLanceSkill.CHARGE).
	&"arcane_lance": {"clip": ANIM_CAST_RAISE, "clip_time": ArcaneLanceSkill.CHARGE, "clip_to": CAST_RAISE_UP, "time": ArcaneLanceSkill.CHARGE},
	&"phantom_echo": {"clip": ANIM_CAST_RAISE, "clip_time": 0.5, "clip_to": CAST_RAISE_UP, "time": 0.5},
	&"spirit_shield": {"clip": ANIM_CAST_RAISE, "clip_time": 0.5, "clip_to": CAST_RAISE_UP, "time": 0.5},
	# Leaps up, cuts an X down at the target, backflips back onto the spot; only the clip moves.
	&"sky_blade": {"clip": ANIM_SKY_BLADE, "clip_time": 1.2, "time": 1.25, "iframe": true, "leap": true},
}

const COMBO_ANIM_CLIPS: Array[StringName] = [
	&"Combo7_1", &"Combo7_2", &"Combo7_3", &"Combo7_4", &"Combo7_5", &"Combo7_6", &"Combo7_7"
]
const FINISHER := 7
## How much faster than its swing lasts a sword clip plays, its contact with it. The time from one swing to the next
## stays that of attack_interval.
const COMBO_PLAYBACK_SPEED := 1.20
const COMBO_LIBRARY := preload("res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res")
const TRAIL := preload("res://art/vfx/fox_commander/combo7_trail.gd")
const SWORD_TORNADOES := preload("res://art/vfx/twin_blades/twin_tornadoes.tscn")
const DEMON_HOST := preload("res://entities/commander/demon_host.tscn")
const CONTACT_FX := preload("res://art/vfx/fox_commander/combo7_hit_fx.gd")
const PALETTES := preload("res://art/vfx/sword_palettes.gd").DEFAULTS
# Seconds of maximum forward reach sampled from the seven clips at 120 Hz.
const CONTACT := [0.4, 0.25833, 0.25833, 0.275, 0.44167, 0.28333, 0.325]
const CUT_AXIS := [Vector3(0.83,0.55,0), Vector3(-0.9,0.43,0), Vector3(0.81,0.58,0),
	Vector3.RIGHT, Vector3(0.88,-0.47,0), Vector3(-0.89,0.45,0), Vector3.DOWN]
const WINDUP_SPEED := 0.60
## Share of the time a heavy sword needs more for a swing that goes into raising it; the rest is the way back. The cut
## itself is as fast as any sword's.
const HEAVY_RAISE := 0.5
var _combo_trail: TRAIL
## Cuts, slam and sounds of a sword with an element (fire, ice, lightning); null while another sword is held.
var _sword_fx: SwordFx
## What the last blows of the fire, the ice and the lightning sword do beside the hit; each is made with the first of
## them.
var _burning_ground: BurningGround
var _frost_nova: FrostNova
## The dragons of the lightning sword; null until one was taken in hand.
var _dragon_swings: DragonSwings
## The sword held; _equipped_weapon_data is what it has turned into while it has another form.
var _held_weapon: WeaponData
var _sword_tornadoes: SwordTornadoes
## The units Ma Kiếm calls up or turns; made with the first of them.
var _demon_host: DemonHost
## Rage of Ma Kiếm since it last called its units up (see rage_max): a point for each enemy a plain swing cuts, one more
## for each it kills. Skills and passive cards give none.
var _sword_rage := 0
var _turn_rng := RandomNumberGenerator.new()
var _turn_seeded := false
## Whether the swing that strikes now has opened its one chain of lightning.
var _chain_spent := false
## Weapon whose colours the sword trail shows when no passive card tints a swing.
var _combo_weapon_id: StringName = &"sword_base"
var _contact_fx: CONTACT_FX
var _swing_speed := 1.0
## Seconds until the cut of this swing begins, for a swing that raises the sword at a speed of its own; where in the
## clip it begins; seconds until the cut is over and the speed of the clip from there on, for a heavy sword.
var _windup_left := 0.0
var _cut_from := 0.0
var _follow_left := 0.0
var _follow_from := 0.0
var _follow_speed := 1.0
## Whirlwind and Blade Tempest keep the spinning swing the finisher used to have.
const ANIM_SKILL_SPIN: StringName = &"melee/Melee_2H_Attack_Spinning"

const KNOCKBACK_DURATION: float = 0.25
const POST_ACTION_DURATION: float = 0.1
## Game seconds the body takes to turn from the way it dodged back to the front, while it stands or the view is locked.
const DODGE_TURN_TIME: float = 0.5

var aim_dir: Vector3 = Vector3.FORWARD
## Mouse point on the ground plane, Vector3.INF until the mouse has been seen or while the locked view looks above the horizon. Firebomb lands near it.
var aim_point: Vector3 = Vector3.INF
## Phones only: where the last tap on the open field (no button under it) met the ground, INF from
## the start of each Blade Rain until such a tap. It leads the swords to an enemy near it, so the
## finger on the walking stick never does.
var tap_point: Vector3 = Vector3.INF
## Phones only: true while a finger is on the open field. Without one, or with no enemy near it, Blade Rain's swords
## pick their own target (SkillFxManager).
var field_held: bool = false
## One cached sector prism per arc kind (0: normal swing, 1: wide finisher), rebuilt only when the reach or arc changes.
var _sword_prisms: Array = [[], [], [], []]
var _sword_prism_keys: Array[Vector3] = [Vector3(-1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, -1, -1)]
var _sword_query := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER)
var _chain_query := HitboxQuery.new(HitboxQuery.ENEMY_HURT_LAYER, 64)
var _chain_shape := CylinderShape3D.new()
var _equipped_weapon_data: WeaponData
var _weapon_run_state: RunState
var _weapon_model: Node
## The blade in the other hand, of a weapon that comes in two.
var _off_hand_model: Node3D
## A sword just pulled out that is only held up for the scene of it (hold_up), and its other half.
var _held_up: Array[Node3D] = []
## Radians a second the model is turning, kept between ticks so its turns are smooth.
var _yaw_speed: float = 0.0
## Where the last eased turn left the model; anywhere else means it was placed or snapped since, and starts at rest.
var _eased_yaw: float = 0.0
var _body_sway: FoxBodySway
var _sword_carry: FoxSwordCarry
var _warned_weapon_mount := false
var is_dead: bool = false

var _knockback_velocity: Vector3 = Vector3.ZERO
var _knockback_decay: float = 0.0
## A boss's vortex pull: added to the run velocity like a push, but it never locks the controls.
var _pull_velocity: Vector3 = Vector3.ZERO
var _pull_decay: float = 0.0
## The pull ends this close to _pull_point, however the commander moves meanwhile; 0 sets no limit.
var _pull_stop: float = 0.0
var _pull_point: Vector3 = Vector3.ZERO
## What holds the commander in its jaws, null when free. It carries him; sword presses go to it.
var _grabber: Node = null
## The web the commander is stuck in, null when free (snare).
var _snared_by: Node3D = null
# True if knockback was applied to velocity during this physics frame
var _was_pushed: bool = false
var _hit_reaction_timer: float = 0.0
var _post_action_timer: float = 0.0
var _post_action_facing_dir: Vector3 = Vector3.ZERO

# Last value sent on EventBus.aura_changed
var _aura_on: bool = false

# Stun state
## Slow, Stun and stun immunity. The three below are views of it.
var status := StatusComponent.new(StatusComponent.TARGET_COMMANDER)
var is_stunned: bool:
	get: return status.has(StatusComponent.STUN)
	set(value):
		if value == status.has(StatusComponent.STUN):
			return
		if value:
			status.set_time_left(StatusComponent.STUN, _max_stun_duration(), _stun_immunity_duration())
		else:
			status.remove(StatusComponent.STUN)
var _stun_timer: float:
	get: return status.time_left(StatusComponent.STUN)
	set(value): status.set_time_left(StatusComponent.STUN, value, _stun_immunity_duration())
var _stun_immunity_timer: float:
	get: return status.immunity_left(StatusComponent.STUN)
	set(value): status.set_immunity_left(StatusComponent.STUN, value)

# Skill state
var is_using_skill: bool = false
# Battle Cry roots the commander for its animation; active slot skills do not.
var _skill_locks_movement: bool = false
## True during the short cast of a skill whose effect starts at once (stats.skill_cast_time): the
## commander is rooted, only a dodge cuts it, and cutting it leaves the effect playing.
var _quick_cast: bool = false
var _skill_timer: float = 0.0
## The clip a gathering skill holds while it casts (&"" when none), the stages still to play and
## the seconds left until the cast ends when the clip started.
var _cast_clip: StringName = &""
var _cast_skill: StringName = &""
var _cast_stages: Array = []
var _cast_length: float = 0.0
## Second of the held clip it stops on, and whether the cast keeps the commander out of harm's way.
var _cast_clip_end: float = -1.0
var _cast_iframe: bool = false
## A leaping cast: where it leaves from and the target it cuts at (Vector3.INF when none).
var _leap_from: Vector3 = Vector3.INF
var _leap_to: Vector3 = Vector3.INF
## The HELD_SKILLS entry running (&"" when none), its length, and for Blade Rain whether the click
## has sent the swords off.
var _held_skill: StringName = &""
var _held_length: float = 0.0
## A Triple Dash dash: its flat way, metres, game seconds and seconds left. The last one eases out.
var _skill_dash_dir: Vector3 = Vector3.ZERO
var _skill_dash_length: float = 0.0
var _skill_dash_time: float = 0.0
var _skill_dash_left: float = 0.0
var _skill_dash_eases: bool = false
var _skill_dash_index: int = -1
# Sword trails of the model (FoxSlashTrails), hidden while a skill plays a melee clip. Null when
# the model has none.
var _slash_trails: Node
## Set once a skill starts and kept until the next plain swing (see _sync_slash_trails).
var _trails_held_by_skill: bool = false
var _battle_cry_cd_timer: float = 0.0
var _battle_cry_active_timer: float = 0.0
## The red circle of the last Battle Cry while it is on.
var _battle_cry_zone: BattleCryZone
## A skill guarding the commander (Vortex Pull's high tier while it pulls): seconds left, and the
## share of incoming damage it still takes; no knockback meanwhile.
var _skill_guard_left: float = 0.0
## Game seconds left of grant_iframe.
var _iframe_left: float = 0.0
var _skill_guard_taken: float = 1.0
## Seconds the spinning loop keeps playing for a skill that spins on (Blade Tempest).
var _spin_loop_left: float = 0.0

# Dodge state
var is_dodging: bool = false
## Seconds left in which no skill can be cast (the spore fiend's cloud).
var silenced_left := 0.0
var _dodge_timer: float = 0.0
## Seconds the dodge or dash that runs takes from start to end.
var _dodge_time: float = 0.3
var _dodge_cooldown_timer: float = 0.0
var _dodge_trail: DodgeTrail
var _foot_dust: FootDust
var _dodge_dir: Vector3 = Vector3.ZERO
## The way the body faces through the dodge.
var _dodge_face: Vector3 = Vector3.FORWARD
## Where the commander looked as it dodged; zero after a skill dash, which ends the way it goes.
var _dodge_front: Vector3 = Vector3.ZERO
## Game seconds left of the slow turn back to the front after a dodge.
var _dodge_turn_left: float = 0.0

# Combat & Combo state
var is_attacking: bool = false
var current_combo_hit: int = 1
var _attack_timer: float = 0.0
var _strike_timer: float = 0.0
var _has_struck: bool = false
var _combo_reset_timer: float = 0.0
## What _tell_combo said last: swings made, which swing the last blow is, seconds the chain held.
var _told_combo := Vector3(-1.0, -1.0, 0.0)
## Game seconds since the last swing ended and the commander could swing again; -1 when that
## swing was cut or none was made. Sent with the next swing as its rhythm gap.
var _swing_gap: float = -1.0
var _attack_strike_dir: Vector3 = Vector3.FORWARD
## Recovery after the finisher: game seconds since that hit ended, -1 when none runs. No
## walking until combo_hit3_move_lock (a dodge lifts that), no swing until combo_hit3_attack_lock.
var _hit3_recovery: float = -1.0
var _hit3_move_free: bool = false
## Seconds the last blow of the sword in hand holds the commander on its own, while the blade is stuck in the ground.
var _hit3_hold := 0.0
## Game seconds left of the short move lock after regular hits (combo_hit_move_lock); a dodge lifts it.
var _hit_move_lock_left: float = 0.0
## A short slide added to the velocity: the step of a swing. It eases in and out, so it reads as a step, not a jump. _shift_velocity is the
## whole way it moves; _shift_timer the game seconds left of _shift_duration.
var _shift_velocity: Vector3 = Vector3.ZERO
var _shift_timer: float = 0.0
var _shift_duration: float = 0.0
## The last blow being struck leaps, and the game seconds until it leaves the ground: only then does it move ahead.
var _blow_leaps := false
var _take_off_left := 0.0
## Game seconds left of the sword turning into its other form.
var _turn_left := 0.0
## How long that takes, how far into it the blade is up and the bolt strikes, the clip that holds the blade up (from its rise_time to its
## up_time), and how fast that goes on afterwards.
const TURN_TIME := 0.5
const TURN_RAISE := 0.16
const TURN_CLIP := &"combo/Draw_chain_lightning"
const TURN_HOLD_SPEED := 0.12
## Whether that blow gathers its strength on the ground first: until it leaves it the commander may dodge.
var _blow_charges := false
## Game seconds a swing step takes.
const SWORD_STEP_DURATION: float = 0.18
## Metres every swing steps forward along the aim, even with the enemy already in reach.
const SWORD_STEP_MIN: float = 0.2
## Seconds a lunge's swing takes to recover after it lands.
const LUNGE_RECOVERY: float = 0.12
## Key in the StatBlock of a damage bonus for the sword and the skills.
const WEAPON_DEALT_BONUS := &"weapon_dealt_bonus"
## The aim direction taken when the skill started, which the model turns to for its length in the
## locked view.
var _skill_cast_dir: Vector3 = Vector3.FORWARD

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _debug_last_pos: Vector3
var _debug_timer: float = 0.0
var _cmd_input: CommanderInput
var _spawn_position: Vector3
var _wave_state: StringName = &""
var _is_low_hp: bool = false
## True while the camera is in the Hazard Trial frame.
var _third_person_view: bool = false

## Every gameplay read of a commander stat goes through this block.
var stat_block: StatBlock
var _stat_applier: StatCardApplier
var _deploy_locator: DeployLocator
## Keys 1-3: active skill slots, cooldowns and levels.
var skill_runner: SkillRunner
## The passive cards in the passive slots and what they do.
var passive_runner: PassiveRunner
## The shield layer Spirit Shield puts up.
var shield := CommanderShield.new()
## Damage points a skill's ward still soaks (Eclipse) and the game seconds it has left; true damage goes past it.
var _ward_left := 0
var _ward_time := 0.0
## The points the ward was put up with, for the bar over the head.
var _ward_max := 0
var hazard_trial_state: HazardTrialState
## The weapon swap key.
var weapon_swap: WeaponSwap
## The visit to the fortress quarter.
var town_state: TownState
## The countdown after a fall and the buff that follows.
var revive_state: CommanderRevive
## Items bought in the fortress quarter and the scroll cast.
var town_supplies: TownSupplies

@onready var _aim_pivot: Node3D = %AimPivot
@onready var _guard_ring := $GuardRing as Node3D
@onready var health: HealthComponent = %Health


func _ready() -> void:
	add_to_group(&"commander")
	_weapon_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	_spawn_position = global_position
	_debug_last_pos = global_position
	_setup_stat_block()
	_setup_health()
	_setup_animation_player()
	_setup_slash_trails()
	_setup_input()
	_setup_emergency_repair()
	_setup_deploy_locator()
	_setup_skill_runner()
	_setup_passive_runner()
	_setup_hazard_trial_state()
	_setup_weapon_swap()
	_setup_town_and_revive()
	EventBus.prep_started.connect(_on_prep_started)
	EventBus.cycle_flag_reward.connect(_on_cycle_flag_reward)
	EventBus.state_changed.connect(_on_wave_state_changed.unbind(1))
	EventBus.camera_view_changed.connect(_on_camera_view_changed)
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.commander_enemy_killed.connect(_on_enemy_killed)
	EventBus.run_started.connect(_on_progression_reset)
	EventBus.level_up.connect(_on_level_up)
	_sync_wave_state()
	_sync_camera_view()
	_apply_equipped_weapon()
	_drop_real_shadow(_aim_pivot)
	_refresh_aura.call_deferred()


func _setup_stat_block() -> void:
	stat_block = StatBlock.new(stats)
	_stat_applier = StatCardApplier.new()
	_stat_applier.name = "StatCardApplier"
	_stat_applier.stat_block = stat_block
	_stat_applier.table = stat_cards
	_stat_applier.applied.connect(_on_stat_card_applied)
	add_child(_stat_applier)


## The fallback only covers a missing stats resource. Keys must exist in CharacterStats.
func get_stat(stat_key: StringName, fallback: float) -> float:
	return stat_block.get_value(stat_key) if stats != null else fallback


func _on_stat_card_applied(_card_id: StringName) -> void:
	_sync_max_hp()


func _on_progression_reset() -> void:
	_on_level_up(0, 0)


func _on_level_up(level: int, _pending_picks: int) -> void:
	if stats == null:
		return
	apply_level_modifiers(stat_block, level)
	_sync_max_hp()


## Takes max HP from the stat block. A living commander is healed by exactly the amount it grew.
func _sync_max_hp() -> void:
	var new_max := stat_block.get_max_hp()
	if new_max != health.max_hp:
		health.set_max_hp(new_max, true)


func apply_level_modifiers(block: StatBlock, level: int) -> void:
	block.set_add(&"commander_max_hp", &"commander_level", stats.get_level_hp_bonus(level))
	block.set_add(&"level_damage_bonus", &"commander_level", stats.damage_growth_per_level * level)


func is_in_hazard_room() -> bool:
	return hazard_trial_state != null and hazard_trial_state.is_in_room()


## True while the commander waits in the Hazard room for the pillars to rise: no move, no action.
func is_hazard_held() -> bool:
	return hazard_trial_state != null and hazard_trial_state.is_held()


## How many times its starting Attack the commander has from levels.
func get_level_damage_scale() -> float:
	return 1.0 + stat_block.get_add_total(&"level_damage_bonus")


## The Attack that the basic attack, skills and weapon effects are percents of, raised by the level. Percent
## bonuses are left out: each hit adds them up in its dealt multiplier.
func get_attack() -> float:
	return (stat_block.get_base(&"attack") + stat_block.get_add_total(&"attack")) * get_level_damage_scale()


## Factor of all the damage of weapon in this run: a boss's sword can be softer (RunState.get_boss_sword_power).
func get_sword_power(weapon: WeaponData) -> float:
	if weapon == null or weapon.id == RunState.BASE_WEAPON:
		return 1.0
	var run_state := _run_state()
	return run_state.get_boss_sword_power() if run_state != null else 1.0


## The Attack that the blows and the effects of weapon are shares of.
func get_sword_attack(weapon: WeaponData) -> float:
	return get_attack() * get_sword_power(weapon)


## Damage of a combo hit in percent of the Attack.
func _attack_pct(combo_step: int) -> float:
	if combo_step == FINISHER:
		return stats.attack_pct_hit3
	return stats.attack_pct_hit1 if combo_step % 2 == 1 else stats.attack_pct_hit2


func _setup_health() -> void:
	if stats != null:
		health.max_hp = stat_block.get_max_hp()
		health.hp = health.max_hp

	health.hp_changed.connect(_on_hp_changed)
	health.died.connect(_on_died)
	EventBus.commander_hp_changed.emit.call_deferred(health.hp, health.max_hp)


## Used when _anim_player is not set in the scene (for example after set_script in a test).
## The imported model has its own AnimationPlayer next to the one with the commander clips,
## so the one that has ANIM_IDLE wins; otherwise the first one found is used.
func _setup_animation_player() -> void:
	if _anim_player != null:
		return
	var aps := find_children("*", "AnimationPlayer", true, false)
	for ap in aps:
		if (ap as AnimationPlayer).has_animation(ANIM_IDLE):
			_anim_player = ap as AnimationPlayer
			return
	if not aps.is_empty():
		_anim_player = aps[0] as AnimationPlayer


func _setup_slash_trails() -> void:
	if _anim_player != null and _anim_player.get_parent().has_node("Fox_Rig"):
		_body_sway = _anim_player.get_parent().get_node_or_null(^"Fox_Rig/Skeleton3D/FoxBodySway") as FoxBodySway
		_sword_carry = _anim_player.get_parent().get_node_or_null(^"Fox_Rig/Skeleton3D/FoxSwordCarry") as FoxSwordCarry
		if not _anim_player.has_animation_library(&""):
			_anim_player.add_animation_library(&"", COMBO_LIBRARY)
		# Only the combo keys the root bone. Blend unkeyed tracks back to rest
		# so running, dodging and idle never inherit a swing's yaw or offset.
		_anim_player.deterministic = true
		_combo_trail = TRAIL.new()
		_combo_trail.player = _anim_player
		_combo_trail.fox = _anim_player.get_parent()
		add_child(_combo_trail)
		_contact_fx = CONTACT_FX.new()
		add_child(_contact_fx)
		_set_combo_color(&"sword_base")
		_set_combo_visibility(GameState.get_setting(&"reduce_flash", false) == true)
		EventBus.settings_changed.connect(_on_combo_setting)

	var trails := find_child("FoxSlashTrails", true, false)
	if trails != null and trails.has_method(&"set_skill_hidden"):
		_slash_trails = trails
	if _slash_trails != null and stats != null and _slash_trails.has_method(&"set_hit_shape"):
		_slash_trails.call(&"set_hit_shape", get_stat(&"sword_range", 2.2), stats.sword_arc_deg, COMBO_HIT3_ARC_DEG,
			_hit_range(FINISHER))


func _setup_emergency_repair() -> void:
	var repair := EmergencyRepair.new()
	repair.name = "EmergencyRepair"
	add_child(repair)


func _setup_deploy_locator() -> void:
	_deploy_locator = DeployLocator.new()
	_deploy_locator.name = "DeployLocator"
	add_child(_deploy_locator)


func _setup_skill_runner() -> void:
	skill_runner = SkillRunner.new()
	skill_runner.name = "SkillRunner"
	skill_runner.caster = self
	skill_runner.stat_block = stat_block
	add_child(skill_runner)


func _setup_passive_runner() -> void:
	passive_runner = PassiveRunner.new()
	passive_runner.name = "PassiveRunner"
	passive_runner.caster = self
	passive_runner.stat_block = stat_block
	add_child(passive_runner)


func _setup_hazard_trial_state() -> void:
	hazard_trial_state = HazardTrialState.new()
	hazard_trial_state.name = "HazardTrialState"
	add_child(hazard_trial_state)


func _setup_weapon_swap() -> void:
	weapon_swap = WeaponSwap.new()
	weapon_swap.name = "WeaponSwap"
	add_child(weapon_swap)


func _setup_town_and_revive() -> void:
	town_state = TownState.new()
	town_state.name = "TownState"
	add_child(town_state)
	_dodge_trail = DodgeTrail.new()
	_dodge_trail.name = "DodgeTrail"
	add_child(_dodge_trail)
	_foot_dust = FootDust.new()
	_foot_dust.name = "FootDust"
	add_child(_foot_dust)
	revive_state = CommanderRevive.new()
	revive_state.name = "Revive"
	add_child(revive_state)
	var revive_aura := preload("res://art/vfx/revive_aura.gd").new()
	revive_aura.name = "ReviveAura"
	add_child(revive_aura)
	town_supplies = TownSupplies.new()
	town_supplies.name = "TownSupplies"
	add_child(town_supplies)


func is_in_town() -> bool:
	return town_state != null and town_state.in_town


## True while a dodge, a skill with iframes, a leaping last blow, the gathering before it too, the sword turning into its other form or a granted moment (grant_iframe) is running: nothing but
## TRUE damage lands.
func has_iframe() -> bool:
	return is_dodging or _cast_iframe or _iframe_left > 0.0 or _is_in_leaping_blow() or is_turning()


## Nothing but TRUE damage lands for seconds of game time (a parry). A longer one still running stays.
func grant_iframe(seconds: float) -> void:
	_iframe_left = maxf(_iframe_left, seconds)


## A last blow whose clip leaps (take_off) has begun and has not come down yet: no hit and no stun may cost the player that blow.
func _is_in_leaping_blow() -> bool:
	return _blow_leaps and is_attacking and not _has_struck


## True while nothing the player does may cut short what the commander is at: the sword turns into its other form, or a leaping last
## blow has begun and has not come down yet.
func is_uncuttable() -> bool:
	return is_turning() or _is_in_leaping_blow()


## True while the win has the screen (EventBus.victory_hold_changed): no key of the commander's does anything.
func is_held_by_win() -> bool:
	return _cmd_input != null and _cmd_input.is_won


## It is in the air, on its way to the ground.
func _is_leaping() -> bool:
	return _is_in_leaping_blow() and not (_blow_charges and _take_off_left > 0.0)


## Locks the skills for seconds (the spore fiend). A shorter lock never cuts a longer one short.
func silence(seconds: float) -> void:
	silenced_left = maxf(silenced_left, seconds)


## Nothing outside can hurt or target the commander in the fortress quarter.
func is_untouchable() -> bool:
	return is_in_town()


## Down, or inside the quarter while a wave is on the map: no building, upgrading or repairing.
func is_management_locked() -> bool:
	return is_dead or (is_in_town() and not town_state.can_manage())


## Factor of the revive buff on this commander's damage, read by DamageCalc.
func get_buff_dealt_mult(is_boss: bool) -> float:
	return revive_state.get_dealt_mult(is_boss) if revive_state != null else 1.0


## Ends every action in progress, its effects and its push, without spending anything.
func drop_actions(keep_dodge: bool = false) -> void:
	if town_supplies != null:
		town_supplies.cancel_cast()
	_cmd_input.discard()
	_knockback_velocity = Vector3.ZERO
	_knockback_decay = 0.0
	# Only the walk on the field clears it: left on, the body would keep its side to the way it walks in the quarter.
	_was_pushed = false
	_pull_velocity = Vector3.ZERO
	_grabber = null
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	_dodge_turn_left = 0.0
	_turn_left = 0.0
	status.clear()
	_battle_cry_active_timer = 0.0
	_end_battle_cry_zone()
	if is_dodging and not keep_dodge:
		_end_dodge()
	if is_attacking:
		_interrupt_attack()
	_interrupt_skill()


func refresh_aura() -> void:
	_refresh_aura()


## Stops what the commander is doing and plays the scroll cast, stretched to its length.
## Slows and other effects stay.
func begin_cast(seconds: float) -> void:
	_cmd_input.discard()
	if is_attacking:
		_interrupt_attack()
	_interrupt_skill()
	velocity.x = 0.0
	velocity.z = 0.0
	if _anim_player != null and _anim_player.has_animation(ANIM_CAST):
		_anim_player.play(ANIM_CAST, 0.15, _anim_player.get_animation(ANIM_CAST).length / seconds)


func end_cast() -> void:
	if _anim_player != null and _anim_player.current_animation in [ANIM_CAST, ANIM_SPAWN_GROUND] \
			and _anim_player.has_animation(ANIM_IDLE):
		_anim_player.play(ANIM_IDLE, 0.15)


## End of the scroll cast: the ground clip played backwards, so the commander sinks.
func play_travel_sink(seconds: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(ANIM_SPAWN_GROUND) or seconds <= 0.0:
		return
	var length := _anim_player.get_animation(ANIM_SPAWN_GROUND).length
	_anim_player.play(ANIM_SPAWN_GROUND, 0.1, -length / seconds, true)


## Arrival after the scroll: the ground clip played forward, sped up. Input waits for it.
func play_travel_rise(seconds: float) -> void:
	if _anim_player == null or not _anim_player.has_animation(ANIM_SPAWN_GROUND) or seconds <= 0.0:
		return
	var length := _anim_player.get_animation(ANIM_SPAWN_GROUND).length
	_anim_player.play(ANIM_SPAWN_GROUND, 0.0, length / seconds)
	town_state.lock_input(seconds)


## Standing still for the scroll. Moving or dodging gives the cast up.
func _is_held_by_cast(command: StringName, delta: float) -> bool:
	if town_supplies == null or not town_supplies.is_casting():
		return false
	if command == &"dodge" or is_trying_to_move():
		town_supplies.cancel_cast()
		return false
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()
	town_supplies.tick_cast(delta)
	return true


## A fall that did not go through the health component: used after the Hazard Trial put the
## commander back outside.
func die() -> void:
	health.restore_state(0.0, health.max_hp, 0.0)
	_on_died()


## Lands in the fortress quarter at full HP. Cooldowns and weapon durability are kept.
func revive() -> void:
	drop_actions()
	is_dead = false
	health.restore_state(health.max_hp, health.max_hp, 0.0)
	var area := TownArea.find(get_tree())
	var at := area.revive_point.global_position if area != null and area.revive_point != null else _spawn_position
	town_state.enter(at)
	if _anim_player != null and _anim_player.has_animation(ANIM_LAND):
		_anim_player.play(ANIM_LAND)
		town_state.lock_input(_anim_player.get_animation(ANIM_LAND).length)
	elif _anim_player != null and _anim_player.has_animation(ANIM_IDLE):
		_anim_player.play(ANIM_IDLE)


func _setup_input() -> void:
	_cmd_input = CommanderInput.new()
	_cmd_input.name = "CommanderInput"
	if stats != null:
		_cmd_input.buffer_time = stats.input_buffer_time
	add_child(_cmd_input)


## The commander never walks into a closed spawn zone: a step that would end inside one is
## undone on the ground plane. A level opens a zone to the commander with the metadata
## commander_may_enter; the skills that stop at a zone's edge go into an open one too.
func _keep_out_of_spawn_zones(before: Vector3) -> void:
	for node in get_tree().get_nodes_in_group(&"spawn_zone"):
		var zone := node as Area3D
		if zone.get_meta(&"commander_may_enter", false):
			continue
		if WaveManager.is_in_zone(zone, global_position) and not WaveManager.is_in_zone(zone, before):
			global_position.x = before.x
			global_position.z = before.z
			velocity.x = 0.0
			velocity.z = 0.0
			return


func _physics_process(delta: float) -> void:
	_sync_slash_trails()
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return

	if is_dead or (health != null and health.hp <= 0):
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= _gravity * delta
		move_and_slide()
		return

	# Checked before the stun branch so a stunned commander knocked into the void is recovered at once.
	if global_position.y < (stats.fall_y_threshold if stats else -5.0):
		_recover_from_fall()

	_update_cooldowns_and_timers(delta)
	silenced_left = maxf(0.0, silenced_left - delta)
	_refresh_aura()

	if is_in_town():
		_physics_in_town(camera, delta)
		return

	# Hazard room: the commander waits with the boss until the pillars are up. Checked before the
	# stun so nothing pushes or pulls it while it waits.
	if is_hazard_held():
		_physics_hazard_held(camera, delta)
		return

	if is_grabbed():
		_physics_grabbed(camera)
		return

	if is_stunned:
		_cmd_input.discard()
		velocity.x = 0.0
		velocity.z = 0.0
		_add_pull(delta)
		if not _knockback_velocity.is_zero_approx():
			velocity.x += _knockback_velocity.x
			velocity.z += _knockback_velocity.z
			_knockback_velocity = _knockback_velocity.move_toward(Vector3.ZERO, _knockback_decay * delta)
		if not is_on_floor():
			velocity.y -= _gravity * delta
		move_and_slide()
		if _anim_player != null and not _anim_player.is_playing() and _anim_player.has_animation(ANIM_IDLE):
			_anim_player.play(ANIM_IDLE, 0.2)
		return

	if is_turning():
		_physics_turning(delta)
		return

	# A turn and a command can arrive in the same tick. Lock the strike or skill to this
	# camera direction before the command snapshots aim_dir and aim_point.
	_update_aim(camera)
	var command := _cmd_input.next_command(_command_busy_left)
	if _is_held_by_cast(command, delta):
		return
	_execute_command(command, camera)
	_keep_channel_spin_playing()
	_keep_cast_pose()

	if is_dodging:
		_update_dodge_movement(delta)
	elif is_using_skill and _skill_locks_movement:
		_update_skill_movement(delta)
		if _cast_clip == &"" and _held_skill == &"":
			_play_idle_when_free()
	else:
		_update_movement(camera, delta)

	_add_pull(delta)
	_was_pushed = false
	if not _knockback_velocity.is_zero_approx():
		_was_pushed = true
		velocity.x += _knockback_velocity.x
		velocity.z += _knockback_velocity.z
		_knockback_velocity = _knockback_velocity.move_toward(Vector3.ZERO, _knockback_decay * delta)
	if _shift_timer > 0.0 and delta > 0.0:
		var done_before := _ease_in_out(1.0 - _shift_timer / _shift_duration)
		_shift_timer = maxf(0.0, _shift_timer - delta)
		var share := _ease_in_out(1.0 - _shift_timer / _shift_duration) - done_before
		velocity.x += _shift_velocity.x * share / delta
		velocity.z += _shift_velocity.z * share / delta

	if is_snared():
		velocity.x = 0.0
		velocity.z = 0.0
	var before_move := global_position
	move_and_slide()
	_keep_out_of_spawn_zones(before_move)

	if is_dodging and _dodge_timer <= 0.0:
		_end_dodge()

	_update_aim(camera)
	_update_model_facing(delta)

	if debug_print_speed:
		_debug_report_speed(delta)


## Stands still in the Hazard room while the pillars rise. Held keys stay held, so the walk
## resumes at once on release; a skill key held now aims at nothing and casts nothing.
func _physics_hazard_held(camera: Camera3D, delta: float) -> void:
	_cmd_input.discard()
	_cmd_input.aiming = &""
	_cmd_input.cast_locked = false
	_knockback_velocity = Vector3.ZERO
	_pull_velocity = Vector3.ZERO
	_dodge_trail.set_active(false)
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()
	_update_aim(camera)
	var face := Vector3.ZERO
	if hazard_trial_state.hold_face.is_finite():
		face = hazard_trial_state.hold_face - global_position
		face.y = 0.0
	_turn_model(delta, face.normalized() if not face.is_zero_approx() else Vector3.ZERO)
	if _anim_player != null and _anim_player.current_animation != ANIM_IDLE and _anim_player.has_animation(ANIM_IDLE):
		_anim_player.play(ANIM_IDLE, 0.2)


## Held by a boss: no walking, dodging or casting. Each sword press tears at what holds him.
func _physics_grabbed(camera: Camera3D) -> void:
	if not is_instance_valid(_grabber):
		release_grab()
		return
	_cmd_input.aiming = &""
	_cmd_input.cast_locked = false
	if _cmd_input.next_command(func(_command: StringName) -> float: return 0.0) == &"attack":
		if _grabber.has_method(&"struggle"):
			_grabber.call(&"struggle")
		if _anim_player != null and _anim_player.has_animation(ANIM_HIT):
			_anim_player.play(ANIM_HIT, 0.05)
			_anim_player.seek(0.0, true)
	velocity = Vector3.ZERO
	_update_aim(camera)
	if _anim_player != null and not _anim_player.is_playing() and _anim_player.has_animation(ANIM_IDLE):
		_anim_player.play(ANIM_IDLE, 0.2)


## A boss takes hold of the commander. False when it cannot: down, in town, mid dodge or mid leap.
func grab(grabber: Node) -> bool:
	if is_dead or is_grabbed() or is_untouchable() or has_iframe() or is_hazard_held():
		return false
	if is_attacking:
		_interrupt_attack()
	if is_using_skill:
		_interrupt_skill()
	_grabber = grabber
	_knockback_velocity = Vector3.ZERO
	_pull_velocity = Vector3.ZERO
	velocity = Vector3.ZERO
	return true


## Lets go of the commander, throwing him the length of fling.
func release_grab(fling: Vector3 = Vector3.ZERO) -> void:
	_grabber = null
	_cmd_input.discard()
	if not fling.is_zero_approx():
		_set_pull(global_position + fling, fling.length() * 2.0, 0.5)


func is_grabbed() -> bool:
	return _grabber != null


## A web catches the commander: it cannot walk or dodge until by lets go (free_from_snare) or is gone, but it can
## turn, strike and cast. False when it does not hold.
func snare(by: Node3D) -> bool:
	if is_dead or is_untouchable() or has_iframe() or is_snared() or is_grabbed():
		return false
	if shield.guards_control() or resists_debuff():
		return false
	_snared_by = by
	_stop_shift()
	return true


func free_from_snare(by: Node3D) -> void:
	if _snared_by == by:
		_snared_by = null


func is_snared() -> bool:
	return is_instance_valid(_snared_by) and not _snared_by.is_queued_for_deletion()


## The part of velocity that is not the commander's own doing: a shove or a pull.
func pushed_velocity() -> Vector3:
	return _knockback_velocity + _pull_velocity


## Which way the swing or skill now out is aimed; zero between them.
func swing_direction() -> Vector3:
	if is_attacking:
		return _attack_strike_dir
	return aim_dir if is_using_skill else Vector3.ZERO


## In the fortress quarter the commander walks and dodges.
func _physics_in_town(camera: Camera3D, delta: float) -> void:
	_pull_velocity = Vector3.ZERO
	_update_aim(camera)
	var command := _cmd_input.next_command(_command_busy_left)
	if town_state.is_landing():
		_cmd_input.discard()
		velocity = Vector3.ZERO
		move_and_slide()
		return
	if command == &"dodge":
		_execute_command(command, camera)
	if is_dodging:
		_update_dodge_movement(delta)
	else:
		_update_movement(camera, delta)
	move_and_slide()
	town_state.clamp_position()
	if is_dodging and _dodge_timer <= 0.0:
		_end_dodge()
	_update_aim(camera)
	_update_model_facing(delta)


func _update_cooldowns_and_timers(delta: float) -> void:
	_iframe_left = maxf(0.0, _iframe_left - delta)
	if _skill_guard_left > 0.0:
		_skill_guard_left = maxf(0.0, _skill_guard_left - delta)
	if _ward_left > 0:
		_ward_time -= delta
		if _ward_time <= 0.0 or is_dead or is_in_town():
			set_ward(0)
	if _spin_loop_left > 0.0:
		_spin_loop_left = maxf(0.0, _spin_loop_left - delta)
	if _hit_reaction_timer > 0.0:
		_hit_reaction_timer = maxf(0.0, _hit_reaction_timer - delta)

	if _post_action_timer > 0.0:
		_post_action_timer = maxf(0.0, _post_action_timer - delta)

	status.tick(delta)

	if _dodge_cooldown_timer > 0.0:
		var prev_cd := _dodge_cooldown_timer
		_dodge_cooldown_timer = maxf(0.0, _dodge_cooldown_timer - delta)
		var total_cd := stats.dodge_cooldown if stats else 1.5
		if _dodge_cooldown_timer == 0.0 or ceili(prev_cd) != ceili(_dodge_cooldown_timer):
			EventBus.skill_cooldown_changed.emit(&"dodge", _dodge_cooldown_timer, total_cd)
	_dodge_trail.set_active(_dodge_recovering())
	_foot_dust.set_moving(not is_dead and is_on_floor() and not _is_leaping() and Vector2(velocity.x, velocity.z).length_squared() > 0.25)

	if _battle_cry_cd_timer > 0.0:
		var prev_cd := _battle_cry_cd_timer
		_battle_cry_cd_timer = maxf(0.0, _battle_cry_cd_timer - delta)
		var total_cd := stats.skill_cooldown if stats else 12.0
		if _battle_cry_cd_timer == 0.0 or ceili(prev_cd) != ceili(_battle_cry_cd_timer):
			EventBus.skill_cooldown_changed.emit(&"battle_cry", _battle_cry_cd_timer, total_cd)

	if _battle_cry_active_timer > 0.0:
		_battle_cry_active_timer = maxf(0.0, _battle_cry_active_timer - delta)

	if is_using_skill:
		_skill_timer -= delta
		if _skill_timer <= 0.0:
			_end_skill()

	if is_attacking and not _has_struck:
		if _take_off_left > 0.0:
			_take_off_left -= delta
			if _take_off_left <= 0.0:
				_start_shift(_attack_strike_dir, _equipped_weapon_data.get_param(&"leap_distance"), _strike_timer)
		if _windup_left > 0.0:
			_windup_left -= delta
			if _windup_left <= 0.0:
				_play_swing_from(_cut_from - _windup_left * _swing_speed, _swing_speed)
		_strike_timer -= delta
		if _strike_timer <= 0.0:
			_has_struck = true
			_execute_sword_strike(current_combo_hit)

	if is_attacking:
		if _follow_left > 0.0:
			_follow_left -= delta
			if _follow_left <= 0.0:
				_play_swing_from(_follow_from - _follow_left * _follow_speed, _follow_speed)
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_end_attack()
	elif _swing_gap >= 0.0:
		_swing_gap += delta
	if is_turning():
		_tick_turning(delta)
	_fit_sword_form()

	if not is_attacking and not is_dodging and _combo_reset_timer > 0.0:
		_combo_reset_timer -= delta
		if _combo_reset_timer <= 0.0:
			current_combo_hit = 1
	_tell_combo()

	if _hit3_recovery >= 0.0:
		_hit3_recovery += delta
		if _hit3_recovery >= _hit3_attack_lock():
			_hit3_recovery = -1.0
	_hit_move_lock_left = maxf(0.0, _hit_move_lock_left - delta)


## True when the commander stands free of any action, hit reaction or push.
func is_idle() -> bool:
	if is_dead or is_stunned or is_turning():
		return false
	if is_attacking or is_dodging or is_using_skill:
		return false
	return _knockback_velocity.is_zero_approx()


func is_trying_to_move() -> bool:
	return not _move_input().is_zero_approx()


func get_wave_state() -> StringName:
	return _wave_state


## Movement and combat commands run for the whole battle, the PREP between waves included. An
## empty state means no wave system is running (isolated test scenes), so nothing is locked.
func _ground_actions_allowed() -> bool:
	return _wave_state in [&"", &"PREP", &"COMBAT", &"BOSS_COMBAT", &"HAZARD_TRIAL"]


func _move_input() -> Vector2:
	if not _ground_actions_allowed():
		return Vector2.ZERO
	return _cmd_input.get_move_vector()


## Game seconds left of the skill being used, 0 when none. The HUD cast bar reads it once a cast has
## started; a held skill or a channel may set it after the cast signal.
func get_skill_time_left() -> float:
	return _skill_timer if is_using_skill else 0.0

## Game seconds until the commander can start the command. Dodge can cancel the recovery
## of an attack, other commands wait for it.
func _command_busy_left(command: StringName) -> float:
	var left := maxf(_turn_left, 0.0)
	if is_dodging:
		left = maxf(left, _dodge_timer)
	# A dodge cuts a skill's cast short; anything else waits for it.
	if is_using_skill and not (command == &"dodge" and _dodge_cuts_skill()):
		left = maxf(left, _skill_timer)
	if is_attacking and command != &"dodge" and not _is_instant_command(command):
		# A skill cuts the recovery of a sword swing short, but not the swing before it lands.
		left = maxf(left, _attack_timer if not _is_skill_command(command) or not _has_struck else 0.0)
	if command == &"dodge" and _is_in_leaping_blow():
		# Nothing can hit it anyway, and a press by mistake would cost the blow; it rolls off once it is down.
		left = maxf(left, _strike_timer)
	if skill_runner != null and _is_skill_command(command):
		left = maxf(left, skill_runner.get_wait_left(_skill_slot(command)))
	if command == &"attack":
		left = maxf(left, attack_lock_left())
	return left


func _hit3_move_lock() -> float:
	return maxf(stats.combo_hit3_move_lock if stats != null else 0.1, _hit3_hold)


func _hit3_attack_lock() -> float:
	return maxf(stats.combo_hit3_attack_lock if stats != null else 0.4, _hit3_hold)


## Game seconds until a swing may start again after the finisher.
func attack_lock_left() -> float:
	if _hit3_recovery < 0.0:
		return 0.0
	return maxf(0.0, _hit3_attack_lock() - _hit3_recovery)


## True just after hit 1 or 2, and in the first part of the recovery after the finisher, until a
## dodge lifts it.
func is_move_locked() -> bool:
	if _hit_move_lock_left > 0.0:
		return true
	return _hit3_recovery >= 0.0 and not _hit3_move_free and _hit3_recovery < _hit3_move_lock()


## Slides the commander `distance` along `direction` over `duration` game seconds.
func _start_shift(direction: Vector3, distance: float, duration: float) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.is_zero_approx() or distance <= 0.0 or duration <= 0.0:
		_stop_shift()
		return
	_shift_velocity = flat.normalized() * distance
	_shift_timer = duration
	_shift_duration = duration


static func _ease_out(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return 1.0 - (1.0 - u) * (1.0 - u)


## Smooth start and end, so a step eases in and out instead of jerking.
static func _ease_in_out(t: float) -> float:
	var u := clampf(t, 0.0, 1.0)
	return u * u * (3.0 - 2.0 * u)


func _stop_shift() -> void:
	_shift_velocity = Vector3.ZERO
	_shift_timer = 0.0


func _is_skill_command(command: StringName) -> bool:
	return command == &"skill_1" or command == &"skill_2" or command == &"skill_3"


## True for a skill key whose slot holds an instant skill: it never waits for a swing to end.
func _is_instant_command(command: StringName) -> bool:
	if skill_runner == null or not _is_skill_command(command):
		return false
	return _is_instant_slot(_skill_slot(command))


## True when the slot holds a skill whose data is marked instant (SkillData.instant): it goes off at the key
## press and asks nothing of the commander (no cast clip, no root, no cut swing; the combo and the sword
## trails stay as they were), so it may be cast during a swing. After Image is the exception on the swing:
## the dash it makes cuts it.
func _is_instant_slot(slot: int) -> bool:
	var data := skill_runner.get_data(slot) if skill_runner != null else null
	return data != null and data.instant


## skill_1..3 -> slot 0..2.
func _skill_slot(command: StringName) -> int:
	return String(command).trim_prefix("skill_").to_int() - 1


func _execute_command(command: StringName, camera: Camera3D) -> void:
	if not _ground_actions_allowed():
		return
	match command:
		&"dodge":
			_try_dodge(camera)
		&"battle_cry":
			_try_battle_cry()
		&"attack":
			_try_attack()
		&"skill_1", &"skill_2", &"skill_3":
			var slot := _skill_slot(command)
			var spot := _cmd_input.locked_spot(self, slot) if _cmd_input.cast_locked else Vector3.INF
			_cmd_input.cast_locked = false
			if spot.is_finite():
				_try_skill(slot, SkillAim.flat_dir(global_position, spot, aim_dir), spot)
			else:
				_try_skill(slot)


## Do not freeze in the middle of a dodge, stun or Battlecry cast that would block all skills.
func can_wait_for_skill() -> bool:
	if is_instance_valid(_battle_cry_zone) and _battle_cry_zone.is_taunting():
		return false
	return not (is_stunned or is_dodging or is_using_skill or is_attacking or is_turning() or is_dead)


## The reader of the commander's keys, for a lesson that presses, keeps or clears them.
func command_input() -> CommanderInput:
	return _cmd_input


## Seconds before the Battlecry can be used again, and seconds its circle still stands.
func battle_cry_cooldown() -> float:
	return _battle_cry_cd_timer


func battle_cry_time_left() -> float:
	return _battle_cry_active_timer


## Makes the Battlecry and the dodge ready at once, as a lesson that hands them over needs.
func ready_battle_cry_now() -> void:
	_battle_cry_cd_timer = 0.0


func ready_dodge_now() -> void:
	_dodge_cooldown_timer = 0.0
	EventBus.skill_cooldown_changed.emit(&"dodge", 0.0, 1.0)


## Where a skill in slot lands on the target it picks by itself; INF when it has no shape to aim
## or no enemy is within reach (the skill then goes toward the mouse as before). With a mouse cursor
## on the ground only an enemy within GameConfig.skill_snap_radius of it is picked.
func auto_skill_spot(slot: int) -> Vector3:
	var aim := SkillAim.of(skill_runner, slot)
	if aim == null:
		return Vector3.INF
	var has_cursor := not PhoneInput.enabled and aim_point.is_finite()
	var target := aim.pick_target_near(self, aim_point, GameConfig.skill_snap_radius) if has_cursor \
			else aim.pick_target(self, aim_dir)
	if target == null:
		return Vector3.INF
	return aim.landing(skill_runner.get_skill_id(slot), self, target.global_position, aim_dir)


## True when letting go of the skill in slot now casts it. The aim marker shows the same answer.
## early_by: seconds the commander may still be busy, for a key press that is kept and cast late.
func can_cast_skill(slot: int, early_by := 0.0) -> bool:
	if not _ground_actions_allowed() or TimeManager.is_paused or ScreenManager.has_dialog() or is_hazard_held():
		return false
	if silenced_left > 0.0 or skill_runner == null or not skill_runner.can_use(slot):
		return false
	return _command_busy_left(SkillRunner.SLOT_IDS[slot]) <= early_by


## A phone skill button let go: the skill goes toward point on the ground (the phone works out
## the spot with SkillAim, so it lands where the marker showed).
func cast_phone_skill(slot: int, point: Vector3) -> void:
	if not can_cast_skill(slot):
		return
	_try_skill(slot, SkillAim.flat_dir(global_position, point, aim_dir), point)

func _try_skill(slot: int, cast_direction := Vector3.ZERO, cast_point := Vector3.INF) -> void:
	if is_dodging or is_using_skill or is_stunned or is_turning() or silenced_left > 0.0:
		return
	if health != null and health.hp <= 0:
		return
	if skill_runner == null or not skill_runner.can_use(slot):
		return
	if _is_instant_slot(slot):
		_cast_instant_skill(slot, cast_direction, cast_point)
		return
	if _is_in_leaping_blow():
		return
	if is_attacking:
		_interrupt_attack()
	var previous_aim := aim_dir
	var previous_point := aim_point
	if not cast_direction.is_zero_approx():
		aim_dir = cast_direction
		aim_point = cast_point
	var data := skill_runner.activate(slot)
	var direction := aim_dir
	aim_dir = previous_aim
	aim_point = previous_point
	if data == null:
		return
	is_using_skill = true
	_sync_slash_trails()
	_skill_cast_dir = direction
	_skill_locks_movement = false
	var anim_time: float = stats.skill_animation_time if stats else 0.5
	_skill_timer = anim_time
	if CAST_SKILLS.has(data.id):
		if bool(CAST_SKILLS[data.id].get("leap", false)):
			_aim_leap(cast_point if cast_point.is_finite() else aim_point)
		_start_cast(data.id, _cast_time(data, skill_runner.get_level(slot)), skill_runner.is_high_tier(data.id))
		return
	if HELD_SKILLS.has(data.id):
		_start_held_skill(data.id)
		return
	if data.id != &"blade_tempest":
		_quick_cast = true
		_skill_locks_movement = true
		anim_time = quick_cast_time()
		_skill_timer = anim_time
	var high_clip := StringName(String(data.id) + "_high")
	if skill_runner.is_high_tier(data.id) and SKILL_CLIPS.has(high_clip):
		_play_skill_clip(SKILL_CLIPS[high_clip])
		return
	if SKILL_CLIPS.has(data.id):
		_play_skill_clip(SKILL_CLIPS[data.id])
		return
	# Whirlwind shares the spinning swing of the finisher until it gets its own clip.
	var clip := ANIM_SKILL_SPIN
	if data.id == &"blade_tempest":
		# The commander spins for as long as the sweep turns.
		_spin_loop_left = BladeTempestSkill.duration(skill_runner.is_high_tier(data.id))
		_skill_timer = _spin_loop_left
	if _anim_player != null and _anim_player.has_animation(clip):
		# A skill that spins on keeps spinning at its own speed instead of fitting the cast lock.
		var speed := channel_spin_anim_speed
		if _spin_loop_left <= 0.0:
			speed = _anim_player.get_animation(clip).length / maxf(0.01, anim_time)
		_anim_player.play(clip, 0.05, speed)
		# play() keeps going from where the clip is when the finisher is already
		# playing it, so the skill would only show the tail of the spin.
		_anim_player.seek(0.0, true)


## Casts an instant skill: the same aim handling as _try_skill, then nothing else. The swing, the combo,
## the trails and the movement are left alone.
func _cast_instant_skill(slot: int, cast_direction: Vector3, cast_point: Vector3) -> void:
	var previous_aim := aim_dir
	var previous_point := aim_point
	if not cast_direction.is_zero_approx():
		aim_dir = cast_direction
		aim_point = cast_point
	skill_runner.activate(slot)
	aim_dir = previous_aim
	aim_point = previous_point


## A second press of the key of the skill in slot while its effect runs, handled at once (a timing
## input, never kept in the buffer, whatever the commander is doing). True when the effect took it.
func repress_skill(slot: int) -> bool:
	if skill_runner == null or not _ground_actions_allowed() or TimeManager.is_paused:
		return false
	if is_in_town() or is_hazard_held() or is_turning():
		return false
	return skill_runner.press_again(slot)


## Seconds the short cast of a skill whose effect starts at once roots the commander.
func quick_cast_time() -> float:
	return stats.skill_cast_time if stats else 0.3


## Plays a SKILL_CLIPS entry: from its from seconds, its hit lead seconds from now.
func _play_skill_clip(spec: Dictionary) -> void:
	if _anim_player == null or not _anim_player.has_animation(spec.clip):
		return
	var speed := (float(spec.hit) - float(spec.from)) / maxf(float(spec.lead), 0.01)
	_anim_player.play(spec.clip, 0.05, speed)
	_anim_player.seek(float(spec.from), true)


## Seconds a gathering skill casts: its cast_time at that level, else the time in CAST_SKILLS.
func _cast_time(data: SkillData, level: int) -> float:
	if data.values.has(&"cast_time"):
		return data.get_value(&"cast_time", level)
	return float(CAST_SKILLS[data.id].get("time", 0.5))


## Starts the gathering cast of skill_id (a key of CAST_SKILLS) on its own, for a skill whose
## effect is started elsewhere: length seconds (the time in CAST_SKILLS when below 0), with the
## high tier's stages when high_tier. A leaping cast cuts at target (the aim point when INF, ahead
## when there is none), pulled into SkyLeap's reach. False when the commander cannot cast now.
func start_cast(skill_id: StringName, length := -1.0, high_tier := false, target := Vector3.INF) -> bool:
	if not CAST_SKILLS.has(skill_id):
		return false
	if is_dodging or is_using_skill or is_stunned or is_dead:
		return false
	var leaps := bool(CAST_SKILLS[skill_id].get("leap", false))
	if is_attacking:
		_interrupt_attack()
	is_using_skill = true
	_skill_cast_dir = aim_dir
	if leaps:
		_aim_leap(target if target != Vector3.INF else aim_point)
	_start_cast(skill_id, length if length >= 0.0 else float(CAST_SKILLS[skill_id].get("time", 0.5)), high_tier)
	return true


## Seconds into Sky Blade's cast when the first cut ends and the blades leave the sword, from the
## clip's length and the time the cast plays it over. SkyBladeSkill and SkillFxManager time the
## blades and their hits from it.
func get_sky_blade_cut_time() -> float:
	var sky: Dictionary = CAST_SKILLS[&"sky_blade"]
	if _anim_player == null or not _anim_player.has_animation(sky.clip):
		return SkyBladeSkill.DEFAULT_CUT
	return SkyLeap.cut_time(_anim_player.get_animation(sky.clip).length, float(sky.clip_time))


## Middle of the sword blade in the world, where Sky Blade's blades set off; above the commander
## when the model has no sword.
func get_sword_middle() -> Vector3:
	var sword := find_child("FoxSword", true, false) as MeshInstance3D
	if sword == null or not sword.is_visible_in_tree():
		return global_position + Vector3.UP
	return sword.global_transform * sword.get_aabb().get_center()


## Where Sky Blade's cut lands: on the floor right under the leaping model (call it at the cut,
## when the model holds the top over the target), at the leap target's height. INF when there is
## no leap.
func get_sky_blade_strike_point() -> Vector3:
	var top := get_sky_blade_top()
	if top == Vector3.INF:
		return Vector3.INF
	return Vector3(top.x, _leap_to.y, top.z)


## Where the leaping model holds the top of its leap, worked out from the leap and the body rather than
## read from the model node, so a model that lags the clip (a frame hitch, a clip cut by a hit) cannot
## put the cut at the body instead. INF when there is no leap.
func get_sky_blade_top() -> Vector3:
	if _aim_pivot == null or _leap_to == Vector3.INF or _leap_from == Vector3.INF:
		return Vector3.INF
	return _aim_pivot.global_position + SkyLeap.top(_leap_from, _leap_to)


## Sets a leaping cast to cut at the target (here when INF) pulled into SkyLeap's reach, the way
## SkillRunner places the skill, and faces it.
func _aim_leap(target: Vector3) -> void:
	var at := target if target != Vector3.INF else global_position
	at = SkyLeap.clamp_target(global_position, at, aim_dir)
	_leap_from = global_position
	_leap_to = at
	var flat := Vector3(at.x - global_position.x, 0.0, at.z - global_position.z)
	if flat.length_squared() > 0.0001:
		_skill_cast_dir = flat.normalized()


## Roots the commander for a HELD_SKILLS skill; its logic drives the rest (skill_dash, the swords).
func _start_held_skill(skill_id: StringName) -> void:
	_held_skill = skill_id
	_held_length = float(HELD_SKILLS[skill_id])
	_skill_timer = _held_length
	_skill_locks_movement = true
	# Triple Dash takes no damage from its cast until it is over, between the dashes too.
	_cast_iframe = skill_id == &"triple_dash"
	if skill_id == &"blade_rain":
		tap_point = Vector3.INF
		_play_clip_over(ANIM_RAIN_SUMMON, BladeRainSkill.LIFT_TIME)


## Plays clip from its start so it ends in time seconds.
func _play_clip_over(clip: StringName, time: float, from := 0.0) -> void:
	if _anim_player == null or not _anim_player.has_animation(clip):
		return
	var rest := maxf(_anim_player.get_animation(clip).length - from, 0.01)
	_anim_player.play(clip, 0.05, rest / maxf(time, 0.01))
	_anim_player.seek(from, true)


## Triple Dash's dash number index (from TripleDashSkill): the commander moves length metres along
## dir in time game seconds, stopping at enemies, and plays that dash's clip. It takes no damage for
## the whole skill (_start_held_skill to _end_held_skill).
func skill_dash(index: int, dir: Vector3, length: float, time: float) -> void:
	if _held_skill != &"triple_dash" or not is_using_skill:
		return
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() <= 0.0001:
		flat = aim_dir
	_skill_dash_dir = flat.normalized()
	_skill_dash_length = length
	_skill_dash_time = maxf(time, 0.01)
	_skill_dash_left = _skill_dash_time
	_skill_dash_index = index
	_skill_dash_eases = index >= DASH_CLIPS.size() - 1
	_skill_cast_dir = _skill_dash_dir
	_cast_iframe = true
	var clip: StringName = DASH_CLIPS[mini(index, DASH_CLIPS.size() - 1)]
	if _anim_player == null or not _anim_player.has_animation(clip):
		return
	if _skill_dash_eases:
		_play_clip_over(clip, _skill_dash_time * (_anim_player.get_animation(clip).length / DASH_SPIN_FROM))
	else:
		_anim_player.play(clip, 0.05, DASH_CLIP_HIT / _skill_dash_time)
		_anim_player.seek(0.0, true)


## Share of the dash covered: even, or easing out for the last one.
func _skill_dash_progress() -> float:
	var k := 1.0 - _skill_dash_left / maxf(_skill_dash_time, 0.01)
	return _ease_out(k) if _skill_dash_eases else k


func _end_skill_dash() -> void:
	_skill_dash_left = 0.0
	_cast_iframe = _held_skill == &"triple_dash"
	if not _skill_dash_eases or _anim_player == null:
		return
	# The last dash comes to its spin as it ends and spins through the ring.
	var clip: StringName = DASH_CLIPS[DASH_CLIPS.size() - 1]
	if _anim_player.has_animation(clip):
		_anim_player.play(clip, 0.0, (DASH_SPIN_TO - DASH_SPIN_FROM) / DASH_RING_TIME)
		_anim_player.seek(DASH_SPIN_FROM, true)


## True while the commander casts a skill a dodge may cut: a gathering cast, a held skill, the
## Blade Tempest spin or a short cast.
func _dodge_cuts_skill() -> bool:
	return _cast_clip != &"" or _held_skill != &"" or _spin_loop_left > 0.0 or _quick_cast


## Turns the commander towards point while a held skill runs (Blade Rain's swords).
func face_skill_toward(point: Vector3) -> void:
	if _held_skill == &"":
		return
	var flat := Vector3(point.x - global_position.x, 0.0, point.z - global_position.z)
	if flat.length() > 0.2:
		_skill_cast_dir = flat.normalized()


## Roots the commander for length seconds and plays the cast's clip, then its stages as they come.
func _start_cast(skill_id: StringName, length: float, high_tier := false) -> void:
	var cast: Dictionary = CAST_SKILLS[skill_id]
	_cast_skill = skill_id
	_skill_locks_movement = true
	_skill_timer = length
	_cast_length = length
	_cast_iframe = bool(cast.get("iframe", false))
	_cast_stages = (cast.get("stages", []) as Array).duplicate()
	if high_tier:
		_cast_stages.append_array(cast.get("high_stages", []))
	_cast_stages.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_play_cast_clip(cast.clip, length, 0.0, float(cast.get("clip_time", -1.0)), float(cast.get("clip_to", -1.0)))


## Plays clip from the from seconds to to (its end when below 0) in play_time seconds; with no
## play_time, at its own speed or faster to finish within time_left.
func _play_cast_clip(clip: StringName, time_left: float, from := 0.0, play_time := -1.0, to := -1.0) -> void:
	_cast_clip = clip
	if _anim_player == null or not _anim_player.has_animation(clip):
		return
	var length := _anim_player.get_animation(clip).length
	_cast_clip_end = to if to > 0.0 else length
	var rest := maxf(_cast_clip_end - from, 0.01)
	var speed := rest / play_time if play_time > 0.0 else maxf(1.0, rest / maxf(time_left, 0.01))
	_anim_player.play(clip, 0.1, speed)
	_anim_player.seek(from, true)


## Starts the stages that are due, and holds the cast clip on its last frame once it has played.
func _keep_cast_pose() -> void:
	if _cast_clip == &"" or not is_using_skill:
		return
	var into := _cast_length - _skill_timer
	while not _cast_stages.is_empty() and into >= float(_cast_stages[0][0]):
		var stage: Array = _cast_stages.pop_front()
		var play_time := float(stage[3]) if stage.size() > 3 else -1.0
		_play_cast_clip(stage[1], _skill_timer, float(stage[2]) if stage.size() > 2 else 0.0, play_time)
		if stage.size() > 4 and bool(stage[4]) and play_time > 0.0:
			_skill_timer = minf(_skill_timer, play_time)
	if _anim_player == null or not _anim_player.has_animation(_cast_clip):
		return
	_place_leaping_model()
	if _anim_player.assigned_animation != _cast_clip:
		# Cut by a hit clip: back on the frame it holds.
		_anim_player.play(_cast_clip, 0.1)
		_anim_player.seek(_cast_clip_end, true)
		_anim_player.pause()
	elif _anim_player.is_playing() and _anim_player.current_animation_position >= _cast_clip_end:
		_anim_player.seek(_cast_clip_end, true)
		_anim_player.pause()


## A leaping cast's model sits along SkyLeap at the clip's time; the body stays where it is.
func _place_leaping_model() -> void:
	if _leap_to == Vector3.INF or _anim_player.assigned_animation != _cast_clip:
		return
	var model := _aim_pivot.get_node_or_null(^"Model") as Node3D
	if model != null:
		model.global_position = _aim_pivot.global_position + SkyLeap.model_offset(_leap_from, _leap_to,
			_anim_player.current_animation_position)


## Puts a leaping cast's model back on the body.
func _land_leap() -> void:
	if _leap_to == Vector3.INF:
		return
	_leap_from = Vector3.INF
	_leap_to = Vector3.INF
	var model := _aim_pivot.get_node_or_null(^"Model") as Node3D
	if model != null:
		model.position = Vector3.ZERO


## Loops the spinning segment of the clip while a skill spins on, and resumes it inside the loop
## when a hit clip cut it. Dodge and death play their own clips.
func _keep_channel_spin_playing() -> void:
	if _spin_loop_left <= 0.0:
		return
	if is_dodging or is_dead or is_stunned or _anim_player == null:
		return
	var clip := ANIM_SKILL_SPIN
	if not _anim_player.has_animation(clip):
		return
	if _anim_player.is_playing() and _anim_player.current_animation == clip:
		var pos := _anim_player.current_animation_position
		if pos >= channel_spin_loop_end:
			# Keep the overshoot so the loop phase stays even.
			_anim_player.seek(channel_spin_loop_start + (pos - channel_spin_loop_end), true)
		return
	# Cut by another clip or finished: resume inside the loop, skipping the wind-up.
	_anim_player.play(clip, 0.05, channel_spin_anim_speed)
	_anim_player.seek(channel_spin_loop_start, true)


func _try_dodge(camera: Camera3D) -> void:
	if is_dodging or _dodge_cooldown_timer > 0.0 or is_snared():
		return
	if is_attacking:
		_interrupt_attack(true)
	var cut_cast := _dodge_cuts_skill()
	if cut_cast:
		_interrupt_skill(true)
	_start_dodge(camera, cut_cast)


## cut_cast: the dodge cut a gathering cast; with no move key held it rolls forward away from the
## aim instead of over its hands, so the commander faces the way it moves.
func _start_dodge(camera: Camera3D, cut_cast := false) -> void:
	var input := _move_input()
	_dodge_front = _fight_facing()
	if input.is_zero_approx():
		_dodge_dir = -aim_dir
		_dodge_face = _dodge_dir if cut_cast else aim_dir
	else:
		var cam_basis := camera.global_transform.basis
		var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()
		_dodge_dir = (right * input.x + forward * (-input.y)).normalized()
		_dodge_face = _dodge_facing(_dodge_dir)
	var dodge_clip := _dodge_clip()

	is_dodging = true
	EventBus.commander_dodged.emit(global_position, _dodge_dir)
	# Even a late dodge leaves the full continuation window after landing.
	if _combo_reset_timer > 0.0:
		_combo_reset_timer = stats.combo_window if stats else 1.5
	_knockback_velocity = Vector3.ZERO
	_knockback_decay = 0.0
	# The dodge lifts the move lock after a hit, not the attack lock of the finisher.
	_hit3_move_free = true
	_hit_move_lock_left = 0.0
	_stop_shift()
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	_dodge_time = skill_dash_time() * (ROLL_TIME if dodge_clip == ANIM_ROLL else 1.0)
	_dodge_timer = _dodge_time
	_dodge_cooldown_timer = stats.dodge_cooldown if stats else 1.5

	var total_cd := stats.dodge_cooldown if stats else 1.5
	EventBus.skill_cooldown_changed.emit(&"dodge", _dodge_cooldown_timer, total_cd)

	if _anim_player != null and _anim_player.has_animation(dodge_clip):
		var anim_len := _anim_player.get_animation(dodge_clip).length
		var speed := anim_len / maxf(0.01, _dodge_time)
		_anim_player.play(dodge_clip, 0.05, speed)


## The way the body faces through a dodge along dir, told by where the commander looks: ahead it rolls the way it goes,
## behind it goes over its hands with its back to the way, and to a side it starts with its shoulder to the way.
func _dodge_facing(dir: Vector3) -> Vector3:
	var off := rad_to_deg(_dodge_front.angle_to(dir))
	if off <= DODGE_AHEAD:
		return dir
	if off >= 180.0 - DODGE_BEHIND:
		return -dir
	return Vector3.UP.cross(dir) if dir.dot(_dodge_front.cross(Vector3.UP)) > 0.0 else dir.cross(Vector3.UP)


## Where the commander looks in a fight: along the aim; a phone has no cursor, so there it is the enemy its attack
## button would go for.
func _fight_facing() -> Vector3:
	if PhoneInput.enabled:
		var enemy := _lunge_target()
		if enemy != null:
			var to := enemy.global_position - global_position
			to.y = 0.0
			if not to.is_zero_approx():
				return to.normalized()
	return aim_dir


## 1 to the commander's own right, -1 to its left, 0 ahead or behind.
func _dodge_side() -> int:
	return roundi(_dodge_dir.dot(_dodge_face.cross(Vector3.UP)))


## The way the body faces now in the dodge: a leap to a side comes round to its way before it lands.
func _dodge_facing_now() -> Vector3:
	if _dodge_side() == 0:
		return _dodge_face
	var gone := 1.0 - _dodge_timer / maxf(0.01, _dodge_time)
	return _dodge_face.slerp(_dodge_dir, smoothstep(LEAP_TURN_FROM, 1.0, gone)).normalized()


func _dodge_clip() -> StringName:
	var side := _dodge_side()
	if side != 0:
		return ANIM_LEAP_RIGHT if side > 0 else ANIM_LEAP_LEFT
	return ANIM_ROLL if _dodge_dir.dot(_dodge_face) > 0.0 else ANIM_FLIP


## Starts a dash along dir for a skill (After Image): as long and with the invulnerability of a dodge, but it
## does not use the dodge cooldown. False when the commander cannot dash now.
func start_skill_dash(dir: Vector3) -> bool:
	if is_dodging or is_dead or is_stunned or is_snared() or dir.is_zero_approx():
		return false
	if is_attacking:
		_interrupt_attack(true)
	_dodge_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	_dodge_face = _dodge_dir
	_dodge_front = Vector3.ZERO
	is_dodging = true
	_knockback_velocity = Vector3.ZERO
	_knockback_decay = 0.0
	_hit3_move_free = true
	_hit_move_lock_left = 0.0
	_stop_shift()
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	_dodge_time = skill_dash_time()
	_dodge_timer = _dodge_time
	EventBus.commander_dodged.emit(global_position, _dodge_dir)
	if _anim_player != null and _anim_player.has_animation(ANIM_DASH):
		var anim_len := _anim_player.get_animation(ANIM_DASH).length
		_anim_player.play(ANIM_DASH, 0.05, anim_len / maxf(0.01, _dodge_timer))
	return true


## Game seconds a dodge, and so a skill dash, lasts.
func skill_dash_time() -> float:
	return stats.dodge_iframe if stats else 0.3


func _update_dodge_movement(delta: float) -> void:
	var dodge_dist := stats.dodge_distance if stats else 4.0
	var dodge_speed := dodge_dist / maxf(0.01, _dodge_time)
	if _dodge_side() != 0:
		# Thrown to the side, it loses way until it lands; the whole way stays the same.
		var gone := clampf(1.0 - _dodge_timer / maxf(0.01, _dodge_time), 0.0, 1.0)
		var next := minf(gone + delta / maxf(0.01, _dodge_time), 1.0)
		dodge_speed *= 1.0 + LEAP_EASE - LEAP_EASE * (gone + next)

	velocity.x = _dodge_dir.x * dodge_speed
	velocity.z = _dodge_dir.z * dodge_speed

	if not is_on_floor():
		velocity.y -= _gravity * delta

	_dodge_timer -= delta


func _end_dodge() -> void:
	var side := _dodge_side()
	_post_action_facing_dir = _dodge_dir if side != 0 else _dodge_face
	_post_action_timer = POST_ACTION_DURATION
	_dodge_turn_left = DODGE_TURN_TIME if not _dodge_front.is_zero_approx() else 0.0
	is_dodging = false
	if _body_sway != null and side != 0:
		_body_sway.brake(LEAP_ROCK)
	_dodge_timer = 0.0
	velocity.x = 0.0
	velocity.z = 0.0


func _try_battle_cry() -> void:
	if is_dodging or is_using_skill or is_attacking or _battle_cry_cd_timer > 0.0:
		return
	if health != null and health.hp <= 0:
		return
	_start_battle_cry()


## Roots the commander for battle_cry_cast_time only, like a quick cast: a dodge cuts that root and
## the circle stays, since it lives on its own (BattleCryZone).
func _start_battle_cry() -> void:
	is_using_skill = true
	_quick_cast = true
	_skill_cast_dir = aim_dir
	_skill_locks_movement = true
	var anim_time: float = stats.battle_cry_cast_time if stats else 0.2
	_skill_timer = anim_time

	var total_cd: float = stats.skill_cooldown if stats else 12.0
	_battle_cry_cd_timer = total_cd
	_battle_cry_active_timer = stats.battle_cry_duration if stats else 4.0

	velocity.x = 0.0
	velocity.z = 0.0

	EventBus.skill_cooldown_changed.emit(&"battle_cry", _battle_cry_cd_timer, total_cd)

	if _anim_player != null and _anim_player.has_animation(ANIM_SKILL):
		var anim_len := _anim_player.get_animation(ANIM_SKILL).length
		var speed := anim_len / maxf(0.01, anim_time)
		_anim_player.play(ANIM_SKILL, 0.05, speed)

	_start_battle_cry_zone()


func _update_skill_movement(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	if _skill_dash_left > 0.0 and delta > 0.0:
		var before := _skill_dash_progress()
		_skill_dash_left = maxf(0.0, _skill_dash_left - delta)
		var step := (_skill_dash_progress() - before) * _skill_dash_length / delta
		velocity.x = _skill_dash_dir.x * step
		velocity.z = _skill_dash_dir.z * step
		if _skill_dash_left == 0.0:
			_end_skill_dash()
	if not is_on_floor():
		velocity.y -= _gravity * delta


## True while a slot skill or Battle Cry runs (Blade Tempest's spin included).
func _skill_anim_active() -> bool:
	return is_using_skill


## Read every frame rather than at each way a skill can end (timer, cut, stun, death, channel end).
## The trails stay hidden after the skill too, until the next plain swing: the skill's melee clip
## can still be playing or blending back to idle once the skill is over, and it keys the ribbons on.
func _sync_slash_trails() -> void:
	if _slash_trails == null:
		return
	if _skill_anim_active():
		_trails_held_by_skill = true
	_slash_trails.call(&"set_skill_hidden", _trails_held_by_skill)


func _end_skill() -> void:
	is_using_skill = false
	_quick_cast = false
	_skill_timer = 0.0
	if _cast_clip != &"" and _anim_player != null and _anim_player.has_animation(ANIM_IDLE):
		# The held cast pose eases back into idle.
		_anim_player.play(ANIM_IDLE, CAST_RETURN_BLEND)
	_cast_clip = &""
	_cast_skill = &""
	_cast_stages.clear()
	_cast_iframe = false
	_land_leap()
	if _held_skill != &"":
		_end_held_skill()
		if _anim_player != null and _anim_player.has_animation(ANIM_IDLE):
			_anim_player.play(ANIM_IDLE, CAST_RETURN_BLEND)


func _end_held_skill() -> void:
	_held_skill = &""
	_held_length = 0.0
	_skill_dash_left = 0.0
	_skill_dash_index = -1
	_cast_iframe = false


## Stops the skill. A cut gathering cast drops its held clip for idle (the caller, dodge, stun or
## death, plays its own clip over it right after). A stun or death takes the effect away too (as
## far as SkillRunner.keep_after lets it); a dodge only cuts the cast and leaves the effect playing,
## except for the skills in DODGE_TAKES_EFFECT.
func _interrupt_skill(by_dodge := false) -> void:
	_quick_cast = false
	if is_using_skill:
		is_using_skill = false
		_skill_timer = 0.0
	if _spin_loop_left > 0.0:
		_spin_loop_left = 0.0
		_cut_effect(&"blade_tempest", by_dodge)
	if _held_skill != &"":
		var held := _held_skill
		_end_held_skill()
		_cut_effect(held, by_dodge)
		return
	if _cast_clip == &"":
		return
	var skill_id := _cast_skill
	_cast_clip = &""
	_cast_skill = &""
	_cast_stages.clear()
	_cast_iframe = false
	_land_leap()
	_cut_effect(skill_id, by_dodge)
	if _anim_player != null and _anim_player.has_animation(ANIM_IDLE):
		_anim_player.play(ANIM_IDLE, 0.15)


## Tells the skill's effect its cast was cut, unless a dodge did it and the effect plays on.
func _cut_effect(skill_id: StringName, by_dodge: bool) -> void:
	if by_dodge and not DODGE_TAKES_EFFECT.has(skill_id):
		return
	EventBus.skill_cast_interrupted.emit(skill_id)


## Lays the red circle round the commander; it taunts the units inside for battle_cry_zone_time.
## A circle still on from the cast before is ended first.
func _start_battle_cry_zone() -> void:
	_end_battle_cry_zone()
	var zone := BattleCryZone.new()
	zone.name = "BattleCryZone"
	zone.setup(self, stats.battle_cry_radius if stats else 6.0, stats.battle_cry_zone_time if stats else 2.0,
		stats.battle_cry_taunt_time if stats else 10.0)
	add_child(zone)
	_battle_cry_zone = zone
	zone.tick(0.0)


## Stops the circle's taunt; it fades out by itself.
func _end_battle_cry_zone() -> void:
	if is_instance_valid(_battle_cry_zone):
		_battle_cry_zone.end()
	_battle_cry_zone = null


func _update_movement(camera: Camera3D, delta: float) -> void:
	if is_attacking or is_move_locked():
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= _gravity * delta
		return

	if not _knockback_velocity.is_zero_approx():
		velocity.x = 0.0
		velocity.z = 0.0
	else:
		var input := Vector2.ZERO if is_snared() else _move_input()
		var speed := get_move_speed()

		var cam_basis := camera.global_transform.basis
		var right := Vector3(cam_basis.x.x, 0.0, cam_basis.x.z).normalized()
		var forward := Vector3(-cam_basis.z.x, 0.0, -cam_basis.z.z).normalized()

		var dir := right * input.x + forward * (-input.y)
		velocity.x = dir.x * speed
		velocity.z = dir.z * speed

	if not is_on_floor():
		velocity.y -= _gravity * delta

	# A gathering cast holds its own clip.
	if _anim_player != null and not is_attacking and not is_dodging and health.hp > 0 and _cast_clip == &"":
		# Swings and skill clips play out; run and idle wait for them.
		var is_playing_melee := _anim_player.is_playing() and (_anim_player.current_animation.begins_with("melee/")
			or _is_swing_clip(_anim_player.current_animation)
			or _anim_player.current_animation.begins_with("skill/"))
		# Walking off once the move lock is over cuts the finisher's slow return to guard.
		var walking_off := not is_move_locked() and Vector2(velocity.x, velocity.z).length() > 0.1
		if is_playing_melee and walking_off and _anim_player.current_animation == _swing_clip(FINISHER):
			is_playing_melee = false
		var is_playing_hit := _anim_player.is_playing() and _anim_player.current_animation == ANIM_HIT
		var is_hit_locked := _hit_reaction_timer > 0.0 or not _knockback_velocity.is_zero_approx()

		if not is_playing_melee:
			if is_playing_hit and is_hit_locked:
				pass
			else:
				var horizontal_vel := Vector2(velocity.x, velocity.z)
				if horizontal_vel.length() > 0.1:
					_play_run()
				elif not is_playing_hit:
					if _anim_player.current_animation != ANIM_IDLE:
						_anim_player.play(ANIM_IDLE, RUN_BLEND)


## The way the model faces, flattened to the ground (not where the mouse points).
func model_facing() -> Vector3:
	var yaw := _aim_pivot.rotation.y
	return Vector3(sin(yaw), 0.0, cos(yaw))


#region Pulling a sword out of the ground (SwordDropManager, SwordDrawScene)
## On its feet on the field, with its hands free.
func can_draw_sword() -> bool:
	return not is_dead and is_on_floor() and not is_dodging and not is_using_skill and not is_stunned and not is_uncuttable() and not is_grabbed() \
			and not is_in_town() and not is_in_hazard_room() and not (town_supplies != null and town_supplies.is_casting())


## Metres of the world to one of the fox's own space.
func fox_size() -> float:
	return (_anim_player.get_parent() as Node3D).global_basis.get_scale().y if _anim_player != null else 1.0


## Drops what it was doing and puts the sword in hand away, for the clips that pull out the new one, which run though the
## battle stands still: whoever asks plays them. The new sword comes into the hand as the run gives it (weapon_equipped),
## or is held up for the scene alone (hold_up).
func begin_sword_draw() -> AnimationPlayer:
	drop_actions()
	velocity = Vector3.ZERO
	_run_in_pause(Node.PROCESS_MODE_ALWAYS)
	_guard_ring.hide()
	_show_sword(false)
	return _anim_player


## Has the sword it pulled out in its hands until end_sword_draw, though the run keeps another one equipped.
func hold_up(weapon: WeaponData) -> void:
	var mount := _weapon_group_node(&"weapon_mount")
	if mount == null or weapon.model == null or (_held_weapon != null and _held_weapon.id == weapon.id):
		return
	_held_up = _put_in_hands(weapon, mount)


func end_sword_draw() -> void:
	for held in _held_up:
		if is_instance_valid(held):
			held.free()
	_held_up.clear()
	_show_sword(true)
	_run_in_pause(Node.PROCESS_MODE_INHERIT)
	_guard_ring.show()
	_anim_player.speed_scale = 1.0
	_anim_player.play(ANIM_IDLE, 0.25)


## Shows the sword in hand or puts it out of sight; the plain one is part of the fox and hidden behind any other.
func _show_sword(shown: bool) -> void:
	for held: Node3D in [_weapon_model, _off_hand_model]:
		if is_instance_valid(held):
			held.visible = shown
	var plain := _weapon_group_node(&"weapon_default_model")
	if plain != null:
		plain.visible = shown and not is_instance_valid(_weapon_model)


## The fox and what its sword shows, for a scene that runs though the battle stands still.
func _run_in_pause(mode: Node.ProcessMode) -> void:
	(_aim_pivot as Node).process_mode = mode
	if _sword_fx != null:
		_sword_fx.process_mode = mode


## The blade in hand flares up.
func flare_sword() -> void:
	for held: Node3D in [_weapon_model, _off_hand_model] + _held_up:
		var blade := held.get_node_or_null(^"SwordBlade") as SwordBlade if is_instance_valid(held) else null
		if blade != null:
			blade.flare()
#endregion


## Turns the model to face direction at once (flattened to the ground). Used when the
## commander is placed somewhere with a set facing, such as the command post.
func face_toward(direction: Vector3) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.is_zero_approx():
		return
	aim_dir = flat.normalized()
	_aim_pivot.rotation.y = atan2(aim_dir.x, aim_dir.z)


## Standing still without moving input: replace the looping run clip, or an action clip
## that has finished, with idle. Action clips still playing are left to finish.
func _play_idle_when_free() -> void:
	if _anim_player == null or not _anim_player.has_animation(ANIM_IDLE):
		return
	if not _anim_player.is_playing() or _anim_player.current_animation == ANIM_RUN:
		_anim_player.play(ANIM_IDLE, RUN_BLEND)


func _update_aim(camera: Camera3D) -> void:
	if _is_view_locked():
		_aim_along_camera(camera)
		return
	if PhoneInput.enabled:
		var stick := _move_input()
		if not stick.is_zero_approx():
			var forward := flat_forward(camera.global_basis)
			aim_dir = (forward.cross(Vector3.UP) * stick.x - forward * stick.y).normalized()
		aim_point = Vector3.INF
		return
	var viewport := get_viewport()
	var mouse := viewport.get_mouse_position()

	if not viewport.get_visible_rect().has_point(mouse):
		return

	var ray_origin := camera.project_ray_origin(mouse)
	var ray_dir := camera.project_ray_normal(mouse)
	var hit: Variant = Plane(Vector3.UP, global_position.y).intersects_ray(ray_origin, ray_dir)

	if hit == null:
		return

	var hit_point: Vector3 = hit
	aim_point = hit_point
	if debug_aim_marker:
		debug_aim_marker.global_position = hit_point

	var to_target := hit_point - global_position
	to_target.y = 0.0

	if to_target.length_squared() >= 0.0001:
		aim_dir = to_target.normalized()


## True while the third-person view is on, in the Hazard Trial room too, even when the cursor is
## free (Alt for the Leave button). The lock covers the aim only: the model still faces the way it
## moves. The top-down view keeps the mouse aim everywhere, the room included: locking it there
## would aim every swing at the top of the screen.
func _is_view_locked() -> bool:
	return _third_person_view



## The third-person view locks the aim to the camera the same way, in the corridor too.
func _on_camera_view_changed(view: StringName) -> void:
	_third_person_view = view == &"THIRD_PERSON"


## Locked view: the commander aims the way the camera faces, so attacks go where the view points.
## aim_point is where the middle of the screen meets the ground at the commander's feet; looking
## above the horizon leaves no such point, so it is INF and Firebomb lands the full range ahead.
func _aim_along_camera(camera: Camera3D) -> void:
	var forward := flat_forward(camera.global_basis)
	if not forward.is_zero_approx():
		aim_dir = forward
	var centre := get_viewport().get_visible_rect().get_center()
	var hit: Variant = Plane(Vector3.UP, global_position.y).intersects_ray(
			camera.project_ray_origin(centre), camera.project_ray_normal(centre))
	aim_point = hit if hit != null else Vector3.INF
	if debug_aim_marker and hit != null:
		debug_aim_marker.global_position = hit


## The way the commander moves on the ground, zero while it stands still.
func _move_facing() -> Vector3:
	if Vector2(velocity.x, velocity.z).length() <= 0.1:
		return Vector3.ZERO
	return Vector3(velocity.x, 0.0, velocity.z).normalized()


## Plays the run clip forwards, faster by the commander's speed-up after a dash and by the extra run animation share. Left alone when it
## already runs at that rate.
func _play_run() -> void:
	var rate := GameConfig.dodge_recovery_speed_mult * GameConfig.dodge_recovery_run_anim_mult if _dodge_recovering() \
			else GameConfig.run_anim_mult
	if _anim_player.current_animation == ANIM_RUN and is_equal_approx(_anim_player.get_playing_speed(), rate):
		return
	_anim_player.play(ANIM_RUN, RUN_BLEND, rate)


## A camera's facing laid on the ground, zero when it looks straight up or down.
static func flat_forward(basis: Basis) -> Vector3:
	var f := Vector3(-basis.z.x, 0.0, -basis.z.z)
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.ZERO


func _update_model_facing(delta: float) -> void:
	_turn_model(delta, _move_facing())
	# In the third-person view the head turns with the camera before the body does.
	if _body_sway != null:
		_body_sway.look_dir = aim_dir if _is_view_locked() else Vector3.ZERO


## Turns the model for the action going on. free_dir is where it turns when no action sets the
## facing: the way it moves; zero keeps it.
func _turn_model(delta: float, free_dir: Vector3) -> void:
	var target_dir := Vector3.ZERO
	var snap_instantly := false
	# Only a commander that stands, or one that strafes in the locked view, has time to turn slowly.
	if is_attacking or is_dodging or is_using_skill or _was_pushed or not (free_dir.is_zero_approx() or _is_view_locked()):
		_dodge_turn_left = 0.0

	if is_attacking:
		target_dir = _attack_strike_dir
		snap_instantly = true
	elif is_dodging:
		target_dir = _dodge_facing_now()
		snap_instantly = true
	elif is_using_skill and (_leap_to != Vector3.INF or _held_skill != &""):
		# A leap faces its target the whole way; a dash its way, Blade Rain its swords.
		target_dir = _skill_cast_dir
		snap_instantly = true
	elif is_using_skill:
		# The locked view keeps the direction taken at the start, so turning the camera mid-skill
		# does not turn the model; otherwise it follows the mouse aim as before.
		target_dir = _skill_cast_dir if _is_view_locked() else aim_dir
		snap_instantly = false
	elif _hit3_recovery >= 0.0 and (is_move_locked() or _shift_timer > 0.0):
		# Until the finisher settles the commander faces the cut.
		target_dir = _attack_strike_dir
		snap_instantly = true
	elif _was_pushed:
		target_dir = -_knockback_velocity.normalized()
		snap_instantly = false
	elif _dodge_turn_left > 0.0:
		_dodge_turn_left = maxf(0.0, _dodge_turn_left - delta)
		_post_action_timer = 0.0
		var from := atan2(_post_action_facing_dir.x, _post_action_facing_dir.z)
		var front := free_dir if not free_dir.is_zero_approx() else _dodge_front
		var yaw := lerp_angle(from, atan2(front.x, front.z), _ease_in_out(1.0 - _dodge_turn_left / DODGE_TURN_TIME))
		target_dir = Vector3(sin(yaw), 0.0, cos(yaw))
		snap_instantly = true
	elif _post_action_timer > 0.0 and not _post_action_facing_dir.is_zero_approx():
		if not free_dir.is_zero_approx():
			var t := 1.0 - clampf(_post_action_timer / POST_ACTION_DURATION, 0.0, 1.0)
			if _post_action_facing_dir.dot(free_dir) < -0.999:
				target_dir = free_dir
			else:
				target_dir = _post_action_facing_dir.slerp(free_dir, t).normalized()
		else:
			target_dir = _post_action_facing_dir
		snap_instantly = false
	else:
		target_dir = free_dir

	if not target_dir.is_zero_approx():
		var target_yaw := atan2(target_dir.x, target_dir.z)
		if snap_instantly:
			_aim_pivot.rotation.y = target_yaw
		else:
			_ease_yaw(target_yaw, delta)
	else:
		# Nothing to face: a turn still going on comes to rest softly.
		_ease_yaw(_aim_pivot.rotation.y, delta)


## One tick of a turn to yaw that starts and ends softly (a critically damped spring, exact at any tick length).
func _ease_yaw(yaw: float, delta: float) -> void:
	if _aim_pivot.rotation.y != _eased_yaw:
		_yaw_speed = 0.0
	var behind := -angle_difference(_aim_pivot.rotation.y, yaw)
	var pull := _yaw_speed + TURN_RATE * behind
	var left := exp(-TURN_RATE * delta)
	_yaw_speed = (_yaw_speed - TURN_RATE * pull * delta) * left
	_aim_pivot.rotation.y = wrapf(yaw + (behind + pull * delta) * left, -PI, PI)
	_eased_yaw = _aim_pivot.rotation.y


func _try_attack() -> void:
	if is_dodging or is_attacking or is_using_skill:
		return
	if attack_lock_left() > 0.0:
		return
	_fit_sword_form()
	if is_turning():
		return
	# A sword that has gathered its rage lets it out with the next swing, wherever the combo is.
	_start_attack(FINISHER if _rage_is_full() else current_combo_hit)


func _start_attack(hit_index: int) -> void:
	is_attacking = true
	# A plain swing brings the trails back before its clip keys its ribbon on.
	_trails_held_by_skill = false
	_sync_slash_trails()
	current_combo_hit = hit_index
	_has_struck = false
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO

	var interval := get_stat(&"attack_interval", 0.45 / _weapon_attack_speed()) / (1.0 - status.strength(StatusComponent.ATTACK_SLOW))
	if hit_index == 1 and stats != null and stats.attack_interval > 0.0:
		# The second hit follows the first a little sooner.
		interval -= stats.combo_hit1_time_cut * interval / stats.attack_interval
	# A last blow of a sword's own keeps the time of the plain one; its clip only settles for longer, or runs slower
	# (pace). A swing of its own brings its length and its contact with it, and so does a last blow that leaps.
	var clip := COMBO_LIBRARY.get_animation(COMBO_ANIM_CLIPS[hit_index - 1])
	var contact: float = CONTACT[hit_index - 1]
	var own_clip := _swing_clip(hit_index)
	var has_own := own_clip != COMBO_ANIM_CLIPS[hit_index - 1] and _anim_player.has_animation(own_clip)
	if has_own and hit_index != FINISHER:
		clip = _anim_player.get_animation(own_clip)
		contact = clip.get_meta(&"contact", CONTACT[maxi(COMBO_ANIM_CLIPS.find(own_clip), 0)])
		interval *= float(clip.get_meta(&"takes", 1.0))
	var weight := minf(_weapon_attack_speed(), 1.0)
	_windup_left = 0.0
	_follow_left = 0.0
	_blow_leaps = has_own and hit_index == FINISHER and _anim_player.get_animation(own_clip).has_meta(&"take_off")
	_blow_charges = _blow_leaps and _anim_player.get_animation(own_clip).has_meta(&"charge")
	_take_off_left = 0.0
	if hit_index == FINISHER:
		var rate := (stats.attack_interval if stats != null else 0.45) / maxf(interval, 0.01)
		_cut_from = TRAIL.FINISHER_SWEEP_START
		_windup_left = _cut_from / (WINDUP_SPEED * rate)
		# However heavy the sword, it comes down as fast.
		_swing_speed = TRAIL.FINISHER_SWING_SPEED * rate / weight
		if has_own:
			_swing_speed *= float(_anim_player.get_animation(own_clip).get_meta(&"pace", 1.0))
		_attack_timer = _windup_left + (clip.length - _cut_from) / _swing_speed
		_windup_left /= COMBO_PLAYBACK_SPEED
		_swing_speed *= COMBO_PLAYBACK_SPEED
		_strike_timer = _windup_left + (contact - _cut_from) / _swing_speed
		if _blow_leaps:
			var leap := _anim_player.get_animation(own_clip)
			var after := _attack_timer - _strike_timer
			_windup_left = 0.0
			_swing_speed = rate / weight
			_take_off_left = float(leap.get_meta(&"take_off")) / _swing_speed
			_strike_timer = float(leap.get_meta(&"floor_time")) / _swing_speed
			_attack_timer = _strike_timer + after
	else:
		_swing_speed = COMBO_PLAYBACK_SPEED * clip.length / maxf(interval * weight, 0.01)
		_attack_timer = interval
		_strike_timer = contact / _swing_speed
		if weight < 1.0:
			var cut: Dictionary = clip.get_meta(&"path") if clip.has_meta(&"path") else TRAIL.DATA.get_meta(&"paths")[own_clip]
			var more := interval * (1.0 - weight)
			_cut_from = cut.t0
			_windup_left = _cut_from / _swing_speed + more * HEAVY_RAISE
			_strike_timer = _windup_left + (contact - _cut_from) / _swing_speed
			_follow_from = cut.t1
			_follow_left = _windup_left + (_follow_from - _cut_from) / _swing_speed
			_follow_speed = (clip.length - _follow_from) / maxf(_attack_timer - _follow_left, 0.01)
	_combo_reset_timer = 0.0

	_attack_strike_dir = aim_dir
	var target := _lunge_target()
	var to_target := Vector3.ZERO
	if target != null:
		to_target = SkillAim.hit_point(target, global_position) - global_position
		to_target.y = 0.0
		if to_target.length() > 0.01:
			_attack_strike_dir = to_target.normalized()
	_aim_pivot.rotation.y = atan2(_attack_strike_dir.x, _attack_strike_dir.z)

	var step := maxf(_swing_step(hit_index), SWORD_STEP_MIN)
	var step_time := SWORD_STEP_DURATION
	if target != null and not _blow_leaps:
		var reach := _hit_range(hit_index) - stats.sword_step_reach_cut
		var lunge := minf(to_target.length() - reach + stats.sword_step_margin, stats.sword_lunge_max)
		if to_target.length() > reach and lunge > step:
			# Run at the target; the strike waits for the arrival.
			step = lunge
			step_time = maxf(SWORD_STEP_DURATION, lunge / maxf(stats.sword_lunge_speed, 0.1))
			if step_time > _strike_timer:
				var delay := step_time - _strike_timer
				if _windup_left > 0.0:
					_windup_left += delay
					if _follow_left > 0.0:
						# A heavy sword keeps the whole time of its way back.
						_follow_left += delay
						_attack_timer += delay
					else:
						# The faster clip leaves that much more to wait for, which the swing does not get longer by.
						_attack_timer += maxf(step_time - _strike_timer * COMBO_PLAYBACK_SPEED, 0.0)
				else:
					_swing_speed *= _strike_timer / step_time
					_attack_timer = maxf(_attack_timer, clip.length / _swing_speed)
				_strike_timer = step_time
			_attack_timer = maxf(_attack_timer, _strike_timer + LUNGE_RECOVERY)
	if stats != null:
		# No swing moves the commander further than a lunge may.
		step = minf(step, maxf(stats.sword_lunge_max, SWORD_STEP_MIN))
		# The slash marks lie on the area the swing hits.
		if _slash_trails != null and _slash_trails.has_method(&"set_hit_shape"):
			_slash_trails.call(&"set_hit_shape", get_stat(&"sword_range", 2.2), _hit_arc(1), _hit_arc(FINISHER),
				_hit_range(FINISHER))
	if step > 0.0 and not _blow_leaps:
		_start_shift(_attack_strike_dir, step, step_time)

	_play_attack_animation(current_combo_hit)
	# A passive card may tint this swing when it hears of it below; the last tint ends here.
	_set_combo_color(_combo_weapon_id)
	var rushed := _cmd_input != null and _cmd_input.take_rushed_attack()
	EventBus.commander_swing_started.emit({"combo_step": hit_index, "origin": global_position, "direction": _attack_strike_dir,
			"reach": _hit_range(hit_index), "arc_deg": _hit_arc(hit_index),
			"speed": _swing_speed, "strike_in": _strike_timer, "length": _attack_timer,
			"rhythm_gap": _swing_gap, "rushed": rushed})
	_swing_gap = -1.0


## The enemy a swing turns to and lunges at: the nearest one on the way to the cursor, else the one
## nearest the cursor within sword_lunge_cursor_radius of it, else the nearest one in the fan of
## sword_lunge_cone_deg either side of the way the commander faces, all within sword_lunge_range.
## A phone has no cursor: its attack button takes the one the auto_target setting picks in that
## range, as a skill tapped on its button does (SkillAim.pick_among); in the Hazard room the pillars
## still standing are among them. Null when there is none.
func _lunge_target() -> Node3D:
	if stats == null or not is_inside_tree() or stats.sword_lunge_range <= 0.0:
		return null
	var candidates: Array[Enemy] = []
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy == null or enemy.is_dead or enemy.in_hazard_room != is_in_hazard_room() or not enemy.can_be_targeted() \
				or not Enemy.is_seen(enemy):
			continue
		var to := enemy.get_flat_hit_point(global_position) - global_position
		to.y = 0.0
		if to.length() <= stats.sword_lunge_range and to.length() > 0.01:
			candidates.append(enemy)
	if PhoneInput.enabled:
		var all: Array[Node3D] = []
		all.append_array(candidates)
		if is_in_hazard_room():
			all.append_array(HazardPillar.standing(get_tree(), global_position, stats.sword_lunge_range))
		return SkillAim.pick_among(all, global_position, aim_dir)
	var best: Enemy = null
	if aim_point != Vector3.INF:
		best = _lunge_lane_target(candidates)
		if best != null:
			return best
		var best_gap: float = stats.sword_lunge_cursor_radius
		for enemy in candidates:
			var gap := Vector2(enemy.global_position.x - aim_point.x, enemy.global_position.z - aim_point.z).length()
			if gap <= best_gap:
				best_gap = gap
				best = enemy
		if best != null:
			return best
	var facing := Vector3(aim_dir.x, 0.0, aim_dir.z)
	if facing.is_zero_approx():
		return null
	var cone: float = deg_to_rad(stats.sword_lunge_cone_deg)
	var best_dist: float = INF
	for enemy in candidates:
		var to := enemy.get_flat_hit_point(global_position) - global_position
		to.y = 0.0
		if facing.angle_to(to) <= cone and to.length() < best_dist:
			best_dist = to.length()
			best = enemy
	return best


## The enemy nearest the commander among the candidates standing on the way to the cursor: within
## sword_lunge_lane_width of the line to it, ahead of the commander and not past the cursor. Null when the
## way is clear.
func _lunge_lane_target(candidates: Array[Enemy]) -> Enemy:
	var lane := Vector3(aim_point.x - global_position.x, 0.0, aim_point.z - global_position.z)
	var lane_length := lane.length()
	if lane_length < 0.01:
		return null
	var lane_dir := lane / lane_length
	var best: Enemy = null
	var best_dist: float = INF
	for enemy in candidates:
		var to := enemy.get_flat_hit_point(global_position) - global_position
		to.y = 0.0
		var along := to.dot(lane_dir)
		if along <= 0.0 or along > lane_length:
			continue
		if (to - lane_dir * along).length() > stats.sword_lunge_lane_width:
			continue
		if to.length() < best_dist:
			best_dist = to.length()
			best = enemy
	return best


## Reach of combo hit hit_index: sword_range, times combo_hit3_range_mult for the finisher.
func _hit_range(hit_index: int) -> float:
	var reach := get_stat(&"sword_range", 2.2)
	if hit_index == FINISHER and stats != null:
		reach *= stats.combo_hit3_range_mult
	return reach


## The combo hit that follows hit_index: the next swing, or the last blow once the weapon's combo_swings are done
## (six where it does not say). A sword with a rage goes round its swings; its last blow waits for the rage.
func _hit_after(hit_index: int) -> int:
	if rage_max() > 0:
		return hit_index % (FINISHER - 1) + 1
	var own := roundi(_equipped_weapon_data.get_param(&"combo_swings")) if _equipped_weapon_data != null else 0
	return FINISHER if own > 0 and hit_index >= own else hit_index + 1


## Says how far the chain of swings has come toward the sword's last blow, when that changed or the chain was given
## longer to go on.
func _tell_combo() -> void:
	var own := roundi(_equipped_weapon_data.get_param(&"combo_swings")) if _equipped_weapon_data != null else 0
	var last_blow := 0 if rage_max() > 0 else (own if own > 0 else FINISHER - 1) + 1
	var at := last_blow if current_combo_hit >= FINISHER else current_combo_hit
	var now := Vector3(at if is_attacking else at - 1, last_blow, 0.0 if is_attacking else maxf(_combo_reset_timer, 0.0))
	if now.x != _told_combo.x or now.y != _told_combo.y or now.z > _told_combo.z:
		EventBus.sword_combo_changed.emit(int(now.x), last_blow, now.z)
	_told_combo = now


## Width of the fan combo hit hit_index cuts, in degrees: swing_arc_deg of the weapon, for a broad one, and
## last_arc_deg for its last blow, for one that whirls round.
func _hit_arc(hit_index: int) -> float:
	var last := _equipped_weapon_data.get_param(&"last_arc_deg") if _equipped_weapon_data != null else 0.0
	if hit_index == FINISHER and last > 0.0:
		return last
	var own := _equipped_weapon_data.get_param(&"swing_arc_deg") if _equipped_weapon_data != null else 0.0
	if own > 0.0:
		return own
	return COMBO_HIT3_ARC_DEG if hit_index == FINISHER else stats.sword_arc_deg


## Most enemies one swing hits: swing_targets of the weapon, for a broad one.
func _hit_targets() -> int:
	var own := _equipped_weapon_data.get_param(&"swing_targets") if _equipped_weapon_data != null else 0.0
	return roundi(own) if own > 0.0 else stats.sword_max_targets


## How much further than a plain sword the weapon in hand throws back what it hits (knockback_mult).
func _knockback_mult() -> float:
	return _equipped_weapon_data.get_param(&"knockback_mult", 1.0) if _equipped_weapon_data != null else 1.0


## How far the swing hit_index steps along the aim: 0 unless the nearest enemy ahead stands past
## the reach less sword_step_reach_cut, then far enough to bring it sword_step_margin inside that,
## at most the knockback of the hit before (the finisher's for hit 1). It looks twice that longest step
## out: an enemy there but past the longest step still gets the longest step.
func _swing_step(hit_index: int) -> float:
	if stats == null or not is_inside_tree():
		return 0.0
	var longest: float = [stats.sword_knockback_hit3, stats.sword_knockback_hit1, stats.sword_knockback_hit2][0 if hit_index == 1 else 1 + hit_index % 2]
	longest *= _knockback_mult()
	var reach := _hit_range(hit_index) - stats.sword_step_reach_cut
	var arc_deg := _hit_arc(hit_index)
	var wide := 1 if hit_index == FINISHER else 0
	var nearest := INF
	for body in _query_sword_hits(reach + longest * 2.0, arc_deg, 2 + wide):
		var enemy := body as Enemy
		if enemy == null or enemy.is_dead:
			continue
		var to := enemy.get_flat_hit_point(global_position) - global_position
		to.y = 0.0
		nearest = minf(nearest, to.length())
	if nearest == INF or nearest <= reach:
		return 0.0
	return minf(nearest - reach + stats.sword_step_margin, longest)


func _end_attack() -> void:
	is_attacking = false
	_attack_timer = 0.0
	_has_struck = false
	_swing_gap = 0.0

	_post_action_facing_dir = _attack_strike_dir
	_post_action_timer = POST_ACTION_DURATION
	if current_combo_hit >= FINISHER:
		current_combo_hit = 1
		_combo_reset_timer = 0.0
		_start_hit3_recovery()
	else:
		current_combo_hit = _hit_after(current_combo_hit)
		_combo_reset_timer = stats.combo_window if stats else 1.5
		# Regular hits hold the commander in place a moment; the next swing may still follow.
		_hit_move_lock_left = stats.combo_hit_move_lock if stats != null else 0.1


## The finisher ends in a recovery: no walking until the move lock ends, no swing until the attack
## lock ends.
func _start_hit3_recovery() -> void:
	_hit3_hold = 0.0
	var clip := _swing_clip(FINISHER)
	if _anim_player != null and _anim_player.current_animation == clip:
		var free_at: float = _anim_player.get_animation(clip).get_meta(&"free_time", 0.0)
		_hit3_hold = maxf(free_at - _anim_player.current_animation_position, 0.0) / maxf(_swing_speed, 0.01)
	_hit3_recovery = 0.0
	_hit3_move_free = false


func _interrupt_attack(by_dodge := false) -> void:
	var struck := _has_struck
	_swing_gap = -1.0
	_windup_left = 0.0
	_follow_left = 0.0
	is_attacking = false
	_stop_shift()
	_attack_timer = 0.0
	_has_struck = false
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO

	# A dodge during windup retries the same swing without skipping its damage.
	if by_dodge and not struck and current_combo_hit > 1:
		_combo_reset_timer = stats.combo_window if stats else 1.5
	elif struck:
		if current_combo_hit >= FINISHER:
			current_combo_hit = 1
			_combo_reset_timer = 0.0
		else:
			current_combo_hit = _hit_after(current_combo_hit)
			_combo_reset_timer = stats.combo_window if stats else 1.5
	else:
		current_combo_hit = 1
		_combo_reset_timer = 0.0


func _play_attack_animation(combo_step: int) -> void:
	if _anim_player == null:
		return

	var anim_clip := _swing_clip(combo_step)
	var speed := _cut_from / _windup_left if _windup_left > 0.0 else _swing_speed
	if _anim_player.has_animation(anim_clip):
		var follows := combo_step > 1 and _anim_player.assigned_animation == _swing_clip(combo_step - 1)
		var blend := 0.1 if _blow_leaps or _weapon_attack_speed() < 1.0 else 0.0 if follows else 0.05
		_anim_player.play(anim_clip, blend, speed)


## The clip of combo hit hit_index. A sword with an element may have a last blow of its own, or every swing.
func _swing_clip(hit_index: int) -> StringName:
	if _sword_fx != null:
		var own := _sword_fx.last_clip if hit_index == FINISHER else _sword_fx.clip_of(hit_index)
		if own != &"":
			return own
	return COMBO_ANIM_CLIPS[hit_index - 1]


## True while the lightning sword is the greatsword its last blow turns it into (DragonSwings).
func is_greatsword() -> bool:
	return _equipped_weapon_data != null and _equipped_weapon_data.get_param(&"slam_every") > 0.0


## True for a combo hit that is a swing brought down on the ground.
func is_slam(hit_index: int) -> bool:
	return slams(_equipped_weapon_data, hit_index)


static func slams(weapon: WeaponData, hit_index: int) -> bool:
	var every := roundi(weapon.get_param(&"slam_every")) if weapon != null else 0
	return every > 0 and hit_index != FINISHER and hit_index % every == 0


func _is_swing_clip(clip: StringName) -> bool:
	return clip in COMBO_ANIM_CLIPS or (_sword_fx != null and (clip == _sword_fx.last_clip or clip in _sword_fx.swing_clips))


## Goes on with the clip of the swing at another speed, from seconds into it.
func _play_swing_from(at: float, speed: float) -> void:
	var clip := _swing_clip(current_combo_hit)
	if _anim_player != null and _anim_player.current_animation == clip:
		_anim_player.play(clip, 0.0, speed)
		_anim_player.seek(at, true)


func _execute_sword_strike(combo_step: int) -> void:
	if stats == null:
		return

	var max_range: float = _hit_range(combo_step)
	var arc_deg := _hit_arc(combo_step)

	var max_targets := _hit_targets()
	var sword_raw := get_sword_attack(_equipped_weapon_data) * _attack_pct(combo_step) / 100.0
	if _equipped_weapon_data != null:
		sword_raw *= _equipped_weapon_data.get_param(&"last_blow_mult" if combo_step == FINISHER else &"slam_mult" if is_slam(combo_step) else &"swing_mult", 1.0)
	# No stagger knockback: the enemy slides a light unit, or a broken one, sword_knockback back.
	var knockback: float = 0.0
	var is_heavy := combo_step == FINISHER or is_slam(combo_step)
	var step_index := 2 if is_heavy else (combo_step - 1) % 2
	var poise: int = [stats.poise_hit1, stats.poise_hit2, stats.poise_hit3][step_index]
	var push: float = [stats.sword_knockback_hit1, stats.sword_knockback_hit2, stats.sword_knockback_hit3][step_index] * _knockback_mult()

	if is_heavy:
		_slam_ground(get_sword_attack(_equipped_weapon_data))
	if _has_dragons():
		_bring_up_dragons()
		_dragon_swings.strike()
		if combo_step == FINISHER:
			_dragon_swings.charge(_equipped_weapon_data)

	var hits := _query_sword_hits(max_range, arc_deg, 1 if combo_step == FINISHER else 0)
	var candidates: Array[Dictionary] = []
	for body in hits:
		if body == self or not body.has_method("take_damage"):
			continue

		# Enemies are measured to the nearest point of their hurt shape; other nodes to their centre.
		var enemy_body := body as Enemy
		if enemy_body != null and enemy_body.is_dead:
			continue
		var aim_point: Vector3 = enemy_body.get_flat_hit_point(global_position) if enemy_body != null else body.global_position
		var to_target := aim_point - global_position
		to_target.y = 0.0
		var dist := to_target.length()

		var angle: float = 0.0
		if not to_target.is_zero_approx():
			angle = _attack_strike_dir.angle_to(to_target.normalized())

		var entity_id: int = body.get("entity_id") if "entity_id" in body else body.get_instance_id()
		candidates.append({
			"body": body,
			"distance": dist,
			"angle": angle,
			"id": entity_id,
			"dir": to_target.normalized() if not to_target.is_zero_approx() else _attack_strike_dir
		})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(a.distance, b.distance):
			return a.distance < b.distance
		if not is_equal_approx(a.angle, b.angle):
			return a.angle < b.angle
		return a.id < b.id
	)

	var target_count := mini(candidates.size(), max_targets)
	# The blow that ends the combo has its own weight, on top of each target's hit sound.
	if is_heavy:
		EventBus.sfx_requested.emit(&"sword_finisher", global_position, -1)
	var enemies_hit: Array[Node] = []
	var dealt := 0
	var blows := _split_damage(sword_raw)
	_chain_spent = false
	for i in range(target_count):
		var target_data: Dictionary = candidates[i]
		var target_node: Node = target_data.body
		if target_node == null or not is_instance_valid(target_node) or target_node.is_queued_for_deletion():
			continue
		var hit_dir: Vector3 = target_data.dir

		if not target_node is Enemy and "provoked_by_player" in target_node:
			target_node.set("provoked_by_player", true)

		if target_node.has_method("take_damage"):
			var struck_at: Vector3 = target_node.global_position + Vector3.UP * stats.sword_hit_center_y
			var across: Vector3 = _aim_pivot.global_basis * CUT_AXIS[combo_step - 1]
			if _contact_fx != null and _contact_fx.visible:
				_contact_fx.spawn_hit(struck_at, across)
			if _sword_fx != null:
				_sword_fx.struck(struck_at, across)
			var first := true
			for type in blows:
				var info := DamageInfo.outgoing(blows[type], get_sword_dealt_mult(), type, self, knockback, hit_dir)
				# The second blow of a swing only adds its damage.
				info.is_weapon_effect = not first
				if first:
					info.poise_damage = poise
					info.sword_knockback = push
				first = false
				if is_instance_valid(target_node):
					dealt += int(target_node.take_damage(info))
			if target_node is Enemy:
				enemies_hit.append(target_node)
	_announce_sword_hit(combo_step, enemies_hit)
	EventBus.commander_swing_struck.emit(combo_step, _attack_strike_dir)
	_feed_on_hits(dealt, enemies_hit)
	if rage_max() > 0 and combo_step != FINISHER and not enemies_hit.is_empty():
		var killed := enemies_hit.filter(func(node: Node) -> bool: return is_instance_valid(node) and (node as Enemy).is_dead)
		_set_sword_rage(_sword_rage + enemies_hit.size() + killed.size())


## The blade of the last blow meets the ground: the sword's own effect starts there. What it does beside the hit comes
## from the weapon's params: ground_duration sets the ground ahead on fire (the fire sword), freeze_duration freezes
## the enemies round the commander and leaves the ground iced over (the ice sword), tornado_count
## calls up whirlwinds that drag the enemies off (the twin blades), ally_count calls up units that fight for the
## commander and spends the rage (Ma Kiếm).
func _slam_ground(attack: float) -> void:
	var way := Vector3(_attack_strike_dir.x, 0.0, _attack_strike_dir.z).normalized()
	var from := slam_spot(global_position, way)
	var rate := _swing_speed / (1.0 if _blow_leaps else TRAIL.FINISHER_SWING_SPEED)
	var weapon := _equipped_weapon_data
	var shape := slam_shape(weapon)
	if weapon != null and weapon.get_param(&"ground_duration") > 0.0:
		if _burning_ground == null:
			_burning_ground = BurningGround.new()
			_burning_ground.name = "BurningGround"
			add_child(_burning_ground)
		_burning_ground.lay(from, way, weapon, attack, get_sword_dealt_mult(), get_sword_damage_type(), rate)
		CoopMode.tell_card(weapon.id, &"lay", [from, atan2(way.x, way.z), rate])
		if _sword_fx is FireSwordFx:
			(_sword_fx as FireSwordFx).set_turns(BurningGround.arms_of(weapon))
	elif weapon != null and weapon.get_param(&"freeze_duration") > 0.0:
		if _frost_nova == null:
			_frost_nova = FrostNova.new()
			_frost_nova.name = "FrostNova"
			add_child(_frost_nova)
		_frost_nova.spread(global_position, weapon, attack, get_sword_dealt_mult(), rate, get_sword_damage_type())
	elif weapon != null and weapon.get_param(&"tornado_count") > 0.0:
		if _sword_tornadoes == null:
			_sword_tornadoes = SWORD_TORNADOES.instantiate() as SwordTornadoes
			add_child(_sword_tornadoes)
		_sword_tornadoes.call_up(global_position, way, weapon, self)
		CoopMode.tell_card(weapon.id, &"call_up", [global_position, atan2(way.x, way.z)])
	elif weapon != null and weapon.get_param(&"ally_count") > 0.0:
		# With nobody beaten yet nobody comes, and the rage waits.
		if _host_of_demons().call_up(global_position, way, weapon, self):
			_set_sword_rage(0)
	if _sword_fx != null:
		_sword_fx.slam(from, way, rate, shape.x, shape.y)


## Where the sword's own effect of a blow to the ground starts, for one who stands at stands and strikes along way.
static func slam_spot(stands: Vector3, way: Vector3) -> Vector3:
	var facing := Basis(Vector3.UP.cross(way), Vector3.UP, way)
	var blade_lands: Vector3 = TRAIL.DATA.get_meta(&"floor_point")
	return stands + facing * Vector3(blade_lands.x, 0.0, blade_lands.z * 0.6)


## How far that effect reaches (x) and how many seconds it lies there (y), where the weapon's data sets them; else 0.
static func slam_shape(weapon: WeaponData) -> Vector2:
	if weapon != null and weapon.get_param(&"ground_duration") > 0.0:
		return Vector2(weapon.get_param(&"ground_length"), 0.0)
	if weapon != null and weapon.get_param(&"freeze_duration") > 0.0:
		return Vector2(weapon.get_param(&"freeze_radius"), weapon.get_param(&"floor_duration"))
	return Vector2.ZERO


## Tells the skills that a plain swing landed: once per swing, only when it hit an enemy. Enemies the
## swing killed are still listed while their node lives.
func _announce_sword_hit(combo_step: int, hit_nodes: Array[Node]) -> void:
	var targets: Array = hit_nodes.filter(func(node: Node) -> bool: return is_instance_valid(node))
	if targets.is_empty():
		return
	EventBus.commander_sword_hit.emit(combo_step, _attack_strike_dir, targets)


## Owners whose hurt box touches the sword's sector prism. `slot` picks the cached prism (0 normal,
## 1 wide hit; 2 and 3 the same for the longer reach a swing step looks over).
func _query_sword_hits(reach: float, arc_deg: float, slot: int) -> Array[Node3D]:
	var height: float = stats.sword_hit_height
	var key := Vector3(reach, arc_deg, height)
	var count := 1 if arc_deg <= 180.0 else 2
	if _sword_prism_keys[slot] != key or _sword_prisms[slot].size() != count:
		_sword_prisms[slot] = HitboxQuery.make_sector_prism(reach, arc_deg, height)
		_sword_prism_keys[slot] = key
	_sword_query.set_shapes(_sword_prisms[slot])
	var flat_dir := Vector3(_attack_strike_dir.x, 0.0, _attack_strike_dir.z)
	if flat_dir.is_zero_approx():
		flat_dir = Vector3.FORWARD
	var origin := global_position + Vector3(0.0, stats.sword_hit_center_y - height * 0.5, 0.0)
	var xform := Transform3D(Basis.looking_at(flat_dir.normalized(), Vector3.UP), origin)
	return _sword_query.hit(get_world_3d().direct_space_state, xform)


## Type of a sword hit: the equipped weapon's, CharacterStats.sword_damage_type without one.
func get_sword_damage_type() -> Enums.DamageType:
	if _equipped_weapon_data != null:
		return _equipped_weapon_data.damage_type
	return stats.sword_damage_type if stats != null else Enums.DamageType.PHYSICAL


## Total dealt multiplier for sword hits: 1 + sum of the percentage bonuses.
func get_sword_dealt_mult() -> float:
	return stat_block.get_dealt_mult(&"basic_attack_damage") + get_weapon_dealt_bonus()


## What a Living Altar adds to the damage of the sword and the skills for a while (DemonRules.grant_bargain).
func get_weapon_dealt_bonus() -> float:
	return stat_block.get_add_total(WEAPON_DEALT_BONUS)


## A hit of the commander took HP off target. Only the blows of the sword itself carry its effect; those of a skill
## or a passive card do not.
func on_weapon_hit(target: Enemy, info: DamageInfo) -> void:
	EventBus.commander_hit_landed.emit(target, info)
	var weapon := _equipped_weapon_data
	if weapon == null or info.is_skill:
		return
	var attack := get_sword_attack(weapon)
	match weapon.effect_id:
		&"slow":
			target.apply_slow(weapon.get_param(&"frost_slow_pct"), weapon.get_param(&"frost_duration"), info.damage_type, &"frost_sword")
		&"burn":
			var total: float = attack * weapon.get_param(&"burn_total_pct")
			var seconds: float = weapon.get_param(&"burn_duration")
			var wet := WeatherController.multiplier(target, &"burn_duration_mult")
			if not is_equal_approx(wet, 1.0):
				# A burn ticks on whole seconds: rounded up, so the total falls by the factor and not by more.
				total *= wet
				seconds = ceilf(seconds * wet)
			target.apply_burn(total, seconds, info.damage_type, self, get_sword_dealt_mult())
		&"chain":
			# One a swing.
			if not _chain_spent:
				_chain_spent = true
				open_chain(target, info.damage_type, weapon)


## Lightning that strikes target and leaps from there from one enemy to the next beside it, each of them once.
func open_chain(target: Enemy, damage_type: Enums.DamageType, weapon: WeaponData) -> void:
	var raw := get_sword_attack(weapon) * weapon.get_param(&"chain_damage_pct")
	var visited: Array[Enemy] = []
	var current := target
	var radius: float = weapon.get_param(&"chain_radius")
	for index in int(weapon.get_param(&"chain_max_targets")):
		if current == null:
			break
		visited.append(current)
		var bolt := DamageInfo.outgoing(raw, get_sword_dealt_mult(), damage_type, self)
		bolt.is_weapon_effect = true
		bolt.is_chain = true
		bolt.opens_chain = index == 0
		current.take_damage(bolt)
		var next: Enemy = null
		var nearest := radius
		for owner_node in _chain_hits(current, radius):
			var candidate := owner_node as Enemy
			if candidate == null or candidate in visited or candidate.is_dead or candidate.spawn_grace or candidate.is_queued_for_deletion() \
					or not Enemy.is_seen(candidate):
				continue
			if candidate.in_hazard_room != target.in_hazard_room:
				continue
			var distance := sqrt(candidate.flat_hit_distance_sq(current.global_position))
			if next == null or distance < nearest or (is_equal_approx(distance, nearest) and _weapon_target_id(candidate) < _weapon_target_id(next)):
				next = candidate
				nearest = distance
		current = next


## Enemies whose hurt box touches a vertical cylinder of `radius` around `center_node`.
func _chain_hits(center_node: Enemy, radius: float) -> Array[Node3D]:
	_chain_shape.radius = radius
	_chain_shape.height = stats.sword_hit_height
	_chain_query.set_shape(_chain_shape)
	var origin := center_node.global_position + Vector3(0.0, stats.sword_hit_center_y, 0.0)
	return _chain_query.hit(get_world_3d().direct_space_state, Transform3D(Basis.IDENTITY, origin))


func _weapon_target_id(target: Node) -> int:
	return int(target.get("entity_id")) if "entity_id" in target else target.get_instance_id()


#region Ma Kiếm
## Points it takes to fill the rage of the sword in hand; 0 for a sword without one.
func rage_max() -> int:
	return roundi(_equipped_weapon_data.get_param(&"rage_max")) if _equipped_weapon_data != null else 0


func _rage_is_full() -> bool:
	return rage_max() > 0 and _sword_rage >= rage_max()


## The rage stays with the run: another sword in hand, or another commander, does not lose it.
func _set_sword_rage(value: int) -> void:
	_sword_rage = clampi(value, 0, rage_max())
	var run_state := _run_state()
	if run_state != null:
		run_state.sword_rage = _sword_rage
	tell_sword_rage()


## Says how full the rage of the sword in hand is; a max of 0 for one that has none.
func tell_sword_rage() -> void:
	EventBus.sword_rage_changed.emit(mini(_sword_rage, rage_max()), rage_max())


## Raw damage of a swing split into what each blow of it is: a sword with a magic_share strikes twice at once, one
## blow of each damage type, so nothing that resists one of them stops the other.
func _split_damage(raw: float) -> Dictionary[Enums.DamageType, float]:
	var magic := _equipped_weapon_data.get_param(&"magic_share") if _equipped_weapon_data != null else 0.0
	if magic <= 0.0:
		return {get_sword_damage_type(): raw}
	return {Enums.DamageType.PHYSICAL: raw * (1.0 - magic), Enums.DamageType.MAGIC: raw * magic}


## What a swing of the sword does beyond its damage, once it has hit: the commander drinks a share of the damage, and
## now and then one of those it hit changes sides.
func _feed_on_hits(dealt: int, hit_nodes: Array[Node]) -> void:
	var weapon := _equipped_weapon_data
	if weapon == null:
		return
	if dealt > 0 and weapon.get_param(&"lifesteal") > 0.0:
		health.heal_fractional(dealt * weapon.get_param(&"lifesteal"))
	var chance := weapon.get_param(&"turn_chance")
	if chance <= 0.0:
		return
	for node in hit_nodes:
		var enemy := node as Enemy if is_instance_valid(node) else null
		if HeroAlly.can_turn(enemy) and _turn_rng.randf() < chance:
			_host_of_demons().turn(enemy, weapon, get_sword_power(weapon))


func _host_of_demons() -> DemonHost:
	if _demon_host == null:
		_demon_host = DEMON_HOST.instantiate() as DemonHost
		add_child(_demon_host)
	return _demon_host


func _run_state() -> RunState:
	if not is_instance_valid(_weapon_run_state):
		_weapon_run_state = get_tree().get_first_node_in_group(&"run_state") as RunState
	return _weapon_run_state
#endregion


## For seconds the commander takes only taken (0..1) of each hit and is not pushed back.
func guard_skill(seconds: float, taken: float) -> void:
	_skill_guard_left = maxf(seconds, 0.0)
	_skill_guard_taken = clampf(taken, 0.0, 1.0)


func end_skill_guard() -> void:
	_skill_guard_left = 0.0


## Pulls the commander toward a point (a boss's vortex): a velocity that fades out over duration on
## top of its own run, so it can still walk and act; its run speed is not changed. A dodge, a cast
## iframe or the town ignore it.
func apply_pull(toward: Vector3, speed: float, duration: float) -> void:
	if has_iframe():
		return
	_set_pull(toward, speed, duration)


## A pull a dodge or a cast iframe cannot escape (a boss's full vortex). It ends stop_distance from
## toward, even when the commander runs or dodges that way.
func apply_strong_pull(toward: Vector3, speed: float, duration: float, stop_distance: float = 0.0) -> void:
	_set_pull(toward, speed, duration, stop_distance)


func _set_pull(toward: Vector3, speed: float, duration: float, stop_distance: float = 0.0) -> void:
	if is_dead or is_untouchable():
		return
	var dir := toward - global_position
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		return
	_pull_velocity = dir.normalized() * speed
	_pull_decay = speed / maxf(0.05, duration)
	_pull_point = toward
	_pull_stop = stop_distance


## Adds this frame's share of the pull to the velocity and fades it. A pull with a stop distance keeps
## heading at its point and never carries the commander closer than that.
func _add_pull(delta: float) -> void:
	if _pull_velocity.is_zero_approx():
		return
	var pull := _pull_velocity
	if _pull_stop > 0.0:
		var to_point := _pull_point - global_position
		to_point.y = 0.0
		var gap := to_point.length() - _pull_stop
		if gap <= 0.0:
			_pull_velocity = Vector3.ZERO
			return
		_pull_velocity = to_point.normalized() * _pull_velocity.length()
		pull = _pull_velocity.limit_length(gap / maxf(0.0001, delta))
	velocity.x += pull.x
	velocity.z += pull.z
	_pull_velocity = _pull_velocity.move_toward(Vector3.ZERO, _pull_decay * delta)


func take_damage(damage_input: Variant) -> void:
	if is_dead or is_untouchable() or _wave_state == &"BOSS_INTRO":
		return

	var info: DamageInfo = null
	if damage_input is DamageInfo:
		info = damage_input
	elif damage_input is int:
		info = DamageInfo.new(damage_input, Enums.DamageType.PHYSICAL)
	else:
		return

	if is_instance_valid(info.source) and info.source is Enemy and info.source.in_hazard_room != is_in_hazard_room():
		return
	if has_iframe() and not info.is_true:
		if is_dodging and passive_runner != null:
			passive_runner.on_hit_dodged(info)
		return
	if passive_runner != null and passive_runner.parries(info):
		info.parried = true
		return
	if not info.is_true and shield.absorb(info, self):
		return

	var amount := GameModeData.scale_hit(info, GameModeData.of_run(get_tree()).commander_hit_mult(info))
	if not info.is_true and amount > 0 and is_instance_valid(info.source) and info.source is Enemy:
		amount = maxi(1, roundi(float(amount) * (info.source as Enemy).get_hit_mult()))
	var final_amount: int = amount
	if not info.is_true and stats != null and amount > 0:
		var buff_armor: float = revive_state.get_armor_bonus() if revive_state != null else 0.0
		# The revive buff lifts the cap to its own size while it runs.
		var effective_armor: float = clampf(stat_block.get_value(&"armor_pct") + buff_armor, 0.0,
				maxf(GameConfig.commander_armor_cap, buff_armor))
		var skill_mult: float = stats.battle_cry_damage_mult if _battle_cry_active_timer > 0.0 else 1.0
		final_amount = maxi(1, ceili(float(amount) * (1.0 - effective_armor) * skill_mult))
		if _skill_guard_left > 0.0:
			final_amount = maxi(1, ceili(float(final_amount) * _skill_guard_taken))
		if is_using_skill:
			final_amount = maxi(1, ceili(float(final_amount) * GameConfig.skill_cast_damage_taken))
	if info.hp_share > 0.0 and final_amount > 0:
		final_amount = maxi(1, roundi(health.max_hp * info.hp_share))

	if not info.is_true and _ward_left > 0:
		var soaked := mini(_ward_left, final_amount)
		_ward_left -= soaked
		final_amount -= soaked
		EventBus.ward_soaked.emit(self, soaked)
		if final_amount <= 0:
			return

	var processed_info := DamageInfo.new(
		final_amount,
		info.damage_type,
		info.source,
		info.knockback_force,
		info.hit_direction
	).caused_by(info.cause)
	var damage_taken := health.take_damage(processed_info)
	if damage_taken > 0 and not info.is_dot and is_instance_valid(info.source) and info.source is Enemy:
		EventBus.commander_hit_by_enemy.emit(info.source is BossEnemy or info.source.is_boss())

	var can_knockback: bool = not has_iframe() and _skill_guard_left <= 0.0
	if can_knockback and info.knockback_force > 0.0 and health.hp > 0:
		var kb_dir := info.hit_direction
		kb_dir.y = 0.0
		if kb_dir.length_squared() > 0.001:
			kb_dir = kb_dir.normalized()
		elif info.source is Node3D:
			var from_source: Vector3 = global_position - (info.source as Node3D).global_position
			from_source.y = 0.0
			if from_source.length_squared() > 0.001:
				kb_dir = from_source.normalized()
			else:
				kb_dir = -Vector3(sin(_aim_pivot.rotation.y), 0.0, cos(_aim_pivot.rotation.y))
		else:
			kb_dir = -Vector3(sin(_aim_pivot.rotation.y), 0.0, cos(_aim_pivot.rotation.y))
		var kb_duration: float = KNOCKBACK_DURATION
		var kb_speed: float = (info.knockback_force * 2.0) / kb_duration
		_knockback_velocity = kb_dir * kb_speed
		_knockback_decay = kb_speed / kb_duration
		_stop_shift()
		# A knockback cuts the sword swing short; a running skill goes on. Plain hits never interrupt.
		if is_attacking:
			_interrupt_attack()

	if not is_attacking and not is_dodging and not is_using_skill and health.hp > 0:
		_hit_reaction_timer = KNOCKBACK_DURATION
		if _anim_player != null and _anim_player.has_animation(ANIM_HIT):
			_anim_player.play(ANIM_HIT, 0.05)


## Puts up a ward of points for seconds (it does not add to one already up); 0 points takes it away. It also
## goes when the commander dies or goes into the town.
func set_ward(points: int, seconds := 0.0) -> void:
	_ward_time = maxf(seconds, 0.0)
	_ward_left = maxi(points, 0) if _ward_time > 0.0 else 0
	_ward_max = _ward_left


func ward_left() -> int:
	return _ward_left


## The points the ward was put up with (0 when there is none).
func ward_max() -> int:
	return _ward_max if _ward_left > 0 else 0


func ward_time_left() -> float:
	return _ward_time if _ward_left > 0 else 0.0


## True when a passive card keeps an ill effect (a slow, a stun, a drain, wear) off the commander. from is who did it,
## null when nobody in particular did.
func resists_debuff(from: Node3D = null) -> bool:
	return passive_runner != null and not is_dead and passive_runner.blocks_debuff(from)


## Poison pools call this each tick. Inside the Town it takes no new effect.
func apply_slow_status() -> bool:
	if is_untouchable() or is_dead or (health != null and health.hp <= 0):
		return false
	if resists_debuff():
		return false
	var pct: float = stats.commander_slow_pct if stats != null else 0.4
	var max_dur: float = stats.commander_slow_max_duration if stats != null else 3.0
	return status.apply(StatusComponent.SLOW, pct, max_dur, max_dur)


## Slower feet and slower swings for as long as a source renews it. A stronger slow already on it stays as it is; a
## weaker one gives way, so that its time left does not draw this one out.
func weigh_down(slow: float, attack_slow: float, seconds: float) -> void:
	if is_untouchable() or is_dead or (health != null and health.hp <= 0) or resists_debuff():
		return
	var held := status.strength(StatusComponent.SLOW)
	if held <= slow:
		var longest := maxf(seconds, status.time_left(StatusComponent.SLOW)) if is_equal_approx(held, slow) else seconds
		# Announced at every renewal, so its icon on the HUD stays lit.
		status.apply(StatusComponent.SLOW, slow, seconds, longest)
	if status.strength(StatusComponent.ATTACK_SLOW) <= attack_slow:
		status.hold(StatusComponent.ATTACK_SLOW, attack_slow, seconds)


func get_move_speed() -> float:
	var speed := get_stat(&"move_speed", 6.0) * (1.0 - status.strength(StatusComponent.SLOW))
	return speed * GameConfig.dodge_recovery_speed_mult if _dodge_recovering() else speed


## True while the dodge recharges after a dash: the commander runs a little faster, with speed lines behind it.
func _dodge_recovering() -> bool:
	return _dodge_cooldown_timer > 0.0 and not is_dodging and not is_dead


func _max_stun_duration() -> float:
	return stats.max_stun_duration if stats != null else 1.5


func _stun_immunity_duration() -> float:
	return stats.stun_immunity_duration if stats != null else 3.0


func apply_stun(duration: float = -1.0) -> bool:
	if is_untouchable() or has_iframe() or shield.guards_control():
		return false
	if health != null and health.hp <= 0:
		return false
	if _stun_immunity_timer <= 0.0 and resists_debuff():
		return false
	var max_dur := _max_stun_duration()
	var target_dur := max_dur if duration < 0.0 else duration
	if not status.apply(StatusComponent.STUN, 1.0, target_dur, max_dur, _stun_immunity_duration()):
		return false

	if is_attacking:
		_interrupt_attack()
	# A short cast is only cut by a dodge; the stun waits for it to end.
	if is_using_skill and not _quick_cast:
		_interrupt_skill()
	if town_supplies != null:
		town_supplies.cancel_cast()
	_stop_shift()

	_refresh_aura()
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	velocity.x = 0.0
	velocity.z = 0.0

	if _anim_player != null and _anim_player.has_animation(ANIM_HIT):
		_anim_player.play(ANIM_HIT, 0.05)

	return true


## Pays share of the current HP for a skill (see HealthComponent.pay): it is no hit, so there is no hit
## reaction, no hit stop and no interruption of what the commander is doing. Returns the HP paid.
func pay_health(share: float) -> int:
	if is_dead or health == null:
		return 0
	return health.pay(share)


func _on_hp_changed(current_hp: int, max_hp: int) -> void:
	EventBus.commander_hp_changed.emit(current_hp, max_hp)
	_update_low_hp(health.get_precise_hp(), max_hp)


func _on_enemy_killed(killer: Node, by_sword: bool) -> void:
	if killer == self and not is_untouchable() and not is_dead:
		health.heal_fractional(health.max_hp * stat_block.get_value(&"lifesteal_pct"))
		if by_sword:
			_wear_weapon(1)


## A sword with a wear_mult wears that much faster.
func _wear_weapon(points: int) -> void:
	if points <= 0 or _run_state() == null:
		return
	var mult := _equipped_weapon_data.get_param(&"wear_mult", 1.0) if _equipped_weapon_data != null else 1.0
	_weapon_run_state.wear_equipped_weapon(maxi(roundi(points * mult), 1))


func _update_low_hp(current_hp: float, max_hp: int) -> void:
	var threshold: float = stats.commander_low_hp_warning_pct if stats else 0.25
	var is_low := current_hp > 0.0 and current_hp < max_hp * threshold
	if is_low != _is_low_hp:
		_is_low_hp = is_low
		EventBus.commander_low_hp_changed.emit(is_low)


## The wave system may have entered its first state before the commander was spawned,
## so read the current one instead of waiting for the next state_changed. Without a wave
## manager the state stays empty and nothing is locked. The PREP heal is not run here:
## it belongs to entering PREP, which this commander did not see.
func _sync_wave_state() -> void:
	var wave_manager := get_tree().get_first_node_in_group(&"wave_manager")
	if wave_manager == null or not ("wave_state" in wave_manager):
		return
	# An out-of-range value would crash the lookup, so keep the previous state instead.
	var state_names := Enums.WaveState.keys()
	var index: int = wave_manager.wave_state
	if index >= 0 and index < state_names.size():
		_wave_state = StringName(state_names[index])


## The camera rig may have sent its view before this commander existed (a respawn in
## the third-person view), so read the current ones instead of waiting for the next change.
func _sync_camera_view() -> void:
	var rig := get_tree().get_first_node_in_group(&"camera_rig")
	if rig == null or not rig.has_method(&"get_view"):
		return
	_on_camera_view_changed(rig.get_view())


## Weapon range goes into the StatBlock as a multiplier on the base sword range.
func _on_weapon_equipped(weapon_id: StringName) -> void:
	_apply_weapon(weapon_id)


## A commander that appears after the weapon was equipped still picks it up.
func _apply_equipped_weapon() -> void:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState
	if run_state != null:
		_apply_weapon(run_state.equipped_weapon)


func _on_combo_setting(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_set_combo_visibility(value == true)


func _set_combo_visibility(reduced: bool) -> void:
	if _combo_trail != null:
		_combo_trail.visible = not reduced
	if _contact_fx != null:
		_contact_fx.visible = not reduced
	if _sword_fx != null:
		_sword_fx.visible = not reduced


func _set_combo_color(weapon_id: StringName) -> void:
	_combo_weapon_id = weapon_id
	if _combo_trail != null:
		var palette: SkillPalette = PALETTES.get(weapon_id, PALETTES[&"sword_base"])
		_combo_trail.support_color = palette.band
		_contact_fx.sword_color = palette.band
	if _sword_fx != null:
		_sword_fx.tint_swing(Color(1, 1, 1, 0))


## Colours the sword trail and the contact sparks of the swing being played (a passive card's look on the
## blade); the next swing starts with the weapon's colours again.
func tint_swing(color: Color) -> void:
	if _combo_trail == null or _contact_fx == null:
		return
	_combo_trail.support_color = color
	_contact_fx.sword_color = color
	if _sword_fx != null:
		_sword_fx.tint_swing(color)


func _apply_weapon(weapon_id: StringName) -> void:
	_set_combo_color(weapon_id)
	var path := WEAPON_DATA_PATH % weapon_id
	_held_weapon = load(path) as WeaponData if ResourceLoader.exists(path) else null
	if _held_weapon == null:
		push_warning("Commander: no WeaponData at %s, the sword keeps the base range" % path)
	_turn_left = 0.0
	_take_in_hand(_held_weapon)
	_take_up_rage()
	_take_up_charge()


## The model, the way it is carried, the effects and the numbers of a sword. turns: it is the one in hand in another form, whose
## effects play out.
func _take_in_hand(weapon: WeaponData, turns := false) -> void:
	_equipped_weapon_data = weapon
	_swap_weapon_model(weapon)
	_carry_sword()
	_bring_up_sword_fx(turns)
	var range_mult := weapon.range_mult if weapon != null else 1.0
	stat_block.set_mul(&"sword_range", WEAPON_SOURCE, range_mult - 1.0)
	stat_block.set_mul(&"attack_interval", WEAPON_SOURCE, 1.0 / _weapon_attack_speed() - 1.0)
	stat_block.set_mul(&"move_speed", WEAPON_SOURCE, (weapon.get_param(&"move_speed_mult", 1.0) if weapon != null else 1.0) - 1.0)
	# A chain gone further than this sword's own swings goes on with its last blow.
	var own := roundi(weapon.get_param(&"combo_swings")) if weapon != null else 0
	if own > 0 and not is_attacking and current_combo_hit > own:
		current_combo_hit = FINISHER


## Turns the sword in hand into its other form while its last blow has it so, and back. Never in the middle of a swing.
func _fit_sword_form() -> void:
	if _dragon_swings == null or _held_weapon == null or _held_weapon.form == null or is_attacking or is_using_skill or is_turning() or is_dead:
		return
	var wanted := _held_weapon.form if _dragon_swings.is_on() else _held_weapon
	if _equipped_weapon_data == wanted or not _equipped_weapon_data in [_held_weapon, _held_weapon.form]:
		return
	if _dragon_swings.is_waiting():
		_begin_turning()
		return
	_take_in_hand(wanted, true)
	if wanted == _held_weapon:
		_dragon_swings.lose_form()
	else:
		_take_form()


## The other form is in hand: it lights up, with the bolt when it is the first time (DragonSwings.turn).
func _take_form() -> void:
	_dragon_swings.turn(_held_weapon)
	if _sword_fx != null:
		_sword_fx.turn_up()


## The charged sword is held up at the sky, a bolt strikes it and the commander, and it is the other form. Until that is over (TURN_TIME)
## no input counts and nothing hurts them.
func is_turning() -> bool:
	return _turn_left > 0.0


## Waits while the commander cannot stand still for it.
func _begin_turning() -> void:
	if is_dodging or is_stunned or is_grabbed() or is_in_town() or is_hazard_held() or not _ground_actions_allowed() \
			or (town_supplies != null and town_supplies.is_casting()):
		return
	_turn_left = TURN_TIME
	_cmd_input.discard()
	_stop_shift()
	_knockback_velocity = Vector3.ZERO
	_knockback_decay = 0.0
	_hit3_recovery = -1.0
	_hit_move_lock_left = 0.0
	_hit_reaction_timer = 0.0
	if _anim_player != null and _anim_player.has_animation(TURN_CLIP):
		var clip := _anim_player.get_animation(TURN_CLIP)
		var from := float(clip.get_meta(&"rise_time"))
		_anim_player.play(TURN_CLIP, 0.06, (float(clip.get_meta(&"up_time")) - from) / TURN_RAISE)
		_anim_player.seek(from)


func _tick_turning(delta: float) -> void:
	var was := _turn_left
	_turn_left = maxf(_turn_left - delta, 0.0)
	var strikes := TURN_TIME - TURN_RAISE
	if was > strikes and _turn_left <= strikes:
		_take_in_hand(_held_weapon.form, true)
		_take_form()
		# It stays up there.
		if _anim_player != null and _anim_player.assigned_animation == TURN_CLIP:
			_anim_player.play(TURN_CLIP, -1.0, TURN_HOLD_SPEED)
	if _turn_left <= 0.0 and _anim_player != null and _anim_player.assigned_animation == TURN_CLIP and _anim_player.has_animation(ANIM_IDLE):
		_anim_player.play(ANIM_IDLE, 0.2)


## Rooted to the spot; what is pressed meanwhile is lost.
func _physics_turning(delta: float) -> void:
	_cmd_input.discard()
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()


## The charges gathered so far, or its other form, come back with the sword.
func _take_up_charge() -> void:
	if _dragon_swings != null:
		if _charges_needed() > 0:
			_dragon_swings.show_on_body()
		else:
			_dragon_swings.hide_on_body()
	tell_sword_charge()


## Last blows the sword held takes to turn into its other form; 0 for one without.
func _charges_needed() -> int:
	return roundi(_held_weapon.get_param(&"dragon_charges")) if _held_weapon != null else 0


## Says how far the sword held is charged and how long its other form lasts; needed is 0 for one without.
func tell_sword_charge() -> void:
	var needed := _charges_needed() if _dragon_swings != null else 0
	if needed > 0:
		EventBus.sword_charge_changed.emit(_dragon_swings.charges(), needed, _dragon_swings.time_left(), _held_weapon.get_param(&"dragon_time"))
	else:
		EventBus.sword_charge_changed.emit(0, 0, 0.0, 0.0)


## The rage gathered so far comes back with the sword.
func _take_up_rage() -> void:
	var run_state := _run_state()
	if run_state != null:
		_sword_rage = run_state.sword_rage
		if not _turn_seeded:
			_turn_seeded = true
			_turn_rng.seed = hash([run_state.run_seed, "sword_turn"])
	tell_sword_rage()


func _weapon_group_node(group: StringName) -> Node3D:
	if not is_inside_tree():
		return null
	for node in get_tree().get_nodes_in_group(group):
		if node is Node3D and is_ancestor_of(node):
			return node as Node3D
	return null


func _swap_weapon_model(weapon: WeaponData) -> void:
	if is_instance_valid(_weapon_model):
		_weapon_model.free()
	if is_instance_valid(_off_hand_model):
		_off_hand_model.free()
	_weapon_model = null
	_off_hand_model = null
	var default_model := _weapon_group_node(&"weapon_default_model")
	if default_model != null:
		default_model.show()
	if weapon == null or weapon.model == null:
		return
	var mount := _weapon_group_node(&"weapon_mount")
	if mount == null or default_model == null:
		if not _warned_weapon_mount:
			_warned_weapon_mount = true
			push_warning("Commander: weapon_mount and weapon_default_model groups are required for weapon models")
		return
	var models := _put_in_hands(weapon, mount)
	_weapon_model = models[0]
	_off_hand_model = models[1] if models.size() > 1 else null
	default_model.hide()


## The model of a weapon on the mount of the right hand and, of one that comes in two, its other half in the left hand.
func _put_in_hands(weapon: WeaponData, mount: Node3D) -> Array[Node3D]:
	return put_in_hands(weapon, mount, _weapon_group_node(&"weapon_mount_left"))


## The same for any fox with those two mounts; left_mount may be null.
static func put_in_hands(weapon: WeaponData, mount: Node3D, left_mount: Node3D) -> Array[Node3D]:
	var model := weapon.model.instantiate() as Node3D
	mount.add_child(model)
	_drop_real_shadow(model)
	var models: Array[Node3D] = [model]
	# A weapon that comes in two carries the one for the other hand with it.
	var off_hand := model.get_node_or_null(^"OffHand") as Node3D
	if off_hand != null and left_mount != null:
		off_hand.reparent(left_mount, false)
		off_hand.transform = Transform3D.IDENTITY
		models.append(off_hand)
	return models


## Takes the meshes under root out of the shadow map: like the units, the commander has a spot on the ground instead
## (UnitShadows).
static func _drop_real_shadow(root: Node) -> void:
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if root is GeometryInstance3D:
		(root as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Runs and stands the way the sword in hand is carried.
func _carry_sword() -> void:
	carry_sword(_weapon_model if is_instance_valid(_weapon_model) else null, _body_sway, _sword_carry)


## The same for any fox: model is the sword in its hand, null for the one of the fox model itself.
static func carry_sword(model: Node3D, sway: FoxBodySway, holder: FoxSwordCarry) -> void:
	if sway == null or holder == null:
		return
	var blade := model.get_node_or_null(^"SwordBlade") as SwordBlade if model != null else null
	var carry := blade.carry if blade != null and blade.carry != null else FoxCarry.new()
	sway.carry = carry
	holder.carry = carry
	if blade != null:
		holder.blade_length = blade.tip_y * model.get_parent_node_3d().transform.basis.get_scale().y


## A sword with an element, told by the SwordBlade in its model, cuts and sounds its own way instead of with the
## plain slash trail.
func _bring_up_sword_fx(turns := false) -> void:
	if _combo_trail == null:
		return
	var blade := _weapon_model.get_node_or_null(^"SwordBlade") as SwordBlade if is_instance_valid(_weapon_model) else null
	var effects := blade.effects if blade != null else null
	_combo_trail.plain_cuts = effects == null
	_combo_trail.last_blow(COMBO_ANIM_CLIPS[-1])
	if _sword_fx != null and (effects == null or _sword_fx.scene_file_path != effects.resource_path):
		if turns:
			_sword_fx.retire()
		else:
			_sword_fx.queue_free()
		_sword_fx = null
	if effects == null:
		return
	if _sword_fx == null:
		_sword_fx = effects.instantiate() as SwordFx
		_sword_fx.player = _anim_player
		_sword_fx.fox = _anim_player.get_parent() as Node3D
		_sword_fx.carry = _sword_carry
		_sword_fx.visible = _combo_trail.visible
		_sword_fx.process_mode = (_aim_pivot as Node).process_mode
		add_child(_sword_fx)
	_sword_fx.take_up(blade, _off_hand_model.get_node_or_null(^"SwordBlade") as SwordBlade if is_instance_valid(_off_hand_model) else null)
	_combo_trail.last_blow(_sword_fx.last_clip)
	if _has_dragons():
		_bring_up_dragons()


## True for a sword whose last blow brings dragons to its swings (DragonSwings).
func _has_dragons() -> bool:
	return has_dragons(_equipped_weapon_data)


## Whether the swings of a sword may bring dragons (DragonSwings).
static func has_dragons(weapon: WeaponData) -> bool:
	return weapon != null and (weapon.get_param(&"dragon_time") > 0.0 or weapon.get_param(&"slam_every") > 0.0)


func _bring_up_dragons() -> void:
	if _dragon_swings == null:
		_dragon_swings = DragonSwings.new()
		add_child(_dragon_swings)
		_dragon_swings.setup(self, _anim_player)
		_dragon_swings.changed.connect(tell_sword_charge)
	if _sword_fx != null and not _sword_fx.cut_begun.is_connected(_on_dragon_cut):
		_sword_fx.cut_begun.connect(_on_dragon_cut)
		_sword_fx.blade_raised.connect(func() -> void: _dragon_swings.gather_storm(_equipped_weapon_data))
		_sword_fx.sky_called.connect(func() -> void: _dragon_swings.call_down(_equipped_weapon_data))


func _on_dragon_cut(path: Dictionary, is_last: bool) -> void:
	if _equipped_weapon_data != null:
		_dragon_swings.begin_cut(path, _sword_fx.blade, is_last, _equipped_weapon_data, is_slam(current_combo_hit))


## What the sword in hand has gathered, as the other players of a co-op run are told it (rows of CoopCards).
func shown_sword_rows() -> Array:
	var sword := CoopCards.sword_of(_held_weapon.id) if _held_weapon != null else &""
	if sword == &"" or CoopCards.state_of(sword) == 0:
		return []
	var state: Array[int] = []
	state.resize(CoopCards.state_of(sword))
	if _dragon_swings != null:
		state = _dragon_swings.pack_state()
	return [[sword, 1, state]]


## What the sword in hand shows and sounds like when it has an element of its own, for the skills that cut with it; null
## for a plain one.
func sword_effects() -> SwordFx:
	return _sword_fx if is_instance_valid(_sword_fx) and not _sword_fx.is_queued_for_deletion() else null


## The blow of a plain swing shakes and shoves its own cuts, not the screen (SwordFeelPlayer).
func jolt_cuts(strength: float, push := Vector3.ZERO) -> void:
	if _combo_trail != null:
		_combo_trail.jolt(strength, push)
	var effects := sword_effects()
	if effects != null:
		effects.jolt(strength, push)


## How often the weapon in hand swings against a plain one; below 1 it is a heavy one, which is slow to raise and slow
## to come back, but cuts as fast as any.
func _weapon_attack_speed() -> float:
	var weapon := _equipped_weapon_data
	if weapon == null:
		return 1.0
	var speed := weapon.get_param(&"swift_attack_speed_mult" if weapon.effect_id == &"swift" else &"attack_speed_mult", 1.0)
	return speed if is_finite(speed) and speed > 0.0 else 1.0


func _on_wave_state_changed(new_state: StringName) -> void:
	_wave_state = new_state


func _on_prep_started(_cleared_wave: int, _prestige_gain: int, _seconds_left: float) -> void:
	_grant_prep_heal()


## A cycle flag called early pays the same heal as a PREP.
func _on_cycle_flag_reward(_flag_wave: int, _prestige_gain: int) -> void:
	_grant_prep_heal()


## The PREP reward of the commander. The Hazard room fight uses the real HP, so it heals that too.
func _grant_prep_heal() -> void:
	var heal_pct: float = stats.prep_heal_pct if stats else 0.10
	if not is_dead:
		health.heal(floori(float(health.max_hp) * heal_pct))


## Falling out of the map costs a fraction of max HP as TRUE damage but never kills.
func _recover_from_fall() -> void:
	if is_dodging:
		_end_dodge()
	if is_attacking:
		_interrupt_attack()
	velocity = Vector3.ZERO
	_knockback_velocity = Vector3.ZERO
	_stop_shift()
	global_position = _find_deploy_position()

	var hp_before := health.hp
	var fall_pct: float = stats.fall_damage_pct if stats else 0.15
	var amount := mini(ceili(float(health.max_hp) * fall_pct), health.hp - 1)
	if amount > 0:
		take_damage(DamageInfo.true_damage(amount))
	print("Commander fell off the map: moved to deploy point, lost %d HP" % (hp_before - health.hp))


func _find_deploy_position() -> Vector3:
	var area := TownArea.find(get_tree()) if is_in_town() else null
	if area != null and area.revive_point != null:
		return area.revive_point.global_position
	if _deploy_locator != null:
		return _deploy_locator.find_deploy_position()
	var scene := get_tree().current_scene
	var marker := scene.find_child("DeployPoint", true, false) as Node3D if scene != null else null
	return marker.global_position if marker != null else _spawn_position


func _on_died() -> void:
	if hazard_trial_state != null and hazard_trial_state.is_in_room():
		return
	if is_dead:
		return
	is_dead = true
	set_ward(0)
	_cmd_input.discard()
	_knockback_velocity = Vector3.ZERO
	_knockback_decay = 0.0
	_was_pushed = false
	_stop_shift()
	_hit3_recovery = -1.0
	_hit_move_lock_left = 0.0
	_hit_reaction_timer = 0.0
	_post_action_timer = 0.0
	_post_action_facing_dir = Vector3.ZERO
	_dodge_turn_left = 0.0
	status.clear()
	if is_dodging:
		_end_dodge()
	if is_attacking:
		_interrupt_attack()
	_interrupt_skill()
	_refresh_aura()
	if _anim_player != null and _anim_player.has_animation(ANIM_DEATH):
		_anim_player.play(ANIM_DEATH)
	EventBus.commander_died.emit()


## Frontline aura source: on (dodging included), off while Stunned, dead or inside the Town.
## Towers read this on each scan.
func is_aura_source() -> bool:
	return (not is_untouchable() and not is_dead and not is_stunned
		and health != null and health.hp > 0)


## Emits EventBus.aura_changed only when the source state flips, in the frame it flips.
func _refresh_aura() -> void:
	var on := is_aura_source()
	if on == _aura_on:
		return
	_aura_on = on
	EventBus.aura_changed.emit(on)


func _debug_report_speed(delta: float) -> void:
	var moved := Vector2(global_position.x - _debug_last_pos.x, global_position.z - _debug_last_pos.z)
	_debug_last_pos = global_position
	_debug_timer += delta
	var flat_velocity := Vector2(velocity.x, velocity.z)

	if _debug_timer < 0.5 or flat_velocity.is_zero_approx():
		return

	_debug_timer = 0.0
	print("velocity: %.3f m/s | moved: %.3f m/s | expected: %.3f m/s" % [
		flat_velocity.length(), moved.length() / delta, get_stat(&"move_speed", 6.0)])


## The combo sword trail, or null before the commander has built it; for the warm-up rehearsal.
func combo_trail() -> TRAIL:
	return _combo_trail
