class_name CommanderInput
extends Node
## Commander key handling: resolves same-tick conflicts by priority, keeps a one-slot
## buffer for a command pressed just before the commander can act, and drops held keys
## on context changes so they must be released and pressed again.
## Skill keys aim while held and cast when let go (SkillAimMarker shows the reach and the landing
## spot meanwhile); a right click (cancel) while one aims drops it, and letting the key go then casts
## nothing. Phones aim with their own skill sticks and leave this off.

## Ordered by priority: Dodge > Skill > Attack. Skills keep slot order.
const COMMANDS: Array[StringName] = [
	&"dodge", &"battle_cry", &"skill_1", &"skill_2", &"skill_3", &"attack",
]
const SKILLS: Array[StringName] = [&"skill_1", &"skill_2", &"skill_3"]
const MOVE_ACTIONS: Array[StringName] = [&"move_up", &"move_down", &"move_left", &"move_right"]
## These are never queued: they are either accepted now or ignored.
const UNBUFFERED: Array[StringName] = []

## How long before the commander can act again a press is still remembered.
var buffer_time: float = 0.15
## Skill keys aim while held and cast on release; off on phones.
var hold_to_aim := true
## The skill key held to aim, empty while none is.
var aiming: StringName = &""
## True when the skill key just let go was held without moving the mouse: the skill then goes to the
## target it picks by itself (SkillAim.pick_target). Read once by the commander.
var cast_locked := false
## How far the mouse may move while a skill key is held before the aim follows it instead.
const AIM_LOCK_PIXELS := 16.0
## Seconds after a skill key goes down in which mouse movement is taken as a slip, not as aiming:
## a skill let go inside it always goes to the picked target.
const AIM_GRACE := 0.1
var _aim_mouse := Vector2.INF
var _aim_free := false
var _aim_since := 0.0
## Where the held skill lands on the target picked when its key went down: taken once and kept, so
## the aim does not slide after an enemy that walks on. INF when nothing was in reach.
var _spot := Vector3.INF
var _spot_taken := false

## Set by the beginner run to walk the commander somewhere: taken as the movement keys' vector.
var guided_move := Vector2.ZERO

## While valid, the attack key calls this instead of swinging the weapon: something the commander is
## working by hand, such as a stone thrower.
var attack_override := Callable()
## Called when the attack key is let go, for what is worked by holding it (a winch drawn by hand).
var attack_release := Callable()
## The movement keys do nothing while set: the commander sits at something.
var pinned := false
## The win has the screen (EventBus.victory_hold_changed): the commander stands and takes no command.
var is_won := false

var _actions: Array[StringName] = []
var _presses: Array[StringName] = []
var _buffered: StringName = &""
## True when an attack press came too early to be kept in the buffer and was dropped (read by
## the next swing: the Perfect Rhythm card takes it as a swing out of time).
var _rushed_attack := false
# Actions held when the context changed; ignored until released.
var _blocked: Dictionary = {}

func _ready() -> void:
	for action in MOVE_ACTIONS + COMMANDS:
		if InputMap.has_action(action):
			_actions.append(action)
	EventBus.town_state_changed.connect(_on_town_state_changed)
	EventBus.pause_changed.connect(_on_context_changed)
	EventBus.state_changed.connect(_on_wave_state_changed.unbind(2))
	ScreenManager.dialog_context_changed.connect(clear_held)
	EventBus.victory_hold_changed.connect(_on_victory_hold_changed)

# Using unhandled input means clicks swallowed by UI never reach the commander.
func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog() or GameState.is_menu_over_run():
		return
	# A phone swings with its attack button only: the click a touch on the field also sends is not one.
	# A real mouse plugged into it still clicks.
	if PhoneInput.enabled and event is InputEventMouseButton and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if aiming != &"" and event.is_action_pressed(&"cancel", false):
		_blocked[aiming] = true
		aiming = &""
		get_viewport().set_input_as_handled()
		return
	for action in _actions:
		if event.is_action_released(action):
			var was_blocked := _blocked.has(action)
			_blocked.erase(action)
			if action == &"attack" and attack_release.is_valid() and not was_blocked:
				attack_release.call()
			if action == aiming:
				cast_locked = aim_locked()
				aiming = &""
				if not was_blocked:
					register_press(action)
		elif event.is_action_pressed(action, false):
			_blocked.erase(action)
			if is_won:
				continue
			if presses_again(action):
				continue
			if hold_to_aim and not PhoneInput.enabled and SKILLS.has(action):
				# Another skill key while one aims takes over the aim; the first is dropped.
				aiming = action
				_spot_taken = false
				_aim_mouse = get_viewport().get_mouse_position()
				_aim_free = false
				_aim_since = TimeManager.real_time
			else:
				register_press(action)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_held()

## True when a press of a skill key goes to the running effect of that skill (a second press): taken
## at once, never aimed or buffered, and the key's release then does nothing.
func presses_again(action: StringName) -> bool:
	var slot := SKILLS.find(action)
	if slot == -1 or is_won or BeginnerRun.holds(get_tree(), action):
		return false
	var commander := get_parent()
	return commander != null and commander.has_method(&"repress_skill") and commander.call(&"repress_skill", slot)


func register_press(action: StringName) -> void:
	if COMMANDS.has(action) and not is_won and not BeginnerRun.holds(get_tree(), action):
		if action == &"attack" and attack_override.is_valid():
			attack_override.call()
		else:
			_presses.append(action)

