extends Node3D
## Campaign 1's bosses as the game dresses them, next to a grunt. F6 to run: 1-8 looks at one, 0 at
## all; the mouse drags round, the wheel zooms; Space plays the next move, S the sting or the walk.

const LOOKS: Array = [["bulwark", 5], ["skeletal_centipede", 10], ["bulwark", 15], ["skeletal_centipede", 20], ["bulwark", 25],
		["skeletal_centipede", 30], ["necromancer", 31], ["necromancer", 31]]
const SCENES := {
	"bulwark": "res://entities/enemy/bulwark.tscn",
	"skeletal_centipede": "res://entities/enemy/skeletal_centipede.tscn",
	"necromancer": "res://entities/enemy/necromancer/necromancer.tscn",
}
const IDLE := {"bulwark": &"general/Idle_A", "skeletal_centipede": &"walk", "necromancer": &"general/Idle_A"}
const SPACING := 9.0

var bosses: Array[BossEnemy] = []
var camera := Camera3D.new()
var focus := -1
var yaw := 0.45
var zoom := 1.0
var clip := 0


func _ready() -> void:
	_build_world()
	for i in LOOKS.size():
		var id: String = LOOKS[i][0]
		var boss := (load(SCENES[id]) as PackedScene).instantiate() as BossEnemy
		boss.spawn_wave = LOOKS[i][1]
		add_child(boss)
		boss.set_physics_process(false)
		boss.set_process(false)
		boss.global_position = _spot(i)
		boss.rotation.y = 0.0
		bosses.append(boss)
		if i == 7:
			boss.get(&"_look").wear(BossLooks.NECROMANCERS[1])
		boss.anim_player.play(IDLE[id])
		boss.anim_player.speed_scale = 0.5
		_name(i)
		var grunt := (load("res://contents/assets/characters/enemy and boss/grunt_model.tscn") as PackedScene).instantiate() as Node3D
		add_child(grunt)
		grunt.position = _spot(i) + Vector3(-3.2, 0, 1.6)
	camera.fov = 32.0
	add_child(camera)
	camera.make_current()
	_aim()
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "--shots":
		_shots(args[1], args.slice(2))


func _spot(i: int) -> Vector3:
	return Vector3((i % 4 - 1.5) * SPACING, 0.0, -10.0 if i < 4 else 0.0)


func _name(i: int) -> void:
	var text := Label3D.new()
	var look := BossLooks.NECROMANCERS[1] if i == 7 else BossLooks.of(LOOKS[i][0], LOOKS[i][1])
	text.text = tr(BossLooks.look_name_key(look))
	text.font_size = 96
	text.pixel_size = 0.004
	text.outline_size = 20
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(text)
	text.position = _spot(i) + Vector3(0, 0.4, 3.4)


func _build_world() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = Color("8fa39a")
	air.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	air.ambient_light_color = Color(0.75, 0.78, 0.85)
	air.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = air
	add_child(world)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 60)
	ground.mesh = plane
	ground.material_override = load("res://art/materials/env_grass.tres")
	add_child(ground)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw -= event.relative.x * 0.01
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom = clampf(zoom * (0.9 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.4, 2.0)
	elif event is InputEventKey and event.pressed and event.keycode >= KEY_0 and event.keycode <= KEY_8:
		focus = event.keycode - KEY_1
		yaw = 0.45
	elif event is InputEventKey and event.pressed and event.keycode == KEY_SPACE and focus >= 0:
		clip += 1
		var player := bosses[focus].anim_player
		player.play(player.get_animation_list()[clip % player.get_animation_list().size()])
	elif event is InputEventKey and event.pressed and event.keycode == KEY_S and focus >= 0:
		bosses[focus].anim_player.play(IDLE[LOOKS[focus][0]])
		if bosses[focus] is SkeletalCentipede:
			(bosses[focus] as SkeletalCentipede).flair.strike(bosses[focus].global_position, Vector3.BACK, 4.0, false)
	else:
		return
	_aim()


func _aim() -> void:
	var at := _spot(focus) + Vector3(0, 1.9, 0) if focus >= 0 else Vector3(0, 1.0, -4.0)
	var turn := yaw if focus >= 0 else yaw - 0.45
	camera.position = at + Vector3(sin(turn), 0.22 if focus >= 0 else 0.45, cos(turn)).normalized() * (13.5 if focus >= 0 else 46.0) * zoom
	camera.look_at(at)
	for i in bosses.size():
		bosses[i].visible = focus < 0 or i == focus


## Pictures for a review: every look from the front and from behind, then any "look:clip:seconds".
func _shots(folder: String, extra: PackedStringArray) -> void:
	await get_tree().create_timer(1.0).timeout
	if extra.is_empty():
		for i in LOOKS.size() * 2:
			focus = i % LOOKS.size()
			yaw = 0.45 if i < LOOKS.size() else 2.6
			_aim()
			await _shot("%s/look_%s%d.png" % [folder, "f" if i < LOOKS.size() else "b", focus + 1])
	for k in extra.size():
		var ask := extra[k].split(":")
		focus = int(ask[0]) - 1
		yaw = float(ask[3]) if ask.size() > 3 else 0.45
		_aim()
		var player := bosses[focus].anim_player
		player.play(ask[1])
		player.seek(float(ask[2]), true)
		player.pause()
		if bosses[focus] is SkeletalCentipede:
			(bosses[focus] as SkeletalCentipede).flair.roll(1.0 if ask[1].begins_with("roll") else 0.0)
		await get_tree().create_timer(0.7).timeout
		await _shot("%s/pose_%d.png" % [folder, k + 1])
	get_tree().quit()


func _shot(path: String) -> void:
	for k in 5:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
