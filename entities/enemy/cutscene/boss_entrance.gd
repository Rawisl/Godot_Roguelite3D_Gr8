extends Node
## A boss's entrance, staged like the armour breaks (boss_break_cutscene.gd): the battle stands still,
## the view goes down before the place the boss comes to between two black bars, the boss arrives with
## a held frame and a flash, its name lands on the picture, and the view goes back.
## How it arrives depends on what it is: it leaps in, comes up out of the ground, or is summoned. The
## cave's bosses each have their own way (entrance_cave.gd), the dark point's a scene of their own with
## the shot it is taken in (DemonScene), and the Inferno's bring theirs with them (StagedBoss.entrance).
## The game's own boss intro pause (TimeManager.begin_boss_intro) holds the battle and ends it;
## GameConfig.boss_intro_duration has to be TOTAL. With the reduced_motion setting the view cuts there and back
## (ViewCut) in place of gliding; screen_shake and reduce_flash tone it down. A boss that is not staged is fought at once.

signal finished

const Clips := preload("res://entities/enemy/cutscene/break_clips.gd")
const BreakFx := preload("res://levels/cave/enemies/break_fx.gd")
const SCREEN := preload("res://levels/cave/enemies/fx/break_screen.gdshader")
const TITLE_INK := preload("res://entities/enemy/cutscene/title_ink.gdshader")
const ViewCut := preload("res://entities/enemy/cutscene/view_cut.gd")
const RockSight := preload("res://entities/enemy/cutscene/demon/rock_sight.gd")
const Cave := preload("res://entities/enemy/cutscene/entrance_cave.gd")
const CaveBoss := preload("res://levels/cave/enemies/cave_boss.gd")
const WAYS := {
	&"leap": preload("res://entities/enemy/cutscene/entrance_leap.gd"),
	&"rise": preload("res://entities/enemy/cutscene/entrance_rise.gd"),
	&"summon": preload("res://entities/enemy/cutscene/entrance_summon.gd"),
}
## How each boss comes; one that is neither here nor in DemonScene and brings no scene of its own is not staged.
const COMES := {
	&"bulwark": &"leap", &"skeletal_centipede": &"rise", &"necromancer": &"summon",
	&"ice_golem": &"golem", &"cave_crystal": &"crystal", &"cave_abyss": &"abyss",
	&"cave_jailer": &"jailer", &"cave_shield": &"shield", &"cave_priest": &"priest",
}
## Each way's shot, by the same words as SHOTS in boss_break_cutscene.gd: three moments are as it
## begins, at the arrival and after. again: seconds after the arrival that the view is jolted once more.
const SHOTS := {
	&"leap": {"from": 40.0, "to": 20.0, "drift": -9.0, "pitch": [6.0, -3.0, -6.0], "shown": [14.0, 10.0, 6.8],
			"focus": [6.0, 2.4, 2.4], "kicks": [], "again": []},
	&"rise": {"from": -58.0, "to": -34.0, "drift": 12.0, "pitch": [20.0, 7.0, 2.0], "shown": [7.0, 8.4, 8.6],
			"focus": [0.6, 1.6, 2.3], "kicks": [0.25, 0.5, 0.75], "again": [0.67]},
	&"summon": {"from": 30.0, "to": 14.0, "drift": -8.0, "pitch": [24.0, 4.0, -5.0], "shown": [10.0, 9.0, 6.6],
			"focus": [1.2, 2.7, 2.1], "kicks": [], "again": []},
	&"golem": {"from": -46.0, "to": -24.0, "drift": 8.0, "pitch": [18.0, 5.0, -5.0], "shown": [8.0, 8.8, 7.2],
			"focus": [0.6, 1.9, 2.1], "kicks": [0.2, 0.45, 0.7], "again": []},
	&"crystal": {"from": -52.0, "to": -16.0, "drift": 14.0, "pitch": [20.0, 6.0, -4.0], "shown": [9.0, 9.0, 7.4],
			"focus": [1.0, 2.0, 2.1], "kicks": [], "again": [0.95]},
	&"abyss": {"from": -42.0, "to": -22.0, "drift": 9.0, "pitch": [14.0, 1.0, -6.0], "shown": [10.5, 10.5, 8.0],
			"focus": [2.2, 3.1, 2.4], "kicks": [], "again": [0.14]},
	&"jailer": {"from": -46.0, "to": -22.0, "drift": 8.0, "pitch": [6.0, -3.0, -6.0], "shown": [14.0, 10.0, 7.0],
			"focus": [5.6, 2.5, 2.2], "kicks": [0.1, 0.25, 0.4, 0.55], "again": [0.62]},
	&"shield": {"from": -60.0, "to": -14.0, "drift": 6.0, "pitch": [6.0, -2.0, -5.0], "shown": [14.0, 10.0, 7.2],
			"focus": [5.6, 2.5, 2.1], "kicks": [], "again": [0.34]},
	&"priest": {"from": -34.0, "to": -18.0, "drift": 8.0, "pitch": [24.0, 4.0, -5.0], "shown": [10.0, 9.6, 7.4],
			"focus": [1.2, 2.8, 2.2], "kicks": [], "again": [0.5]},
}
## The lettering of each boss's name: the campaign's by look (BossLooks), the others' by id.
const LOOK_TITLE := "res://ui/screens/bulwark_intro/looks/%s_title.png"
const CAVE_TITLE := "res://ui/screens/bulwark_intro/cave/%s_title.png"
const DEMON_TITLE := "res://ui/screens/bulwark_intro/demon/%s_title.png"
## The way of a boss that has a scene of its own.
const SCENE := &"scene"
## Where a look's colour and sounds come from when it has no armour break of its own.
const SOUL := {"color": Color("5df3ff"), "sound": &"priest"}

