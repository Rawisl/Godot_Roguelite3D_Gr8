class_name MusicLibrary
extends Resource
## Music for each part of the game. Loops should be .ogg at -14 LUFS with loop on in the import
## settings. A missing track plays silence.

## MainMenu, MetaShop and Settings.
@export var menu: AudioStream
## PREP, and after the victory sting.
@export var prep: AudioStream
## COMBAT.
@export var combat: AudioStream
## BOSS_INTRO and BOSS_COMBAT.
@export var boss: AudioStream
## RunEnd, after the lose sting.
@export var run_end: AudioStream
## The film of a won run (WinningOutro).
@export var winning_outro: AudioStream
## Win sting for a cleared wave; nothing plays it at the moment.
@export var win_sting: AudioStream
## Played once when the run is lost (RunEnd).
@export var lose_sting: AudioStream
## Played once when the victory wave is cleared and the victory screen opens; PREP music follows.
@export var victory_sting: AudioStream
## Played once at RunEnd when the run had already passed the victory wave (it ended in endless).
@export var endless_end_sting: AudioStream
