extends Node
## Skill and sword clips for the skill panel and the encyclopedia, recorded in the skill lab. Run:
##   godot --path . --fixed-fps 60 --disable-vsync --audio-driver Dummy res://tests/skill_shots.tscn -- --out=<folder> [--only=<id>,<id>] [--swords] [--skills]
## --fixed-fps 60 is needed: every rendered frame is then 1/60 of a second however long it takes to save.
## Each active skill is cast through the commander at its low and its high rarity tier (so its clip
## and effects run as in a run), in a new lab each time, at a few grunts that only stand and take the
## hits: they are pushed, pulled and stunned, but never walk to the commander or swing. Frames of the
## 3D view only (no panel, skill bar or damage numbers) are saved at FPS frames per second:
## <out>/<id>_<low|high>/<nnn>.png and <out>/weapon_<id>/<nnn>.png. tools/encyclopedia_clips.py
## packs each folder into the sprite sheet the game plays.
## The aim is held on the shot's target by feeding the lab mouse motion to that point every frame.

const LAB_SCENE := preload("res://tests/skill_lab.tscn")
const GRUNT_SCENE := preload("res://entities/enemy/grunt.tscn")
## Size of the saved frames of a skill: upright, the shape of the clip box in the skill panel
## (SkillDetailPanel), so the clip fills its height. The view is twice that, for smooth edges.
const SKILL_SHOT := Vector2i(384, 480)
## A sword clip is wide (16:9), as the encyclopedia's sword pages show it.
const SWORD_SHOT := Vector2i(480, 270)
const RENDER_SCALE := 2
## The window waits off the screen while it records.
const WINDOW_SPOT := Vector2i(-6000, 0)
## Frames per second of a clip, and rendered frames per saved one at --fixed-fps 60.
const FPS := 15.0
const RENDERED_PER_FRAME := 4
const GRUNT_HP := 100000
## Rendered frames between setting the stage and the cast, until the grunts' first mist and flame are gone.
const SETTLE_FRAMES := 90

