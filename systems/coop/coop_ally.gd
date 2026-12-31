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
## Most a clip is played faster than it was made to keep up with its marks: a swing of the greatsword runs near 3 times
## as fast, and marks that come unevenly ask for half as much again.
const MOST_SPEED := 8.0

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
## The place of the clip last told of, of the one it plays.
var _clip_phase := 0.0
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


## The numbers the effects of a sword ask of who holds it. Nothing is hurt by them here: the attack is the one
## DamageInfo reads of a caster that has none.
func get_attack() -> float:
	return DamageInfo.attack_of(null)


func get_sword_attack(_weapon: WeaponData) -> float:
	return get_attack()


func get_sword_dealt_mult() -> float:
	return 1.0


## A passive card colours the swing just started, as on the commander.
func tint_swing(color: Color) -> void:
	fx.tint_swing(color)


## A clip that does not loop keeps the pace of its owner's: it heads for the next mark at the speed that gets it there
## on time and never runs backwards, for the effects of a sword take that for a new swing. mark_phase is that mark as a
## share of the clip, negative when none is known, and mark_in the seconds until it. A loop is played as the units are.
func _run_clip(index: int, phase: float, mark_phase: float, mark_in: float) -> void:
	if index >= _clips.size():
		return
	var clip := _clips[index]
	var animation := _player.get_animation(clip)
	if animation.loop_mode != Animation.LOOP_NONE or animation.length <= 0.0:
		_player.speed_scale = 1.0
		CoopPuppet.show_clip(_player, _clips, index, phase)
		return
	var is_fresh := String(_player.assigned_animation) != clip
	# The same clip made again from its start.
	var is_again := not is_fresh and phase < _clip_phase - CoopPuppet.PHASE_SLACK
	_clip_phase = phase
	if is_fresh or is_again:
		_player.speed_scale = 1.0
		if is_again:
			_player.stop()
			fx.swing_again()
		_player.play(clip, CoopPuppet.CLIP_BLEND)
		if phase > CoopPuppet.PHASE_SLACK:
			_player.seek(phase * animation.length)
	elif not _player.is_playing():
		# It ran out before the marks did: it stays at its end.
		return
	elif _player.current_animation_position / animation.length < phase - CoopPuppet.PHASE_SLACK:
		_player.seek(phase * animation.length)
	if mark_phase >= 0.0:
		var left := maxf(mark_in, 1.0 / Engine.physics_ticks_per_second)
		_player.speed_scale = clampf((mark_phase * animation.length - _player.current_animation_position) / left, 0.0, MOST_SPEED)


## What the sword in its hand shows and sounds like when it has an element, for the skills that cut with it.
func sword_effects() -> SwordFx:
	return fx.sword_effects()


func model_facing() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func show_pose(pos: Vector3, p_yaw: float, pose: Dictionary, mark_phase := -1.0, mark_in := 0.0) -> void:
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
	_run_clip(pose["clip"], pose["phase"], mark_phase, mark_in)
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
