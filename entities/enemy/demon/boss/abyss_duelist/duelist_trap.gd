class_name DuelistTrap
extends MeshInstance3D
## The seal the Abyss Duelist leaves where it jumped back from. Once it is armed a commander who steps on it sets
## it off: the ground shows in red, then blows up. Left alone it fades after its time.

## Points round it where its power gathers and crystal breaks out, and their place as a share of its reach.
const POINTS := 8
const POINTS_AT := 0.72
## Metres over the ground the small swords circle.
const SWORDS_HIGH := 0.9
const SWORD_LOOK := preload("res://art/materials/abyss_crystal.tres")
const CRYSTAL_TALL := 2.3

## The colours of its blast: its own, unlike the cuts of its layer.
@export var fx_look: DemonFxLook
## Radians a second its sign turns.
@export var turn_speed: float = 0.5
## How heavy the blast looks (AbyssRupture).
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
var _swords: MultiMeshInstance3D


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
	_hang_swords()
	_show(0.0)
	AbyssSparks.gather(get_parent(), position + Vector3.UP * 0.4, m.size * 0.8, _arm_time, 20, fx_look)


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
		_crack_open()


## Draws itself while it arms, steady once it can be set off, bright as its fuse burns.
func _show(delta: float) -> void:
	_turn += delta * turn_speed * (6.0 if _set_off else 1.0)
	ShaderParams.set_param(self, &"turn", _turn)
	ShaderParams.set_param(self, &"drawn", 1.0 - clampf(_arm / _arm_time, 0.0, 1.0))
	ShaderParams.set_param(self, &"lit", 1.0 - clampf(_fuse / _fuse_time, 0.0, 1.0) if _set_off else 0.0)
	_turn_swords()


func _is_stepped_on() -> bool:
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	return hero != null and DemonArea.circle(_area.origin, _trigger).touches(hero.global_position, 0.0)


func _blow_up() -> void:
	_strike.land_in(get_tree(), _area)
	_strike = null
	_set_off = false
	_break_out()
	EventBus.sfx_requested.emit(&"enemy_siege", global_position, -1)
	queue_free()


#region Its look
func _point(index: int, share: float = POINTS_AT) -> Vector3:
	return _area.origin + Vector3.BACK.rotated(Vector3.UP, TAU * index / POINTS) * _area.reach * share


func _hang_swords() -> void:
	_swords = MultiMeshInstance3D.new()
	_swords.name = "Swords"
	_swords.top_level = true
	_swords.multimesh = MultiMesh.new()
	_swords.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_swords.multimesh.mesh = AbyssShapes.crystal()
	_swords.multimesh.instance_count = POINTS
	_swords.material_override = SWORD_LOOK
	_swords.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_swords)
	_swords.global_position = Vector3.ZERO
	fx_look.paint(_swords)


## They circle slowly while it waits. Once it is set off each stops over a point, turns down and drives into it.
func _turn_swords() -> void:
	var burning := 1.0 - clampf(_fuse / _fuse_time, 0.0, 1.0) if _set_off else 0.0
	var drawn := 1.0 - clampf(_arm / _arm_time, 0.0, 1.0)
	var settled := smoothstep(0.0, 0.35, burning)
	var driven := smoothstep(0.7, 1.0, burning)
	for i in POINTS:
		var angle := TAU * i / POINTS + (_turn if not _set_off else 0.0) * (1.0 - settled)
		var out := Vector3.BACK.rotated(Vector3.UP, angle)
		var height := SWORDS_HIGH + 0.18 * sin(_turn * 3.0 + i * 1.7) + 1.3 * settled - (2.6 + SWORDS_HIGH) * driven * driven
		# Lying along the circle while they turn, on their points when they fall.
		var lying := Basis(out, PI * 0.5)
		var stance := lying.slerp(Basis(out, PI), settled) * Basis(Vector3.UP, angle)
		var size := maxf(drawn, 0.01)
		_swords.multimesh.set_instance_transform(i, Transform3D(stance.scaled(Vector3(0.75, 1.15, 0.75) * size),
				_area.origin + out * _area.reach * POINTS_AT + Vector3.UP * height))


## Violet cracks run from its middle to the points, where power is drawn together.
func _crack_open() -> void:
	var starts: Array = []
	for i in POINTS:
		var out := (_point(i) - _area.origin).normalized()
		starts.append([_area.origin + out * 0.5, out, _area.reach * POINTS_AT - 0.5])
		AbyssSparks.gather(get_parent(), _point(i) + Vector3.UP * 0.3, 1.3, _fuse_time * 0.85, 7, fx_look)
	AbyssRupture.from_places(get_parent(), starts, fx_look, 0.55).smoulder(_fuse_time + 0.2)


## The ground gives way at the points, one just after the other, and stone blades come up through it.
func _break_out() -> void:
	var starts: Array = []
	for i in POINTS:
		var out := (_point(i) - _area.origin).normalized()
		for turn: float in [-0.9, 0.0, 0.9]:
			starts.append([_point(i), out.rotated(Vector3.UP, turn), _area.reach * 0.26])
	var ground := AbyssRupture.from_places(get_parent(), starts, fx_look, strength).with_stones(16, 18)
	for i in POINTS:
		var out := (_point(i) - _area.origin).normalized()
		ground.with_cluster(_point(i), Vector3.UP + out * 0.45, CRYSTAL_TALL * randf_range(0.85, 1.15), 0.05 + 0.02 * (i % 4))
	for i in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 3.0 + 0.4)
		ground.with_cluster(_area.origin + out * _area.reach * 0.3, Vector3.UP + out * 0.3, CRYSTAL_TALL * 0.75, 0.0)
	ground.with_embers(26, 9).smoulder(1.0)
	AbyssShock.roll(get_parent(), _area.origin + Vector3.UP * 0.05, _area.reach, fx_look, 0.9, 0.4)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.CHIP, _area.origin + Vector3.UP * 0.6, Vector3.UP, 26, fx_look, 11.0, 70.0, _area.reach * 0.6)
#endregion


## Taken away with its fuse lit, it takes its warning along.
func _exit_tree() -> void:
	if _set_off:
		_area.unmark()