## The commander stands at the origin facing target (-Z). All times are seconds from the cast.
## target: aim point. grunts: where they stand. length: seconds recorded.
## cam: camera keys [time, focus, distance]; the camera eases from one to the next.
## yaw: degrees the camera stands round the focus, 0 behind the commander, 90 on its right.
## pitch: degrees it looks down. follow: the focus moves along with the commander.
## cut: [from, to] seconds left out of the clip (a stretch where the effect only runs on).
## circle: the aim goes round the target this far out, for skills that chase it.
## attacks: the sword is swung all through.
## beats: when the skill key is pressed again (Moon Beat). run: the commander runs forward until then.
## stars: where Star Chart's stars wait. high: entries that replace the ones above for the high tier.
const SKILLS := {
	&"whirlwind": {target = Vector3(0, 0, -3), length = 0.8,
		cam = [[0.0, Vector3(0, 1.3, -0.4), 8.5], [0.5, Vector3(0, 1.0, -0.1), 12.8]],
		grunts = [Vector3(0.3, 0, -2.4), Vector3(-2.4, 0, -0.6), Vector3(2.4, 0, -1.4), Vector3(-1.4, 0, 2.2)],
		high = {cam = [[0.0, Vector3(0, 1.3, -0.4), 8.5], [0.5, Vector3(0, 1.0, -0.1), 14.5]], length = 1.2}},
	&"sword_wave": {target = Vector3(0, 0, -4), length = 0.7,
		cam = [[0.0, Vector3(0, 1.2, -0.8), 7.8], [0.4, Vector3(0.2, 1.1, -2.0), 9.2]],
		grunts = [Vector3(0, 0, -2.6), Vector3(-1.1, 0, -3.6), Vector3(0.9, 0, -3.9)],
		high = {length = 1.0, cam = [[0.0, Vector3(0, 1.3, -1.0), 9.0], [0.4, Vector3(0, 1.1, -3.0), 12.5]]}},
	&"firebomb": {target = Vector3(0, 0, -4), length = 3.2,
		cam = [[0.0, Vector3(0, 1.3, -1.2), 9.0], [0.7, Vector3(0, 1.0, -2.6), 12.0]],
		grunts = [Vector3(0, 0, -4), Vector3(-1.8, 0, -4.6), Vector3(1.7, 0, -3.6), Vector3(0.5, 0, -6.0)],
		high = {cam = [[0.0, Vector3(0, 1.3, -1.2), 9.0], [0.7, Vector3(0, 1.0, -2.8), 14.0]]}},
	&"blade_tempest": {target = Vector3(0, 0, -3), length = 0.9,
		cam = [[0.0, Vector3(0, 1.3, -0.4), 9.0], [0.35, Vector3(0, 1.0, -0.1), 14.5]],
		grunts = [Vector3(0.3, 0, -2.6), Vector3(-2.8, 0, -0.8), Vector3(2.6, 0, -1.8), Vector3(-1.4, 0, 2.6)],
		high = {length = 1.1}},
	&"ground_pound": {target = Vector3(0, 0, -3), length = 1.5,
		cam = [[0.0, Vector3(0, 1.3, -0.4), 8.5], [0.5, Vector3(0, 1.0, -0.1), 12.8]],
		grunts = [Vector3(0.3, 0, -2.4), Vector3(-2.4, 0, -0.6), Vector3(2.4, 0, -1.4), Vector3(-1.4, 0, 2.2)],
		high = {cam = [[0.0, Vector3(0, 1.3, -0.4), 8.5], [0.5, Vector3(0, 1.0, -0.1), 14.5]], length = 1.8}},
	&"vortex_pull": {target = Vector3(0, 0, -3), length = 3.6,
		cam = [[0.0, Vector3(0, 1.3, -0.4), 9.0], [1.0, Vector3(0, 1.2, -0.1), 14.8]],
		grunts = [Vector3(0.3, 0, -3.4), Vector3(-3.2, 0, -0.8), Vector3(2.8, 0, -2.0), Vector3(-1.6, 0, 3.0)]},
	&"gravity_well": {target = Vector3(0, 0, -6), length = 3.5, yaw = 24.0,
		cam = [[0.0, Vector3(0, 1.3, -1.4), 9.5], [0.6, Vector3(0, 1.6, -3.8), 16.5]],
		grunts = [Vector3(0.2, 0, -8.6), Vector3(-2.8, 0, -6.4), Vector3(2.7, 0, -5.4), Vector3(-1.6, 0, -3.4)],
		high = {target = Vector3(0, 0, -7.5), cam = [[0.0, Vector3(0, 1.3, -1.4), 9.5], [0.6, Vector3(0, 1.8, -4.8), 19.0]]}},
	&"sky_blade": {target = Vector3(0, 0, -4), length = 1.4,
		cam = [[0.0, Vector3(0, 1.4, -1.0), 8.5], [0.25, Vector3(0, 2.7, -2.2), 12.6]],
		grunts = [Vector3(-0.1, 0, -4.0), Vector3(-1.5, 0, -4.4), Vector3(1.3, 0, -3.8)],
		high = {length = 2.2}},
	&"triple_dash": {target = Vector3(0, 0, -14), length = 1.6, follow = true,
		cam = [[0.0, Vector3(0, 1.3, -1.0), 9.0], [1.0, Vector3(0, 1.0, -0.6), 13.0]],
		grunts = [Vector3(-1.4, 0, -3.2), Vector3(-1.6, 0, -6.0), Vector3(-2.2, 0, -8.2), Vector3(0.6, 0, -9.4)],
		high = {length = 1.8}},
	&"blade_rain": {target = Vector3(0, 0, -3.5), length = 6.8, circle = 1.2, cut = [2.9, 6.0],
		cam = [[0.0, Vector3(0, 1.6, -0.4), 9.0], [1.4, Vector3(0, 1.4, -1.6), 13.0]],
		grunts = [Vector3(0, 0, -3.8), Vector3(-1.8, 0, -3.2), Vector3(1.8, 0, -4.2)],
		high = {length = 11.6, cut = [2.3, 9.3]}},
	&"lightning_strike": {target = Vector3(0, 0, -4), length = 0.9,
		cam = [[0.0, Vector3(0, 1.3, -1.0), 9.0], [0.35, Vector3(0, 1.7, -2.4), 14.0]],
		grunts = [Vector3(0, 0, -4), Vector3(-1.6, 0, -4.6), Vector3(1.5, 0, -3.8), Vector3(0.4, 0, -5.8)]},
	&"fox_fire": {target = Vector3(0, 0, -4), length = 2.6,
		cam = [[0.0, Vector3(0, 1.2, -0.4), 7.5], [0.8, Vector3(0.1, 1.2, -1.2), 9.4]],
		grunts = [Vector3(-0.2, 0, -3.2), Vector3(-1.8, 0, -2.6), Vector3(1.5, 0, -3.0)]},
	&"wind_step": {target = Vector3(0, 0, -40), length = 2.9, follow = true, run = 2.9, yaw = 0.0, 
		cam = [[0.0, Vector3(0, 1.3, -0.4), 8.5], [0.8, Vector3(0, 1.1, -0.8), 13.0]],
		grunts = [Vector3(-2.2, 0, -4), Vector3(2.4, 0, -7), Vector3(-2.2, 0, -11), Vector3(2.4, 0, -14), Vector3(-2.2, 0, -18)]},
	&"torrent": {target = Vector3(0, 0, -5), length = 2.5, yaw = 22.0,
		cam = [[0.0, Vector3(0, 1.3, -1.2), 9.0], [0.6, Vector3(0, 1.6, -3.0), 15.0]],
		grunts = [Vector3(0.2, 0, -5.8), Vector3(-2.2, 0, -5.0), Vector3(2.0, 0, -4.4), Vector3(0.2, 0, -8.0)]},
	&"mirror_fox": {target = Vector3(0, 0, -4), length = 6.0, cut = [2.6, 4.6],
		cam = [[0.0, Vector3(0, 1.3, -0.2), 9.0], [0.45, Vector3(0, 1.1, 0.6), 13.0]],
		grunts = [Vector3(0.2, 0, -2.4), Vector3(-2.6, 0, -1.2), Vector3(2.2, 0, -2.2)]},
	&"spirit_shield": {target = Vector3(0, 0, -3), length = 4.7, cut = [1.8, 3.6],
		cam = [[0.0, Vector3(0, 1.3, -0.3), 8.0], [3.6, Vector3(0, 1.3, -0.3), 8.5], [4.4, Vector3(0, 1.1, -0.4), 14.0]],
		grunts = [Vector3(0.3, 0, -2.4), Vector3(-2.0, 0, -0.9), Vector3(1.7, 0, -1.9)]},
	&"phantom_echo": {target = Vector3(0, 0, -3), length = 4.0, attacks = true,
		cam = [[0.0, Vector3(0, 1.4, -0.6), 8.0], [0.9, Vector3(0, 1.4, -1.6), 10.2]],
		grunts = [Vector3(-0.1, 0, -2.6), Vector3(-1.3, 0, -3.2), Vector3(1.1, 0, -3.4)]},
	&"arcane_lance": {target = Vector3(0, 0, -6), length = 1.4, yaw = 24.0,
		cam = [[0.0, Vector3(0, 1.3, -1.2), 9.0], [0.5, Vector3(0, 1.1, -3.2), 13.0]],
		grunts = [Vector3(0, 0, -3.0), Vector3(-0.8, 0, -4.6), Vector3(0.8, 0, -6.0), Vector3(-1.8, 0, -6.6)]},
	&"celestial_rupture": {target = Vector3(0, 0, -5), length = 2.4, yaw = 24.0,
		cam = [[0.0, Vector3(0, 1.3, -1.2), 9.5], [0.5, Vector3(0, 2.0, -3.2), 16.5]],
		grunts = [Vector3(0, 0, -5), Vector3(-2.4, 0, -5.6), Vector3(2.4, 0, -4.4), Vector3(0.6, 0, -7.6)]},
	&"spirit_talisman": {target = Vector3(0, 0, -3), length = 3.8, attacks = true, follow = true,
		cam = [[0.0, Vector3(0, 1.2, -0.6), 7.5], [0.9, Vector3(0, 1.2, -1.0), 10.0]],
		grunts = [Vector3(-0.2, 0, -2.4), Vector3(-1.5, 0, -2.8), Vector3(1.1, 0, -3.0)]},
	&"nine_tails": {target = Vector3(0, 0, -4), length = 3.6,
		cam = [[0.0, Vector3(0, 1.4, -0.4), 7.5], [0.8, Vector3(-0.3, 1.3, -1.0), 9.6]],
		grunts = [Vector3(-0.2, 0, -3.8), Vector3(-1.8, 0, -3.4), Vector3(1.2, 0, -4.0)]},
	&"soul_lantern": {target = Vector3(0, 0, -4), length = 3.8,
		cam = [[0.0, Vector3(0, 1.3, -0.6), 7.0], [0.8, Vector3(0.2, 1.3, -1.6), 8.8]],
		grunts = [Vector3(-0.2, 0, -3.4), Vector3(-1.6, 0, -3.2), Vector3(1.2, 0, -3.6)]},
	&"blood_pact": {target = Vector3(0, 0, -3), length = 1.5,
		cam = [[0.0, Vector3(0, 1.3, -0.4), 8.5], [0.5, Vector3(0, 1.1, -0.3), 14.0]],
		grunts = [Vector3(0.3, 0, -2.6), Vector3(-2.8, 0, -0.8), Vector3(2.6, 0, -1.8), Vector3(-1.4, 0, 2.6)]},
	&"eclipse": {target = Vector3(0, 0, -3), length = 2.6,
		cam = [[0.0, Vector3(0, 1.2, -0.4), 13.0], [1.0, Vector3(0, 1.3, -0.3), 9.5], [1.4, Vector3(0, 1.3, -0.3), 9.5], [1.8, Vector3(0, 1.2, -0.3), 13.5]],
		grunts = [Vector3(0.3, 0, -4.2), Vector3(-3.8, 0, -1.2), Vector3(3.2, 0, -2.6), Vector3(-1.8, 0, 3.4)]},
	&"spirit_line": {target = Vector3(0, 0, -7), length = 2.6, yaw = 24.0,
		cam = [[0.0, Vector3(0, 1.3, -1.2), 9.0], [0.6, Vector3(0, 1.3, -3.2), 13.0]],
		grunts = [Vector3(0.2, 0, -2.6), Vector3(-0.6, 0, -4.4), Vector3(0.6, 0, -5.8)]},
	&"mirror_array": {target = Vector3(0, 0, -4.5), length = 2.5,
		cam = [[0.0, Vector3(0, 1.3, -1.4), 9.0], [0.4, Vector3(0.2, 1.3, -3.2), 12.2]],
		grunts = [Vector3(0.1, 0, -4.6), Vector3(-1.3, 0, -5.0), Vector3(1.3, 0, -4.2)]},
	&"ice_lotus": {target = Vector3(0, 0, -4), length = 3.4,
		cam = [[0.0, Vector3(0, 1.3, -1.2), 9.0], [2.0, Vector3(0, 1.2, -2.0), 11.0], [2.8, Vector3(0, 1.2, -2.4), 13.0]],
		grunts = [Vector3(0, 0, -5.4), Vector3(-1.6, 0, -4.8), Vector3(1.7, 0, -3.8)]},
	&"chain_bolt": {target = Vector3(0, 0, -3.5), length = 1.1,
		cam = [[0.0, Vector3(0, 1.2, -1.0), 8.0], [0.35, Vector3(0.2, 1.4, -2.2), 10.2]],
		grunts = [Vector3(0.1, 0, -2.8), Vector3(-1.6, 0, -3.8), Vector3(0, 0, -5.2), Vector3(1.5, 0, -4.0)]},
	&"star_shower": {target = Vector3(0, 0, -4.5), length = 4.0,
		cam = [[0.0, Vector3(0, 1.3, -1.2), 9.0], [0.7, Vector3(0, 1.8, -2.8), 14.0]],
		grunts = [Vector3(0, 0, -4.5), Vector3(-2.2, 0, -5.0), Vector3(2.0, 0, -3.8), Vector3(0.4, 0, -6.8)]},
	&"after_image": {target = Vector3(0, 0, -20), length = 1.1,
		cam = [[0.0, Vector3(0, 1.3, -0.6), 8.5], [0.4, Vector3(0, 1.1, -1.9), 12.5]],
		grunts = [Vector3(-1.4, 0, -1.6), Vector3(1.7, 0, -1.2), Vector3(-1.8, 0, 1.2)]},
	&"moon_beat": {target = Vector3(0, 0, -3), length = 3.0, beats = [0.8, 1.6, 2.4],
		cam = [[0.0, Vector3(0, 1.3, -0.4), 9.0], [0.7, Vector3(0, 1.1, -0.3), 14.5]],
		grunts = [Vector3(0.3, 0, -2.8), Vector3(-2.8, 0, -0.8), Vector3(2.6, 0, -2.0), Vector3(-1.4, 0, 2.8)]},
	&"star_chart": {target = Vector3(0, 0, -4), length = 1.4,
		stars = [Vector3(-3.0, 0, -1.4), Vector3(-1.8, 0, -5.4), Vector3(2.2, 0, -5.0), Vector3(3.0, 0, -1.6)],
		cam = [[0.0, Vector3(0, 1.2, -1.8), 12.5], [0.5, Vector3(0, 1.1, -2.4), 13.8]],
		grunts = [Vector3(0, 0, -3.0), Vector3(-1.5, 0, -3.8), Vector3(1.4, 0, -4.2)]},
}
## The aim runs up the upright frame, a little to the right.
const DEFAULT_YAW := 32.0
const DEFAULT_PITCH := 38.0
## Light of the clips: brighter than the lab, with shadows under the units.
const SUN_ENERGY := 1.15
const AMBIENT_ENERGY := 0.75
const SWORDS: Array[StringName] = [&"sword_base", &"frost", &"chain_lightning", &"burn", &"rampage", &"swift"]
## Game seconds of a sword clip: the whole combo.
const SWORD_LENGTH := 2.4
const CAMERA_FOV := 40.0
## A sword clip looks at the commander from the front and side, close, so the blade shows.
const SWORD_CAMERA := Vector3(2.4, 2.0, -3.0)