## Seconds: the way in, the arrival, the frame held there, the start of the way out, and the end.
## On a map with a RunWarmup LateWarmup compiles shaders at the arrival, so its stall falls in the held frame.
const IN := 0.42
const LAND := 0.75
const HITSTOP := 0.12
const OUT := 1.98
const TOTAL := 2.4
const TITLE_AT := 0.92
## How far right of the middle the boss ends up, as a share of the picture's height: the name is on the left.
const ASIDE := 0.24
const PERSPECTIVE_FOV := 45.0
const CLEARANCE := 9.0
const STAGE_HALF_WIDTH := 2.5
const WALL_REACH := 9.0
const OTHER_SIDES: Array[float] = [0.0, NAN, 90.0, -90.0, 180.0]
## The boss looks this far off the lens, for a three-quarter face.
const FACE_OFF := 0.35
## Farther than this from the view, or with the commander in the Hazard room, it cuts there: a glide would
## race over the whole map.
const GLIDE_MOST := 90.0
const BAR_SHARE := 0.11
const SHAKE := 0.34
const KICK := 0.1
const SHAKE_SECONDS := 0.55
const RUMBLE := 0.05
const FLASH := 0.6
const FLASH_SECONDS := 0.3
const SHADE := 0.75

var playing := false
## Slows the staging only; the pause has to be made longer by whoever sets it.
var speed := 1.0

var _boss: Enemy
var _model: Node3D
var _way := &"summon"
var _shot: Dictionary
var _fx: Node3D
## _fx, for a boss that has a scene of its own; null for the others.
var _scene: BreakFx
## The script of that scene, for a boss that brings its own.
var _own: GDScript
var _rocks := RockSight.new()
var _dark: DarknessRule
var _clip := &""
var _sound := &""
var _time := 0.0
var _landed := false
var _shake := 0.0
var _kicks: Array = []
var _again: Array = []
var _rest := Transform3D.IDENTITY
var _model_mode := Node.PROCESS_MODE_INHERIT
var _yaw := 0.0
var _skeleton: Skeleton3D
## What the boss was playing, and how fast: it goes on with it.
var _was_clip := &""
var _was_speed := 1.0
var _camera: Camera3D
var _previous: Camera3D
var _from: Dictionary = {}
var _turned := 0.0
## The third-person view is cut from instead of glided from (view_cut.gd), and what the shot is turned from.
var _cuts := false
var _base_yaw := 0.0
var _dip := ColorRect.new()
var _held := false
var _shake_scale := 1.0
var _flashes := true
var _hidden: Array[Node] = []
var _kept: Array[Array] = []
var _voices: Array = []
var _holder: Node
var _bars := CanvasLayer.new()
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _screen := ColorRect.new()
var _screen_material := ShaderMaterial.new()
var _title := Sprite2D.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_bars.layer = 120
	_bars.visible = false
	add_child(_bars)
	_screen_material.shader = SCREEN
	_screen.material = _screen_material
	_screen.anchor_right = 1.0
	_screen.anchor_bottom = 1.0
	_top.anchor_right = 1.0
	_bottom.anchor_right = 1.0
	_bottom.anchor_bottom = 1.0
	_top.color = Color.BLACK
	_bottom.color = Color.BLACK
	for rect: ColorRect in [_screen, _top, _bottom]:
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bars.add_child(rect)
	var ink := ShaderMaterial.new()
	ink.shader = TITLE_INK
	_title.material = ink
	_bars.add_child(_title)
	_dip.color = Color.BLACK
	_dip.anchor_right = 1.0
	_dip.anchor_bottom = 1.0
	_dip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bars.add_child(_dip)
	EventBus.enemy_spawned.connect(_on_enemy_spawned)


