extends Node
## Skill and sword clips for the encyclopedia, recorded in the skill lab. Run:
##   godot --path . res://tests/skill_shots.tscn -- --out=<folder> [--only=<id>,<id>] [--swords] [--skills]
## Each active skill is cast through the commander at its low and its high rarity tier (so its clip
## and effects run as in a run) on the empty pad, and each sword swings its full combo. Frames of the
## 3D view only (no panel, skill bar or damage numbers) are saved at FPS frames per game second:
## <out>/<id>_<low|high>/<nnn>.png and <out>/weapon_<id>/<nnn>.png. tools/encyclopedia_clips.py
## packs each folder into the sprite sheet the encyclopedia plays.
## The aim is held on the shot's target by feeding the lab mouse motion to that point every frame.

const LAB_SCENE := preload("res://tests/skill_lab.tscn")
## Size of the saved frames (16:9, cropped from the middle of the window).
const SHOT_SIZE := Vector2i(480, 270)
const WINDOW_SIZE := Vector2i(1600, 900)
## Frames per game second of a clip.
const FPS := 15.0
## Game time runs this slow while frames are saved, so a frame's readback does not skip game time.
const SLOW_TIME := 0.25

## target: aim point (the commander stands at the origin facing -Z). focus: where the camera looks.
## zoom: camera distance next to CAMERA_OFFSET. length: game seconds recorded from the cast.
## side: seen from the side (SIDE_CAMERA), for skills that travel far along the aim.
## circle: the aim goes round the target this far out while recording, for skills that chase it.
## release: game seconds after the cast when a click sends the skill off (Blade Rain).
## attacks: the sword is swung all through the clip (Phantom Echo copies the swings).
const SKILLS := {
	&"whirlwind": {target = Vector3(0, 0, -3), focus = Vector3(0, 0.5, 0), zoom = 1.15, length = 1.2},
	&"sword_wave": {target = Vector3(0, 0, -6), focus = Vector3(0, 0.5, -4.5), zoom = 1.45, side = true, length = 1.6},
	&"firebomb": {target = Vector3(0, 0, -5), focus = Vector3(0, 0.5, -2.5), zoom = 1.49, length = 3.0},
	&"blade_tempest": {target = Vector3(0, 0, -3), focus = Vector3(0, 0.5, 0), zoom = 1.69, length = 3.6},
	&"ground_pound": {target = Vector3(0, 0, -3), focus = Vector3(0, 0.5, 0), zoom = 1.22, length = 1.6},
	&"vortex_pull": {target = Vector3(0, 0, -3), focus = Vector3(0, 0.5, 0), zoom = 2.0, length = 3.4},
	&"gravity_well": {target = Vector3(0, 0, -5), focus = Vector3(0, 0.5, -4.0), zoom = 3.2, length = 3.4},
	&"sky_blade": {target = Vector3(0, 0, -5), focus = Vector3(0, 1.5, -2.8), zoom = 2.0, length = 2.2},
	&"triple_dash": {target = Vector3(0, 0, -7), focus = Vector3(0, 0.5, -4.0), zoom = 1.3, side = true, length = 2.6},
	&"blade_rain": {target = Vector3(0, 0, -4), focus = Vector3(0, 0.5, -2.5), zoom = 1.9, length = 6.0,
		circle = 2.2, release = 2.6},
	# The skills with one tier (a clip of their own, recorded once as <id>_low).
	&"lightning_strike": {target = Vector3(0, 0, -4), focus = Vector3(0, 0.5, -2.0), zoom = 1.6, length = 2.2},
	&"fox_fire": {target = Vector3(0, 0, -4), focus = Vector3(0, 0.5, -0.5), zoom = 1.1, length = 2.6},
	&"wind_step": {target = Vector3(0, 0, -3), focus = Vector3(0, 0.4, 0), zoom = 1.7, length = 3.4},
	&"torrent": {target = Vector3(0, 0, -6), focus = Vector3(0, 0.5, -3.8), zoom = 2.2, length = 3.4},
	&"mirror_fox": {target = Vector3(0, 0, -4), focus = Vector3(0, 0.5, -1.5), zoom = 2.2, length = 4.4},
	&"spirit_shield": {target = Vector3(0, 0, -3), focus = Vector3(0, 0.6, 0), zoom = 1.05, length = 5.0},
	&"phantom_echo": {target = Vector3(0, 0, -3), focus = Vector3(0, 0.6, -0.5), zoom = 1.4, length = 3.4, attacks = true},
	&"arcane_lance": {target = Vector3(0, 0, -9), focus = Vector3(0, 0.3, -6.5), zoom = 3.3, length = 2.4},
	&"celestial_rupture": {target = Vector3(0, 0, -8), focus = Vector3(0, 0.5, -5.5), zoom = 3.0, length = 3.4},
}
const SWORDS: Array[StringName] = [&"sword_base", &"frost", &"chain_lightning", &"burn", &"rampage", &"swift"]
## Game seconds of a sword clip: the whole combo.
const SWORD_LENGTH := 2.4
## Camera offset from its focus: above, behind and to the side.
const CAMERA_OFFSET := Vector3(3.0, 5.2, 5.0)
const CAMERA_FOV := 40.0
## Side view: the aim runs across the frame from left to right.
const SIDE_CAMERA := Vector3(7.5, 5.5, 0.6)
## A sword clip looks at the commander from the front and side, close, so the blade shows.
const SWORD_CAMERA := Vector3(2.4, 2.0, -3.0)

var _lab: Node3D
var _commander: CharacterBody3D
var _camera: Camera3D
var _aim := Vector3(0, 0, -3)
var _out := ""