## The lab runs in a view of its own: there the cursor is the one _hold_aim feeds, where the main
## window would report the real mouse (Blade Rain's swords chase it).
var _view: SubViewport
var _lab: Node3D
var _commander: CharacterBody3D
var _camera: Camera3D
var _grunts: Array[Enemy] = []
var _aim := Vector3(0, 0, -3)
var _shot := SKILL_SHOT
var _out := ""


func _ready() -> void:
	# Before the grunts' own physics step, so they never get to act on a target.
	process_physics_priority = -20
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
	# The window only runs the engine; it stays out of the way and takes no real click or key.
	var window := get_window()
	window.borderless = true
	window.unfocusable = true
	window.mouse_passthrough = true
	window.position = WINDOW_SPOT
	if skills:
		for id: StringName in SKILLS:
			if only.is_empty() or String(id) in only:
				for high in ([false] if _is_single_tier(id) else [false, true]):
					await _record_skill(id, high)
	if swords:
		for id in SWORDS:
			if only.is_empty() or String(id) in only:
				await _record_sword(id)
	print("skill_shots: done -> ", _out)
	get_tree().quit()


func _is_single_tier(id: StringName) -> bool:
	for data in SkillRunner.SKILLS:
		if data.id == id:
			return data.single_tier
	return false


