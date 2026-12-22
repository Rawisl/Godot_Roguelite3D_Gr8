class_name CaveCrystalBossData
extends CaveGolemBossData

## Tinh Thạch, the cave's wave 20 boss (levels/cave/enemies/boss_crystal.gd): crystals that lock towers
## and ward the boss.

@export var plant_at: float = 1.2
@export var plant_length: float = 2.2
@export var plant_cooldown: float = 16.0
@export var crystals: int = 3
@export var crystal_ring: float = 7.0

## A crystal's health, as a share of the boss's.
@export var crystal_hp: float = 0.07
@export var ward_taken_mult: float = 0.25
@export var plant_radius: float = 1.7