func _exit_tree() -> void:
	if playing:
		playing = false
		_give_back()


## The wave starts the intro and puts the boss on the map in the same frame.
func _on_enemy_spawned(enemy: Node) -> void:
	var boss := enemy as BossEnemy
	if boss == null or not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO):
		return
	if CoopMode.is_on() and has_entrance(boss):
		# The server stands as long as the players watch, and one who has nothing to see waits for the others.
		if CoopMode.is_client():
			play(boss)
	elif not play(boss):
		TimeManager.cut_boss_intro()


static func has_entrance(boss: BossEnemy) -> bool:
	return _own_of(boss) != null or COMES.has(boss.data.id) or DemonScene.has(boss.data.id)


static func _own_of(boss: BossEnemy) -> GDScript:
	return (boss as StagedBoss).entrance() if boss is StagedBoss else null


## Stages the entrance of a boss that has just been put where it is to stand. False when it is not.
func play(boss: BossEnemy) -> bool:
	if playing or not is_instance_valid(boss) or not boss.is_inside_tree():
		return false
	_previous = get_viewport().get_camera_3d()
	_model = boss.get_node_or_null(^"Model") as Node3D
	_own = _own_of(boss)
	if _previous == null or _model == null or not has_entrance(boss):
		return false
	playing = true
	_boss = boss
	_time = 0.0
	_landed = false
	_held = false
	_shake = 0.0
	_shake_scale = clampf(float(GameState.get_setting(&"screen_shake", 1.0)), 0.0, 1.0)
	_flashes = GameState.get_setting(&"reduce_flash", false) != true
	_way = COMES.get(boss.data.id, SCENE) if _own == null else SCENE
	if _own != null:
		_shot = _own.SHOT
	else:
		_shot = SHOTS[_way] if _way != SCENE else DemonScene.shot(boss.data.id, &"ENTER_SHOT")
	_kicks = (_shot.kicks as Array).duplicate()
	_again = (_shot.again as Array).duplicate()
	_rest = _model.transform
	_yaw = boss.rotation.y
	_model_mode = _model.process_mode
	if boss.anim_player != null:
		_was_clip = boss.anim_player.current_animation
		_was_speed = boss.anim_player.get_playing_speed()
	_model.process_mode = Node.PROCESS_MODE_ALWAYS
	_dark = DarknessRule.find(get_tree())
	if boss is StagedBoss:
		(boss as StagedBoss).be_filmed(true)
	_holder = boss.get_parent()
	_holder.child_entered_tree.connect(_keep_running)
	_make_clip()
	_set_camera()
	# It faces the lens from the start, so a body with weight has not to turn first.
	_face(0.0)
	_make_effect()
	_make_title()
	_clear_the_view()
	_bars.visible = true
	if _scene == null:
		_play_sound(StringName("break_charge_%s" % _sound))
	_show_moment()
	return true


## One mesh for each kind of material in the level, for ShaderWarmup: the run's own view looks down on the
## floor, so the woods and hills behind it are first drawn when an entrance or a break looks up.
func get_warmup_nodes() -> Array[Node]:
	var root := Node3D.new()
	var seen := {}
	for node in get_parent().find_children("*", "GeometryInstance3D", true, false):
		var multi := node as MultiMeshInstance3D
		var single := node as MeshInstance3D
		var mesh: Mesh = null
		if multi != null and multi.multimesh != null:
			mesh = multi.multimesh.mesh
		elif single != null and single.skin == null:
			mesh = single.mesh
		if mesh == null:
			continue
		var fresh := false
		for material: Material in ShaderWarmup._materials_of(node as GeometryInstance3D, mesh):
			var key := "" if material == null else "%s %s" % [_shader_kind(material), multi != null]
			if key != "" and not seen.has(key):
				seen[key] = true
				fresh = true
		if fresh:
			# Without its script and children: it only has to be drawn.
			var copy := node.duplicate(0) as Node
			for child in copy.get_children():
				copy.remove_child(child)
				child.free()
			root.add_child(copy)
	return [root]


