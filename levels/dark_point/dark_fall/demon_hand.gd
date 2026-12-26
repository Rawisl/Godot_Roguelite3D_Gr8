class_name DemonHand
extends Node3D
## The giant demon hand of DarkFall. The origin is the wrist: the arm goes down from it, the palm looks at +Z and the
## fingers point up. A pose is a dictionary of angles in degrees, see POSES; mix() goes from one to another.
## The model is made by tools/dark_fall_test/make_demon_hand.py.

const MODEL := preload("res://levels/dark_point/dark_fall/hand/demon_hand.glb")
const SHADER := preload("res://art/shaders/demon_hand.gdshader")
const CRACKS := preload("res://levels/dark_point/dark_fall/hand/demon_hand_cracks.png")
const JOINTS: Array[String] = ["A", "B", "C"]
## wrist: how far the palm bends to its inner side. fan: the fingers apart, times how they were modelled.
## fingers: the three joints of each, from the first finger to the little one. thumb: its three joints.
const POSES: Dictionary[StringName, Dictionary] = {
	&"open": {"wrist": -14.0, "fan": 2.1, "fingers": [[-8, 14, 12], [-14, 10, 10], [-10, 14, 12], [-4, 20, 16]], "thumb": [-18, 8, 10]},
	&"claw": {"wrist": 22.0, "fan": 1.9, "fingers": [[8, 48, 40], [2, 50, 42], [6, 50, 42], [14, 52, 44]], "thumb": [-6, 26, 30]},
	&"grip": {"wrist": 30.0, "fan": 0.8, "fingers": [[42, 52, 34], [40, 54, 36], [44, 54, 36], [50, 56, 40]], "thumb": [22, 34, 34]},
	&"press": {"wrist": 6.0, "fan": 2.3, "fingers": [[-6, 26, 30], [-12, 24, 30], [-8, 26, 30], [0, 30, 32]], "thumb": [-20, 14, 24]},
	&"hold": {"wrist": 4.0, "fan": 4.6, "fingers": [[34, 50, 36], [50, 48, 34], [54, 46, 34], [40, 52, 40]], "thumb": [6, 30, 36]},
	&"fist": {"wrist": 20.0, "fan": 0.3, "fingers": [[78, 88, 58], [78, 90, 60], [80, 90, 60], [82, 90, 60]], "thumb": [38, 44, 46]},
}

var material: ShaderMaterial
var heat := 1.0:
	set(value):
		heat = value
		material.set_shader_parameter(&"heat", value)

var _nodes: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Basis] = {}


func _init() -> void:
	material = ShaderMaterial.new()
	material.shader = SHADER
	# Over the flash of the crystal in it, which it stands black against.
	material.render_priority = 18
	material.set_shader_parameter(&"cracks", CRACKS)
	var model := MODEL.instantiate()
	add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false) + ([model] if model is MeshInstance3D else []):
		var part := node as MeshInstance3D
		part.material_override = material
		_nodes[String(part.name)] = part
		_rest[String(part.name)] = part.basis
	take(POSES[&"open"])


## An even way from one pose to another.
static func mix(from: Dictionary, to: Dictionary, share: float) -> Dictionary:
	var fingers := []
	for i in 4:
		fingers.append(_mixed(from.fingers[i], to.fingers[i], share))
	return {"wrist": lerpf(from.wrist, to.wrist, share), "fan": lerpf(from.fan, to.fan, share),
			"fingers": fingers, "thumb": _mixed(from.thumb, to.thumb, share)}


static func _mixed(from: Array, to: Array, share: float) -> Array:
	var angles := []
	for k in 3:
		angles.append(lerpf(from[k], to[k], share))
	return angles


func take(pose: Dictionary) -> void:
	_turn("Palm", pose.wrist)
	for i in 4:
		for k in 3:
			_turn("Finger%d%s" % [i + 1, JOINTS[k]], pose.fingers[i][k], pose.fan if k == 0 else 1.0)
	for k in 3:
		_turn("Thumb" + JOINTS[k], pose.thumb[k])


func _turn(part: String, degrees: float, fan := 1.0) -> void:
	var rest := _rest[part]
	if fan != 1.0:
		rest = Basis.from_euler(rest.get_euler() * Vector3(1.0, 1.0, fan))
	_nodes[part].basis = rest * Basis(Vector3.RIGHT, deg_to_rad(degrees))
