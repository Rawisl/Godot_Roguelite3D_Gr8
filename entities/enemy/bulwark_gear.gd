class_name BulwarkGear
extends RefCounted
## What a Bulwark wears: the look of its style (BossLooks: the Gatebreaker with his hammer, the Iron
## Wall with his gate, the Butcher with his axe), what happens to the gate and the axe when the armour
## breaks, and the Enrage glow. Visuals only; the rules are in Bulwark.

const AXE: PackedScene = preload("res://contents/assets/characters/enemy and boss/assets/gltf/Skeleton_Golem_Axe_Large.gltf")
const AXE_SCALE := 1.2
const AXE_LEAN := -0.45
## How far along the stake his fist holds it, and its size against one standing in the field.
const STAKE_GRIP := 0.9
const STAKE_HELD_SCALE := 1.3
## Enrage: the bright red kept for a boss that has lost its temper.
const RAGE_GLOW := Color(1.0, 0.07, 0.02)
const RAGE_GLOW_ENERGY := 0.22
const RAGE_EYE_ENERGY := 3.0
## The whirl: a pale gold body, so it reads as untouchable.
const SPIN_GLOW := Color(1.0, 0.8, 0.35)
const SPIN_GLOW_ENERGY := 0.5
const SHARDS := 5
const SHARD_TIME := 0.8
const THROW_TIME := 0.7
## The lost axe standing in the ground: its lean, how far its head is from the grip and how much of
## it goes under (model metres).
const STUCK_TILT := 0.35
const AXE_HEAD := 2.47
const AXE_BURIED := 0.6

var _skeleton: Skeleton3D
var _mace: BoneAttachment3D
var _held: BoneAttachment3D
## The hammer of the first style, in the mace's place.
var _hammer: BoneAttachment3D
## Own copies, so another boss does not glow with this one: body, eyes and decorations.
var _material: ShaderMaterial
var _eyes: ShaderMaterial
var _paint: ShaderMaterial
var _worn: Array[Node] = []
var _style: int = 0
var _flying_axe: Node3D
## The axe he lost at the break. It stays in the field, to stand where he calls it.
var _lost_axe: Node3D
## Its flight from his hand, while that lasts.
var _axe_fall: Tween
## The Gatebreaker's stakes that come off his back, and the one in his left hand.
var _stakes: Array[Node] = []
var _stake_held: BoneAttachment3D
var _enraged := false


func _init(model: Node3D) -> void:
	if model == null:
		return
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	_skeleton = skeletons[0] as Skeleton3D
	for child in _skeleton.get_children():
		var attachment := child as BoneAttachment3D
		if attachment != null and attachment.bone_name == "handslot.r":
			_mace = attachment


## Puts on the look and the weapons of a style, whatever was worn before.
func wear(style: int) -> void:
	if _skeleton == null:
		return
	_style = style
	drop_lost_axe()
	_held = _drop(_held)
	_hammer = _drop(_hammer)
	_stake_held = _drop(_stake_held)
	BossLooks.take_off(_worn)
	var look := BossLooks.BULWARKS[clampi(style, 0, BossLooks.BULWARKS.size() - 1)]
	_material = BossLooks.material(look).duplicate() as ShaderMaterial
	_paint = BossLooks.material(look, "_parts").duplicate() as ShaderMaterial
	_eyes = BossLooks.material(look).duplicate() as ShaderMaterial
	_eyes.set_shader_parameter(&"albedo_color", Color.BLACK)
	_eyes.set_shader_parameter(&"glow", BossLooks.EYES[look])
	_eyes.set_shader_parameter(&"glow_energy", 1.0)
	if _mace != null:
		_mace.visible = style == Bulwark.Style.SHIELD
	match style:
		Bulwark.Style.SHIELD:
			_held = _attach("handslot.l", _weapon())
		Bulwark.Style.BUTCHER:
			var axe := _axe(AXE_SCALE)
			# Its great blade leads the swing; the pack has it lead with the hammer side. Leant back
			# in the fist, a slam buries half the blade instead of all of it.
			axe.rotation = Vector3(0.0, PI, AXE_LEAN)
			_held = _attach("handslot.r", axe)
		_:
			_hammer = _attach("handslot.r", _weapon())
	for node in _skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.material_override != _paint:
			mesh.material_override = _eyes if String(mesh.name).ends_with("Eyes") else _material
	(_skeleton.get_parent() as Node3D).scale = BossLooks.SHAPE.get(look, Vector3.ONE)
	_worn = BossLooks.put_on(_skeleton, look, _paint)
	var parts := BossLooks.parts(look)
	_stakes = _worn.slice(parts.bones.size() - parts.loose, parts.bones.size())
	if _enraged:
		enrage()


