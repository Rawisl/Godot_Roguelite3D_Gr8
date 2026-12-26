class_name SkillHitStyle
extends Resource
## One look for a skill's hit on an enemy (SkillHitFx): a star at the spot, streaks and shards knocked off the way the
## blow goes, and optionally embers, the cuts of a blade and a ring under a heavy hit. Sizes are in metres, times in game seconds.

@export_group("Colours")
## From the hottest to the outermost.
@export var core := Color("#FFFFFF")
@export var glow := Color("#C9D1D9")
@export var deep := Color("#8A97A6")
## Glow and deep come from the skill's own colour (SkillFeelConfig.flash_colors) instead.
@export var own_color := false

@export_group("Cuts")
## Lines drawn across the enemy, one SwordHit each: none for magic, two for a cross.
@export var cuts: Array[SwordHitStyle] = []

@export_group("Star")
@export var star_size := 2.4
@export var star_time := 0.2
## Game seconds before the same enemy gets another star and cuts: a skill that strikes it many times a second would
## bury it in them. The hits in between only throw a few bits.
@export var star_gap := 0.3
## A ring that runs out over the floor under a heavy hit (the star has one of its own); 0 for none.
@export var ring_size := 0.0
@export var ring_time := 0.3

@export_group("Streaks")
@export var streaks := 6
## Sparks drawn one behind the other in a streak: more make it longer.
@export var streak_length := 3
@export var streak_size := 0.3
@export var streak_speed := 9.0
@export var streak_time := 0.3
@export var streak_fall := 10.0
## How far the bits leave the way of the blow: 0 all along it, 1 every way.
@export_range(0.0, 1.0) var spread := 0.55

@export_group("Shards")
@export var shards := 5
@export var shard_size := 0.3
@export var shard_speed := 6.0
@export var shard_time := 0.45
@export var shard_fall := 16.0

@export_group("Embers")
## Bits that hang and rise after the blow. A tick of damage over time shows only these.
@export var embers := 0
@export var ember_size := 0.2
@export var ember_rise := 1.6
@export var ember_time := 0.6