## The same for materials that share one compiled shader: colours and numbers do not change it, but
## switches do, and whether each texture is there.
static func _shader_kind(material: Material) -> String:
	var custom := material as ShaderMaterial
	if custom != null:
		return str(custom.shader.get_instance_id()) if custom.shader != null else ""
	var parts := PackedStringArray()
	for property in material.get_property_list():
		if not property.usage & PROPERTY_USAGE_STORAGE or String(property.name).begins_with("resource_"):
			continue
		var value: Variant = material.get(property.name)
		match property.type:
			TYPE_BOOL, TYPE_INT:
				parts.append(str(int(value)))
			TYPE_OBJECT:
				parts.append("t" if value != null else "-")
	return ",".join(parts)


## Ends it now and leaves the boss standing where it belongs. The battle is not this stage's to start.
func stop() -> void:
	if not playing:
		return
	playing = false
	if not _landed and is_instance_valid(_fx):
		_fx.call(&"burst")
	_give_back()
	if is_instance_valid(_previous) and _previous.is_inside_tree():
		_previous.make_current()
	_camera.queue_free()
	finished.emit()


func _give_back() -> void:
	if is_instance_valid(_boss) and is_instance_valid(_model):
		_model.transform = _rest
		_model.visible = true
		_model.process_mode = _model_mode
		if _boss.anim_player != null and _boss.anim_player.has_animation(_was_clip):
			_boss.anim_player.play(_was_clip, 0.2, _was_speed if _was_speed != 0.0 else 1.0)
	if is_instance_valid(_dark):
		_dark.lift_for_shot(0.0)
	_scene = null
	if is_instance_valid(_holder) and _holder.child_entered_tree.is_connected(_keep_running):
		_holder.child_entered_tree.disconnect(_keep_running)
	for entry in _kept:
		if is_instance_valid(entry[0]):
			entry[0].process_mode = entry[1]
	_kept.clear()
	# After those: a voice of its own may be among them.
	if is_instance_valid(_boss) and _boss is StagedBoss:
		(_boss as StagedBoss).be_filmed(false)
	AudioManager.give_voices_back(_voices)
	_voices.clear()
	for node in _hidden:
		if is_instance_valid(node):
			node.call(&"show")
	_hidden.clear()
	_rocks.give_back()
	_bars.visible = false


func _process(delta: float) -> void:
	if not playing:
		return
	# The pause ends by itself on its own clock, or is dropped when the run is left.
	if not is_instance_valid(_boss) or not _boss.is_inside_tree() \
			or not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_INTRO):
		stop()
		return
	var held := TimeManager.is_paused_besides(TimeManager.REASON_BOSS_INTRO)
	if held != _held:
		_hold(held)
	if _held:
		return
	_time = minf(_time + delta / maxf(Engine.time_scale, 0.001) * speed, TOTAL)
	_shake = maxf(0.0, _shake - delta * SHAKE / SHAKE_SECONDS)
	if not _landed and not _kicks.is_empty() and _time / LAND >= _kicks[0]:
		_kicks.pop_front()
		_shake = maxf(_shake, KICK)
	if _landed and not _again.is_empty() and _time - LAND >= _again[0]:
		_again.pop_front()
		_shake = SHAKE
	if not _landed and _time >= LAND:
		_landed = true
		_shake = SHAKE
		if is_instance_valid(_fx):
			_fx.set(&"progress", 1.0)
			_fx.call(&"burst")
		if _scene == null:
			_play_sound(StringName("break_%s" % _sound))
	_show_moment()


## Freezes the shot, or lets it go on. The warm-up of shaders is not to be seen, so the picture stays
## for it; anything else (the pause menu) gets the screen to itself.
func _hold(held: bool) -> void:
	_held = held
	_bars.visible = not held or TimeManager.has_pause_reason(TimeManager.REASON_WARMUP)
	_model.process_mode = _model_mode if held else Node.PROCESS_MODE_ALWAYS
	for entry in _kept:
		if is_instance_valid(entry[0]):
			entry[0].process_mode = entry[1] if held else Node.PROCESS_MODE_ALWAYS


