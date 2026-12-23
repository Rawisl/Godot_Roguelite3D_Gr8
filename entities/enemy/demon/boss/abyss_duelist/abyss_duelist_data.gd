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
## Game seconds of rest in the middle of the twin flurry.
@export var flurry_pause: float = 1.4
## How hard the last blow of any chain shakes the screen; the others do not.
@export_range(0.0, 1.0) var ender_shake: float = 0.35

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

@export_group("Backstep")
@export var backstep_length: float = 5.0
@export var backstep_time: float = 0.35
## The least room behind it for the jump.
@export var backstep_room: float = 2.5
## Game seconds before the seal can be set off, how near the commander sets it off, and from then to the blast.
@export var trap_arm: float = 0.5
@export var trap_trigger: float = 1.2
@export var trap_fuse: float = 0.6

@export_group("Sky Cleave")
## Metres the model rises, and the game seconds of crouching before it does.
@export var leap_height: float = 4.5
@export var leap_crouch: float = 0.3
## Metres short of the middle of the circle it lands.
@export var leap_short: float = 1.6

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
## What it takes of any damage while it channels.
@export_range(0.0, 1.0) var channel_taken: float = 0.05
## How hard the one cut at the end of it shakes the screen.
@export_range(0.0, 1.0) var final_shake: float = 0.7
