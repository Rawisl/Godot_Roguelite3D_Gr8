class_name SwordFeelPlayer
extends BossFeelPlayer
## Makes the commander's plain swings felt as they land on enemies, each sword in its own way: how long the game holds
## still, and the rhythm of the shakes and the shove of the cuts themselves (jolt_cuts of the commander). The camera stays still. The numbers of a sword are the BossFeel of its id in FEELS,
## with a cue for a plain swing (hit), for the middle blow of a combo (heavy, where the sword has one) and for the blow that
## ends it (last), which is also felt a little when it hits nobody. A swing through a crowd is felt harder.
## It is a node of the commander and only listens to the EventBus.

const FEELS: Dictionary[StringName, BossFeel] = {
	&"sword_base": preload("res://data/config/weapon_feel/sword_base.tres"),
	&"burn": preload("res://data/config/weapon_feel/burn.tres"),
	&"frost": preload("res://data/config/weapon_feel/frost.tres"),
	&"chain_lightning": preload("res://data/config/weapon_feel/chain_lightning.tres"),
	&"swift": preload("res://data/config/weapon_feel/swift.tres"),
	&"rampage": preload("res://data/config/weapon_feel/rampage.tres"),
}
const PLAIN := &"sword_base"
const HIT := &"hit"
const MIDDLE := &"heavy"
const LAST := &"last"
## Combo hits as the commander counts them: the middle blow, and the one that ends a combo of any length.
const MIDDLE_STEP := 4
const LAST_STEP := 7

## What each enemy past the first adds to a blow, and the most a blow grows to.
@export var per_enemy := 0.06
@export var most_share := 1.3

## The swing being struck hit an enemy.
var _landed := false


func _ready() -> void:
	feel = FEELS[PLAIN]
	EventBus.weapon_equipped.connect(_on_weapon_equipped)
	EventBus.commander_sword_hit.connect(_on_sword_hit)
	EventBus.commander_swing_struck.connect(_on_swing_struck)


func _on_weapon_equipped(weapon_id: StringName) -> void:
	hush()
	feel = FEELS.get(weapon_id, FEELS[PLAIN])


func _on_sword_hit(combo_step: int, direction: Vector3, targets: Array) -> void:
	_landed = true
	# A swing brought down on the ground is felt like a last blow.
	var is_slam: bool = get_parent().has_method(&"is_slam") and get_parent().call(&"is_slam", combo_step)
	var cue := LAST if combo_step == LAST_STEP or is_slam else MIDDLE if combo_step == MIDDLE_STEP and feel.find_cue(MIDDLE) != null else HIT
	play(cue, true, Vector3.INF, minf(1.0 + per_enemy * (targets.size() - 1), most_share), direction)


## Comes after commander_sword_hit of the same swing.
func _on_swing_struck(combo_step: int, direction: Vector3) -> void:
	if not _landed and combo_step == LAST_STEP:
		play(LAST, false, Vector3.INF, 1.0, direction)
	_landed = false


func _shake(trauma: float, _source: StringName, _is_first: bool) -> void:
	get_parent().call(&"jolt_cuts", trauma)


func _shove(push: Vector3) -> void:
	get_parent().call(&"jolt_cuts", 0.0, push)


## Reduced motion and low combat effects keep the game running, as "Reduce flashing" does.
func _stop_after(seconds: float, stop: float) -> void:
	if GameState.get_setting(&"reduced_motion", false) != true \
			and QualitySettings.current(&"combat_effects") != QualitySettings.LOW:
		super(seconds, stop)