func enrage() -> void:
	_enraged = true
	if _material == null:
		return
	for entry: Array in [[_material, RAGE_GLOW_ENERGY], [_paint, RAGE_GLOW_ENERGY], [_eyes, RAGE_EYE_ENERGY]]:
		var material := entry[0] as ShaderMaterial
		material.set_shader_parameter(&"glow", RAGE_GLOW)
		material.set_shader_parameter(&"glow_energy", entry[1])


## The body glows while the whirl keeps every hit out.
func set_spin_glow(on: bool) -> void:
	if _material == null:
		return
	var energy := SPIN_GLOW_ENERGY if on else (RAGE_GLOW_ENERGY if _enraged else 0.0)
	for material: ShaderMaterial in [_material, _paint]:
		material.set_shader_parameter(&"glow", SPIN_GLOW if on else RAGE_GLOW)
		material.set_shader_parameter(&"glow_energy", energy)


## Where the axe in the hand is.
func axe_at(boss: Node3D) -> Vector3:
	return _held.global_position if is_instance_valid(_held) else boss.global_position + Vector3.UP * 3.0


## Takes the axe out of the hand and puts a loose one in the air. Returns where it starts.
func launch_axe(boss: Node3D) -> Vector3:
	if not is_instance_valid(_held):
		return boss.global_position
	catch_axe()
	_held.visible = false
	var at := _held.global_position
	_flying_axe = _loose(boss.get_parent(), _axe(1.0), at, boss.global_basis.get_scale().x)
	return at


## The thrown axe at a point of its flight, turned about its own axis by spin.
func move_axe(at: Vector3, yaw: float, spin: float) -> void:
	if is_instance_valid(_flying_axe):
		var size := _flying_axe.scale
		_flying_axe.global_position = at
		_flying_axe.rotation = Vector3(PI * 0.5, yaw + spin, 0.0)
		_flying_axe.scale = size


## The axe is back in the hand, or the throw was cut short.
func catch_axe() -> void:
	if is_instance_valid(_flying_axe):
		_flying_axe.queue_free()
		if is_instance_valid(_held):
			_held.visible = true
	_flying_axe = null


## Leaves this many stakes on his back.
func show_stakes(count: int) -> void:
	for i in _stakes.size():
		(_stakes[i] as Node3D).visible = i < count


## Puts a stake in his left hand, its point down as it will fly.
func hold_stake() -> void:
	if _skeleton == null:
		return
	_stake_held = _drop(_stake_held)
	var stake := _weapon_piece()
	stake.position.y = -STAKE_GRIP
	stake.scale = Vector3.ONE * STAKE_HELD_SCALE
	_stake_held = _attach("handslot.l", stake)


## Takes the stake out of his hand. Returns where it was, or otherwise when he held none.
func drop_stake(otherwise := Vector3.ZERO) -> Vector3:
	if not is_instance_valid(_stake_held):
		return otherwise
	var at := _stake_held.global_position if _stake_held.is_inside_tree() else otherwise
	_stake_held = _drop(_stake_held)
	return at


func held_visible() -> bool:
	return is_instance_valid(_held) and _held.visible


## The armour broke: the gate bursts into planks, the axe is thrown away. quiet only takes the
## weapon off, for a boss that comes out already broken.
func break_off(boss: Node3D, quiet: bool = false) -> void:
	if not is_instance_valid(_held):
		return
	_held.visible = false
	if quiet or not boss.is_inside_tree():
		return
	var parent := boss.get_parent()
	var at := _held.global_position
	var forward := boss.global_basis.z.normalized()
	var side := boss.global_basis.x.normalized()
	var size := boss.global_basis.get_scale().x
	var floor_y := boss.global_position.y
	if _style == Bulwark.Style.SHIELD:
		for i in SHARDS:
			var angle := TAU * float(i) / float(SHARDS)
			var shard := _loose(parent, _weapon_piece(), at, size * 0.75)
			var land := at + (side * cos(angle) + forward * (sin(angle) * 0.6 + 0.8)) * 2.4 * size
			land.y = floor_y + 0.1
			_fling(shard, at, land, 1.2 * size, Vector3(angle, TAU, PI * 0.5), SHARD_TIME, 0.6)
	elif _style == Bulwark.Style.BUTCHER:
		var from := take_lost_axe(boss)
		var land := boss.global_position + (side * 1.0 + forward * 0.35) * 4.0 * size
		land.y = floor_y
		var axe := _lost_axe
		var yaw := boss.global_rotation.y
		_axe_fall = axe.create_tween()
		_axe_fall.tween_method(func(t: float) -> void:
			move_lost_axe(from.lerp(land + Vector3.UP, t) + Vector3.UP * sin(t * PI) * 2.5 * size, yaw, t * TAU * 2.0),
				0.0, 1.0, THROW_TIME)
		_axe_fall.tween_callback(stick_axe.bind(land, yaw))


