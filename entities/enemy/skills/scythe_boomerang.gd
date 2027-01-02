extends Node3D
## The Undead's thrown scythe: it flies flat and spinning straight out past where the commander stood
## and straight back to its thrower. It cuts the commander once on the way out and once on the way
## back, outlives its thrower and frees itself at the end.

const TRAIL_MATERIAL := preload("res://art/materials/enemy_scythe_trail.tres")

## Height the blade flies at.
@export var flight_height := 1.0
## Turns a second of the flying scythe.
@export var spin_rate := 3.0

var damage := 0
var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
var speed := 9.0
var hit_radius := 0.8
var done := false

var _source: WeakRef
var _from := Vector3.ZERO
var _to := Vector3.ZERO
## Where the thrower was last seen standing: the blade comes back there.
var _hand := Vector3.ZERO
var _leg_seconds := 1.0
var _progress := 0.0
## Whom the blade has cut on the way out and on the way back.
var _cut_out: Array[Node3D] = []
var _cut_back: Array[Node3D] = []
## Those the blade is still in after it cut them: turning at the far end, it does not cut them again.
var _in_hero: Array[Node3D] = []
var _for_ally := false
## Id of the unit behind it, which may be gone by the time it hits.
var _unit_id: StringName = &""
var _spinner: Node3D


func _ready() -> void:
	add_to_group(&"enemy_skill_object")


func launch(source: Node3D, from: Vector3, to: Vector3, scythe: Node3D) -> void:
	CoopMode.repeat(self, &"launch", [source, from, to, scythe])
	_source = weakref(source)
	_for_ally = BattleSide.is_ally(source)
	_unit_id = DamageInfo.enemy_id_of(source)
	_from = from
	_to = to
	_hand = from
	_leg_seconds = maxf(Vector2(to.x - from.x, to.z - from.z).length() / maxf(speed, 0.1), 0.05)
	_spinner = Node3D.new()
	add_child(_spinner)
	if scythe != null:
		_add_scythe_copy(scythe)
		# On a player's machine nobody else takes it out of the thrower's hand.
		if CoopMode.is_client():
			scythe.hide()
			tree_exiting.connect(func() -> void:
				if is_instance_valid(scythe):
					scythe.show())
	var trail := MeshInstance3D.new()
	trail.mesh = _band(hit_radius, hit_radius * 0.45, PI * 1.3)
	trail.material_override = TRAIL_MATERIAL
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spinner.add_child(trail)
	global_position = from + Vector3.UP * flight_height


## The scythe off the model, laid flat with its middle on the spin axis.
func _add_scythe_copy(scythe: Node3D) -> void:
	var copy := scythe.duplicate() as Node3D
	copy.visible = true
	var lay := Basis(Vector3.RIGHT, PI * 0.5).scaled(scythe.global_basis.get_scale())
	copy.transform = Transform3D(lay, Vector3.ZERO)
	_spinner.add_child(copy)
	for node in copy.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_overlay = null
	var meshes := copy.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		return
	var blade := meshes[0] as MeshInstance3D
	var middle := _spinner.global_transform.affine_inverse() * (blade.global_transform * blade.get_aabb().get_center())
	copy.position -= middle


## Where the blade is at progress: 0 in the hand, 1 at the far end, 2 back. Fast from the hand, slow to
## the far end, and gathering speed again on the way back.
func point_at(progress: float) -> Vector3:
	if progress <= 1.0:
		var left := 1.0 - progress
		return _from.lerp(_to, 1.0 - left * left)
	var back := progress - 1.0
	return _to.lerp(_hand, back * back)


## Seconds until the blade is back in the hand.
func seconds_left() -> float:
	return (2.0 - _progress) * _leg_seconds


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	if done or delta <= 0.0:
		return
	_follow_thrower()
	var turn := delta / _leg_seconds
	# Short steps, so a long frame cannot carry the blade past the commander. It is twice its average
	# speed at the hand.
	var steps := maxi(1, ceili(speed * 2.0 * delta / maxf(hit_radius * 0.5, 0.1)))
	for i in steps:
		_progress = minf(_progress + turn / steps, 2.0)
		var at := point_at(_progress)
		global_position = at + Vector3.UP * flight_height
		_cut(at)
		if _progress >= 2.0:
			_finish()
			return
	_spinner.rotate_y(TAU * spin_rate * delta)


func _follow_thrower() -> void:
	var source := _source.get_ref() as Node3D if _source != null else null
	if source == null or not source.is_inside_tree() or source.get(&"is_dead") == true \
			or source.get(&"is_reviving") == true:
		return
	_hand = Vector3(source.global_position.x, _from.y, source.global_position.z)


func _cut(at: Vector3) -> void:
	var source := _source.get_ref() as Node if _source != null else null
	var spent := _cut_back if _progress > 1.0 else _cut_out
	for foe in BattleSide.foes(get_tree(), _for_ally):
		var away := foe.global_position - at
		away.y = 0.0
		if away.length() > hit_radius:
			_in_hero.erase(foe)
			continue
		if foe in _in_hero or foe in spent:
			continue
		_in_hero.append(foe)
		# A dodge through the blade spends this half's cut too.
		spent.append(foe)
		SkillEnemy.hurt_commander(foe, damage, damage_type, source, 0.0, away, false, true, _unit_id)


func _finish() -> void:
	done = true
	queue_free()


func _exit_tree() -> void:
	done = true


## A flat arc of the given outer radius and width, sweep radians long.
static func _band(radius: float, width: float, sweep: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var steps := 48
	for i in steps + 1:
		var angle := sweep * i / steps
		var out := Vector3(cos(angle), 0.0, sin(angle))
		tool.add_vertex(out * radius)
		tool.add_vertex(out * maxf(radius - width, 0.0))
	return tool.commit()
