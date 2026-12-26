class_name SwordFeelPlayer
extends BossFeelPlayer
## Makes the commander's plain swings felt as they land on enemies, each sword in its own way: how long the game holds
## still, the rhythm of the shakes and the shove of the camera. The numbers of a sword are the BossFeel of its id in FEELS,
## with a cue for a plain swing (hit), for the middle blow of a combo (heavy, where the sword has one) and for the blow that
## ends it (last), which is also felt a little when it hits nobody. A swing through a crowd is felt harder.
## It is a node of the commander and only listens to the EventBus. The shakes the swing asks for itself (a heavy blade
## meeting the ground) count toward the same blow, so the two never add up.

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
## Names a swing shakes the screen under by itself: SwordFx, then the commander where hits 4 and 7 have a shake of their own.
const BLADE_SHAKES: Array[StringName] = [&"sword", &"sword_hit", &"sword_swing"]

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
	EventBus.screen_shake_requested.connect(_on_shake_requested)


func _on_weapon_equipped(weapon_id: StringName) -> void:
	hush()
	feel = FEELS.get(weapon_id, FEELS[PLAIN])


func _on_sword_hit(combo_step: int, direction: Vector3, targets: Array) -> void:
	_landed = true
	var cue := LAST if combo_step == LAST_STEP else MIDDLE if combo_step == MIDDLE_STEP and feel.find_cue(MIDDLE) != null else HIT
	play(cue, true, Vector3.INF, minf(1.0 + per_enemy * (targets.size() - 1), most_share), direction)


## Comes after commander_sword_hit of the same swing.
func _on_swing_struck(combo_step: int, direction: Vector3) -> void:
	if not _landed and combo_step == LAST_STEP:
		play(LAST, false, Vector3.INF, 1.0, direction)
	_landed = false


func _on_shake_requested(intensity: float, source: StringName) -> void:
	if not source in BLADE_SHAKES:
		return
	_level = minf(level() + intensity, 1.0)
	_level_at = TimeManager.real_time
	_level_decay = LIGHT_DECAY


## Reduced motion and low combat effects keep the game running, as "Reduce flashing" does.
func _stop_after(seconds: float, stop: float) -> void:
	if GameState.get_setting(&"reduced_motion", false) != true \
			and QualitySettings.current(&"combat_effects") != QualitySettings.LOW:
		super(seconds, stop)