## Movement vector from WASD with the same diagonal normalisation as Input.get_vector.
func get_move_vector() -> Vector2:
	# Standing still in a conversation: W and S pick the reply then.
	if ScreenManager.has_dialog() or DialogueBalloon.any_open(get_tree()) or GameState.is_menu_over_run():
		return Vector2.ZERO
	if pinned or is_won:
		return Vector2.ZERO
	if guided_move != Vector2.ZERO:
		return guided_move
	var strength := func(action: StringName) -> float:
		if _blocked.has(action) or TutorialService.holds(get_tree(), action) or BeginnerRun.holds(get_tree(), action):
			return 0.0
		return Input.get_action_strength(action)
	var vector := Vector2(
			strength.call(&"move_right") - strength.call(&"move_left"),
			strength.call(&"move_down") - strength.call(&"move_up"))
	return vector.limit_length(1.0)

## Returns the command to run this tick, or an empty name. busy_left takes a command and
## returns how many game seconds until the commander can start it (0 when ready).
func next_command(busy_left: Callable) -> StringName:
	_unblock_released()
	_catch_lost_release()
	var fresh := _highest_priority(_presses)
	_presses.clear()

	var candidate := fresh
	if not _buffered.is_empty() and (fresh.is_empty() or _rank(_buffered) < _rank(fresh)):
		candidate = _buffered
	if candidate.is_empty():
		return &""

	var left: float = busy_left.call(candidate)
	if left <= 0.0:
		_buffered = &""
		return candidate

	# A new press only replaces the buffer when it lands inside the buffer window.
	if candidate == fresh and left <= buffer_time:
		_buffered = candidate
	elif candidate == fresh and fresh == &"attack":
		_rushed_attack = true
	return &""

## True once after an attack press was dropped for coming too early; reading it clears it.
func take_rushed_attack() -> bool:
	var rushed := _rushed_attack
	_rushed_attack = false
	return rushed

## Forgets pending presses and the buffered command (stun, death, mode change).
func discard() -> void:
	_presses.clear()
	_buffered = &""
	_rushed_attack = false

## A key held as the win comes up has to be pressed again after it.
func _on_victory_hold_changed(is_held: bool) -> void:
	is_won = is_held
	clear_held()


## Ignores every key currently held until it is released.
func clear_held() -> void:
	discard()
	aiming = &""
	cast_locked = false
	for action in _actions:
		if Input.is_action_pressed(action):
			_blocked[action] = true

## Hears the move keys again without a new press: the finger on the phone's stick stayed down through what
## made them be ignored (PhoneControls._walk_on).
func free_moves() -> void:
	for action in MOVE_ACTIONS:
		_blocked.erase(action)

## True while the held skill key still aims at the picked target: the mouse has not moved past
## AIM_LOCK_PIXELS since the key went down (once it has, the aim follows the mouse to the end).
## Movement inside AIM_GRACE does not count; the distance is measured from where the mouse rests
## when it ends.
func aim_locked() -> bool:
	if aiming == &"" or _aim_free or not _aim_mouse.is_finite():
		return false
	if aim_in_grace(_aim_since):
		return true
	if _aim_since >= 0.0:
		_aim_since = -1.0
		_aim_mouse = get_viewport().get_mouse_position()
	if get_viewport().get_mouse_position().distance_to(_aim_mouse) >= AIM_LOCK_PIXELS:
		_aim_free = true
	return not _aim_free


## The landing spot on the target the held skill picked when its key went down (see _spot); taken
## from commander.auto_skill_spot the first time it is asked for after the press.
func locked_spot(commander: Node, slot: int) -> Vector3:
	if not _spot_taken:
		_spot_taken = true
		_spot = commander.call(&"auto_skill_spot", slot)
	return _spot


## True while less than AIM_GRACE has passed since since (TimeManager.real_time, seconds; < 0 = never).
## Real time, so the grace stays the same at x2 or x3 speed.
static func aim_in_grace(since: float) -> bool:
	return since >= 0.0 and TimeManager.real_time - since < AIM_GRACE

func get_buffered() -> StringName:
	return _buffered

func get_blocked() -> Array:
	return _blocked.keys()

func _on_context_changed(_value: Variant) -> void:
	clear_held()

## A commander set down on the other side of the gate waits for new presses; one that walked through
## it keeps running on the keys it holds.
func _on_town_state_changed(_inside: bool) -> void:
	var town: Variant = get_parent().get(&"town_state")
	if town != null and town.crossed_on_foot:
		aiming = &""
		cast_locked = false
		_hold_commands()
	else:
		clear_held()

## A wave state change (the wave starting, a boss intro, the prep ending) drops pending presses and makes
## held commands wait for a new press, but a held move key keeps moving: the wave deck drawing in must
## not stop a commander who is running.
func _on_wave_state_changed() -> void:
	_hold_commands()

func _hold_commands() -> void:
	discard()
	for action in COMMANDS:
		if _actions.has(action) and Input.is_action_pressed(action):
			_blocked[action] = true

func _unblock_released() -> void:
	for action in _blocked.keys():
		if not Input.is_action_pressed(action):
			_blocked.erase(action)

## A frozen commander hears no keys, so a skill key let go while it stood still (a gift of the
## beginner run over the fight) never reached _unhandled_input. Once it moves again the skill is
## cast as if the key went up now, instead of aiming on forever.
func _catch_lost_release() -> void:
	if aiming == &"" or Input.is_action_pressed(aiming):
		return
	var action := aiming
	cast_locked = aim_locked()
	aiming = &""
	register_press(action)

func _highest_priority(actions: Array[StringName]) -> StringName:
	for command in COMMANDS:
		if actions.has(command):
			return command
	return &""

# Priority class: lower is stronger. Skill slots share a class.
func _rank(command: StringName) -> int:
	match command:
		&"dodge":
			return 0
		&"attack":
			return 2
	return 1