## The lost axe, made in his hand's place when he has none lying about. Returns where it is.
func take_lost_axe(boss: Node3D) -> Vector3:
	if not is_instance_valid(_lost_axe):
		var at := _held.global_position if is_instance_valid(_held) else boss.global_position + Vector3.UP * 2.0
		_lost_axe = _loose(boss.get_parent(), _axe(1.0), at, boss.global_basis.get_scale().x * AXE_SCALE)
	# Still in the air from the break: it goes from where it is.
	_stop_fall()
	return _lost_axe.global_position


func _stop_fall() -> void:
	if _axe_fall != null and _axe_fall.is_valid():
		_axe_fall.kill()
	_axe_fall = null


## The lost axe at a point of its flight, turned about its own axis by spin.
func move_lost_axe(at: Vector3, yaw: float, spin: float) -> void:
	if is_instance_valid(_lost_axe):
		var size := _lost_axe.scale
		_lost_axe.global_position = at
		_lost_axe.rotation = Vector3(PI * 0.5, yaw + spin, 0.0)
		_lost_axe.scale = size


## Drives the lost axe into the ground at at, head first.
func stick_axe(at: Vector3, yaw: float) -> void:
	if not is_instance_valid(_lost_axe):
		return
	var size := _lost_axe.scale.x
	var lean := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, STUCK_TILT) * Basis(Vector3.BACK, PI)
	_lost_axe.global_transform = Transform3D(lean.scaled(Vector3.ONE * size),
			at - lean * Vector3.UP * (AXE_HEAD - AXE_BURIED) * size)


## Where the lost axe is, or INF with none in the field.
func lost_axe_at() -> Vector3:
	return _lost_axe.global_position if is_instance_valid(_lost_axe) else Vector3.INF


func drop_lost_axe() -> void:
	_stop_fall()
	if is_instance_valid(_lost_axe):
		_lost_axe.queue_free()
	_lost_axe = null


func _weapon_piece() -> Node3D:
	return BossLooks.piece(BossLooks.parts(BossLooks.BULWARKS[_style]).weapon_piece, _paint)


func _weapon() -> Node3D:
	return BossLooks.piece(BossLooks.parts(BossLooks.BULWARKS[_style]).weapon, _paint)


## The pack's great axe in the body's own colours.
func _axe(size: float) -> Node3D:
	var axe := AXE.instantiate() as Node3D
	axe.scale = Vector3.ONE * size
	for node in axe.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = _material
	return axe


func _attach(bone: String, item: Node3D) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	_skeleton.add_child(attachment)
	attachment.add_child(item)
	return attachment


func _drop(attachment: BoneAttachment3D) -> BoneAttachment3D:
	if is_instance_valid(attachment):
		_skeleton.remove_child(attachment)
		attachment.queue_free()
	return null


func _loose(parent: Node, item: Node3D, at: Vector3, size: float) -> Node3D:
	parent.add_child(item)
	item.global_position = at
	# The shards and the thrown axe are far smaller than the weapon in hand reads at this scale.
	item.scale = Vector3.ONE * size
	return item


## Flies an item along an arc to the ground, lets it lie, sinks it away and frees it.
func _fling(item: Node3D, from: Vector3, to: Vector3, height: float, spin: Vector3, time: float, lie: float) -> void:
	var tween := item.create_tween()
	tween.tween_method(func(t: float) -> void:
		item.global_position = from.lerp(to, t) + Vector3.UP * sin(t * PI) * height
		item.rotation = spin * t, 0.0, 1.0, time)
	tween.tween_interval(lie)
	tween.tween_property(item, ^"position:y", to.y - 1.5, 0.6)
	tween.tween_callback(item.queue_free)
