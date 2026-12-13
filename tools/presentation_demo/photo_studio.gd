extends Node3D
## Posed still shots for the slides: the real arena, models held on one animation frame, skill
## effects frozen at their peak, one camera per shot. Nothing here plays a run.
## Run: godot --path . tools/presentation_demo/photo_studio.tscn -- --out=<folder> [--only=a,b] [--draft]
## Each shot is a function below named _shot_<name>.

const ARENA := preload("res://levels/arena/arena_level.tscn")
const FOX := preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const COMMANDER := preload("res://entities/commander/commander.gd")
const PILLAR := preload("res://entities/hazard/hazard_pillar.gd")
const TOWERS := {
	"arrow": preload("res://entities/tower/arrow.tscn"),
	"cannon": preload("res://entities/tower/cannon.tscn"),
}
## Supersampling: rendered this much larger, then scaled down.
const SUPERSAMPLE := 2

var _arena: Node3D
var _stage: Node3D
var _fx: SkillFxManager
var _view: SubViewport
var _camera: Camera3D
var _out := "user://studio"
var _draft := false
var _size := Vector2i(1920, 1080)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var only: PackedStringArray = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		elif arg == "--draft":
			_draft = true
	DirAccess.make_dir_recursive_absolute(_out)

	_view = SubViewport.new()
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_camera = Camera3D.new()
	_view.add_child(_camera)

	for method in get_method_list():
		var method_name: String = method.name
		if not method_name.begins_with("_shot_"):
			continue
		var shot := method_name.trim_prefix("_shot_")
		if not only.is_empty() and not only.has(shot):
			continue
		await _run(shot)
	get_tree().quit()


## A fresh arena for every shot, so weather and effects never leak from one to the next.
func _run(shot: String) -> void:
	seed(hash(shot))
	_arena = ARENA.instantiate()
	_arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_arena)
	_stage = Node3D.new()
	_stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_stage)
	_fx = SkillFxManager.new()
	_stage.add_child(_fx)
	await _frames(10)

	await call("_shot_" + shot)

	get_tree().paused = true
	var factor := 1 if _draft else SUPERSAMPLE
	_view.size = _size * factor
	_camera.make_current()
	await _frames(6)
	var image := _view.get_texture().get_image()
	if factor > 1:
		image.resize(_size.x, _size.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(_out.path_join(shot + ".png"))
	print("shot ", shot)

	get_tree().paused = false
	_arena.queue_free()
	_stage.queue_free()
	await _frames(4)


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, false).timeout


# --- Staging ------------------------------------------------------------------------------------

func _cam(at: Vector3, target: Vector3, fov: float, size := Vector2i(1920, 1080), roll := 0.0) -> void:
	_size = size
	_camera.fov = fov
	_camera.position = at
	_camera.look_at_from_position(at, target)
	_camera.rotate_object_local(Vector3.BACK, deg_to_rad(roll))


static func _yaw(from: Vector3, to: Vector3) -> float:
	return atan2(to.x - from.x, to.z - from.z)


## The fox held on one frame of a clip, facing a point.
func _fox(at: Vector3, face: Vector3, clip: StringName, time: float, scale_by := 1.0) -> Node3D:
	var fox := FOX.instantiate() as Node3D
	_stage.add_child(fox)
	fox.position = at
	fox.rotation.y = _yaw(at, face)
	fox.scale *= scale_by
	var player := fox.get_node("%FoxAnimationPlayer") as AnimationPlayer
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.play(clip)
	player.seek(time, true, true)
	return fox


## A combo swing with its slash ribbon: the clip plays for real and stops at the given time.
func _fox_swing(at: Vector3, face: Vector3, clip: StringName, time: float) -> Node3D:
	var fox := _fox(at, face, &"general/Idle_A", 0.0)
	var player := fox.get_node("%FoxAnimationPlayer") as AnimationPlayer
	if not player.has_animation_library(&""):
		player.add_animation_library(&"", COMMANDER.COMBO_LIBRARY)
	player.deterministic = true
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var trail: Node = COMMANDER.TRAIL.new()
	trail.player = player
	trail.fox = player.get_parent()
	_stage.add_child(trail)
	player.play(clip)
	while player.current_animation_position < time and player.is_playing():
		await get_tree().process_frame
	player.pause()
	return fox