func _physics_process(_delta: float) -> void:
	if _commander == null:
		return
	_hold_aim()
	for grunt in _grunts:
		if is_instance_valid(grunt):
			_hold_grunt(grunt)


## The commander reads its aim from the mouse each physics frame; feed it the target's point.
func _hold_aim() -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = _camera.unproject_position(_aim)
	motion.global_position = motion.position
	_view.push_input(motion)
	_commander.set(&"aim_point", _aim)
	var flat := _aim - _commander.global_position
	flat.y = 0.0
	if flat.length_squared() > 0.0001:
		_commander.set(&"aim_dir", flat.normalized())


## Keeps a grunt a standing target: no one to chase or hit, no steps of its own, the idle clip while
## nothing else plays, facing the commander. Pushes, pulls and stuns still work on it.
func _hold_grunt(grunt: Enemy) -> void:
	if grunt.is_dead:
		return
	grunt.current_target = null
	grunt._retarget_timer = 0.0
	grunt.speed_multiplier = 0.0
	# Standing still for seconds is not being stuck: the rule for that takes the unit away.
	grunt._stuck_clock = 0.0
	if grunt.current_state in [Enums.EnemyState.CHASE, Enums.EnemyState.ATTACK, Enums.EnemyState.WAIT]:
		grunt.change_state(Enums.EnemyState.ADVANCE)
	if grunt.current_state != Enums.EnemyState.ADVANCE:
		return
	if grunt.anim_player != null and grunt.anim_player.current_animation in [&"", grunt.data.anim_walk, &"move/Running_A"]:
		grunt.play_anim(&"general/Idle_B")
	var to := _commander.global_position - grunt.global_position
	if Vector2(to.x, to.z).length_squared() > 0.01:
		grunt.rotation.y = atan2(to.x, to.z)