func _ready() -> void:
	process_physics_priority = 100
	get_window().size = WINDOW_SIZE
	var args := OS.get_cmdline_user_args()
	var only: PackedStringArray = []
	var swords := args.has("--swords")
	var skills := args.has("--skills") or not swords
	for arg in args:
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	if _out.is_empty():
		_out = ProjectSettings.globalize_path("user://skill_shots")
	_lab = LAB_SCENE.instantiate()
	add_child(_lab)
	await _frames(3)
	_commander = _lab.get("_commander")
	_camera = _lab.get("_camera")
	# The lab follows the commander with its own far view; the clips hold the camera themselves.
	_lab.set_process(false)
	_camera.fov = CAMERA_FOV
	for layer in _lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	# The level's grass reads better on paper than the lab's dark floor.
	while String(_lab.get("FLOORS")[_lab.get("_floor")]) != "grass":
		_lab.call(&"_cycle_floor")
	var dummy: Node = _lab.get("_dummy")
	if is_instance_valid(dummy):
		dummy.queue_free()
	if skills:
		for id: StringName in SKILLS:
			if only.is_empty() or String(id) in only:
				var single := false
				for data in SkillRunner.SKILLS:
					if data.id == id:
						single = data.single_tier
				for high in ([false] if single else [false, true]):
					await _record_skill(id, high)
	if swords:
		for id in SWORDS:
			if only.is_empty() or String(id) in only:
				await _record_sword(id)
	print("skill_shots: done -> ", _out)
	get_tree().quit()


func _physics_process(_delta: float) -> void:
	if _commander != null:
		_hold_aim()


## The commander reads its aim from the mouse each physics frame; feed it the target's point.
func _hold_aim() -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = _camera.unproject_position(_aim)
	motion.global_position = motion.position
	Input.parse_input_event(motion)
	_commander.set(&"aim_point", _aim)
	var flat := _aim - _commander.global_position
	flat.y = 0.0
	if flat.length_squared() > 0.0001:
		_commander.set(&"aim_dir", flat.normalized())


func _record_skill(id: StringName, high: bool) -> void:
	var spec: Dictionary = SKILLS[id]
	await _reset_stage(spec.target, spec.focus, spec.zoom, SIDE_CAMERA if spec.get("side", false) else CAMERA_OFFSET)
	var runner: SkillRunner = _commander.get(&"skill_runner")
	for slot in SkillRunner.SLOT_IDS.size():
		var held := runner.get_skill_id(slot)
		if held != &"":
			runner.remove_skill(held)
	runner.set_skill_slot(id, 0, 3)
	runner.high_tier[id] = high
	runner.get(&"_cooldowns").clear()
	await _frames(4)
	_hold_aim()
	var folder := "%s/%s_%s" % [_out, id, "high" if high else "low"]
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.time_scale = SLOW_TIME
	await _save("%s/%03d" % [folder, 0])
	_commander.call(&"_try_skill", 0)
	await _record(folder, float(spec.length), 1, spec)
	Engine.time_scale = 1.0
	await _settle()


func _record_sword(id: StringName) -> void:
	await _reset_stage(Vector3(0, 0, -3), Vector3(0, 1.0, -0.4), 0.85, SWORD_CAMERA)
	EventBus.weapon_equipped.emit(id)
	await get_tree().create_timer(0.5).timeout
	var folder := "%s/weapon_%s" % [_out, id]
	DirAccess.make_dir_recursive_absolute(folder)
	Engine.time_scale = SLOW_TIME
	var total := int(SWORD_LENGTH * FPS)
	for i in total:
		# Held attack: each swing chains into the next hit of the combo as soon as it may.
		_commander.call(&"_try_attack")
		await get_tree().create_timer(1.0 / FPS, true, false, false).timeout
		await _save("%s/%03d" % [folder, i])
	Engine.time_scale = 1.0
	await _settle()


## Saves frames from `first` on, one every 1 / FPS game seconds, for `length` game seconds.
func _record(folder: String, length: float, first: int, spec := {}) -> void:
	var released := false
	for i in range(first, int(length * FPS) + 1):
		var at := i / FPS
		if spec.has("circle"):
			_aim = spec.target + Vector3(sin(at * 2.4), 0.0, -cos(at * 2.4)) * float(spec.circle)
		if spec.get("attacks", false):
			_commander.call(&"_try_attack")
		if spec.has("release") and not released and at >= float(spec.release):
			released = true
			_commander.call(&"_try_attack")
		await get_tree().create_timer(1.0 / FPS, true, false, false).timeout
		await _save("%s/%03d" % [folder, i])


## Commander back at the origin with nothing left of the last cast, camera on the clip's focus.
func _reset_stage(target: Vector3, focus: Vector3, zoom: float, offset := CAMERA_OFFSET) -> void:
	for zone in get_tree().root.find_children("*", "FirebombZone", true, false):
		zone.queue_free()
	_commander.global_position = Vector3.ZERO
	_commander.velocity = Vector3.ZERO
	_aim = target
	_camera.global_position = focus + offset * zoom
	_camera.look_at(focus, Vector3.UP)
	await get_tree().create_timer(0.8).timeout


func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var size := image.get_size()
	var height := mini(size.y, int(size.x * 9.0 / 16.0))
	var width := int(height * 16.0 / 9.0)
	image = image.get_region(Rect2i((size.x - width) / 2, (size.y - height) / 2, width, height))
	image.resize(SHOT_SIZE.x, SHOT_SIZE.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(file + ".png")


## Lets the last cast finish before the next one.
func _settle() -> void:
	var waited := 0.0
	while waited < 6.0 and (_commander.get(&"is_using_skill") or _commander.get(&"is_attacking")):
		await get_tree().create_timer(0.2).timeout
		waited += 0.2
	await get_tree().create_timer(1.5).timeout


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
