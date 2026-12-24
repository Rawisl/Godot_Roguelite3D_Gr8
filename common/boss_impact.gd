class_name BossImpact
extends Resource
## How one blow of a boss is felt: how long the game holds still as it bites, and how hard the camera is struck. A blow that
## reaches the commander is felt more than one that was dodged. Played by HierophantFeel.

## Real seconds the whole game holds still (TimeManager.hit_stop, at most 0.15): when the commander was hit, and when not.
## Leave both 0 for a blow that comes many times in a row.
@export_range(0.0, 0.15) var stop_hit := 0.0
@export_range(0.0, 0.15) var stop_miss := 0.0
## Trauma sent to the camera, 0 to 1. The offset grows with its square: 0.3 is a tremble, 0.6 a blow.
@export_range(0.0, 1.0) var shake_hit := 0.0
@export_range(0.0, 1.0) var shake_miss := 0.0
## The camera is struck instead of shaken: three times as far, slower, and with its full force only as the game moves again.
@export var heavy := false
## Game seconds from the blow to the moment it is seen to bite.
@export_range(0.0, 0.3) var delay := 0.0