## An enemy held on one frame of a clip. It never thinks or moves.
func _foe(kind: String, at: Vector3, face: Vector3, clip := &"move/Running_A", time := 0.2) -> Node3D:
	var foe := (load("res://entities/enemy/%s.tscn" % kind) as PackedScene).instantiate() as Node3D
	foe.position = at
	foe.rotation.y = _yaw(at, face)
	_stage.add_child(foe)
	foe.set_process(false)
	foe.set_physics_process(false)
	var player: AnimationPlayer = foe.get("anim_player")
	if player != null and player.has_animation(clip):
		player.play(clip)
		player.seek(time, true, true)
		player.pause()
	for part in ["UnitMarkers"]:
		var node := foe.get_node_or_null(part) as Node3D
		if node != null:
			node.hide()
	return foe


## A tower standing on one of the wall's build slots, W1 to W4.
func _tower(kind: String, slot: String) -> void:
	var anchor := _arena.get_node("Slots/%s/TowerAnchor" % slot) as Node3D
	var tower := (TOWERS[kind] as PackedScene).instantiate() as Node3D
	tower.process_mode = Node.PROCESS_MODE_DISABLED
	_stage.add_child(tower)
	tower.global_position = anchor.global_position
	tower.rotation.y = PI * 0.5


## A block of skeletons advancing on a point, ragged rows so it does not read as a grid.
func _horde(kinds: Array, from: Vector3, toward: Vector3, rows: int, columns: int, gap := 1.7) -> void:
	var forward := (toward - from).normalized()
	var side := forward.cross(Vector3.UP).normalized()
	for row in rows:
		for column in columns:
			var at := from - forward * (row * gap * 1.15) + side * ((column - (columns - 1) * 0.5) * gap)
			at += Vector3(randf_range(-0.45, 0.45), 0.0, randf_range(-0.45, 0.45))
			var clip := &"move/Running_A" if randf() < 0.75 else &"melee/Melee_1H_Attack_Slice_Diagonal"
			_foe(kinds[randi() % kinds.size()], at, toward, clip, randf_range(0.05, 0.6))


func _weather(id: StringName) -> void:
	_arena.get_node("Weather").call("set_weather", id, true)


func _sun(pitch: float, yaw: float, color: Color, energy: float) -> void:
	var sun := _arena.get_node("DirectionalLight3D") as DirectionalLight3D
	sun.rotation_degrees = Vector3(pitch, yaw, 0.0)
	sun.light_color = color
	sun.light_energy = energy


## The arena's evening: a low orange sun against violet shade.
func _dusk(sun_yaw := -125.0, sun_pitch := -16.0) -> void:
	_sun(sun_pitch, sun_yaw, Color(1.0, 0.55, 0.26), 2.0)
	var env := (_arena.get_node("Environment") as WorldEnvironment).environment.duplicate() as Environment
	(_arena.get_node("Environment") as WorldEnvironment).environment = env
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.42, 0.78)
	env.ambient_light_energy = 0.62
	env.fog_light_color = Color(0.62, 0.33, 0.45)
	var sky: ShaderMaterial = _arena.get_node("Weather").get("_sky")
	if sky != null:
		sky.set_shader_parameter(&"tint", Vector3(1.25, 0.62, 0.62))


## Throws a foe off its feet, as a hit would.
func _knock(foe: Node3D, lift: float, lean: float) -> void:
	foe.position.y += lift
	foe.rotate_object_local(Vector3.RIGHT, deg_to_rad(-lean))


func _palette() -> SkillPalette:
	return _fx.current_palette()


# --- Shots --------------------------------------------------------------------------------------

## Survey of the arena, for placing the others.
func _shot_map() -> void:
	_cam(Vector3(10, 45, 40), Vector3(-8, 0, 0), 55.0)


# Slide 1: the title sits on the left third, so the fox stands right of centre.
func _shot_cover() -> void:
	_dusk()
	var hero := Vector3(-6.0, 0.0, 0.0)
	await _fox_swing(hero, hero + Vector3(1.0, 0.0, 0.35), &"Combo7_3", 0.42)
	_horde(["grunt", "grunt", "knight"], Vector3(-4.6, 0.0, -4.6), hero, 2, 3, 1.4)
	_cam(Vector3(-1.7, 1.1, 4.1), Vector3(-7.4, 1.55, 0.35), 46.0, Vector2i(2560, 1440))


