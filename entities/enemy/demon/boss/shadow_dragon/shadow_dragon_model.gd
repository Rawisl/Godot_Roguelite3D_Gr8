class_name ShadowDragonModel
extends DemonBossModel
## The Shadow Dragon: a long lean body whose tail (children named Coil...) winds behind it, and two red eyes that show in
## the dark as well. It comes apart as it melts into the ground. Under a false copy it moves the same but has no eyes.

const OWN_POSES := {
	&"bite": {"Head": [Vector3(-34, 0, 0), Vector3(28, 0, 0)], "Jaw": [Vector3(40, 0, 0), Vector3(2, 0, 0)],
			"Neck": [Vector3(-30, 0, 0), Vector3(38, 0, 0)], "Body": [Vector3(-6, 0, 0), Vector3(6, 0, 0)]},
	&"breath": {"Head": [Vector3(-30, 0, 0), Vector3(-6, 0, 0)], "Jaw": [Vector3(8, 0, 0), Vector3(44, 0, 0)],
			"Neck": [Vector3(-24, 0, 0), Vector3(26, 0, 0)]},
	&"howl": {"Head": [Vector3(24, 0, 0), Vector3(-50, 0, 0)], "Jaw": [Vector3(0, 0, 0), Vector3(46, 0, 0)],
			"Neck": [Vector3(20, 0, 0), Vector3(-16, 0, 0)], "WingL": [Vector3(0, 0, 14), Vector3(0, 0, -50)],
			"WingR": [Vector3(0, 0, -14), Vector3(0, 0, 50)]},
	&"plant": {"ArmL": [Vector3(-120, 0, -12), Vector3(-20, 0, -8)], "ArmR": [Vector3(-120, 0, 12), Vector3(-20, 0, 8)],
			"Body": [Vector3(-20, 0, 0), Vector3(10, 0, 0)], "Head": [Vector3(14, 0, 0), Vector3(20, 0, 0)]},
	&"rake": {"ArmR": [Vector3(-140, 0, -20), Vector3(-10, 0, 30)], "Body": [Vector3(-12, 16, 0), Vector3(8, -18, 0)],
			"Head": [Vector3(-10, 0, 0), Vector3(14, 0, 0)]},
	&"dash": {"Neck": [Vector3(18, 0, 0), Vector3(44, 0, 0)], "Head": [Vector3(-14, 0, 0), Vector3(-34, 0, 0)],
			"ArmL": [Vector3(20, 0, 0), Vector3(70, 0, 0)], "ArmR": [Vector3(20, 0, 0), Vector3(70, 0, 0)],
			"Body": [Vector3(8, 0, 0), Vector3(4, 0, 0)]},
	&"melt": {"Neck": [Vector3(46, 0, 0), Vector3(0, 0, 0)], "Head": [Vector3(20, 0, 0), Vector3(-30, 0, 0)],
			"WingL": [Vector3(0, 0, -30), Vector3(0, 0, -50)], "WingR": [Vector3(0, 0, 30), Vector3(0, 0, 50)]},
}

## Open wings for this one.
const WIDE_POSE := &"howl"
const MELT_POSE := &"melt"
## Parts that go as it melts, from the end of the tail on, and how far it is wound up by then.
const MELTS: Dictionary[String, float] = {"Coil3": 0.25, "Coil2": 0.42, "Coil1": 0.6, "Tail": 0.78}
## The glow on the spines, and the duller one of a false copy.
const SPINE := preload("res://art/materials/demon_magic.tres")
const DOUBLE_SPINE := preload("res://art/materials/shadow_dragon_double_spine.tres")

@export var coil_deg: float = 16.0
@export var coil_speed: float = 2.6
@export var fin_sway_deg: float = 7.0

var _double: ShadowDouble
var _coils: Array[Node] = []
var _melting: Dictionary[Node3D, float] = {}
var _neck: Node3D
var _neck_rest := Transform3D.IDENTITY


func _ready() -> void:
	super()
	var node := get_parent()
	while node != null and not node is ShadowDouble:
		node = node.get_parent()
	_double = node as ShadowDouble
	_coils = find_children("Coil*", "Node3D", true, false)
	show_part("Loose", false)
	for part in MELTS:
		var found := find_child(part) as Node3D
		if found != null:
			_melting[found] = MELTS[part]
	if _double != null:
		_dull_spines()
	_neck = find_child("Neck") as Node3D
	if _neck != null:
		_neck_rest = _neck.transform
		_turn["Neck"] = Vector3.ZERO
	var eyes := find_child("Eyes") as Node3D
	if eyes == null:
		return
	# The dark leaves them alone, whether they are there or not.
	eyes.add_to_group(DarkVeil.SHOWN_GROUP)
	eyes.visible = _double == null


func _dull_spines() -> void:
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i) == SPINE:
				part.set_surface_override_material(i, DOUBLE_SPINE)


func own_poses() -> Dictionary:
	return OWN_POSES


func _process(delta: float) -> void:
	if _double != null:
		if _double.is_dead or TimeManager.is_paused:
			return
		_phase += _pace() * stride * delta
	super(delta)
	if TimeManager.is_paused or (_boss != null and _boss.is_dead):
		return
	if _boss != null:
		var posing := maxf(_boss.pose_wind, _boss.pose_blow) > 0.0
		open_wings(posing and _boss.pose == WIDE_POSE)
		show_part("Loose", posing and _boss.pose == MELT_POSE)
		for part in _melting:
			part.visible = _boss.pose != MELT_POSE or _boss.pose_wind < _melting[part]
	for i in _coils.size():
		(_coils[i] as Node3D).rotation.y = deg_to_rad(coil_deg) * sin(_clock * coil_speed - (i + 1) * 0.9)
	if _neck != null:
		var wanted: Vector3 = _wanted_turns().get("Neck", Vector3.ZERO)
		wanted.y += 5.0 * sin(_clock * 1.3)
		_turn["Neck"] = _turn["Neck"].lerp(wanted, minf(1.0, delta * follow))
		_neck.transform = Transform3D(_neck_rest.basis * Basis.from_euler(_turn["Neck"] * (PI / 180.0)), _neck_rest.origin)


func _wanted_turns() -> Dictionary:
	var turns := _bite_turns() if _double != null else super()
	var step := sin(_phase) * leg_swing_deg * clampf(_pace() / 2.0, 0.0, 1.0)
	_add(turns, "ArmL", Vector3(-step, 0, 0))
	_add(turns, "ArmR", Vector3(step, 0, 0))
	if _double != null:
		_add(turns, "LegL", Vector3(step, 0, 0))
		_add(turns, "LegR", Vector3(-step, 0, 0))
	var sway := sin(_clock * 2.1) * fin_sway_deg
	_add(turns, "WingL", Vector3(0, 0, sway))
	_add(turns, "WingR", Vector3(0, 0, -sway))
	return turns


func _bite_turns() -> Dictionary:
	var turns := {}
	for part: String in OWN_POSES[&"bite"]:
		var ends: Array = OWN_POSES[&"bite"][part]
		turns[part] = (ends[1] as Vector3) * _double.pose_blow if _double.pose_blow > 0.0 else (ends[0] as Vector3) * _double.pose_wind
	return turns


## Metres a second its body walks at.
func _pace() -> float:
	var body: CharacterBody3D = _double if _double != null else _boss
	return Vector2(body.velocity.x, body.velocity.z).length() if body != null else 0.0


static func _add(turns: Dictionary, part: String, turn: Vector3) -> void:
	var now: Vector3 = turns.get(part, Vector3.ZERO)
	turns[part] = now + turn
