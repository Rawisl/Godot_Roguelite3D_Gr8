class_name KillStreakPassive
extends PassiveEffect
## Kill Streak: each kill of the commander that comes within `streak_gap` game seconds of the last one adds a
## step, up to `max_stacks`; each step makes the sword `speed_per_stack` faster. A gap longer than that drops
## every step at once.
## Looks: each new step opens a ring at the feet and runs light up into the blade; while the streak lasts the
## blade keeps an orange-gold glow that grows with the steps and the swing trail takes that colour; step marks
## over the head (on the HUD's plate while the camera looks from above) show the steps with a thin bar for the
## time left. In the last WARN_TIME seconds the blade light flickers and dims; losing the streak puts it out and
## breaks the marks.

## Seconds before the streak runs out when the blade starts to flicker.
const WARN_TIME := 0.6
## The lasting blade glow: strength at one step, added per step, and its place among the cards' glows.
const AURA_BASE := 0.25
const AURA_PER_STEP := 0.1
const AURA_PRIORITY := 35
## The swing trail stays this long after the blade lands.
const BLADE_AFTER := 0.1

var stacks := 0
var _gap_left := 0.0


func on_enemy_killed(_world_pos: Vector3) -> void:
	var had := stacks
	stacks = mini(stacks + 1, int(value(&"max_stacks"))) if _gap_left > 0.0 else 1
	_gap_left = value(&"streak_gap")
	_apply()
	var look := fx()
	if look != null and stacks > had:
		look.streak_step(stacks, int(value(&"max_stacks")))
	_show()


func on_swing_started(swing: Dictionary) -> void:
	var look := fx()
	if look == null or stacks <= 0:
		return
	look.request_swing(look.streak_color, AURA_BASE + AURA_PER_STEP * stacks + 0.2, 25, 0.0,
			float(swing.get("strike_in", 0.0)) + BLADE_AFTER)


## Share faster the sword swings now (0.1 = 10% more swings per second).
func speed_bonus() -> float:
	return value(&"speed_per_stack") * stacks


func on_level_changed() -> void:
	_apply()
	if stacks <= 0 and fx() != null:
		fx().tell_no_steps(data.id, int(value(&"max_stacks")), fx().streak_color)


func on_removed() -> void:
	stacks = 0
	var block := stat_block()
	if block != null:
		block.clear_source(data.id)
	var look := fx()
	if look != null:
		look.clear_aura_source(data.id)
		look.clear_row(data.id)
		look.tell_no_steps(data.id, 0, look.streak_color)


func _physics_process(delta: float) -> void:
	if _gap_left <= 0.0:
		return
	_gap_left -= delta
	if _gap_left <= 0.0:
		stacks = 0
		_apply()
		var look := fx()
		if look != null:
			look.streak_lost()
		return
	_show()


## The swing interval divided by 1 + the bonus, through the stat block.
func _apply() -> void:
	var block := stat_block()
	if block != null:
		block.set_mul(&"attack_interval", data.id, 1.0 / (1.0 + speed_bonus()) - 1.0)


## The blade glow and the step marks for the steps and the time left.
func _show() -> void:
	var look := fx()
	if look == null or stacks <= 0:
		return
	var gap := maxf(value(&"streak_gap"), 0.001)
	var warn := 1.0 - clampf(_gap_left / WARN_TIME, 0.0, 1.0)
	var strength := (AURA_BASE + AURA_PER_STEP * stacks) * (1.0 - 0.5 * warn)
	look.set_aura_source(data.id, look.streak_color, strength, AURA_PRIORITY, warn)
	look.set_row(data.id, &"head", int(value(&"max_stacks")), stacks, look.streak_color, PassiveCardFx.SHAPE_DIAMOND,
			_gap_left / gap)