func _record_skill(id: StringName, high: bool) -> void:
	var spec: Dictionary = SKILLS[id].duplicate()
	if high:
		spec.merge(spec.get("high", {}), true)
	_shot = SKILL_SHOT
	await _build_stage(spec.target)
	for spot: Vector3 in spec.get("grunts", []):
		_add_grunt(spot)
	var runner: SkillRunner = _commander.get(&"skill_runner")
	runner.set_skill_slot(id, 0, 3)
	runner.high_tier[id] = high
	_place_camera(spec, 0.0)
	await _frames(SETTLE_FRAMES)
	for star: Vector3 in spec.get("stars", []):
		(get_tree().get_first_node_in_group(&"star_chart_recorder") as StarChartRecorder).add_star(star)
		await _frames(4)
	var folder := "%s/%s_%s" % [_out, id, "high" if high else "low"]
	DirAccess.make_dir_recursive_absolute(folder)
	await _save("%s/%03d" % [folder, 0])
	_commander.call(&"_try_skill", 0)
	await _record(folder, spec)
	_clear_stage()


## Saves a frame every 1 / FPS seconds for the length of the shot, moving the camera and giving the
## shot's presses on every rendered frame.
func _record(folder: String, spec: Dictionary) -> void:
	var saved := 1
	var cut: Array = spec.get("cut", [INF, INF])
	var beats: Array = spec.get("beats", []).duplicate()
	if spec.has("run"):
		Input.action_press(&"move_up")
	for frame in range(1, int(float(spec.length) * FPS) * RENDERED_PER_FRAME + 1):
		var at := frame / (FPS * RENDERED_PER_FRAME)
		if spec.has("run") and at >= float(spec.run):
			Input.action_release(&"move_up")
		if spec.has("circle"):
			_aim = spec.target + Vector3(sin(at * 2.4), 0.0, -cos(at * 2.4)) * float(spec.circle)
		if spec.get("attacks", false):
			_commander.call(&"_try_attack")
		if not beats.is_empty() and at >= float(beats[0]):
			beats.pop_front()
			_commander.call(&"repress_skill", 0)
		_place_camera(spec, at)
		await get_tree().process_frame
		if frame % RENDERED_PER_FRAME == 0 and (at < float(cut[0]) or at > float(cut[1])):
			await _save("%s/%03d" % [folder, saved])
			saved += 1
	Input.action_release(&"move_up")


