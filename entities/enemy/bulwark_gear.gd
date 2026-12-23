class_name BulwarkGear
extends RefCounted
## What a Bulwark wears: its red tint, the shield or the great axe of its style, what happens to
## them when the armour breaks, and the Enrage glow. Visuals only; the rules are in Bulwark.

const BASE_MATERIAL: ShaderMaterial = preload("res://contents/assets/characters/enemy and boss/textures/skeleton_material_A.tres")
const SHIELD: PackedScene = preload("res://contents/assets/characters/enemy and boss/assets/gltf/Skeleton_Shield_Large_A.gltf")
const AXE: PackedScene = preload("res://contents/assets/characters/enemy and boss/assets/gltf/Skeleton_Golem_Axe_Large.gltf")
## The skeleton shield is made for a man-sized skeleton; the Golem needs it this much bigger.
const SHIELD_SCALE := 2.3
## Cloth colour per style (Bulwark.Style order): armour and cloth turn dark red, bones stay.
const TINTS: Array[Color] = [Color(1.25, 0.36, 0.3), Color(1.05, 0.3, 0.3), Color(0.9, 0.19, 0.22)]
## Enrage: the bright red kept for a boss that has lost its temper.
const RAGE_GLOW := Color(1.0, 0.07, 0.02)
const RAGE_GLOW_ENERGY := 0.22
const RAGE_EYE_ENERGY := 3.0
## The whirl: a pale gold body, so it reads as untouchable.
const SPIN_GLOW := Color(1.0, 0.8, 0.35)
const SPIN_GLOW_ENERGY := 0.5
## The bubble around a boss that absorbs hits, and how long a hit lights it up.
const BUBBLE_MATERIAL := preload("res://art/materials/skill_shield_shell.tres")
const BUBBLE_RADIUS := 2.3
const BUBBLE_HEIGHT := 1.7
const BUBBLE_KICK := 1.12
const BUBBLE_KICK_TIME := 0.18
const SHARDS := 5
const SHARD_TIME := 0.8
const THROW_TIME := 0.7
const AXE_LIE_TIME := 3.0

var _skeleton: Skeleton3D
var _mace: BoneAttachment3D
var _held: BoneAttachment3D
var _material: ShaderMaterial
var _eyes: ShaderMaterial
var _style: int = 0
var _bubble: MeshInstance3D
var _flying_axe: Node3D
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
	_material = BASE_MATERIAL.duplicate() as ShaderMaterial
	_eyes = BASE_MATERIAL.duplicate() as ShaderMaterial


## Puts on the tint and the weapons of a style, whatever was worn before.
func wear(style: int) -> void:
	if _skeleton == null:
		return
	_style = style
	_drop_held()
	if _mace != null:
		_mace.visible = style != Bulwark.Style.BUTCHER
	match style:
		Bulwark.Style.SHIELD:
			_held = _attach("handslot.l", SHIELD, SHIELD_SCALE)
		Bulwark.Style.BUTCHER:
			_held = _attach("handslot.r", AXE, 1.0)
	var tint: Color = TINTS[clampi(style, 0, TINTS.size() - 1)]
	_material.set_shader_parameter(&"cloth_color", tint)
	for node in _skeleton.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.material_override = _eyes if String(mesh.name).ends_with("Eyes") else _material


func enrage() -> void:
	_enraged = true
	if _material == null:
		return
	for entry: Array in [[_material, RAGE_GLOW_ENERGY], [_eyes, RAGE_EYE_ENERGY]]:
		var material := entry[0] as ShaderMaterial
		material.set_shader_parameter(&"glow", RAGE_GLOW)
		material.set_shader_parameter(&"glow_energy", entry[1])


## The body glows while the whirl keeps every hit out.
func set_spin_glow(on: bool) -> void:
	if _material == null:
		return
	var energy := SPIN_GLOW_ENERGY if on else (RAGE_GLOW_ENERGY if _enraged else 0.0)
	_material.set_shader_parameter(&"glow", SPIN_GLOW if on else RAGE_GLOW)
	_material.set_shader_parameter(&"glow_energy", energy)


func show_bubble(boss: Node3D) -> void:
	hide_bubble()
	var sphere := SphereMesh.new()
	sphere.radius = BUBBLE_RADIUS
	sphere.height = BUBBLE_RADIUS * 2.0
	_bubble = MeshInstance3D.new()
	_bubble.mesh = sphere
	_bubble.material_override = BUBBLE_MATERIAL
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	_bubble.position.y = BUBBLE_HEIGHT
	boss.add_child(_bubble)


## A hit went into the bubble.
func kick_bubble() -> void:
	if not is_instance_valid(_bubble) or not _bubble.is_inside_tree():
		return
	_bubble.scale = Vector3.ONE * BUBBLE_KICK
	_bubble.create_tween().tween_property(_bubble, ^"scale", Vector3.ONE, BUBBLE_KICK_TIME)


func hide_bubble() -> void:
	if is_instance_valid(_bubble):
		_bubble.queue_free()
	_bubble = null


## Takes the axe out of the hand and puts a loose one in the air. Returns where it starts.
func launch_axe(boss: Node3D) -> Vector3:
	if not is_instance_valid(_held):
		return boss.global_position
	catch_axe()
	_held.visible = false
	var at := _held.global_position
	_flying_axe = _loose(boss.get_parent(), AXE, at, boss.global_basis.get_scale().x)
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


func held_visible() -> bool:
	return is_instance_valid(_held) and _held.visible


## The armour broke: the shield bursts into pieces, the axe is thrown away. quiet only takes the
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
			var shard := _loose(parent, SHIELD, at, size * 0.75)
			var land := at + (side * cos(angle) + forward * (sin(angle) * 0.6 + 0.8)) * 2.4 * size
			land.y = floor_y + 0.1
			_fling(shard, at, land, 1.2 * size, Vector3(angle, TAU, PI * 0.5), SHARD_TIME, 0.6)
	elif _style == Bulwark.Style.BUTCHER:
		var axe := _loose(parent, AXE, at, size * 0.75)
		var land := boss.global_position + (side * 1.0 + forward * 0.35) * 4.0 * size
		land.y = floor_y + 0.25
		_fling(axe, at, land, 2.5 * size, Vector3(PI * 0.5, TAU * 2.0, 0.0), THROW_TIME, AXE_LIE_TIME)


func _attach(bone: String, scene: PackedScene, size: float) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	_skeleton.add_child(attachment)
	var item := scene.instantiate() as Node3D
	item.scale = Vector3.ONE * size
	attachment.add_child(item)
	return attachment


func _drop_held() -> void:
	if is_instance_valid(_held):
		_held.get_parent().remove_child(_held)
		_held.queue_free()
	_held = null


func _loose(parent: Node, scene: PackedScene, at: Vector3, size: float) -> Node3D:
	var item := scene.instantiate() as Node3D
	parent.add_child(item)
	item.global_position = at
	# The shards and the thrown axe are far smaller than the weapon in hand reads at this scale.
	item.scale = Vector3.ONE * size
	for node in item.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_override = _material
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
