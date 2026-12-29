class_name BloodLoan
extends Node3D
## Blood on its way from the commander to a demon. There, it heals twice what was taken; touched by the commander before
## that, all of it goes back.

const HEIGHT := 1.1
## Game seconds before it can be caught: it has just left the commander.
const FREE_AFTER := 0.45
const CATCH := 1.1
const START_AHEAD := 1.6
const GAIN := 2.0

var _amount := 0
var _heir: Enemy
var _left := 1.0
var _age := 0.0
var _look: DemonFxLook
var _thread: DemonBeam

@onready var _core := %Core as MeshInstance3D
@onready var _shade := %Shade as MeshInstance3D


func carry(amount: int, heir: Enemy, seconds: float, look: DemonFxLook) -> void:
	CoopMode.repeat(self, &"carry", [amount, heir, seconds, look])
	_amount = amount
	_heir = heir
	_left = maxf(seconds, 0.1)
	_look = look
	add_to_group(DarkVeil.SHOWN_GROUP)
	var way := (heir.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	global_position += way.limit_length(START_AHEAD) + Vector3.UP * HEIGHT
	_shade.global_position.y = 0.06
	look.paint(_core)
	_thread = DemonBeam.link(get_parent(), self, heir, look, seconds, 0.1)
	_thread.set_lifts(Vector3.ZERO, Vector3.UP * 1.4)


func amount() -> int:
	return _amount


func _physics_process(delta: float) -> void:
	if _look == null:
		return
	delta *= TimeManager.arena_scale_for(self)
	_age += delta
	_core.rotation = Vector3(sin(_age * 3.1) * 0.5, _age * 2.4, 0.0)
	_core.scale = Vector3.ONE * (1.0 + 0.1 * sin(_age * 7.0))
	if _is_caught():
		return
	if not is_instance_valid(_heir) or _heir.is_dead:
		# Nobody left to have it: it lies where it is until its time is up.
		_left -= delta
		if is_instance_valid(_thread):
			_thread.snap_off()
		if _left <= 0.0:
			_burst()
		return
	var way := (_heir.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
	global_position += way * minf(delta / maxf(_left, delta), 1.0)
	_left -= delta
	if _left <= 0.0:
		_heir.health.heal(roundi(_amount * GAIN))
		DemonImpact.play(get_parent(), DemonArea.circle(_heir.global_position, 1.4), _look, 0.6)
		_burst()


func _is_caught() -> bool:
	if _age < FREE_AFTER:
		return false
	for node in get_tree().get_nodes_in_group(&"commander"):
		var who := node as Node3D
		if who == null or who.get(&"is_dead") == true:
			continue
		var gap := (who.global_position - global_position) * Vector3(1.0, 0.0, 1.0)
		if gap.length() > CATCH:
			continue
		if who.has_method(&"give_back"):
			who.call(&"give_back", _amount)
		else:
			(who.get(&"health") as HealthComponent).heal(_amount)
		EventBus.sfx_requested.emit(&"heal_start", global_position, -1)
		_burst()
		return true
	return false


func _burst() -> void:
	DemonDust.puff_at(get_parent(), global_position, _look, 8)
	if is_instance_valid(_thread):
		_thread.snap_off()
	queue_free()