func _shot_skill_pound() -> void:
	var hero := Vector3(-3.0, 0.0, 0.0)
	_fox(hero, hero + Vector3(0.7, 0.0, 1.0), &"skill/Melee_2H_Attack_Chop", 0.9)
	var angles := [150.0, 190.0, 235.0, 280.0, 325.0, 10.0, 120.0]
	for i in angles.size():
		var angle := deg_to_rad(angles[i])
		var at := hero + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(2.8, 3.8)
		var foe := _foe(["grunt", "knight", "undead"][i % 3], at, hero, &"general/Hit_B", 0.15)
		_knock(foe, randf_range(0.5, 1.5), randf_range(20.0, 55.0))
	_fx.area_fx().play_ground_pound(hero, 5.0, _palette(), true)
	await _wait(0.2)
	_cam(hero + Vector3(3.6, 3.0, 6.4), hero + Vector3(0.0, 0.9, -0.4), 46.0)


func _shot_skill_well() -> void:
	_dusk(40.0, -30.0)
	var hero := Vector3(-4.5, 0.0, 2.5)
	var centre := Vector3(1.0, 0.0, -0.5)
	var fox := _fox(hero, centre, &"skill/Ranged_Magic_Raise", 0.7)
	for i in 11:
		var angle := TAU * i / 11.0
		var at := centre + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(1.8, 3.4)
		var foe := _foe(["grunt", "knight", "undead"][i % 3], at, centre, &"general/Hit_B", 0.2)
		_knock(foe, randf_range(0.2, 1.8), randf_range(-45.0, -15.0))
	_fx.area_fx().play_gravity_well(centre, 4.5, _palette(), fox, true)
	await _wait(0.9)
	_cam(Vector3(-5.5, 3.4, 8.6), Vector3(-0.7, 1.4, 0.0), 48.0)


func _rain(shot_wait: float) -> void:
	_weather(&"blood_moon")
	var hero := Vector3(-4.0, 0.0, 0.0)
	var centre := Vector3(0.5, 0.0, 0.0)
	var fox := _fox(hero, centre, &"skill/Skill_BladeRain_Point", 0.3)
	_horde(["grunt", "knight", "undead"], centre + Vector3(1.0, 0, 0), hero, 3, 4, 1.5)
	_fx.area_fx().play_blade_rain(centre, 4.5, _palette(), func() -> Vector3: return centre, fox, true)
	await _wait(shot_wait)
	_cam(Vector3(-8.6, 3.0, 4.2), Vector3(0.0, 1.7, -0.4), 52.0)


func _shot_skill_rain() -> void:
	await _rain(1.12)


func _shot_skill_rain2() -> void:
	await _rain(1.55)


func _shot_skill_whirl() -> void:
	var hero := Vector3(-3.0, 0.0, 0.0)
	_fox(hero, hero + Vector3(1.0, 0.0, 0.8), &"melee/Melee_2H_Attack_Spinning", 0.35)
	for i in 8:
		var angle := TAU * i / 8.0 + 0.2
		var at := hero + Vector3(cos(angle), 0.0, sin(angle)) * randf_range(2.9, 3.6)
		var foe := _foe(["grunt", "knight"][i % 2], at, hero, &"general/Hit_B", 0.2)
		_knock(foe, randf_range(0.0, 0.5), randf_range(12.0, 35.0))
	_fx.play_whirlwind(hero, 3.6, Vector3.RIGHT, true)
	await _wait(0.2)
	_cam(hero + Vector3(3.4, 4.0, 5.4), hero + Vector3(0.0, 0.5, 0.0), 46.0)


func _wave_at(t: float) -> void:
	var hero := Vector3(-6.0, 0.0, 0.0)
	_fox(hero, hero + Vector3.RIGHT, &"skill/Skill_SwordWave_B", 0.95)
	_horde(["grunt", "knight", "undead"], hero + Vector3(8.0, 0, 0), hero, 3, 4, 1.5)
	_fx.play_sword_wave(hero, Vector3.RIGHT, 5.0, 14.0, 18.0, 1.0, true)
	await _wait(t)
	_cam(hero + Vector3(-1.5, 3.6, 7.0), hero + Vector3(3.6, 0.8, -0.3), 50.0)


func _shot_skill_wave() -> void:
	await _wave_at(0.1)


