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
## Rings of blades its blast throws up: [how many, how far out as a share of its reach, metres tall, how far they lean out].
const RINGS: Array[Array] = [[5, 0.2, 3.1, 0.2], [11, 0.52, 2.4, 0.38], [20, 0.88, 1.7, 0.6]]
## Seconds from one ring to the next, and that they stand before they break.
const RING_GAP := 0.07
const STAND_TIME := 0.62

## The colours of its blast: its own, unlike the cuts of its layer.
@export var fx_look: DemonFxLook
## Radians a second its sign turns.
@export var turn_speed: float = 0.5
## How heavy the blast looks (AbyssRupture).
@export var strength: float = 1.0

var _strike: DemonStrike
var _layer: DemonBoss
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
	CoopMode.repeat(self, &"lay", [layer, m, numbers])
	position.y = 0.05
	scale = Vector3(m.size * 2.0, 1.0, m.size * 2.0)
	_area = DemonArea.circle(position * Vector3(1.0, 0.0, 1.0), m.size)
	_strike = layer.strike_of(m.power)
	_strike.push = m.push
	_layer = layer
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
	elif _arm <= 0.0 and not CoopMode.is_client() and _is_stepped_on():
		go_off()


func go_off() -> void:
	CoopMode.repeat(self, &"go_off", [])
	_set_off = true
	# The warning and the sound of the server's own reach the players by themselves.
	if not CoopMode.is_client():
		_area.mark(_fuse)
	_draw_in()


## Draws itself while it arms, steady once it can be set off, bright as its fuse burns.
func _show(delta: float) -> void:
	_turn += delta * turn_speed * (6.0 if _set_off else 1.0)
	ShaderParams.set_param(self, &"turn", _turn)
	ShaderParams.set_param(self, &"drawn", 1.0 - clampf(_arm / _arm_time, 0.0, 1.0))
	ShaderParams.set_param(self, &"lit", 1.0 - clampf(_fuse / _fuse_time, 0.0, 1.0) if _set_off else 0.0)
	_turn_swords()


func _is_stepped_on() -> bool:
	var ground := DemonArea.circle(_area.origin, _trigger)
	return Heroes.all(get_tree()).any(func(hero: Node3D) -> bool: return ground.touches(hero.global_position, 0.0))


func _blow_up() -> void:
	var before := Heroes.hp_of_all(get_tree())
	_strike.land_in(get_tree(), _area)
	if is_instance_valid(_layer):
		_layer.feel(&"backstep_trap", not Heroes.wounded_since(before).is_empty(), global_position)
	_strike = null
	_set_off = false
	_break_out()
	if not CoopMode.is_client():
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


## Power is drawn out of the ground to the points and on to the middle, faster and faster.
func _draw_in() -> void:
	for i in POINTS:
		AbyssSparks.gather(get_parent(), _point(i) + Vector3.UP * 0.3, 1.4, _fuse_time * 0.8, 6, fx_look)
	AbyssSparks.gather(get_parent(), _area.origin + Vector3.UP * 0.8, _area.reach * 0.8, _fuse_time, 26, fx_look)


## Blades of violet stone burst up in rings from the middle to its edge, one ring after the other, round a pillar of fire,
## stand a moment and fly to pieces.
func _break_out() -> void:
	var look := fx_look
	var middle := _area.origin
	AbyssFire.rise(get_parent(), middle, 7.0, 1.9, look, 0.75)
	var points := PackedVector3Array([middle])
	for i in 11:
		points.append(middle + Vector3.BACK.rotated(Vector3.UP, i * 2.4) * _area.reach * sqrt((i + 1) / 12.0) * 0.9)
	var ground := AbyssRupture.loose(get_parent(), points, Vector3.BACK, look, strength).with_stones(0, 26)
	for ring in RINGS.size():
		var count: int = RINGS[ring][0]
		var far: float = _area.reach * RINGS[ring][1]
		for i in count:
			var out := Vector3.BACK.rotated(Vector3.UP, TAU * (i + 0.5 * (ring % 2) + randf_range(-0.15, 0.15)) / count)
			ground.with_blade(middle + out * far * randf_range(0.94, 1.04), Vector3.UP + out * (RINGS[ring][3] as float), (RINGS[ring][2] as float) * randf_range(0.8, 1.2),
					RING_GAP * ring + randf_range(0.0, 0.03))
	ground.shattering(STAND_TIME).smoulder(0.8)
	for i in 6:
		var out := Vector3.BACK.rotated(Vector3.UP, TAU * i / 6.0 + 0.3)
		AbyssFire.rise(get_parent(), middle + out * _area.reach * 0.62, 2.4, 0.8, look, 0.55)
	AbyssShock.roll(get_parent(), middle + Vector3.UP * 0.05, _area.reach, look, 1.0, 0.35)
	AbyssFlash.light(get_parent(), middle + Vector3.UP * 2.0, look, 14.0, 7.0, 0.5)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.EMBER, middle + Vector3.UP * 0.5, Vector3.UP, 30, look, 15.0, 65.0, 1.0)
	AbyssSparks.throw(get_parent(), AbyssSparks.Kind.SMOKE, middle + Vector3.UP * 0.4, Vector3.UP, 12, look, 4.0, 80.0, _area.reach * 0.6)
#endregion


## Taken away with its fuse lit, it takes its warning along.
func _exit_tree() -> void:
	if _set_off and not CoopMode.is_client():
		_area.unmark()
