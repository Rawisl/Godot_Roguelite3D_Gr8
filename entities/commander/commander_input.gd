class_name CommanderInput
extends Node
## Commander key handling: resolves same-tick conflicts by priority, keeps a one-slot
## buffer for a command pressed just before the commander can act, and drops held keys
## on context changes so they must be released and pressed again.
## Skill keys aim while held and cast when let go, always where the mouse points (SkillAimMarker shows
## the reach and the landing spot meanwhile); a right click (cancel) while one aims drops it, and letting
## the key go then casts nothing. Phones aim with their own skill sticks and leave this off.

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
## Seconds after a phone's skill button goes down in which a drag is taken as a slip, not as aiming:
## a skill let go inside it always goes to the picked target.
const AIM_GRACE := 0.1

## Set by the beginner run to walk the commander somewhere: taken as the movement keys' vector.
var guided_move := Vector2.ZERO

var _actions: Array[StringName] = []
var _presses: Array[StringName] = []
var _buffered: StringName = &""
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

# Using unhandled input means clicks swallowed by UI never reach the commander.
func _unhandled_input(event: InputEvent) -> void:
	if ScreenManager.has_dialog():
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
			if action == aiming:
				aiming = &""
				if not was_blocked:
					register_press(action)
		elif event.is_action_pressed(action, false):
			_blocked.erase(action)
			if presses_again(action):
				continue
			if hold_to_aim and not PhoneInput.enabled and SKILLS.has(action):
				# Another skill key while one aims takes over the aim; the first is dropped.
				aiming = action
			else:
				register_press(action)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		clear_held()

## True when a press of a skill key goes to the running effect of that skill (a second press): taken
## at once, never aimed or buffered, and the key's release then does nothing.
func presses_again(action: StringName) -> bool:
	var slot := SKILLS.find(action)
	if slot == -1 or BeginnerRun.holds(get_tree(), action):
		return false
	var commander := get_parent()
	return commander != null and commander.has_method(&"repress_skill") and commander.call(&"repress_skill", slot)


func register_press(action: StringName) -> void:
	if COMMANDS.has(action) and not BeginnerRun.holds(get_tree(), action):
		_presses.append(action)

## Movement vector from WASD with the same diagonal normalisation as Input.get_vector.
func get_move_vector() -> Vector2:
	if ScreenManager.has_dialog():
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
	return &""

## Forgets pending presses and the buffered command (stun, death, mode change).
func discard() -> void:
	_presses.clear()
	_buffered = &""

## Ignores every key currently held until it is released.
func clear_held() -> void:
	discard()
	aiming = &""
	for action in _actions:
		if Input.is_action_pressed(action):
			_blocked[action] = true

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