func _shot_skill_wave2() -> void:
	await _wave_at(0.34)


# --- Table of contents: one tall frame per section ------------------------------------------------

const TALL := Vector2i(720, 1680)


func _shot_toc_game() -> void:
	_dusk(-100.0, -18.0)
	var hero := Vector3(-8.0, 0.0, 0.0)
	_fox(hero, hero + Vector3(1.0, 0.0, 0.3), &"general/Idle_A", 0.4)
	_cam(Vector3(-3.4, 1.4, 1.7), Vector3(-8.6, 0.55, -0.2), 52.0, TALL)


func _shot_toc_demo() -> void:
	var hero := Vector3(-3.0, 0.0, 0.0)
	_fox(hero, hero + Vector3(1.0, 0.0, 0.8), &"melee/Melee_2H_Attack_Spinning", 0.35)
	for i in 6:
		var angle := TAU * i / 6.0 + 0.5
		var at := hero + Vector3(cos(angle), 0.0, sin(angle)) * 3.0
		var foe := _foe(["grunt", "knight"][i % 2], at, hero, &"general/Hit_B", 0.2)
		_knock(foe, randf_range(0.3, 1.2), randf_range(20.0, 45.0))
	_fx.play_whirlwind(hero, 3.2, Vector3.RIGHT, true)
	await _wait(0.2)
	_cam(hero + Vector3(4.4, 6.4, 5.2), hero + Vector3(0.6, 0.0, 0.7), 50.0, TALL)


## The five skeletons the team slide uses as portraits, one per member.
func _shot_toc_team() -> void:
	_dusk(-110.0, -22.0)
	var front := Vector3(-8.0, 0.0, 0.0)
	var kinds := ["captain", "knight", "undead", "assassin", "archer"]
	var spots := [Vector3(0, 0, 0), Vector3(-1.1, 0, -1.0), Vector3(-1.1, 0, 1.0), Vector3(-2.3, 0, -0.55),
		Vector3(-2.3, 0, 0.6)]
	for i in 5:
		_foe(kinds[i], front + spots[i], front + spots[i] + Vector3(6, 0, 0), &"general/Idle_A", 0.2 * i)
	_cam(front + Vector3(5.8, 3.6, 0.0), front + Vector3(-1.6, -0.2, 0.0), 50.0, TALL)


func _shot_toc_tech() -> void:
	_horde(["grunt", "knight", "undead", "captain", "brute", "archer"], Vector3(-2.0, 0.0, 0.0),
		Vector3(-12.0, 0.0, 0.0), 14, 8, 1.35)
	_fox(Vector3(-6.0, 0.0, 0.0), Vector3(0.0, 0.0, 0.0), &"general/Idle_A", 0.3)
	_cam(Vector3(-15.0, 10.0, 0.0), Vector3(1.0, 0.0, 0.0), 52.0, TALL)


func _shot_toc_playtest() -> void:
	_dusk(30.0, -28.0)
	var hero := Vector3(-4.0, 0.0, 1.0)
	var boss := Vector3(0.2, 0.0, -1.0)
	_fox(hero, boss, &"general/Idle_A", 0.2)
	_foe("bulwark", boss, hero, &"melee/Melee_1H_Attack_Slice_Diagonal", 0.35)
	_cam(Vector3(-7.6, 2.8, 5.0), Vector3(-1.2, 0.3, -0.2), 52.0, TALL)


func _shot_toc_lessons() -> void:
	_dusk(-150.0, -12.0)
	var hero := Vector3(2.0, 0.0, 0.0)
	_fox(hero, hero + Vector3(-6.0, 0.0, 0.0), &"general/Idle_A", 0.6)
	_cam(Vector3(8.6, 3.0, 0.3), Vector3(-6.0, -0.9, -0.1), 50.0, TALL)


# --- The game: four panels ------------------------------------------------------------------------

const PANEL := Vector2i(1200, 960)


func _shot_towers() -> void:
	_dusk(35.0, -30.0)
	_tower("arrow", "W1")
	_tower("cannon", "W2")
	_tower("arrow", "W3")
	_tower("cannon", "W4")
	var hero := Vector3(-17.8, 0.0, -2.2)
	_fox(hero, hero + Vector3(1.0, 0.0, 0.5), &"general/Idle_A", 0.3)
	_horde(["grunt", "knight"], Vector3(-15.5, 0.0, -4.5), Vector3(-22.0, 0.0, -1.0), 2, 3, 1.5)
	_cam(Vector3(-11.0, 12.0, 2.5), Vector3(-21.0, 3.2, -3.6), 46.0, PANEL)