## The camera at second at of the shot, eased between its keys.
func _place_camera(spec: Dictionary, at: float) -> void:
	var keys: Array = spec.cam
	var focus: Vector3 = keys[-1][1]
	var distance: float = keys[-1][2]
	for i in range(1, keys.size()):
		if at < float(keys[i][0]):
			var share := smoothstep(float(keys[i - 1][0]), float(keys[i][0]), at)
			focus = (keys[i - 1][1] as Vector3).lerp(keys[i][1], share)
			distance = lerpf(keys[i - 1][2], keys[i][2], share)
			break
	if spec.get("follow", false):
		focus += _commander.global_position
	var turn := Basis.from_euler(Vector3(-deg_to_rad(spec.get("pitch", DEFAULT_PITCH)), deg_to_rad(spec.get("yaw", DEFAULT_YAW)), 0.0))
	_camera.global_transform = Transform3D(turn, focus + turn.z * distance)


func _record_sword(id: StringName) -> void:
	_shot = SWORD_SHOT
	await _build_stage(Vector3(0, 0, -3))
	var focus := Vector3(0, 1.0, -0.4)
	_camera.global_position = focus + SWORD_CAMERA * 0.85
	_camera.look_at(focus, Vector3.UP)
	EventBus.weapon_equipped.emit(id)
	await _frames(30)
	var folder := "%s/weapon_%s" % [_out, id]
	DirAccess.make_dir_recursive_absolute(folder)
	for i in int(SWORD_LENGTH * FPS):
		for step in RENDERED_PER_FRAME:
			# Held attack: each swing chains into the next hit of the combo as soon as it may.
			_commander.call(&"_try_attack")
			await get_tree().process_frame
		await _save("%s/%03d" % [folder, i])
	_clear_stage()


