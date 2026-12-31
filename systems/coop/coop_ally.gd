class_name CoopAlly
extends Node3D
## Another player as this machine shows it: the fox in that player's colour, a name and a dashed ring.
## It is not in the group "commander", so the camera, the HUD and the effects keep to the local one.

const MODEL := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const COMBO_LIBRARY := preload("res://contents/assets/characters/fox_commander/animations/fox_combo7_low_windup.res")
## Fur of each player, by slot; the first keeps the fox as it is.
const FUR: Array[Material] = [null, preload("res://contents/assets/characters/fox_commander/fox_material_blue.tres"),
	preload("res://contents/assets/characters/fox_commander/fox_material_violet.tres"),
	preload("res://contents/assets/characters/fox_commander/fox_material_white.tres"),
	preload("res://contents/assets/characters/fox_commander/fox_material_green.tres")]
const RING := preload("res://art/materials/coop_ally_ring.tres")
const BODY_MESH := "model_low_25"
const NAME_HEIGHT := 2.5
const RING_RADIUS := 0.75
const RING_WIDTH := 0.08
const RING_DASHES := 10

var slot := 0
var player_name := ""
var hp := 1
var max_hp := 1
var is_away := false
var is_dead := false
## Their dodge is over and recharging.
var is_recovering := false
## What skills and their effects ask of a caster.
var velocity := Vector3.ZERO
var aim_point := Vector3.ZERO
var yaw := 0.0
var aim_dir: Vector3:
	get:
		var way := aim_point - global_position
		way.y = 0.0
		return way.normalized() if way.length_squared() > 0.01 else model_facing()
var skill_runner: SkillRunner:
	get: return fx.runner
var fx := CoopAllyFx.new()
var _model: Node3D
var _player: AnimationPlayer
var _clips: PackedStringArray = []
var _label := Label3D.new()
var _ring := MeshInstance3D.new()


func _init() -> void:
	add_to_group(SkillActor.SHOWN)


func setup(p_slot: int, p_name: String) -> void:
	slot = p_slot
	player_name = p_name
	_model = MODEL.instantiate() as Node3D
	# Mirror Fox and Phantom Echo copy the model by this name.
	_model.name = "CommanderModel"
	add_child(_model)
	paint(_model, slot)
	_player = _model.find_child("FoxAnimationPlayer", true, false) as AnimationPlayer
	# The commander adds the same library to its own player, so both lists of clips match.
	if not _player.has_animation_library(&""):
		_player.add_animation_library(&"", COMBO_LIBRARY)
	# Like the commander's own: only the swings turn the root bone, and without this the next clip keeps
	# that turn, so the fox runs lying on its side.
	_player.deterministic = true
	_clips = CoopPuppet.clip_names(_player)
	_label.text = player_name
	_label.position.y = NAME_HEIGHT
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 40
	_label.outline_size = 10
	_label.pixel_size = 0.007
	add_child(_label)
	_ring.mesh = dashed_ring()
	_ring.material_override = RING
	_ring.position.y = 0.06
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	add_child(fx)
	fx.setup(self, _player)


## Gives a fox model the fur of a slot.
static func paint(model: Node, p_slot: int) -> void:
	var body := model.find_child(BODY_MESH, true, false) as MeshInstance3D
	if body != null and p_slot < FUR.size() and FUR[p_slot] != null:
		body.material_override = FUR[p_slot]


## A line over the name: a call, or the skill just cast. Empty for none.
func say(text: String, color: Color) -> void:
	_label.text = player_name if text == "" else "%s\n%s" % [text, player_name]
	_label.modulate = color if text != "" else Color.WHITE


## Called by SkillRunner for a cast of this fox.
func show_cast_fx(skill_id: StringName, level: int, origin: Vector3, radius: float) -> void:
	fx.show_cast_fx(skill_id, level, origin, radius)


## A passive card colours the swing just started, as on the commander.
func tint_swing(color: Color) -> void:
	fx.tint_swing(color)


func model_facing() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func show_pose(pos: Vector3, p_yaw: float, pose: Dictionary) -> void:
	global_position = pos
	yaw = p_yaw
	velocity = pose["velocity"]
	aim_point = pose["aim"]
	aim_point.y = pos.y
	_model.rotation.y = yaw
	# In a leaping skill the model leaves the body.
	_model.position = pose["lift"]
	var was_up := not is_dead and not is_away
	hp = pose["hp"]
	max_hp = pose["max_hp"]
	is_away = int(pose["flags"]) & CoopProtocol.HERO_AWAY != 0
	is_dead = int(pose["flags"]) & CoopProtocol.HERO_DEAD != 0
	is_recovering = int(pose["flags"]) & CoopProtocol.HERO_RECOVERING != 0
	visible = not is_away
	_ring.visible = not is_dead
	CoopPuppet.show_clip(_player, _clips, pose["clip"], pose["phase"])
	if was_up and (is_dead or is_away):
		fx.drop_carried(is_dead)
	fx.follow(StringName(_player.assigned_animation), int(pose["flags"]) & CoopProtocol.HERO_DODGING != 0,
			CoopProtocol.WEAPONS[pose["weapon"]] if int(pose["weapon"]) < CoopProtocol.WEAPONS.size() else &"sword_base")


static func dashed_ring() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 4
	for dash in RING_DASHES:
		for step in steps:
			var from := TAU * (dash + 0.6 * step / steps) / RING_DASHES
			var to := TAU * (dash + 0.6 * (step + 1) / steps) / RING_DASHES
			var corners: Array[Vector3] = []
			for angle: float in [from, to]:
				for radius: float in [RING_RADIUS - RING_WIDTH, RING_RADIUS]:
					corners.append(Vector3(cos(angle), 0.0, sin(angle)) * radius)
			for i: int in [0, 1, 2, 2, 1, 3]:
				tool.add_vertex(corners[i])
	return tool.commit()