# --- the picture at _time

## The boss's own time: it stands still for the held frame, then makes up for it.
func _acted() -> float:
	if _time < LAND:
		return _time
	var since := _time - LAND
	if since < HITSTOP:
		return LAND + since * 0.12
	return lerpf(LAND + HITSTOP * 0.12, TOTAL, (since - HITSTOP) / (TOTAL - LAND - HITSTOP))


func _show_moment() -> void:
	var acted := _acted()
	var out := smoothstep(OUT, TOTAL, _time)
	var k := smoothstep(0.0, IN, _time) * (1.0 - out)
	var gathered := clampf(_time / LAND, 0.0, 1.0)
	var since := maxf(0.0, _time - LAND)
	var settled := 1.0 - pow(1.0 - clampf((since - HITSTOP) / 0.5, 0.0, 1.0), 3.0) if _landed else 0.0
	var drift := clampf(since / (OUT - LAND), 0.0, 1.0)

	# It goes back to the way it was facing as the view leaves it.
	var close := ViewCut.closeness(_time, TOTAL) if _cuts else k
	var turned_back := (1.0 if _landed and close == 0.0 else 0.0) if _cuts else out
	_dip.color.a = ViewCut.darkness(_time, TOTAL) if _cuts else 0.0
	_face(turned_back)
	if is_instance_valid(_dark):
		_dark.lift_for_shot(close)
	if _way == SCENE:
		if is_instance_valid(_scene):
			_model.transform = (_scene.call(&"place", acted) as Transform3D) * _rest
			_scene.run(acted)
	else:
		var place: Transform3D = Cave.place(_way, acted) if Cave.ACTS.has(_way) else WAYS[_way].place(acted)
		_model.transform = place * _rest
		_model.visible = _landed or not _way in [&"summon", &"priest"]
	if Cave.ACTS.has(_way):
		if Cave.has_clips(_boss.anim_player, _way):
			Cave.pose(_boss.anim_player, _skeleton, _way, acted)
	elif _clip != &"":
		_boss.anim_player.play(_clip, 0.0)
		_boss.anim_player.seek(acted, true)
		_boss.anim_player.pause()
	if not _landed and is_instance_valid(_fx):
		_fx.set(&"progress", gathered)

	_top.anchor_bottom = BAR_SHARE * k
	_bottom.anchor_top = 1.0 - BAR_SHARE * k
	_screen_material.set_shader_parameter(&"shade", float(_shot.get("shade", SHADE)) * k * (0.6 + 0.4 * gathered - 0.35 * settled))
	_screen_material.set_shader_parameter(&"flash",
			FLASH * pow(clampf(1.0 - since / FLASH_SECONDS, 0.0, 1.0), 2.0) if _landed and _flashes else 0.0)
	_place_title(1.0 if turned_back == 1.0 else out)
	_aim(close, gathered, settled, drift)


## Turned to the lens, but for the share of the way back it has come.
func _face(turned_back: float) -> void:
	var lens_yaw := _base_yaw + deg_to_rad(float(_shot.to) + float(_shot.drift) * 0.5 + _turned)
	var faced := lerp_angle(lens_yaw - FACE_OFF - _rest.basis.get_euler().y, _yaw, turned_back)
	if _boss is CaveBoss:
		# Its look turns after its body, which the pause holds back.
		(_boss as CaveBoss).snap_pose(faced)
	else:
		_boss.rotation.y = faced


