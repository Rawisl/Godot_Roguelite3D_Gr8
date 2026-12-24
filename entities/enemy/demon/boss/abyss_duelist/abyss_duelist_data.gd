class_name AbyssDuelistData
extends DemonBossData
## The Abyss Duelist's numbers that no other boss has. What a move shares with every other boss is in its
## DemonBossMove.

@export_group("Chains")
## Cuts a chain may gain from Dark Seals, one for each notch.
@export var most_extra_cuts: int = 4
## Cuts the plain chain gains with the second sword.
@export var second_sword_cuts: int = 1
## Metres it steps after the target between two cuts, and how near it steps up.
@export var step_length: float = 1.5
@export var step_stop: float = 3.0
## Times the wind-up and the power of the last cut of the plain chain.
@export var last_cut_windup: float = 1.6
@export var last_cut_power: float = 1.4
## The last cut comes straight down: its strip is this many times the reach of the others long, and so many metres wide.
@export var chop_reach: float = 1.2
@export var chop_width: float = 2.6
## The twin flurry: warning of each cut after the first, how many cuts at its end are the big ones, and how much
## larger, slower and harder those are.
@export var flurry_windup: float = 0.34
@export var flurry_big_cuts: int = 2
@export var big_cut_size: float = 1.3
@export var big_cut_time: float = 1.4
@export var big_cut_power: float = 1.3

@export_group("Impact")
## The last blow of a chain: how hard it strikes the camera and the real seconds it holds the game (HeavyBlow). The cuts
## before it are light. The first of the two big cuts of the flurry has first_big_share of both.
@export_range(0.0, 1.0) var ender_shake: float = 0.5
@export_range(0.0, 0.15) var ender_stop: float = 0.08
@export_range(0.0, 1.0) var first_big_share: float = 0.6
## Its guard catches a sword.
@export_range(0.0, 1.0) var parry_shake: float = 0.32
@export_range(0.0, 0.15) var parry_stop: float = 0.06
## Its armour breaks, or the last of its planted swords.
@export_range(0.0, 1.0) var break_shake: float = 0.6
@export_range(0.0, 0.15) var break_stop: float = 0.12
## The blow that kills it, and its body flying apart.
@export_range(0.0, 0.15) var death_stop: float = 0.15
@export_range(0.0, 1.0) var apart_shake: float = 0.8
@export_range(0.0, 0.15) var apart_stop: float = 0.1

@export_group("Guard")
## Game seconds it takes to raise the sword, before the rim lights up and it blocks.
@export var guard_raise: float = 0.4

@export_group("Pierce")
## Metres it goes on past the target, and how long the dash takes.
@export var pierce_past: float = 3.0
@export var dash_time: float = 0.25
## The strip of the dash hurts this much of the cut that ends it.
@export var dash_power: float = 0.7

@export_group("Sword Wave")
## Metres a second.
@export var wave_speed: float = 13.0
## Metres of ground the blade covers along its way at any moment.
@export var wave_depth: float = 1.6

@export_group("Backstep")
@export var backstep_length: float = 5.0
@export var backstep_time: float = 0.35
## The least room behind it for the jump.
@export var backstep_room: float = 2.5
## Game seconds before the seal can be set off, how near the commander sets it off, and from then to the blast.
@export var trap_arm: float = 0.5
@export var trap_trigger: float = 2.6
@export var trap_fuse: float = 0.9

@export_group("Sky Cleave")
## Metres the model rises, and the game seconds of crouching before it does.
@export var leap_height: float = 4.5
@export var leap_crouch: float = 0.3
## Metres short of the middle of the circle it lands.
@export var leap_short: float = 1.6
## While its seal lies on the ground it leaps over the target instead, so that the blow throws it back into the seal:
## metres past the target it comes down, the least that needs, and the most and least metres it throws.
@export var leap_past: float = 2.2
@export var leap_past_room: float = 1.2
@export var throw_least: float = 2.5
@export var throw_most: float = 7.0

@export_group("Spin")
## Metres a second it goes after the target as the whirl begins and as it ends, and how near it comes.
@export var spin_speed: float = 2.8
@export var spin_speed_end: float = 6.6
@export var spin_stop: float = 1.4

@export_group("Echo")
## Game seconds from the cut to its echo, and the metres it draws back from the copy.
@export var echo_delay: float = 1.0
@export var echo_step_back: float = 3.0

@export_group("Final Duel")
@export var sword_scene: PackedScene
## Metres from it to each planted sword.
@export var sword_distance: float = 3.4
## Game seconds of planting them, before the channel starts.
@export var plant_windup: float = 0.8
## Game seconds it takes to raise its arms over the planted swords; they stay up until the cut.
@export var gather_raise: float = 0.6
## What it takes of any damage while it channels.
@export_range(0.0, 1.0) var channel_taken: float = 0.05