func _shot_hazard() -> void:
	var room := _arena.get_node("HazardRoom") as HazardRoom
	EventBus.hazard_trial_entered.emit(5, [])
	room.set_entry_progress(1.0)
	room.set_backdrop_sweep()
	var spawns := room.get_enemy_spawns()
	for i in spawns.size():
		var pillar := PILLAR.new()
		pillar.setup(i + 1, 2.0 + i * 0.5)
		_stage.add_child(pillar)
		pillar.global_position = spawns[i].global_position
	await _wait(1.2)
	var centre := room.get_camera_focus()
	var far := room.get_far_direction()
	var side := far.cross(Vector3.UP).normalized()
	var hero := centre - far * 3.0 - side * 1.5
	var boss := centre + far * 1.0 + side * 1.5
	_fox(hero, boss, &"skill/Melee_2H_Attack_Chop", 0.6)
	_foe("bulwark", boss, hero, &"general/Idle_A", 0.3)
	_cam(centre - far * 10.0 + Vector3.UP * 5.6, centre + far * 2.0 + Vector3.UP * 0.6, 50.0, PANEL)


# --- Lessons and backgrounds ----------------------------------------------------------------------

const CARD := Vector2i(840, 1520)


## Every kind of foe in one line, each with its own numbers in the data tables.
func _shot_lineup() -> void:
	var kinds := ["grunt", "archer", "knight", "captain", "brute", "assassin", "sniper", "undead"]
	for i in kinds.size():
		var at := Vector3(-8.0 + i * 1.7, 0.0, (-0.9 if i % 2 == 0 else 0.9))
		_foe(kinds[i], at, at + Vector3(-5.0, 0.0, at.z * 0.6), &"general/Idle_A", 0.15 * i)
	_cam(Vector3(-13.6, 3.4, 0.0), Vector3(-4.0, 0.7, 0.0), 46.0, CARD)


func _shot_crowd() -> void:
	_weather(&"blood_moon")
	_horde(["grunt", "knight", "undead", "captain", "archer"], Vector3(-4.0, 0.0, 0.0),
		Vector3(-14.0, 0.0, 0.0), 12, 9, 1.35)
	_cam(Vector3(-11.0, 6.5, 2.0), Vector3(1.0, 0.0, -0.5), 55.0, CARD)


## The fox and its towers hold the line together.
func _shot_teamwork() -> void:
	_tower("arrow", "W1")
	_tower("cannon", "W2")
	var hero := Vector3(-15.0, 0.0, -3.0)
	_fox(hero, hero + Vector3(1.0, 0.0, 0.2), &"skill/Skill_SwordWave_B", 0.95)
	_horde(["grunt", "knight"], Vector3(-9.0, 0.0, -2.0), hero, 3, 3, 1.5)
	_cam(Vector3(-7.5, 13.0, 0.5), Vector3(-16.5, -2.0, -3.0), 55.0, CARD)


func _shot_fortress() -> void:
	_dusk(-60.0, -20.0)
	_tower("arrow", "W1")
	_tower("cannon", "W2")
	_tower("arrow", "W3")
	_tower("cannon", "W4")
	_cam(Vector3(-1.0, 7.5, 14.0), Vector3(-20.0, 4.0, -1.0), 50.0)


func _shot_aerial() -> void:
	_cam(Vector3(20.0, 30.0, 30.0), Vector3(-12.0, 0.0, -2.0), 52.0)


## A swing meeting a blade, the thing a playtest has to judge.
func _shot_duel() -> void:
	_dusk(25.0, -30.0)
	var hero := Vector3(-3.0, 0.0, 0.0)
	var foe_at := hero + Vector3(2.1, 0.0, 0.0)
	await _fox_swing(hero, foe_at, &"Combo7_2", 0.36)
	_foe("knight", foe_at, hero, &"melee/Melee_1H_Attack_Slice_Diagonal", 0.4)
	_cam(Vector3(-2.45, 2.8, 10.6), Vector3(-2.3, -1.2, 0.0), 46.0, CARD)
