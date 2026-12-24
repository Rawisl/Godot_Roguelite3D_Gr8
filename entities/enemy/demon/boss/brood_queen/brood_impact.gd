class_name BroodImpact
extends Resource
## How one blow of the Brood Queen is felt: the camera shake, the moment the game holds still, and a rumble after it.
## BroodFeel plays it.

## Trauma of the camera, 0 to 1. What is seen of it grows with its square: 0.3 is hardly noticed, 0.7 is heavy.
@export_range(0.0, 1.0) var shake: float = 0.0
## A heavy one: a larger, slower swing that waits for the hit stop to end (the camera's impact shake).
@export var is_heavy: bool = false
## Real seconds the game holds still when the blow meets something; a blow that is dodged never stops it.
@export_range(0.0, 0.15) var stop: float = 0.0
## Trauma the camera is kept at after the blow, and the game seconds it is.
@export_range(0.0, 1.0) var rumble: float = 0.0
@export var rumble_for: float = 0.0