func _aim(k: float, gathered: float, settled: float, drift: float) -> void:
	var size := _boss.scale.y
	var smooth := smoothstep(0.0, 1.0, gathered)
	var turn := lerpf(_shot.from, _shot.to, smooth) + float(_shot.drift) * drift + _turned
	var shown := _three(_shot.shown, smooth, settled) * size * (1.0 - 0.07 * drift)
	var looked := _boss.global_position + Vector3.UP * _three(_shot.focus, smooth, settled) * size
	var at: Vector3 = (_from.at as Vector3).lerp(looked, k)
	var yaw := lerp_angle(_from.yaw, _base_yaw + deg_to_rad(turn), k)
	var pitch := lerpf(_from.pitch, deg_to_rad(_three(_shot.pitch, smooth, settled)), k)
	at -= Vector3(cos(yaw), 0.0, -sin(yaw)) * ASIDE * shown * k * smooth
	var distance := lerpf(_from.distance, shown * 0.5 / tan(deg_to_rad(PERSPECTIVE_FOV) * 0.5), k)
	var height := lerpf(_from.height, shown, k)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.global_position = at + back * distance
	# Looking up at it never takes the lens under the floor.
	_camera.global_position.y = maxf(_camera.global_position.y, _boss.global_position.y - float(_shot.get("aloft", 0.0)) + 0.35)
	_camera.look_at(at)
	_camera.fov = rad_to_deg(2.0 * atan(height * 0.5 / distance))
	_camera.near = lerpf(_previous.near, maxf(_previous.near, distance - CLEARANCE * size), k)
	var shake := (_shake + (0.0 if _landed else RUMBLE * gathered * k)) * _shake_scale
	_camera.h_offset = _previous.h_offset * (1.0 - k) + sin(_time * 71.0) * shake
	_camera.v_offset = _previous.v_offset * (1.0 - k) + sin(_time * 53.0) * shake


## One of a shot's three moments: as it begins, at the arrival, after.
static func _three(moments: Array, gathered: float, settled: float) -> float:
	return lerpf(lerpf(moments[0], moments[1], gathered), moments[2], settled)


## The name comes down on the left of the picture and is gone with it.
func _place_title(out: float) -> void:
	var land := clampf((_time - TITLE_AT) / 0.1, 0.0, 1.0)
	_title.visible = land > 0.0 and _title.texture != null
	if not _title.visible:
		return
	var view := get_viewport().get_visible_rect().size
	var unit := minf(view.x / 1920.0, view.y / 1080.0)
	var full := minf(760.0 / _title.texture.get_width(), 330.0 / _title.texture.get_height()) * unit
	_title.scale = Vector2.ONE * full * lerpf(2.1, 1.0, 1.0 - pow(1.0 - land, 3.0))
	_title.rotation = lerpf(-0.12, 0.0, land)
	var creep := 26.0 * unit * (_time - TITLE_AT)
	_title.position = Vector2(490.0 * unit + creep - 500.0 * unit * out * out, view.y - 330.0 * unit)
	_title.modulate.a = minf(1.0, land * 3.0) * (1.0 - out)


# --- set-up

func _make_clip() -> void:
	_clip = &""
	var found := _model.find_children("*", "Skeleton3D", true, false)
	_skeleton = found[0] as Skeleton3D if not found.is_empty() else null
	if _way == SCENE or _skeleton == null or _boss.anim_player == null or Cave.ACTS.has(_way):
		return
	_clip = Clips.make(_boss.anim_player, _skeleton, StringName("enter_%s" % _way), WAYS[_way].recipe())


func _make_effect() -> void:
	var look := _way if Cave.ACTS.has(_way) else BossLooks.of(_boss.data.id, _boss.spawn_wave)
	var known: bool = BreakFx.STYLES.has(look)
	var colour: Color = BreakFx.STYLES[look].color if known else SOUL.color
	if _own != null:
		look = _own.STYLE
		colour = BreakFx.STYLES[look].color
	elif _way == SCENE:
		look = _boss.data.id
		colour = DemonScene.BOSSES[look]
	_sound = look if known else SOUL.sound
	_screen_material.set_shader_parameter(&"flash_tint", colour.lerp(Color.WHITE, 0.75))
	if _way == SCENE:
		_scene = _own.new() if _own != null else DemonScene.of(_boss.data.id)
		_fx = _scene
	elif _way == &"priest":
		# His own rite, with the column gone sooner.
		_fx = WAYS[&"summon"].new()
	else:
		_fx = CaveBoss.BREAK_LOOKS[_way].new() if Cave.ACTS.has(_way) else WAYS[_way].new()
	_fx.call(&"setup", _boss, look)
	_fx.set(&"_color", colour)
	_fx.set(&"lean", PhoneInput.enabled)
	_fx.set(&"progress", 0.0)
	_holder.add_child(_fx)