## A new lab with the commander at the origin facing target, on the level's grass, without the lab's
## panel, dummy or camera follow.
func _build_stage(target: Vector3) -> void:
	_view = SubViewport.new()
	_view.size = _shot * RENDER_SCALE
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_lab = LAB_SCENE.instantiate()
	_view.add_child(_lab)
	await _frames(3)
	_commander = _lab.get("_commander")
	_camera = _lab.get("_camera")
	_lab.set_process(false)
	_camera.fov = CAMERA_FOV
	for layer in _lab.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	# The level's grass reads better on paper than the lab's dark floor.
	while String(_lab.get("FLOORS")[_lab.get("_floor")]) != "grass":
		_lab.call(&"_cycle_floor")
	var sun := _lab.find_child("Sun") as DirectionalLight3D
	sun.light_energy = SUN_ENERGY
	sun.shadow_enabled = true
	(_lab.find_child("WorldEnvironment") as WorldEnvironment).environment.ambient_light_energy = AMBIENT_ENERGY
	var dummy: Node = _lab.get("_dummy")
	if is_instance_valid(dummy):
		dummy.free()
	_aim = target
	_commander.call(&"face_toward", target)


func _add_grunt(spot: Vector3) -> void:
	var grunt := GRUNT_SCENE.instantiate() as Enemy
	_lab.add_child(grunt)
	grunt.global_position = spot
	grunt.spawn_grace = false
	grunt.is_in_spawn_zone = false
	grunt.change_state(Enums.EnemyState.ADVANCE)
	grunt.health.max_hp = GRUNT_HP
	grunt.health.hp = GRUNT_HP
	_grunts.append(grunt)
	# WeaponFxManager makes a unit's mist and flame on its first slow and burn, and their first particle
	# shows at the world origin. Made now, that particle is gone before the cast.
	grunt.apply_slow(0.05, 0.05)
	grunt.apply_burn(0.05, 0.05, Enums.DamageType.MAGIC)


func _clear_stage() -> void:
	_grunts.clear()
	_commander = null
	_view.free()


## The view scaled down to the size of the shot.
func _save(file: String) -> void:
	await RenderingServer.frame_post_draw
	var image := _view.get_texture().get_image()
	image.resize(_shot.x, _shot.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(file + ".png")


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
