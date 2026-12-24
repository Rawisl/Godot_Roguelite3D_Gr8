class_name NecromancerLook
extends RefCounted
## What the Necromancer wears in each stage (BossLooks.NECROMANCERS): the Soul Caller with his staff
## and floating book, then the Underlord, taller, robed, his staff alight and souls round him. Both
## sets are made at once and shown in turn, so the change costs nothing mid-fight. Looks only.

const Staff := preload("res://entities/enemy/looks/upright_staff.gd")
const BOOK := preload("res://entities/enemy/looks/floating_book.gd")
## The Underlord stands this much taller.
const TALLER := 1.12
const SOULS := 3

## The look he has on.
var worn: StringName = &""

var _model: Node3D
var _skeleton: Skeleton3D
## Look -> the nodes only it shows.
var _sets: Dictionary = {}


func _init(model: Node3D) -> void:
	_model = model
	if model == null:
		return
	_skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	if _skeleton == null:
		return
	for look in BossLooks.NECROMANCERS:
		_sets[look] = _make(look)


func wear(look: StringName) -> void:
	if not _sets.has(look):
		return
	worn = look
	for name: StringName in _sets:
		for node: Node3D in _sets[name]:
			node.visible = name == look
	for mesh: MeshInstance3D in _skeleton.find_children("*", "MeshInstance3D", false, false):
		if String(mesh.name).ends_with("_Crown"):
			mesh.material_override = BossLooks.material(look, "_crown")
		else:
			mesh.material_override = BossLooks.material(look)
	(_skeleton.get_parent() as Node3D).scale = Vector3.ONE * (TALLER if look == &"underlord" else 1.0)


func _make(look: StringName) -> Array[Node]:
	var paint := BossLooks.material(look, "_parts")
	var worn := BossLooks.parts(look)
	var made := BossLooks.put_on(_skeleton, look, paint)
	var hand := BoneAttachment3D.new()
	hand.bone_name = "handslot.r"
	_skeleton.add_child(hand)
	var staff := Staff.new()
	staff.turn = worn.weapon_turn
	staff.skeleton = _skeleton
	hand.add_child(staff)
	staff.add_child(BossLooks.piece(worn.weapon, paint))
	made.append(hand)
	if look == &"underlord":
		var fire := SoulFire.flame()
		fire.position = worn.flame_at
		staff.add_child(fire)
		for k in SOULS:
			var soul := SoulFire.circling(float(k) / SOULS)
			_model.add_child(soul)
			made.append(soul)
	if worn.prop != null:
		var book := BOOK.new()
		book.rest = worn.prop_at
		book.add_child(BossLooks.piece(worn.prop, paint))
		_model.add_child(book)
		made.append(book)
	return made