## Path of a boss's lettering, empty for one that has none.
static func title_art(boss_id: StringName, wave := 0) -> String:
	if DemonScene.has(boss_id):
		return DEMON_TITLE % boss_id
	var look := BossLooks.of(boss_id, wave)
	if look != &"":
		return LOOK_TITLE % look
	return CAVE_TITLE % boss_id if BossData.find(boss_id) is CaveBossData else ""


func _make_title() -> void:
	var art: String = _own.TITLE if _own != null else title_art(_boss.data.id, _boss.spawn_wave)
	_title.texture = load(art) if art != "" else null


func _play_sound(cue: StringName) -> void:
	EventBus.bulwark_sfx.emit(_boss.get_instance_id(), cue)
	_voices.append_array(AudioManager.keep_voices_through_pause())


## A camera of its own that starts on the game's picture, drawn in perspective from the start.
func _set_camera() -> void:
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.environment = _previous.environment
	_camera.attributes = _previous.attributes
	_camera.far = _previous.far
	_camera.keep_aspect = _previous.keep_aspect
	var back := _previous.global_basis.z.normalized()
	var focus := _boss.global_position + Vector3.UP * 2.0 * _boss.scale.y
	var distance := maxf((_previous.global_position - focus).dot(back), 1.0)
	var height := _previous.size
	if _previous.projection == Camera3D.PROJECTION_PERSPECTIVE:
		height = 2.0 * distance * tan(deg_to_rad(_previous.fov) * 0.5)
	_from = {"at": _previous.global_position - back * distance, "yaw": atan2(back.x, back.z),
			"pitch": asin(clampf(back.y, -1.0, 1.0)), "height": height, "distance": distance}
	_base_yaw = ViewCut.base_yaw(_previous) if ViewCut.is_needed(_previous) else float(_from.yaw)
	var off := _previous.global_position - _boss.global_position
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	_cuts = ViewCut.is_needed(_previous) or Vector2(off.x, off.z).length() > GLIDE_MOST \
			or (rig != null and rig.is_in_hazard_trial()) \
			or (_way == SCENE and ViewCut.is_far(_previous, _boss.global_position)) \
			or GameState.get_setting(&"reduced_motion", false) == true
	_turned = RockSight.find_turn(_boss, _shot, _base_yaw) if _way == SCENE else _clear_side(_base_yaw)
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.make_current()


## Degrees to add to the shot's angles so that no Fortress wall stands between lens and boss.
func _clear_side(base: float) -> float:
	var space := _previous.get_world_3d().direct_space_state
	var from := _boss.global_position + Vector3.UP * 2.0 * _boss.scale.y
	for other in OTHER_SIDES:
		var turned: float = -2.0 * float(_shot.to) if is_nan(other) else other
		var yaw := base + deg_to_rad(float(_shot.to) + turned)
		var query := PhysicsRayQueryParameters3D.create(from, from + Vector3(sin(yaw), 0.0, cos(yaw)) * WALL_REACH)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or not (hit.collider as Node).is_in_group(&"fortress"):
			return turned
	return 0.0


## Hides the HUD, and whoever stands between the lens and the boss or where it comes down.
func _clear_the_view() -> void:
	var run: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for node in run.find_children("*", "CanvasLayer", true, false):
		var layer := node as CanvasLayer
		if layer != _bars and layer.visible:
			layer.hide()
			_hidden.append(layer)
	var yaw := _base_yaw + deg_to_rad(float(_shot.to) + _turned)
	var toward := Vector3(sin(yaw), 0.0, cos(yaw))
	var half := float(_shot.get("clear", STAGE_HALF_WIDTH))
	var units := get_tree().get_nodes_in_group(&"enemy") + get_tree().get_nodes_in_group(&"commander") \
			+ get_tree().get_nodes_in_group(SkillActor.SHOWN)
	if _way == SCENE:
		_rocks.clear(_boss, _shot, _base_yaw + deg_to_rad(_turned))
	for node in units:
		var unit := node as Node3D
		if unit == null or unit == _boss or not unit.visible:
			continue
		var off := unit.global_position - _boss.global_position
		off.y = 0.0
		var ahead := off.dot(toward)
		if off.length() < half or (ahead > 0.0 and (off - toward * ahead).length() < half + ahead * 0.4):
			unit.hide()
			_hidden.append(unit)


func _keep_running(node: Node) -> void:
	_kept.append([node, node.process_mode])
	node.process_mode = Node.PROCESS_MODE_ALWAYS
