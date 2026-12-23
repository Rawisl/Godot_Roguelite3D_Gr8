class_name DuelistTrap
extends MeshInstance3D
## The seal the Abyss Duelist leaves where it jumped back from. Once it is armed a commander who steps on it sets
## it off: the ground shows in red, then blows up. Left alone it fades after its time.

const BURST := preload("res://entities/enemy/demon/demon_burst.tscn")

## The colours and the spikes of its blast: its own, unlike the cuts of its layer.
@export var fx_look: DemonFxLook
@export var blast_material: Material
## Radians a second its sign turns.
@export var turn_speed: float = 0.5
## How heavy the blast looks (DemonImpact).
@export var strength: float = 1.0

var _strike: DemonStrike
var _area: DemonArea
var _trigger := 0.0
var _arm := 0.0
var _arm_time := 0.01
var _fuse := 0.0
var _fuse_time := 0.01
var _turn := 0.0
var _left := 0.0
var _set_off := false


## Takes its blast from the move (size, power, push) and the seconds it stays (duration).
func lay(layer: DemonBoss, m: DemonBossMove, numbers: AbyssDuelistData) -> void:
	position.y = 0.05
	scale = Vector3(m.size * 2.0, 1.0, m.size * 2.0)
	_area = DemonArea.circle(position * Vector3(1.0, 0.0, 1.0), m.size)
	_strike = layer.strike_of(m.power)
	_strike.push = m.push
	_trigger = numbers.trap_trigger
	_arm = numbers.trap_arm
	_arm_time = maxf(_arm, 0.01)
	_fuse = numbers.trap_fuse
	_fuse_time = maxf(_fuse, 0.01)
	_left = m.duration
	_show(0.0)


func is_set_off() -> bool:
	return _set_off


func _physics_process(delta: float) -> void:
	if _strike == null:
		return
	delta *= TimeManager.arena_scale_for(self)
	_show(delta)
	if _set_off:
		_fuse -= delta
		if _fuse <= 0.0:
			_blow_up()
		return
	_arm -= delta
	_left -= delta
	if _left <= 0.0:
		queue_free()
	elif _arm <= 0.0 and _is_stepped_on():
		_set_off = true
		_area.mark(_fuse)


## Draws itself while it arms, steady once it can be set off, bright as its fuse burns.
func _show(delta: float) -> void:
	_turn += delta * turn_speed * (6.0 if _set_off else 1.0)
	ShaderParams.set_param(self, &"turn", _turn)
	ShaderParams.set_param(self, &"drawn", 1.0 - clampf(_arm / _arm_time, 0.0, 1.0))
	ShaderParams.set_param(self, &"lit", 1.0 - clampf(_fuse / _fuse_time, 0.0, 1.0) if _set_off else 0.0)


func _is_stepped_on() -> bool:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	return hero != null and DemonArea.circle(_area.origin, _trigger).touches(hero.global_position, 0.0)


func _blow_up() -> void:
	_strike.land_in(get_tree(), _area)
	_strike = null
	_set_off = false
	var spikes := BURST.instantiate() as DemonBurst
	get_parent().add_child(spikes)
	spikes.burst(_area, blast_material, fx_look, strength)
	EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)
	queue_free()


## Taken away with its fuse lit, it takes its warning along.
func _exit_tree() -> void:
	if _set_off:
		_area.unmark()
