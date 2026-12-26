extends "res://levels/inferno/monster_preview.gd"
## The boss bench with the brutes' and the two knights' moves acted out: a stand-in hero, the floor warnings
## and rough effects, so a move can be judged before it is built into the game. A move is shown, then
## shown again the other way (answered, or not). Under tools/, so no build takes it.

const Fx := preload("res://levels/inferno/enemies/inferno_fx.gd")
const CaveFx := preload("res://levels/cave/enemies/cave_fx.gd")
const HERO: PackedScene = preload("res://contents/assets/characters/fox_commander/fox_commander_model.tscn")
const MONSTER := "res://contents/assets/characters/inferno_monsters/%s.glb"
const KIND := &"boss_preview"
const IDLE := "general/Idle_A"
const RUN := "move/Running_A"
const DASH := "advance/Dodge_Forward"
const HURT := "general/Hit_A"
const CHOP := "skill/Melee_1H_Attack_Chop"
## Key: [boss, move, name].
const DEMOS := {
	KEY_Q: ["vac_lua", "_nap_lo", "Vạc Lửa · Nạp Lò"],
	KEY_W: ["vac_lua", "_nung_dat", "Vạc Lửa · Nung Đất"],
	KEY_E: ["vac_lua", "_no_lo", "Vạc Lửa · Nổ Lò"],
	KEY_A: ["thiet_quyen", "_de_bua", "Thiết Quyền · Đe và Búa"],
	KEY_S: ["thiet_quyen", "_dong_dinh", "Thiết Quyền · Đóng Đinh"],
	KEY_D: ["thiet_quyen", "_quyen_trang", "Thiết Quyền · Quyền Trắng"],
	KEY_C: ["thiet_quyen", "_tom_thieu", "Thiết Quyền · Tóm Thiêu"],
	KEY_V: ["hoa_son", "_quat_tay", "Hỏa Sơn · Quật Tay"],
	KEY_B: ["hoa_son", "_gia_dat", "Hỏa Sơn · Giã Đất"],
	KEY_Z: ["hoa_son", "_phun_trao", "Hỏa Sơn · Phun Trào"],
	KEY_X: ["hoa_son", "_ngoi_no", "Hỏa Sơn · Ngòi Nổ"],
	KEY_T: ["xich_kiem", "_chem_kiem", "Xích Kiếm · Chém Kiếm"],
	KEY_Y: ["xich_kiem", "_bo_kiem", "Xích Kiếm · Bổ Kiếm"],
	KEY_U: ["xich_kiem", "_dam_dat", "Xích Kiếm · Dậm Đất"],
	KEY_I: ["xich_kiem", "_cam_kiem", "Xích Kiếm · Cắm Kiếm"],
	KEY_F: ["tan_ky", "_quet_co", "Tàn Kỳ · Quét Cờ"],
	KEY_G: ["tan_ky", "_dam_co", "Tàn Kỳ · Đâm Cờ"],
	KEY_H: ["tan_ky", "_trieu_quan", "Tàn Kỳ · Triệu Quân"],
	KEY_J: ["tan_ky", "_goi_loc", "Tàn Kỳ · Gọi Lốc"],
	KEY_K: ["tan_ky", "_co_tan", "Tàn Kỳ · Cờ Tàn"],
	KEY_F1: ["rock_dragon", "_long_cao", "Viêm Long, phase 1 · Cào"],
	KEY_F2: ["rock_dragon", "_long_can", "Viêm Long, phase 1 · Cắn"],
	KEY_F3: ["rock_dragon", "_long_gam", "Viêm Long, phase 1 · Gầm"],
	KEY_F4: ["rock_dragon", "_long_phun", "Viêm Long, phase 1 · Phun Lửa"],
	KEY_F5: ["rock_dragon", "_long_bay", "Viêm Long, hết phase 1 · Vút Lên Trời"],
	KEY_O: ["viem_long_p2", "_long_laser", "Viêm Long, phase 2 · Laser"],
	KEY_P: ["viem_long_p2", "_long_bo_nhao", "Viêm Long, phase 2 · Bổ Nhào"],
	KEY_L: ["viem_long", "_long_cao_can_lua", "Viêm Long, phase 3 · Cào Cắn Lửa"],
	KEY_N: ["viem_long", "_long_gam_lon", "Viêm Long, phase 3 · Gầm"],
	KEY_M: ["viem_long", "_long_laser_dat", "Viêm Long, phase 3 · Laser"],
	KEY_F6: ["viem_long", "_long_laser_quet", "Viêm Long, phase 3 · Laser Quét"],
}
const DEMO_HELP := """
DIỄN THỬ ĐÒN (mỗi đòn tự lặp, lần lượt: hero xử lý được / không xử lý được)
Vạc Lửa        Q  Nạp Lò         W  Nung Đất      E  Nổ Lò
Hỏa Sơn        V  Quật Tay       B  Giã Đất
               Z  Phun Trào      X  Ngòi Nổ
Thiết Quyền    A  Đe và Búa      S  Đóng Đinh     D  Quyền Trắng
               C  Tóm Thiêu
Xích Kiếm      T  Chém Kiếm      Y  Bổ Kiếm
               U  Dậm Đất        I  Cắm Kiếm
Tàn Kỳ         F  Quét Cờ        G  Đâm Cờ
               H  Triệu Quân     J  Gọi Lốc       K  Cờ Tàn
Viêm Long 1    F1  Cào    F2  Cắn    F3  Gầm    F4  Phun Lửa    F5  Vút Lên Trời
Viêm Long 2    O  Laser          P  Bổ Nhào
Viêm Long 3    L  Cào Cắn Lửa    N  Gầm           M  Laser    F6  Laser Quét
R  diễn lại kiểu kia        Esc hoặc ↑  về hàng boss"""
const PAUSE := 1.8
const DEMO_PITCH := 0.42

var _demo := KEY_NONE
var _token := 0
var _round := 0
var _time := 0.0
var _stage: Node3D
var _boss: Node3D
var _boss_anim: AnimationPlayer
var _bones: Skeleton3D
var _home := Vector3.ZERO
var _hero: Node3D
var _hero_anim: AnimationPlayer
var _hero_meshes: Array = []
var _glows: Array = []  # [node, bone name, offset in the bone]
var _bareheaded := false  # Tàn Kỳ has thrown its helmet away
var _caught := false  # the hero hangs in Thiết Quyền's talons
var _roll_till := 0.0  # the hero is rolling until then: the raked beam passes over them
var _borrowed: Array[Node] = []  # nodes a move hangs on the boss itself
var _extras: Array[Node3D] = []  # the labels and the grunt, out of the way during a move
var _warnings: TelegraphFxManager
var _note: Label
var _fuse_demons: Array[Node3D] = []
var _look := Vector3.ZERO
var _reach := 14.0
var _around := 0.9
var _side := 0.0  # where a close-up came round from, while it lasts
var _close := false


func _ready() -> void:
	super._ready()
	for child in get_children():
		if child is Label3D or child.scene_file_path == GRUNT:
			_extras.append(child as Node3D)
	for layer in find_children("*", "CanvasLayer", false, false):
		var help := Label.new()
		help.text = DEMO_HELP
		help.add_theme_color_override(&"font_color", Color(1.0, 0.82, 0.55))
		layer.get_child(0).add_child(help)
		_note = Label.new()
		_note.add_theme_font_size_override(&"font_size", 26)
		_note.add_theme_color_override(&"font_outline_color", Color.BLACK)
		_note.add_theme_constant_override(&"outline_size", 6)
		_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_note.offset_top = -90.0
		layer.add_child(_note)
	_lend_clips()
	_warnings = TelegraphFxManager.new()
	add_child(_warnings)


func _process(delta: float) -> void:
	if _demo == KEY_NONE:
		super._process(delta)
		return
	_time += delta
	var away := Vector3(sin(_around) * cos(DEMO_PITCH), sin(DEMO_PITCH), cos(_around) * cos(DEMO_PITCH))
	_camera.position = _camera.position.lerp(_look + away * _reach * _zoom, 1.0 - exp(-6.0 * delta))
	_camera.look_at(_look)
	for glow: Array in _glows:
		(glow[0] as Node3D).global_position = _on_bone(glow[1], glow[2])
	if _caught:
		_hero.position = _on_bone("hand_R", TALON_GRIP) + Vector3.DOWN * 0.95


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		if DEMOS.has(key.physical_keycode):
			_round = _round + 1 if key.physical_keycode == _demo else 0
			_start(key.physical_keycode)
			return
		if _demo != KEY_NONE:
			if key.physical_keycode == KEY_R:
				_round += 1
				_start(_demo)
				return
			if key.physical_keycode in [KEY_UP, KEY_LEFT, KEY_RIGHT, KEY_ESCAPE] or CLIP_KEYS.has(key.physical_keycode):
				_end()
	if _demo == KEY_NONE:
		super._unhandled_input(event)
		return
	var drag := event as InputEventMouseMotion
	if drag != null and drag.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_around -= drag.relative.x * 0.008
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed:
		if wheel.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(_zoom * 0.9, 0.4)
		elif wheel.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(_zoom * 1.1, 2.0)


# ---------------------------------------------------------------- the stage

func _start(key: Key) -> void:
	var fresh := key != _demo
	_clear()
	_demo = key
	var who: String = DEMOS[key][0]
	_boss = _holders[_names.find(BOSS_NAMES[who])]
	_home = BOSS_AT[who]
	for holder in _holders:
		holder.visible = holder == _boss
	for extra in _extras:
		extra.visible = false
	_boss_anim = _boss.find_children("*", "AnimationPlayer", true, false)[0]
	if not _boss_anim.mixer_applied.is_connected(_keep_bare):
		_boss_anim.mixer_applied.connect(_keep_bare)
	_bones = _boss.find_children("*", "Skeleton3D", true, false)[0]
	_stage = Node3D.new()
	add_child(_stage)
	_time = 0.0
	if fresh:
		_zoom = 1.0
		_around = 0.95
	_title.text = DEMOS[key][2]
	_say("")
	call(DEMOS[key][1], _round % 2)


func _clear() -> void:
	_token += 1
	_glows.clear()
	_fuse_demons.clear()
	for node in _borrowed:
		node.queue_free()
	_borrowed.clear()
	_caught = false
	_roll_till = 0.0
	if _close:
		_close = false
		_around = _side
	if _bareheaded:
		_bareheaded = false
		_bones.set_bone_pose_scale(_bones.find_bone("helm"), Vector3.ONE)
	_warnings.clear()
	if _stage != null:
		_stage.queue_free()
		_stage = null
	if _boss != null:
		_boss.position = _home
		_boss.rotation = Vector3.ZERO
		_boss_anim.speed_scale = 1.0
		_boss_flash(null)


func _end() -> void:
	_clear()
	_demo = KEY_NONE
	for holder in _holders:
		holder.visible = true
	for extra in _extras:
		extra.visible = true
	_say("")
	_play(_clip)
	_frame(_focus)


## Waits until the showing has run this long; false when another took its place meanwhile.
func _until(seconds: float) -> bool:
	var token := _token
	while token == _token and _time < seconds:
		await get_tree().process_frame
	return token == _token


func _again() -> void:
	if await _until(_time + PAUSE):
		_round += 1
		_start(_demo)


func _say(text: String) -> void:
	_note.text = text


func _camera_on(offset: Vector3, reach: float) -> void:
	_look = _home + offset
	_reach = reach


func _at(x: float, z: float, y := 0.0) -> Vector3:
	return _home + Vector3(x, y, z)


func _bone(bone: String) -> Vector3:
	return _on_bone(bone, Vector3.ZERO)


## A point carried by a bone, given in the bone's own frame.
func _on_bone(bone: String, offset: Vector3) -> Vector3:
	return _bones.global_transform * (_bones.get_bone_global_pose(_bones.find_bone(bone)) * offset)


func _boss_play(clip: String, then := "idle") -> void:
	_boss_anim.stop()
	_boss_anim.clear_queue()
	_boss_anim.play(clip, 0.2)
	if then != "":
		_boss_anim.queue(then)


func _boss_flash(material: Material) -> void:
	for mesh: GeometryInstance3D in _boss.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = material


func _boss_struck(text: String) -> void:
	_boss_flash(HIT_FLASH)
	_tag(_bone("head") + Vector3.UP * 0.8, text, Color(1.0, 0.92, 0.6))
	var token := _token
	await get_tree().create_timer(0.1).timeout
	if token == _token:
		_boss_flash(null)


# ---------------------------------------------------------------- the stand-in hero

func _make_hero(at: Vector3) -> void:
	_hero = HERO.instantiate()
	_stage.add_child(_hero)
	_hero.position = at
	_face(_hero, _home)
	_hero_anim = _hero.find_child("FoxAnimationPlayer", true, false)
	for clip: String in [IDLE, RUN]:
		_hero_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_hero_meshes = _hero.find_children("*", "MeshInstance3D", true, false)
	_hero_anim.play(IDLE)


func _face(node: Node3D, target: Vector3) -> void:
	var way := target - node.position
	if Vector2(way.x, way.z).length() > 0.05:
		node.rotation.y = atan2(way.x, way.z)


func _hero_play(clip: String, seconds := 0.0, then := IDLE) -> void:
	_hero_anim.speed_scale = 1.0
	_hero_anim.stop()
	_hero_anim.clear_queue()
	var speed := 1.0 if seconds <= 0.0 else _hero_anim.get_animation(clip).length / seconds
	_hero_anim.play(clip, 0.08, speed)
	if then != "" and clip != RUN and clip != IDLE:
		_hero_anim.queue(then)


func _run(to: Vector3, seconds: float) -> void:
	_face(_hero, to)
	_hero_play(RUN)
	var tween := _stage.create_tween()
	tween.tween_property(_hero, "position", to, seconds)
	tween.tween_callback(_hero_play.bind(IDLE))


## A run through these points, one after another, in so many seconds in all.
func _run_along(points: Array, seconds: float) -> void:
	var total := 0.0
	var from := _hero.position
	for point: Vector3 in points:
		total += from.distance_to(point)
		from = point
	_hero_play(RUN)
	var tween := _stage.create_tween()
	from = _hero.position
	for point: Vector3 in points:
		var way := point - from
		tween.tween_callback(func() -> void: _hero.rotation.y = atan2(way.x, way.z))
		tween.tween_property(_hero, "position", point, seconds * way.length() / total)
		from = point
	tween.tween_callback(_hero_play.bind(IDLE))


func _dash(to: Vector3) -> void:
	_roll_till = _time + 0.3
	_face(_hero, to)
	_hero_play(DASH, 0.34)
	_stage.create_tween().tween_property(_hero, "position", to, 0.3).set_ease(Tween.EASE_OUT)


func _hero_wear(material: Material) -> void:
	for mesh: GeometryInstance3D in _hero_meshes:
		mesh.material_overlay = material


func _hurt(percent: int, note: String) -> void:
	_tag(_hero.position + Vector3.UP * 2.3, "−%d%% máu" % percent, Color(1.0, 0.3, 0.22))
	_hero_play(HURT, 0.5)
	_hero_wear(HIT_FLASH)
	Fx.flash(_stage, _hero.position + Vector3.UP, Fx.RED, 1.8)
	_say(note)
	var token := _token
	await get_tree().create_timer(0.12).timeout
	if token == _token:
		_hero_wear(null)


func _tag(at: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 72
	label.outline_size = 16
	label.pixel_size = 0.008
	label.modulate = color
	_stage.add_child(label)
	label.global_position = at
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 0.9, 0.9)
	tween.tween_callback(label.queue_free)


## A line of text that stays over something until changed.
func _plate(at: Vector3, text: String) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 60
	label.outline_size = 14
	label.pixel_size = 0.008
	label.modulate = Color(1.0, 0.75, 0.4)
	_stage.add_child(label)
	label.global_position = at
	return label


# ---------------------------------------------------------------- warnings and props

func _warn_ring(at: Vector3, radius: float, seconds: float) -> void:
	EventBus.telegraph_started.emit(KIND, at, radius, seconds)


func _warn_sector(at: Vector3, yaw: float, reach: float, arc: float, seconds: float) -> void:
	EventBus.melee_telegraph_started.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)), reach, arc, 0.0, seconds)


func _warn_box(at: Vector3, yaw: float, length: float, width: float, seconds: float) -> void:
	EventBus.melee_telegraph_started.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)), length, 0.0, width, seconds)


func _turn_warning(at: Vector3, yaw: float) -> void:
	EventBus.telegraph_turned.emit(KIND, at, Vector3(sin(yaw), 0, cos(yaw)))


func _monster(id: String, at: Vector3, clip: String) -> Node3D:
	var node := (load(MONSTER % id) as PackedScene).instantiate() as Node3D
	_stage.add_child(node)
	node.position = at
	var players := node.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty() and (players[0] as AnimationPlayer).has_animation(clip):
		(players[0] as AnimationPlayer).play(clip)
	return node


func _pop(node: Node3D, radius := 0.8) -> void:
	Fx.blast(_stage, node.position, radius)
	node.queue_free()


func _ball(at: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 10
	sphere.rings = 5
	var node := MeshInstance3D.new()
	node.mesh = sphere
	node.material_override = material
	_stage.add_child(node)
	node.global_position = at
	return node


func _lob(node: Node3D, to: Vector3, seconds: float, height: float, landed: Callable) -> void:
	var from := node.global_position
	var tween := node.create_tween()
	tween.tween_method(func(u: float) -> void:
		node.global_position = from.lerp(to, u) + Vector3.UP * height * 4.0 * u * (1.0 - u), 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		landed.call()
		node.queue_free())


func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material


# ---------------------------------------------------------------- Vạc Lửa

func _nap_lo(way: int) -> void:
	var stop := way == 0
	_camera_on(Vector3(0, 1.3, 1.6), 14.0)
	_make_hero(_at(3.6, 3.6))
	var heat := _plate(_at(0, 0, 3.7), "Lửa Lò  ○○○")
	var coals: Array[Node3D] = [Fx.orb(_stage, _at(-1.7, 2.7, 0.2), 0.34), Fx.orb(_stage, _at(1.5, 2.1, 0.2), 0.34)]
	var slimes: Array[Node3D] = [_monster("fire_slime", _at(-3.8, 3.6), "walk"),
			_monster("fire_slime", _at(0.6, 6.4), "walk")]
	for slime in slimes:
		_face(slime, _home)
	_boss_play("nap_lo")
	_say("Nạp Lò: nó kéo song sắt, hít quỷ và than vào bụng. Mỗi thứ lọt vào là +1 nấc lửa.")
	var mouth := _at(0, 0.75, 1.45)
	_stage.create_tween().tween_property(slimes[0], "position", _at(-0.3, 1.1), 2.1).set_delay(0.0)
	_stage.create_tween().tween_property(slimes[1], "position", _at(0.2, 1.1), 2.9).set_delay(0.7)
	var full := 0
	var swallow := func(thing: Node3D) -> void:
		var tween := thing.create_tween().set_parallel()
		tween.tween_property(thing, "position", mouth, 0.24)
		tween.tween_property(thing, "scale", Vector3.ONE * 0.2, 0.24)
		tween.chain().tween_callback(thing.queue_free)
	if stop:
		if not await _until(1.5):
			return
		_say("Hero dash xuyên cục than để dập nó.")
		_dash(_at(0.9, 1.9))
		if not await _until(1.68):
			return
		_pop(coals[1], 0.6)
	if not await _until(2.1):
		return
	swallow.call(slimes[0])
	if not await _until(2.34):
		return
	full += 1
	heat.text = "Lửa Lò  " + "●".repeat(full) + "○".repeat(3 - full)
	Fx.flash(_stage, mouth, Fx.GOLD, 2.2)
	if stop:
		_say("Rồi chạy tới giết con quỷ trước khi nó tới miệng lò.")
		_run(_at(1.1, 2.3), 0.6)
	_stage.create_tween().tween_property(coals[0], "global_position", mouth, 0.45).set_delay(0.4)
	if not await _until(3.0):
		return
	if stop:
		_face(_hero, slimes[1].position)
		_hero_play(CHOP, 0.4)
	if not await _until(3.2):
		return
	coals[0].queue_free()
	full += 1
	heat.text = "Lửa Lò  " + "●".repeat(full) + "○".repeat(3 - full)
	Fx.flash(_stage, mouth, Fx.GOLD, 2.2)
	if stop:
		_pop(slimes[1])
	if not await _until(3.6):
		return
	if not stop:
		swallow.call(slimes[1])
		if not await _until(3.9):
			return
		full += 1
		heat.text = "Lửa Lò  ●●●"
		Fx.flash(_stage, mouth, Fx.GOLD, 3.2)
		Fx.embers(_stage, mouth, 24, 5.0)
		_say("Bỏ mặc: đủ 3 nấc, sắp Nổ Lò (phím E).")
	else:
		_say("Chặn được hai thứ: lò chỉ lên 2 nấc.")
	if not await _until(5.3):
		return
	_again()


func _nung_dat(way: int) -> void:
	var shake_off := way == 0
	_camera_on(Vector3(0, 1.3, 2.8), 15.0)
	_make_hero(_at(0, 5.4))
	var clay := _flat(Color(0.55, 0.34, 0.2, 0.45))
	var layers := 0
	var side := 1.0
	for throw in 3:
		var from := _time
		_boss_play("nung_dat", "")
		var yaw := atan2(_hero.position.x - _home.x, _hero.position.z - _home.z)
		_boss.rotation.y = yaw
		if throw == 0:
			_say("Nung Đất: ba cục đất sét ướt. Trúng là đất bám, mỗi lớp làm chậm 15%.")
		_warn_sector(_home, yaw, 7.5, 46.0, 1.95)
		if not await _until(from + 1.55):
			return
		var hand := _bone("hand_L")
		for spread: float in [-0.3, 0.0, 0.3]:
			var glob := _ball(hand, 0.24, _flat(Color(0.5, 0.3, 0.18)))
			var reach := Vector2(_hero.position.x - _home.x, _hero.position.z - _home.z).length()
			var to := _home + Vector3(sin(yaw + spread), 0.35, cos(yaw + spread)) * Vector3(reach, 1, reach)
			_lob(glob, to, 0.42, 0.9, Fx.dust.bind(_stage, to, 0.7, 6, Color(0.5, 0.32, 0.2)))
		if not await _until(from + 1.97):
			return
		layers += 1
		clay = _flat(Color(0.55, 0.34, 0.2, 0.28 + 0.22 * layers))
		_hero_wear(clay)
		_tag(_hero.position + Vector3.UP * 2.3, "đất %d lớp" % layers, Color(0.95, 0.7, 0.45))
		_hero_play(HURT, 0.4)
		if shake_off:
			if not await _until(from + 2.35):
				return
			_say("Dash một cái là rũ được một lớp, nhưng tốn cú né.")
			side = -side
			_dash(_at(1.7 * side, 5.4))
			Fx.rocks(_stage, _hero.position + Vector3.UP, 8, 1.2, 0.16, 0.0)
			layers -= 1
			_hero_wear(null)
		if not await _until(from + 2.85):
			return
	if shake_off:
		_say("Rũ kịp sau mỗi cục: không bao giờ bị nung cứng.")
		if not await _until(_time + 0.6):
			return
		_again()
		return
	_say("Lớp thứ ba nung cứng: hero thành tượng, và nó lao tới.")
	_hero_wear(_flat(Color(0.42, 0.34, 0.3, 0.95)))
	_hero_anim.speed_scale = 0.0
	Fx.embers(_stage, _hero.position + Vector3.UP, 20, 3.0)
	_boss_play("walk", "")
	var charge := _time
	var toward := _hero.position + (_home - _hero.position).normalized() * 1.9
	_stage.create_tween().tween_property(_boss, "position", toward, 0.9)
	if not await _until(charge + 0.9):
		return
	_boss_play("nen")
	if not await _until(charge + 0.9 + 1.06):
		return
	_hero_wear(null)
	_hero_anim.speed_scale = 1.0
	_hurt(35, "Đứng yên ăn trọn cú nện.")
	Fx.rocks(_stage, _hero.position + Vector3.UP, 14, 2.0, 0.2, 0.0)
	Fx.cracks(_stage, _hero.position, 1.8)
	if not await _until(charge + 3.6):
		return
	_again()


func _no_lo(way: int) -> void:
	var behind := way == 0
	_camera_on(Vector3(0, 1.0, 0.6), 19.0)
	_make_hero(_at(2.0, 4.5))
	_boss_play("no_lo")
	_say("Nổ Lò: rít như ấm nước, lạch bạch quay theo hero. Lửa sẽ phụt 270° về trước.")
	var yaw := atan2(2.0, 4.5)
	_boss.rotation.y = yaw
	_warn_sector(_home, yaw, 8.5, 270.0, 2.38)
	if behind:
		_run_along([_at(4.2, 1.0), _at(2.8, -2.8), _at(-2.0, -3.3)], 2.2)
	while _time < 1.75:
		var want := atan2(_hero.position.x - _home.x, _hero.position.z - _home.z)
		yaw = rotate_toward(yaw, want, get_process_delta_time() * 0.3)
		_boss.rotation.y = yaw
		_turn_warning(_home, yaw)
		if not await _until(_time + 0.001):
			return
	for puff in 3:
		if not await _until(1.75 + puff * 0.18):
			return
		Fx.dust(_stage, _bone("head") + Vector3.UP * 0.4, 0.5, 5, Color(0.85, 0.82, 0.78))
	if not await _until(2.38):
		return
	var mouth := _bone("grate") - Vector3.UP * 0.3
	Fx.flash(_stage, mouth, Fx.GOLD, 5.0, 0.3)
	for turn: float in [-2.1, -1.4, -0.7, 0.0, 0.7, 1.4, 2.1]:
		var way_out := Vector3(sin(yaw + turn), 0, cos(yaw + turn))
		for far: float in [3.0, 6.0]:
			Fx.blast(_stage, _home + way_out * far, 1.1)
			Fx.fire_floor(_stage, _home + way_out * far, 1.1, 2.6)
	if behind:
		_say("Đứng sau lưng là an toàn. Nó ho khói 3 giây: lúc đánh tốt nhất.")
	else:
		_hurt(55, "Đứng trước mặt: ăn trọn nồi lửa.")
		_stage.create_tween().tween_property(_hero, "position", _hero.position + Vector3(sin(yaw), 0, cos(yaw)) * 2.0, 0.3)
	for cough in 3:
		if not await _until(3.7 + cough * 0.5):
			return
		Fx.dust(_stage, _bone("head") + Vector3.DOWN * 0.3, 0.6, 7, Fx.SMOKE)
		if behind:
			_face(_hero, _home)
			if cough == 0:
				_stage.create_tween().tween_property(_hero, "position", _hero.position.move_toward(_home, 0.9), 0.2)
			_hero_play(CHOP, 0.4)
			_boss_struck("")
	if not await _until(5.9):
		return
	_again()


# ---------------------------------------------------------------- Thiết Quyền

func _de_bua(way: int) -> void:
	var sideways := way == 0
	_camera_on(Vector3(0, 1.0, 2.4), 13.0)
	_make_hero(_at(0, 2.75))
	_boss_play("de_bua")
	_say("Đe và Búa: tay trái vung qua đầu, cắm xuống SAU lưng hero.")
	_warn_ring(_at(0.35, 3.55), 0.8, 2.13)
	if not await _until(2.13):
		return
	Fx.cracks(_stage, _at(0.4, 3.5), 1.6)
	Fx.dust(_stage, _at(0.4, 3.5), 1.2, 10)
	_say("Tường đã dựng sau lưng, tay phải sắp quét vào. Lùi là chết kẹp.")
	_warn_box(_at(-2.8, 3.0), PI * 0.5, 3.1, 1.5, 1.4)
	if sideways:
		if not await _until(3.0):
			return
		_dash(_at(2.7, 2.6))
	else:
		if not await _until(2.7):
			return
		_face(_hero, _home)
		_hero_play(RUN)
		_stage.create_tween().tween_property(_hero, "position", _at(0, 3.05), 0.3)
	if not await _until(3.53):
		return
	Fx.flash(_stage, _at(0.1, 3.1, 1.0), Fx.GOLD, 2.6)
	Fx.embers(_stage, _at(0.1, 3.1, 1.0), 20, 6.0)
	if sideways:
		_say("Dash ngang thoát. Tay đe kẹt, nó giật mãi không ra: đánh vào tay +50%.")
		if not await _until(3.8):
			return
		_run(_at(1.9, 3.4), 0.35)
		for hit in 3:
			if not await _until(4.15 + hit * 0.32):
				return
			_face(_hero, _at(0.5, 3.3))
			_hero_play(CHOP, 0.3)
			_boss_struck("+50%")
	else:
		_hurt(50, "Lùi lại: kẹp giữa đe và búa.")
		_stage.create_tween().tween_property(_hero, "scale", Vector3(1.25, 0.55, 1.25), 0.08)
		if not await _until(4.3):
			return
		_stage.create_tween().tween_property(_hero, "scale", Vector3.ONE, 0.25)
	if not await _until(5.7):
		return
	_again()


func _dong_dinh(way: int) -> void:
	var cut := way == 0
	_camera_on(Vector3(0, 1.4, 1.9), 13.0)
	_make_hero(_at(-0.25, 2.95))
	_boss_play("dong_dinh" if cut else "dong_dinh_trung")
	_say("Đóng Đinh: nắm đấm giáng thẳng từ trên đầu.")
	_warn_ring(_hero.position, 1.0, 1.85)
	if not await _until(1.85):
		return
	_hurt(15, "Trúng: lún tới gối, không đi không dash. Vẫn chém được, và cú thứ hai đang giơ lên.")
	_stage.create_tween().tween_property(_hero, "position:y", _home.y - 0.62, 0.07)
	Fx.cracks(_stage, _hero.position, 1.5, 2.6)
	Fx.dust(_stage, _hero.position, 1.0, 10)
	var bar := _plate(_at(0, 1.0, 4.4), "cắt đòn  ▯▯▯▯▯")
	var fills := 5 if cut else 3
	for hit in 5:
		if not await _until(2.25 + hit * 0.27):
			return
		_face(_hero, _home)
		_hero_play(CHOP, 0.26)
		if hit < fills:
			_boss_struck("")
			bar.text = "cắt đòn  " + "▮".repeat(hit + 1) + "▯".repeat(4 - hit)
	if cut:
		if not await _until(3.6):
			return
		bar.text = "CẮT ĐƯỢC!"
		_say("Dồn đủ sát thương kịp lúc: nó loạng choạng, bỏ cú thứ hai.")
		_stage.create_tween().tween_property(_hero, "position:y", _home.y, 0.25)
		if not await _until(4.2):
			return
		_dash(_at(-2.2, 3.4))
	else:
		if not await _until(3.86):
			return
		bar.text = "không kịp"
		_hurt(45, "Không đủ sát thương: ăn cú thứ hai.")
		Fx.blast(_stage, _at(-0.2, 2.9), 1.2)
		if not await _until(4.4):
			return
		_stage.create_tween().tween_property(_hero, "position:y", _home.y, 0.3)
	if not await _until(5.7):
		return
	_again()


func _quyen_trang(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.0, 4.6), 20.0)
	_make_hero(_at(0, 7.4))
	for fist: Array in [["hand_L", Vector3(-0.18, -0.06, -0.02), 0.56], ["hand_R", Vector3(0.13, -0.27, 0.43), 0.5]]:
		var glow := _ball(_on_bone(fist[0], fist[1]), fist[2], CaveFx.glow_material(Color(1.0, 0.92, 0.75, 0.4)))
		_glows.append([glow, fist[0], fist[1]])
	_boss_play("quyen_trang")
	_say("Tay đã trắng: cú kế tiếp là Quyền Trắng. Nó xoắn người lấy đà.")
	_warn_box(_at(0, 1.0), 0.0, 9.0, 2.4, 1.75)
	if not await _until(1.52):
		return
	_stage.create_tween().tween_property(_boss, "position", _at(0, 6.4), 0.62).set_trans(Tween.TRANS_SINE)
	for step in 6:
		if not await _until(1.56 + step * 0.1):
			return
		var under := _at(0, _boss.position.z - _home.z + 2.4)
		Fx.cracks(_stage, under, 1.3, 2.4)
		Fx.fire_floor(_stage, under, 0.8, 2.2)
		if step == 2 and dodges:
			_dash(_at(3.0, 7.4))
			_say("Dash ngang đúng lúc nó lao tới.")
		if step == 3 and not dodges:
			_hurt(55, "Chậm chân: ăn trọn cú lao.")
			_stage.create_tween().tween_property(_hero, "position", _at(0.6, 11.2), 0.45)
	if not await _until(2.44):
		return
	Fx.blast(_stage, _bone("hand_R") * Vector3(1, 0, 1), 1.6)
	Fx.rocks(_stage, _bone("hand_R"), 16, 2.6, 0.3, 0.0)
	if not await _until(3.0):
		return
	for glow: Array in _glows:
		(glow[0] as Node3D).visible = false
	for puff in 5:
		if not await _until(3.1 + puff * 0.36):
			return
		for bone: String in ["hand_L", "hand_R"]:
			Fx.dust(_stage, _bone(bone), 0.4, 4, Color(0.82, 0.8, 0.78))
		if puff == 0:
			_say("Đấm xong tay bốc hơi, về đen, nó đứng thở 2,5 giây.")
	if not await _until(5.3):
		return
	_again()


## The middle of what the talons hold, in the bone of the hand.
const TALON_GRIP := Vector3(0.08, -0.72, 0.57)
## Fire over whoever burns.
const ABLAZE := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float lick = 0.5 + 0.5 * sin(at.y * 14.0 - TIME * 16.0 + sin(at.x * 11.0 + TIME * 7.0) * 1.8);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = mix(vec3(1.0, 0.2, 0.02), vec3(1.0, 0.7, 0.2), lick);
	ALPHA = 0.2 + 0.35 * lick + 0.4 * rim;
}"


## The slag brute's grab. Caught is caught: there is no breaking free, only not being there.
func _tom_thieu(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.7, 3.0), 17.0)
	_make_hero(_at(0.0, 3.9))
	_boss_play("tom_hut" if dodges else "tom_thieu")
	_say("Tóm Thiêu: kéo tay phải ra sau, nắm đấm nứt ra thành bốn vuốt sắt nung.")
	_warn_box(_at(0, 1.4), 0.0, 3.6, 1.9, 1.06)
	if not await _until(0.42):
		return
	var claws := _bone("hand_R")
	Fx.flash(_stage, claws, Fx.GOLD, 2.2)
	Fx.embers(_stage, claws, 16, 3.5)
	if not await _until(0.82):
		return
	if dodges:
		_dash(_at(3.0, 3.3))
		_say("Dash ngang lúc nó bước tới. Đây là cách thoát duy nhất.")
	if not await _until(1.08):
		return
	Fx.dust(_stage, _bone("foot_L") * Vector3(1, 0, 1), 0.8, 8)
	if dodges:
		await _grab_missed()
	else:
		await _grab_caught()


func _grab_missed() -> void:
	if not await _until(1.7):
		return
	for fist: String in ["hand_L", "hand_R"]:
		var under := _bone(fist) * Vector3(1, 0, 1)
		Fx.cracks(_stage, under, 1.4, 2.2)
		Fx.dust(_stage, under, 1.0, 10)
	_say("Chộp hụt: nó chúi theo đà, chống hai tay xuống thở. Có 2 giây để đánh trả.")
	_run(_at(2.5, 1.6), 0.4)
	for hit in 4:
		if not await _until(2.15 + hit * 0.3):
			return
		_face(_hero, _bone("head"))
		_hero_play(CHOP, 0.28)
		_boss_struck("")
	if not await _until(3.4):
		return
	_dash(_at(4.8, 3.6))
	_say("Nó đứng dậy là phải lùi ra.")
	if not await _until(4.9):
		return
	_again()


func _grab_caught() -> void:
	_caught = true
	_hurt(10, "Dính là không thoát: không có bấm nút vùng ra.")
	if not await _until(1.95):
		return
	var held := _on_bone("hand_R", TALON_GRIP)
	Fx.blast(_stage, held, 1.1)
	Fx.embers(_stage, held, 26, 5.0)
	var fire := _shaded(ABLAZE)
	for mesh: GeometryInstance3D in _hero_meshes:
		mesh.material_overlay = fire
	var flames: Array[Node3D] = [Fx.rising(0.45, 46, Fx.FIRE, 0.8, 0.2), Fx.rising(0.35, 26, Fx.GOLD, 0.6, 0.13)]
	for flame: CPUParticles3D in flames:
		flame.local_coords = false
		_stage.add_child(flame)
		_glows.append([flame, "hand_R", TALON_GRIP])
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 3.0
	light.omni_range = 9.0
	_stage.add_child(light)
	_glows.append([light, "hand_R", TALON_GRIP])
	_say("Nó nhấc lên trước mặt, siết vuốt lại và thiêu.")
	for tick in 4:
		if not await _until(2.0 + tick * 0.22):
			return
		_tag(_hero.position + Vector3.UP * 2.3, "−6% máu", Color(1.0, 0.5, 0.15))
		_hero_play(HURT, 0.3)
	if not await _until(3.02):
		return
	_say("Rồi vung qua vai, quăng đi.")
	if not await _until(3.2):
		return
	_caught = false
	_glows.clear()
	for flame: CPUParticles3D in flames:
		flame.emitting = false
	light.queue_free()
	var trail := Fx.rising(0.35, 40, Fx.FIRE, 0.7, 0.17)
	trail.local_coords = false
	_hero.add_child(trail)
	trail.position = Vector3.UP * 0.9
	_hero_play(HURT, 0.6)
	var landing := _at(0.8, 8.2)
	_lob_hero(landing, 0.62, 1.0)
	if not await _until(3.84):
		return
	_hurt(16, "Đập xuống đất: mất tổng cộng 50% máu.")
	Fx.cracks(_stage, landing, 1.3, 2.0)
	Fx.dust(_stage, landing, 1.1, 12)
	if not await _until(4.4):
		return
	trail.emitting = false
	for mesh: GeometryInstance3D in _hero_meshes:
		mesh.material_overlay = null
	if not await _until(5.4):
		return
	_again()


# ---------------------------------------------------------------- Xích Kiếm

## Fire turning about its own middle, for the side of a CylinderMesh.
const TWISTER := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float spin = 7.0;
uniform float fade = 1.0;
uniform vec3 deep = vec3(0.75, 0.07, 0.01);
uniform vec3 bright = vec3(1.0, 0.72, 0.22);
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	float up = 1.0 - UV.y * 2.0;
	VERTEX.xz += vec2(sin(TIME * 3.1 + up * 4.0), cos(TIME * 2.6 + up * 3.4)) * 0.35 * up;
}
void fragment() {
	float up = 1.0 - UV.y * 2.0;
	float a = UV.x * 6.28318 + TIME * spin + up * 6.0;
	float n = noise(vec3(cos(a) * 2.2, sin(a) * 2.2, up * 5.0 - TIME * 2.2));
	n = n * 0.65 + 0.35 * noise(vec3(cos(a) * 5.0, sin(a) * 5.0, up * 11.0 - TIME * 4.0));
	float flame = smoothstep(0.42, 0.72, n);
	ALBEDO = mix(deep, bright, smoothstep(0.5, 0.85, n + 0.15 * (1.0 - up)));
	ALPHA = flame * fade * smoothstep(1.0, 0.7, up) * smoothstep(0.05, 0.6, abs(dot(NORMAL, VIEW))) * 0.75;
}"
## Black rock with fire in its cracks, hottest at the foot.
const FIRE_ROCK := "shader_type spatial;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float vein = abs(sin(at.x * 11.0 + sin(at.y * 9.0) * 1.7) * cos(at.z * 10.0 + at.y * 7.0));
	float heat = smoothstep(0.3, 0.0, vein) * (1.0 - at.y * 0.7) + smoothstep(0.35, 0.0, at.y) * 0.8;
	ALBEDO = vec3(0.13, 0.09, 0.09);
	ROUGHNESS = 1.0;
	EMISSION = mix(vec3(0.9, 0.14, 0.02), vec3(1.0, 0.7, 0.2), heat * 0.6) * heat * 1.5;
}"
## The middle of the sabre and its point, in the bone of the hand that holds it.
const SABRE_MID := Vector3(-0.51, -0.011, 0.829)
const SABRE_TIP := Vector3(-0.992, 0.913, 1.975)


## The blade's path from one moment to another, left burning in the air for so long.
func _blade_trail(from: float, to: float, linger: float, bone := "hand_R", middle := SABRE_MID,
		tip := SABRE_TIP) -> void:
	if not await _until(from):
		return
	var path := ImmediateMesh.new()
	var node := MeshInstance3D.new()
	node.mesh = path
	var material := CaveFx.glow_material(Color(1.0, 0.55, 0.16, 0.95))
	node.material_override = material
	_stage.add_child(node)
	var points: Array[Vector3] = []
	while _time < to:
		points.append(_on_bone(bone, middle))
		points.append(_on_bone(bone, tip))
		if points.size() >= 4:
			path.clear_surfaces()
			path.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
			for i in points.size():
				var along := float(i / 2) / float(points.size() / 2 - 1)
				path.surface_set_color(Color(1.0, 0.35 + 0.6 * (i % 2), 0.1 + 0.5 * (i % 2), (0.15 + 0.85 * (i % 2)) * (0.35 + 0.65 * along)))
				path.surface_add_vertex(points[i])
			path.surface_end()
		if not await _until(_time + 0.001):
			return
	var tween := node.create_tween()
	tween.tween_property(material, "albedo_color:a", 0.0, linger).set_ease(Tween.EASE_IN)
	tween.tween_callback(node.queue_free)


func _shaded(code: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = code
	return material


func _fire_rock(at: Vector3, height: float, lean: Vector3, material: Material, stay: float) -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = CaveFx.spike_mesh()
	rock.material_override = material
	_stage.add_child(rock)
	rock.position = at
	rock.basis = Basis(Vector3.UP.cross(lean).normalized(), lean.length()) * Basis(Vector3.UP, randf() * TAU)
	var full := Vector3(height * 0.5, height, height * 0.5)
	var low := Vector3(full.x, 0.01, full.z)
	rock.scale = low
	var tween := rock.create_tween()
	tween.tween_property(rock, "scale", full, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(stay)
	tween.tween_property(rock, "scale", low, 0.4).set_ease(Tween.EASE_IN)
	tween.tween_callback(rock.queue_free)


func _chem_kiem(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.5, 1.6), 13.0)
	_make_hero(_at(0.4, 3.3))
	_boss_play("chem_kiem")
	_say("Chém kiếm: xoay người thu đao ra sau, bước tới quét ngang một nhát.")
	_warn_sector(_home, 0.0, 4.4, 150.0, 0.7)
	_blade_trail(0.62, 0.9, 0.25)
	if dodges:
		if not await _until(0.5):
			return
		_dash(_at(0.4, 6.2))
		_say("Lùi khỏi tầm đao là thoát.")
	if not await _until(0.74):
		return
	Fx.embers(_stage, _on_bone("hand_R", SABRE_TIP), 14, 4.0)
	if not dodges:
		_hurt(18, "Đứng yên trong tầm quét: ăn nhát chém.")
		_stage.create_tween().tween_property(_hero, "position", _at(1.3, 4.6), 0.25).set_ease(Tween.EASE_OUT)
	if not await _until(1.8):
		return
	_again()


func _bo_kiem(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.7, 1.6), 14.0)
	_make_hero(_at(0.0, 3.8))
	_boss_play("bo_kiem")
	_say("Bổ kiếm: giơ đao qua đầu rồi bổ thẳng xuống. Chậm hơn, đau hơn, nhưng hẹp.")
	_warn_box(_at(0, 0.6), 0.0, 4.9, 1.7, 1.0)
	_blade_trail(0.84, 1.03, 0.3)
	if not await _until(0.72):
		return
	if dodges:
		_dash(_at(2.6, 3.4))
		_say("Dash ngang là né được: đòn này không quét.")
	if not await _until(1.0):
		return
	var struck := _on_bone("hand_R", SABRE_TIP) * Vector3(1, 0, 1)
	Fx.blast(_stage, struck, 1.0)
	Fx.cracks(_stage, struck, 1.7, 2.0)
	Fx.rocks(_stage, struck, 10, 1.8, 0.22, 0.0)
	if not dodges:
		_hurt(30, "Ăn trọn cú bổ.")
	elif await _until(1.12):
		_run(_at(1.7, 1.9), 0.3)
		if not await _until(1.45):
			return
		_say("Đao còn cắm dưới đất: chém lại được một nhát.")
		_face(_hero, _home)
		_hero_play(CHOP, 0.4)
		if not await _until(1.62):
			return
		_boss_struck("trúng")
	if not await _until(2.5):
		return
	_again()


func _dam_dat(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.0, 3.0), 18.0)
	_make_hero(_at(0.3, 5.4))
	_boss_play("dam_dat")
	_say("Dậm Đất: co gối lên cao. Vùng trước mặt sắp mọc đá lửa.")
	_warn_sector(_home, 0.0, 8.0, 70.0, 1.2)
	if not await _until(0.92):
		return
	if dodges:
		_run(_at(5.6, 3.4), 0.7)
		_say("Chạy ra khỏi hình quạt trước khi chân nó chạm đất.")
	if not await _until(1.2):
		return
	var foot := _bone("foot_L") * Vector3(1, 0, 1)
	Fx.ring(_stage, foot, 2.4, Fx.FIRE, 0.35, 0.5)
	Fx.dust(_stage, foot, 1.2, 12)
	Fx.cracks(_stage, _at(0, 3.0), 3.0, 3.2)
	var rock := _shaded(FIRE_ROCK)
	for row in 5:
		if not await _until(1.22 + row * 0.08):
			return
		var far := 2.5 + row * 1.25
		var count := 3 + row
		for i in count:
			var angle := deg_to_rad(lerpf(-31.0, 31.0, float(i) / (count - 1)) + randf_range(-3.0, 3.0))
			var out := Vector3(sin(angle), 0, cos(angle))
			var spot := _home + out * (far + randf_range(-0.25, 0.25))
			_fire_rock(spot, randf_range(1.3, 1.9) + row * 0.12, out * randf_range(0.15, 0.4), rock, 1.7)
			if i % 2 == 0:
				Fx.embers(_stage, spot + Vector3.UP * 0.4, 6, 5.0)
				Fx.fire_floor(_stage, spot, 0.9, 2.2)
		if row == 2 and not dodges:
			_hurt(35, "Đá đội lên hất tung hero.")
			_lob_hero(_at(1.0, 8.6), 0.7, 1.8)
	if not await _until(3.6):
		return
	_again()


func _lob_hero(to: Vector3, seconds: float, height: float) -> void:
	var from := _hero.position
	_stage.create_tween().tween_method(func(u: float) -> void:
		_hero.position = from.lerp(to, u) + Vector3.UP * height * 4.0 * u * (1.0 - u), 0.0, 1.0, seconds)


## A twister of fire. shells: [radius at the foot, at the top, height, how fast it turns] of each.
func _twister(at: Vector3, shells: Array, spread: float) -> Node3D:
	var root := Node3D.new()
	_stage.add_child(root)
	root.position = at
	for shell: Array in shells:
		var side := CylinderMesh.new()
		side.bottom_radius = shell[0]
		side.top_radius = shell[1]
		side.height = shell[2]
		side.radial_segments = 28
		side.rings = 14
		side.cap_top = false
		side.cap_bottom = false
		var node := MeshInstance3D.new()
		node.mesh = side
		var material := _shaded(TWISTER)
		material.set_shader_parameter(&"spin", shell[3])
		material.set_shader_parameter(&"fade", 1.0)
		node.material_override = material
		node.position.y = shell[2] * 0.5
		root.add_child(node)
	var sparks := Fx.rising(spread, int(25 * spread), Fx.FIRE, 1.1, 0.14)
	sparks.initial_velocity_max = 6.0
	sparks.initial_velocity_min = 3.0
	root.add_child(sparks)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 3.0
	light.omni_range = 9.0
	light.position.y = 1.5
	root.add_child(light)
	root.scale = Vector3.ONE * 0.05
	root.create_tween().tween_property(root, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return root


func _end_twister(storm: Node3D) -> void:
	var dying := storm.create_tween().set_parallel()
	dying.tween_property(storm, "scale", Vector3(1.25, 0.3, 1.25), 0.45)
	for shell: MeshInstance3D in storm.find_children("*", "MeshInstance3D", false, false):
		dying.tween_property(shell.material_override, "shader_parameter/fade", 0.0, 0.45)
	dying.chain().tween_callback(storm.queue_free)


func _cam_kiem(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.9, 1.2), 19.0)
	_make_hero(_at(0.5, 3.2))
	_boss_play("cam_kiem")
	_say("Cắm Kiếm: chúc mũi đao xuống, cắm ngập vào đất.")
	_warn_ring(_home, 3.4, 1.33)
	if not await _until(0.75):
		return
	if dodges:
		_run(_at(1.4, 5.8), 0.5)
		_say("Chạy ra khỏi vòng tròn trước khi đao chạm đất.")
	if not await _until(1.33):
		return
	Fx.blast(_stage, _at(-0.3, 1.5), 1.2)
	Fx.cracks(_stage, _home, 3.4, 3.4)
	Fx.ring(_stage, _home, 3.8, Fx.FIRE, 0.4, 0.5)
	var storm := _twister(_home, [[2.1, 2.9, 5.2, 5.0], [2.5, 3.6, 5.8, 3.5]], 2.4)
	for i in 8:
		var angle := TAU * i / 8.0
		Fx.fire_floor(_stage, _home + Vector3(sin(angle), 0, cos(angle)) * 2.6, 1.0, 3.0)
	if dodges:
		_say("Lốc lửa bốc lên bao lấy nó: đang có lốc thì đừng lại gần.")
	else:
		_hurt(28, "Đứng sát nó là bị lốc cuốn: xoay vòng, cháy rồi văng ra.")
		_ride(_home, 1.1)
	while _time < 4.2:
		if _time < 3.9 and _boss_anim.current_animation_position > 2.5:
			_boss_anim.seek(_boss_anim.current_animation_position - 0.915)  # wrings the sabre for as long as the fire lasts
		if not await _until(_time + 0.001):
			return
	_end_twister(storm)
	Fx.dust(_stage, _home, 2.4, 16, Fx.SMOKE)
	if dodges:
		_say("Lốc tan, nó còn đang rút đao lên: lao vào chém.")
		_run(_at(0.6, 2.2), 0.4)
		if not await _until(4.65):
			return
		_face(_hero, _home)
		_hero_play(CHOP, 0.4)
		if not await _until(4.82):
			return
		_boss_struck("trúng")
	if not await _until(5.6):
		return
	_again()


## The hero carried up and round by the twister, then thrown out of it.
func _ride(middle: Vector3, seconds: float, radius := 3.0) -> void:
	var tween := _stage.create_tween()
	var start := atan2(_hero.position.x - middle.x, _hero.position.z - middle.z)
	tween.tween_method(func(u: float) -> void:
		var turn := start + u * TAU * 1.5
		_hero.position = middle + Vector3(sin(turn), 0, cos(turn)) * radius + Vector3.UP * u * 2.8
		_hero.rotation.y = turn * 1.5, 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		var from := _hero.position
		var to := middle + Vector3(3.6, 0, 5.6)
		_stage.create_tween().tween_method(func(u: float) -> void:
			_hero.position = from.lerp(to, u) + Vector3.UP * 2.0 * u * (1.0 - u), 0.0, 1.0, 0.5))


# ---------------------------------------------------------------- Tàn Kỳ

## The fallen knights' embers, brightest round the edges of them.
const GHOST := "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = vec3(1.0, 0.36, 0.08);
	ALPHA = rim * (0.6 + 0.2 * sin(TIME * 5.0));
}"
## Cloth alight. COLOR carries where each corner hangs at rest, and how far down the cloth it is.
const BURNING := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float burn = 0.0;
uniform float puff = 0.0;
varying vec4 rest;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	rest = COLOR;
	VERTEX += NORMAL * (0.03 + puff * COLOR.a * (0.6 + 0.4 * sin(TIME * 13.0 + COLOR.r * 40.0)));
}
void fragment() {
	vec2 p = rest.rg * 34.0;
	float n = 0.6 * noise(vec2(p.x, p.y + TIME * 6.0)) + 0.4 * noise(vec2(p.x * 2.3, p.y * 2.0 + TIME * 11.0));
	float lit = smoothstep(1.0 - burn, 1.25 - burn, n * 0.5 + rest.a * 0.75);
	ALBEDO = mix(vec3(0.85, 0.1, 0.01), vec3(1.0, 0.75, 0.25), smoothstep(0.35, 0.75, n));
	ALPHA = lit * (0.45 + 0.55 * n) * (puff == 0.0 ? 1.0 : 0.5);
}"
## The pole a little short of the cloth, and its point, in the bone of the standard.
const POLE_MID := Vector3(0.51, 2.55, 0.0)
const POLE_TIP := Vector3(0.73, 3.63, 0.0)
const SOLDIER_SIZE := 0.82


## Lays fire over the standard's cloth: its own faces again, on the same bones, twice. Returns what
## burns, for its "burn" to be turned up.
func _light_standard() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for body: MeshInstance3D in _boss.find_children("*", "MeshInstance3D", true, false):
		if body.skin == null:
			continue
		var cloth: Array[int] = []
		for bind in body.skin.get_bind_count():
			var bone := String(body.skin.get_bind_name(bind))
			if bone == "":
				bone = _bones.get_bone_name(body.skin.get_bind_bone(bind))
			if bone.begins_with("banner"):
				cloth.append(bind)
		var mesh := ArrayMesh.new()
		for surface in body.mesh.get_surface_count():
			var arrays := body.mesh.surface_get_arrays(surface)
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var each := bones.size() / points.size()
			var hung := PackedFloat32Array()
			var colors := PackedColorArray()
			for i in points.size():
				var share := 0.0
				for k in each:
					if bones[i * each + k] in cloth:
						share += weights[i * each + k]
				hung.append(share)
				colors.append(Color(points[i].x * 0.2 + 0.3, points[i].y * 0.2, 0.5, clampf((4.4 - points[i].y) / 1.6, 0.0, 1.0)))
			var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if faces.is_empty():
				faces = PackedInt32Array(range(points.size()))
			var kept := PackedInt32Array()
			for i in range(0, faces.size(), 3):
				if hung[faces[i]] + hung[faces[i + 1]] + hung[faces[i + 2]] > 1.5:
					kept.append_array([faces[i], faces[i + 1], faces[i + 2]])
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
			arrays[Mesh.ARRAY_COLOR] = colors
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
					Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if each == 8 else 0)
		if mesh.get_surface_count() == 0:
			continue
		for puff: float in [0.0, 0.2, -0.2]:
			var fire := MeshInstance3D.new()
			fire.mesh = mesh
			fire.skin = body.skin
			var material := _shaded(BURNING)
			material.set_shader_parameter(&"puff", puff)
			material.set_shader_parameter(&"burn", 0.0)
			fire.material_override = material
			fire.transform = body.transform
			fire.custom_aabb = AABB(Vector3.ONE * -8.0, Vector3.ONE * 16.0)
			body.get_parent().add_child(fire)
			fire.skeleton = fire.get_path_to(_bones)
			_borrowed.append(fire)
			out.append(material)
	return out


func _soldier(id: String, at: Vector3) -> Node3D:
	var node := (load(DRAFTS + id + ".glb") as PackedScene).instantiate() as Node3D
	_stage.add_child(node)
	node.position = at
	node.scale = Vector3.ONE * SOLDIER_SIZE
	var glow := _shaded(GHOST)
	for mesh: GeometryInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mesh.material_overlay = glow
	return node


func _order(soldier: Node3D, clip: String, then := "idle") -> void:
	var player: AnimationPlayer = soldier.find_children("*", "AnimationPlayer", true, false)[0]
	player.clear_queue()
	player.play(clip, 0.15)
	if then != "":
		player.queue(then)


func _march(soldier: Node3D, to: Vector3, seconds: float) -> void:
	_face(soldier, to)
	_order(soldier, "walk", "")
	var tween := soldier.create_tween()
	tween.tween_property(soldier, "position", to, seconds)
	tween.tween_callback(_order.bind(soldier, "idle", ""))


## A fallen knight goes back to ash.
func _crumble(soldier: Node3D) -> void:
	_order(soldier, "death", "")
	var tween := soldier.create_tween()
	tween.tween_interval(1.5)
	tween.tween_callback(func() -> void:
		Fx.dust(_stage, soldier.position, 0.9, 12, Fx.ASH)
		Fx.embers(_stage, soldier.position + Vector3.UP * 0.4, 14, 3.0)
		soldier.queue_free())


func _quet_co(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.5, 1.8), 17.0)
	_make_hero(_at(0.3, 3.8))
	_boss_play("quet_co")
	_say("Quét Cờ: vác cờ ra sau, quét ngang hết chiều dài cán.")
	_warn_sector(_home, 0.0, 5.4, 170.0, 1.0)
	_blade_trail(0.88, 1.2, 0.3, "standard", POLE_MID, POLE_TIP)
	if not await _until(0.8):
		return
	if dodges:
		_dash(_at(0.3, 6.6))
		_say("Tầm rất dài: phải lùi hẳn ra ngoài.")
	if not await _until(1.04):
		return
	if not dodges:
		_hurt(22, "Bị cán cờ quét trúng.")
		_stage.create_tween().tween_property(_hero, "position", _at(2.4, 5.2), 0.3).set_ease(Tween.EASE_OUT)
	if not await _until(2.2):
		return
	_again()


func _dam_co(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.5, 2.2), 16.0)
	_make_hero(_at(0.0, 4.6))
	_boss_play("dam_co")
	_say("Đâm Cờ: hạ mũi cờ ngang hông, đâm thẳng tới trước. Nhanh, xa, hẹp.")
	_warn_box(_at(0, 0.6), 0.0, 5.6, 1.4, 0.76)
	_blade_trail(0.66, 0.84, 0.25, "standard", POLE_MID, POLE_TIP)
	if not await _until(0.5):
		return
	if dodges:
		_dash(_at(2.4, 4.0))
		_say("Dash ngang một bước là trượt.")
	if not await _until(0.78):
		return
	Fx.embers(_stage, _on_bone("standard", POLE_TIP), 14, 4.0)
	if not dodges:
		_hurt(24, "Bị mũi cờ đâm trúng, đẩy văng ra sau.")
		_stage.create_tween().tween_property(_hero, "position", _at(0.0, 7.0), 0.25).set_ease(Tween.EASE_OUT)
	if not await _until(1.9):
		return
	_again()


func _trieu_quan(way: int) -> void:
	var fights := way == 0
	_camera_on(Vector3(0, 1.4, 3.0), 21.0)
	_make_hero(_at(0.0, 8.2))
	_boss_play("trieu_quan")
	_say("Triệu Quân: chỉ một lần, lúc nó vừa ra trận. Nó giơ cờ, cắm xuống đất.")
	if not await _until(1.28):
		return
	var butt := _on_bone("standard", Vector3(-0.2, -0.9, 0.0)) * Vector3(1, 0, 1)
	Fx.blast(_stage, butt, 1.2)
	Fx.cracks(_stage, butt, 2.6, 3.0)
	Fx.ring(_stage, butt, 4.6, Fx.FIRE, 0.6, 0.4)
	var graves: Array[Vector3] = [_at(2.9, 3.0), _at(-2.9, 3.0)]
	for grave in graves:
		_warn_ring(grave, 1.2, 0.7)
	if not await _until(1.95):
		return
	_say("Nó gầm lên: hai hiệp sĩ đã chết chui lên từ tro.")
	var soldiers: Array[Node3D] = [_soldier("hon_khien", graves[0]), _soldier("hon_kiem", graves[1])]
	for soldier in soldiers:
		var ground := soldier.position
		Fx.cracks(_stage, ground, 1.5, 2.6)
		Fx.rocks(_stage, ground + Vector3.UP * 0.2, 12, 1.5, 0.22, 0.0)
		Fx.dust(_stage, ground, 1.0, 12, Fx.ASH)
		soldier.position = ground + Vector3.DOWN * 2.7
		soldier.create_tween().tween_property(soldier, "position", ground, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_order(soldier, "rise")
	if not await _until(3.8):
		return
	var shield := soldiers[0]
	var sword := soldiers[1]
	_say("Một con giữ khiên chắn trước hero, một con vác kiếm đi vòng.")
	_march(shield, _at(0.6, 6.3), 1.3)
	_march(sword, _at(-1.9, 6.9), 1.4)
	if not await _until(5.2):
		return
	_face(shield, _hero.position)
	_face(sword, _hero.position)
	_order(sword, "attack")
	_warn_box(sword.position, sword.rotation.y, 2.9, 1.2, 0.8)
	if not await _until(5.65):
		return
	if fights:
		_dash(_at(-2.7, 8.5))
		_say("Né nhát kiếm, đánh con cầm kiếm trước vì nó không đỡ được.")
	if not await _until(6.02):
		return
	if fights:
		if not await _until(6.15):
			return
		_face(_hero, sword.position)
		_hero_play(CHOP, 0.4)
		if not await _until(6.35):
			return
		_crumble(sword)
		if not await _until(6.7):
			return
		_say("Còn một con. Con cuối ngã là tới Cờ Tàn (phím K).")
	else:
		_hurt(16, "Mải nhìn khiên: ăn nhát kiếm từ bên hông.")
		_order(shield, "attack")
		if not await _until(6.66):
			return
		_hurt(10, "Rồi bị khiên húc văng ra.")
		_stage.create_tween().tween_property(_hero, "position", _at(-0.4, 10.8), 0.3).set_ease(Tween.EASE_OUT)
	if not await _until(8.4):
		return
	_again()


## One of the three winds: one easy sway either side of a straight way to a spot chosen before it left.
func _send_wind(storm: Node3D, to: Vector3, seconds: float, turn: float) -> void:
	var from := storm.position
	var ahead := (to - from).normalized()
	var side := ahead.cross(Vector3.UP)
	var tween := storm.create_tween()
	tween.tween_method(func(u: float) -> void:
		storm.position = from.lerp(to, u) + side * sin(u * TAU) * 0.8 * turn, 0.0, 1.0, seconds)
	tween.tween_callback(func() -> void:
		Fx.blast(_stage, to, 1.3)
		Fx.fire_floor(_stage, to, 1.2, 1.2)
		_end_twister(storm))


func _goi_loc(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.4, 4.0), 24.0)
	_make_hero(_at(0.6, 9.0))
	_boss_play("goi_loc")
	_say("Gọi Lốc: giơ cờ lên trước mặt, ba lốc lửa tụ lại quanh nó.")
	var storms: Array[Node3D] = []
	for spot: Vector2 in [Vector2(-4.4, 3.4), Vector2(0.0, 2.3), Vector2(4.4, 3.4)]:
		if not await _until(0.7 + storms.size() * 0.25):
			return
		storms.append(_twister(_at(spot.x, spot.y), [[0.3, 1.0, 3.2, 9.0], [0.5, 1.5, 3.6, 6.0]], 0.8))
		Fx.cracks(_stage, storms.back().position, 1.2, 1.6)
	if not await _until(1.75):
		return
	var target := _hero.position
	_say("Nó chĩa cờ: chỗ hero đang đứng lúc này bị khóa. Lốc không bám theo.")
	_warn_ring(target, 1.8, 1.65)
	if not await _until(1.85):
		return
	for i in 3:
		_send_wind(storms[i], target, 1.55 + i * 0.4, -1.0 if i == 0 else 1.0)
	if dodges:
		if not await _until(2.3):
			return
		_run(_at(4.4, 11.2), 0.8)
		_say("Rời khỏi vòng đỏ, đừng băng qua đường lốc đang bay.")
	if not await _until(3.42):
		return
	if dodges:
		_say("Cả ba lốc lần lượt nổ ở chỗ cũ.")
	else:
		_hurt(26, "Đứng yên: lốc đầu tiên cuốn lên, hai lốc sau nổ ngay dưới chân.")
		_ride(target, 0.8, 0.9)
	if not await _until(5.6):
		return
	_again()


## A lick of fire: a sheet turned to the camera, torn by rising noise and eaten away as it ages (the
## alpha of its colour). Hot where it is whole, red where it is nearly gone.
const LICK := "shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float heat = 1.0;
uniform float cover = 0.35;
varying flat float own;
void vertex() {
	own = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	vec3 across = INV_VIEW_MATRIX[0].xyz;
	vec3 up = normalize(mix(INV_VIEW_MATRIX[1].xyz, vec3(0.0, 1.0, 0.0), 0.6));
	vec3 at = MODEL_MATRIX[3].xyz + across * VERTEX.x * size.x + up * VERTEX.y * size.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}
void fragment() {
	float high = 1.0 - UV.y;
	vec2 spot = vec2(UV.x * 0.3 + own * 7.0, UV.y * 0.22 + own * 3.0 + TIME * 0.55);
	float torn = texture(noise_map, spot).r * 0.6 + texture(noise_map, spot * 2.3 + own).r * 0.4;
	float x = (UV.x * 2.0 - 1.0) + (torn - 0.5) * 1.5 * high + (own - 0.5) * 0.9 * high * high;
	float wide = 0.85 * pow(high + 0.02, 0.35) * pow(1.0 - high, 0.6) * 1.35;
	float body = 1.0 - abs(x) / max(wide, 0.02);
	float left = body * 1.2 - torn * 0.9 - (1.0 - COLOR.a) * 0.75 + 0.22;
	float seen = smoothstep(0.0, 0.22, left) * smoothstep(0.0, 0.3, high + (torn - 0.5) * 0.3) * smoothstep(0.0, 0.25, COLOR.a);
	float hot = clamp(left * 1.25 * heat + (COLOR.a - 0.5) * 0.35 - high * 0.25, 0.0, 1.0);
	vec3 fire = mix(vec3(0.55, 0.03, 0.0), vec3(1.0, 0.27, 0.02), smoothstep(0.0, 0.35, hot));
	fire = mix(fire, vec3(1.0, 0.66, 0.14), smoothstep(0.35, 0.7, hot));
	fire = mix(fire, vec3(1.0, 0.95, 0.68), smoothstep(0.75, 1.0, hot));
	ALBEDO = fire * seen;
	ALPHA = seen * mix(cover, 0.9, hot);
}"


## One layer of the fire that is Tàn Kỳ's head. follow: it stays with the head instead of trailing.
func _licks(amount: int, life: float, size: Vector2, radius: float, speed: float, heat: float, follow: bool) -> CPUParticles3D:
	var fire := CPUParticles3D.new()
	fire.amount = amount
	fire.lifetime = life
	fire.local_coords = follow
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(0, size.y * 0.3, 0)
	var material := _shaded(LICK)
	material.set_shader_parameter("noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter("heat", heat)
	quad.material = material
	fire.mesh = quad
	fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fire.emission_sphere_radius = radius
	fire.direction = Vector3.UP
	fire.spread = 34.0
	fire.gravity = Vector3.UP * speed
	fire.initial_velocity_min = speed * 0.6
	fire.initial_velocity_max = speed * 1.2
	fire.scale_amount_min = 0.55
	fire.scale_amount_max = 1.35
	var swell := Curve.new()
	swell.add_point(Vector2(0.0, 0.55))
	swell.add_point(Vector2(0.25, 1.0))
	swell.add_point(Vector2(1.0, 0.45))
	fire.scale_amount_curve = swell
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0.3), Color.WHITE, Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.0)])
	fire.color_ramp = fade
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return fire


## Fire roaring out of the empty collar: a dense hot heart that keeps to the head, tall tongues that
## trail behind it as it moves, and embers.
func _burn_head() -> void:
	var embers := Fx.rising(0.28, 40, Fx.GOLD, 0.9, 0.09)
	embers.initial_velocity_min = 1.2
	embers.initial_velocity_max = 3.0
	embers.spread = 32.0
	embers.local_coords = false
	for layer: Array in [
			[_licks(60, 0.62, Vector2(0.8, 0.95), 0.3, 1.7, 0.8, false), Vector3(0, 0.2, -0.05)],
			[_licks(40, 0.42, Vector2(0.85, 0.85), 0.24, 0.8, 1.25, true), Vector3(0, -0.02, 0.05)],
			[embers, Vector3(0, 0.45, 0)]]:
		_stage.add_child(layer[0])
		_glows.append([layer[0], "head", layer[1]])


## Keeps the helmet off whatever clip plays: only Cờ Tàn's own clip has it so.
func _keep_bare() -> void:
	if _bareheaded:
		_bones.set_bone_pose_scale(_bones.find_bone("helm"), Vector3.ONE * 0.001)


## Tàn Kỳ's helmet as a thing of its own, about its own middle: the faces its bone carries.
func _loose_helm() -> Node3D:
	var helm := Node3D.new()
	var pivot := _bones.get_bone_global_rest(_bones.find_bone("helm")).origin + Vector3(0, 0.35, 0)
	for body: MeshInstance3D in _boss.find_children("*", "MeshInstance3D", true, false):
		if body.skin == null:
			continue
		var bind := -1
		for i in body.skin.get_bind_count():
			var bone := body.skin.get_bind_name(i)
			if bone == &"helm" or (bone == &"" and body.skin.get_bind_bone(i) == _bones.find_bone("helm")):
				bind = i
		for surface in body.mesh.get_surface_count():
			var from := body.mesh.surface_get_arrays(surface)
			var spots: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = from[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = from[Mesh.ARRAY_WEIGHTS]
			@warning_ignore("integer_division")
			var each := bones.size() / spots.size()
			var faces := PackedInt32Array()
			for corner: int in from[Mesh.ARRAY_INDEX]:
				for k in each:
					if bones[corner * each + k] == bind and weights[corner * each + k] > 0.5:
						faces.append(corner)
			if faces.is_empty():
				continue
			for i in spots.size():
				spots[i] -= pivot
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			for part: int in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV]:
				arrays[part] = from[part]
			arrays[Mesh.ARRAY_VERTEX] = spots
			arrays[Mesh.ARRAY_INDEX] = faces
			var shell := MeshInstance3D.new()
			shell.mesh = ArrayMesh.new()
			(shell.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			shell.material_override = body.get_active_material(surface)
			helm.add_child(shell)
	_stage.add_child(helm)
	return helm


## The helmet out of its hand: a tumbling throw to its right, a bounce, and it lies there.
func _throw_helm(from: Vector3) -> void:
	var helm := _loose_helm()
	helm.position = from
	var first := _at(-4.0, 2.0, 0.42)
	var last := _at(-5.0, 2.5, 0.42)
	var fall := _stage.create_tween()
	fall.tween_method(func(u: float) -> void:
		helm.position = from.lerp(first, u) + Vector3.UP * 2.8 * u * (1.0 - u)
		helm.rotation = Vector3(0.4, 0.3, 1.2).lerp(Vector3(3.0, 0.8, 5.6), u), 0.0, 1.0, 0.55)
	fall.tween_callback(func() -> void: Fx.ring(_stage, first, 0.9, Fx.GOLD, 0.3, 0.2))
	fall.tween_method(func(u: float) -> void:
		helm.position = first.lerp(last, u) + Vector3.UP * 1.6 * u * (1.0 - u)
		helm.rotation = Vector3(3.0, 0.8, 5.6).lerp(Vector3(TAU, 1.0, 7.6), u), 0.0, 1.0, 0.4)


func _co_tan(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.6, 3.2), 21.0)
	_make_hero(_at(0.3, 7.6))
	var soldiers: Array[Node3D] = [_soldier("hon_khien", _at(2.8, 3.6)), _soldier("hon_kiem", _at(-2.8, 3.6))]
	for soldier in soldiers:
		_face(soldier, _hero.position)
		_crumble(soldier)
	_boss_play("co_tan")
	_say("Cờ Tàn: hai hiệp sĩ đều đã ngã. Nó cúi đầu trước lá cờ.")
	if not await _until(0.7):
		return
	for fire in _light_standard():
		_stage.create_tween().tween_property(fire, "shader_parameter/burn", 1.0, 0.8).from(0.0)
	var sparks := Fx.rising(0.5, 34, Fx.FIRE, 0.8, 0.14)
	sparks.local_coords = false
	_stage.add_child(sparks)
	_glows.append([sparks, "banner2", Vector3(0, -0.3, 0)])
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 2.5
	light.omni_range = 8.0
	_stage.add_child(light)
	_glows.append([light, "banner1", Vector3(0, -0.5, 0.4)])
	if not await _until(1.2):
		return
	# Round to its front for this, clear of the standard.
	_side = _around
	_close = true
	_stage.create_tween().tween_property(self, "_around", -0.2, 0.6).set_trans(Tween.TRANS_SINE)
	_camera_on(Vector3(-0.5, 2.4, 0.3), 7.5)
	_say("Nó nắm lấy sừng, giật phăng cái mũ ra.")
	if not await _until(1.92):
		return
	Fx.flash(_stage, _on_bone("head", Vector3(0, 0.3, 0.1)), Fx.FIRE, 2.2)
	_burn_head()
	var glare := OmniLight3D.new()
	glare.light_color = Color(1.0, 0.35, 0.1)
	glare.light_energy = 2.6
	glare.omni_range = 5.0
	_stage.add_child(glare)
	_glows.append([glare, "head", Vector3(0, 0.5, 0.7)])
	if not await _until(2.33):
		return
	_bareheaded = true
	_throw_helm(_on_bone("helm", Vector3(0, 0.35, 0)))
	_say("Trong giáp rỗng không: chỉ có lửa cháy dữ dội.")
	if not await _until(3.0):
		return
	_stage.create_tween().tween_property(self, "_around", _side, 0.8).set_trans(Tween.TRANS_SINE)
	_camera_on(Vector3(0, 1.6, 3.2), 21.0)
	_say("Nó gầm lên: từ giờ đánh nhanh hơn.")
	Fx.ring(_stage, _home, 4.0, Fx.FIRE, 0.5, 0.5)
	Fx.flash(_stage, _on_bone("banner1", Vector3(0, -0.6, 0)), Fx.GOLD, 3.0)
	if not await _until(3.7):
		return
	_close = false
	var target := _hero.position
	var struck := _at(0.3, 7.6)
	_warn_ring(struck, 2.4, 1.1)
	if not await _until(4.16):
		return
	_stage.create_tween().tween_property(_boss, "position", _at(0.3, 2.6), 0.62).set_trans(Tween.TRANS_SINE)
	_blade_trail(4.52, 4.84, 0.4, "standard", POLE_MID, POLE_TIP)
	if not await _until(4.45):
		return
	if dodges:
		_dash(target + Vector3(3.6, 0, -0.6))
		_say("Nó nhảy tới bổ cờ: dash ngang ra khỏi vòng.")
	if not await _until(4.8):
		return
	Fx.blast(_stage, struck, 2.0)
	Fx.cracks(_stage, struck, 2.8, 2.4)
	Fx.rocks(_stage, struck, 16, 2.6, 0.26, 0.0)
	for i in 5:
		Fx.fire_floor(_stage, _at(0.3, 4.2 + i * 0.95), 0.9, 1.8)
	if not dodges:
		_hurt(40, "Ăn trọn cú bổ cờ.")
		_stage.create_tween().tween_property(_hero, "position", target + Vector3(0.6, 0, 2.4), 0.3).set_ease(Tween.EASE_OUT)
	if not await _until(5.9):
		return
	_say("Rồi nối luôn một cú Quét Cờ nhanh gấp rưỡi.")
	var here := _boss.position
	_boss_play("quet_co")
	_boss_anim.speed_scale = 1.5
	_warn_sector(here, 0.0, 5.4, 170.0, 0.68)
	_blade_trail(6.49, 6.71, 0.3, "standard", POLE_MID, POLE_TIP)
	if not await _until(6.25):
		return
	if dodges:
		_dash(_at(4.6, 9.2))
	if not await _until(7.3):
		return
	_say("Quét xong nó mới chịu dừng: lúc phản công.")
	if not await _until(8.3):
		return
	_again()


# ---------------------------------------------------------------- Hỏa Sơn

func _crater_mouth() -> Vector3:
	return _bone("crater") + _boss.global_transform.basis * Vector3(0, 1.0, 0.85)


## The burst itself: lava bombs out of the crater into a sector of 90 degrees.
func _volley(yaw: float, count: int) -> void:
	var from := _crater_mouth()
	Fx.flash(_stage, from, Fx.GOLD, 4.5, 0.25)
	Fx.embers(_stage, from, 30, 11.0)
	for i in count:
		var angle := yaw + randf_range(-0.76, 0.76)
		var to := _home + Vector3(sin(angle), 0, cos(angle)) * randf_range(3.0, 14.5)
		var bomb := Fx.orb(_stage, from, 0.7)
		var land := func() -> void:
			Fx.blast(_stage, to, 1.2)
			Fx.fire_floor(_stage, to, 1.2, 2.8)
		_lob(bomb, to, randf_range(0.6, 0.9), 3.5, land)


## Its plain blow, twice: one arm across, a step in, the other arm back.
func _quat_tay(way: int) -> void:
	var around := way == 0
	_camera_on(Vector3(0, 1.3, 1.6), 18.0)
	_make_hero(_at(0.4, 3.7))
	_boss_play("quat_tay")
	_say("Quật Tay: kéo tay phải ra sau, quét ngang trước mặt.")
	_warn_sector(_home, 0.0, 4.6, 170.0, 1.28)
	_blade_trail(1.12, 1.5, 0.3, "hand_R", Vector3(0, 0.1, 0.1), Vector3(0, -0.75, 0.3))
	if not await _until(0.95):
		return
	_dash(_at(3.7, -0.1) if around else _at(0.6, 5.4))
	if not await _until(1.31):
		return
	Fx.dust(_stage, _at(0, 3.0), 1.6, 12)
	if around:
		_run_along([_at(3.2, -1.9), _at(0.9, -2.6)], 0.9)
		_say("Dash qua hông, vòng ra sau lưng nó.")
	else:
		_say("Lùi ra khỏi nhịp một, nhưng nó bước tới quét ngược tay trái...")
	_warn_sector(_at(0, 1.0), 0.0, 5.2, 170.0, 0.76)
	_blade_trail(1.95, 2.3, 0.3, "hand_L", Vector3(0, 0.1, 0.1), Vector3(0, -0.6, 0.3))
	if not await _until(2.09):
		return
	Fx.dust(_stage, _at(0, 4.2), 1.8, 14)
	if around:
		for hit in 3:
			if not await _until(2.4 + hit * 0.35):
				return
			_face(_hero, _boss.position)
			_hero_play(CHOP, 0.3)
			_boss_struck("trúng lưng")
			_say("Quét hụt cả hai nhịp, lưng nó hở hơn một giây.")
	else:
		_hurt(26, "Lùi thẳng là ăn nhịp hai: phải vòng sang hông.")
		_lob_hero(_hero.position + Vector3(-2.6, 0, 1.2), 0.4, 0.7)
	if not await _until(3.8):
		return
	_again()


## Its other plain blow: both fists as one hammer.
func _gia_dat(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.5, 1.6), 18.0)
	_make_hero(_at(0.2, 3.3))
	_boss_play("gia_dat")
	_say("Giã Đất: chắp hai nắm đấm qua đầu rồi nện xuống.")
	var struck := _at(0, 3.1)
	_warn_ring(struck, 2.1, 1.5)
	if not await _until(1.1):
		return
	if dodges:
		_dash(_at(3.3, 2.7))
	if not await _until(1.5):
		return
	Fx.ring(_stage, struck, 2.4, Fx.FIRE, 0.35, 0.4)
	Fx.flash(_stage, struck + Vector3.UP * 0.4, Fx.GOLD, 2.2)
	Fx.cracks(_stage, struck, 2.3, 2.2)
	Fx.rocks(_stage, struck, 14, 2.4, 0.26, 0.0)
	Fx.dust(_stage, struck, 2.0, 16)
	Fx.embers(_stage, _crater_mouth(), 18, 4.0)
	if dodges:
		_say("Dash ngang ra khỏi vòng. Hai tay nó còn cắm dưới đất.")
		_run(_at(2.3, 1.6), 0.25)
		for hit in 2:
			if not await _until(1.85 + hit * 0.35):
				return
			_face(_hero, _boss.position + Vector3(0, 0, 0.6))
			_hero_play(CHOP, 0.3)
			_boss_struck("trúng sườn")
	else:
		_hurt(32, "Đứng nguyên trong vòng: lãnh trọn cú nện.")
		_lob_hero(_hero.position + Vector3(0.5, 0, 2.6), 0.45, 1.1)
	if not await _until(3.4):
		return
	_again()


func _phun_trao(way: int) -> void:
	var lead_away := way == 0
	_camera_on(Vector3(0, 1.5, 1.0), 34.0)
	_make_hero(_at(5.5, 1.5))
	var wall := MeshInstance3D.new()
	var block := BoxMesh.new()
	block.size = Vector3(12, 3.2, 1.2)
	wall.mesh = block
	wall.material_override = _flat(Color(0.3, 0.28, 0.3))
	_stage.add_child(wall)
	wall.position = _at(0, -9.0, 1.6)
	_plate(_at(0, -9.0, 4.0), "CỔNG THÀNH")
	var demons: Array[Node3D] = []
	for spot: Vector2 in [Vector2(-2.4, 7.5), Vector2(1.6, 10.0), Vector2(3.0, 6.5), Vector2(-4.0, 10.5), Vector2(0.0, 12.5)]:
		demons.append(_monster("ash_wolf", _at(spot.x, spot.y), "walk"))
		_face(demons.back(), _home)
	_boss_play("phun_trao")
	var target := _at(0.3, 8.8) if lead_away else _at(0.5, -7.0)
	_run(target, 1.6)
	_say("Áp suất đầy. Núi chĩa vào hero: " + ("hero dắt nó quay ra xa thành." if lead_away else "hero bỏ chạy về thành."))
	var yaw := atan2(5.5, 1.5)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.45, 0.1)
	glow.omni_range = 9.0
	_stage.add_child(glow)
	var warned := false
	while _time < 2.0:
		var want := atan2(_hero.position.x - _home.x, _hero.position.z - _home.z)
		yaw = rotate_toward(yaw, want, get_process_delta_time() * 2.0)
		_boss.rotation.y = yaw
		glow.global_position = _crater_mouth()
		glow.light_energy = _time * 2.5
		if not warned and _time > 0.6:
			warned = true
			_warn_sector(_home, yaw, 15.5, 90.0, 2.4)
		_turn_warning(_home, yaw)
		if not await _until(_time + 0.001):
			return
	_say("Khóa hướng 1 giây trước khi phun.")
	if not lead_away:
		if not await _until(2.6):
			return
		_dash(_at(6.4, -4.6))
	if lead_away:
		if not await _until(2.25):
			return
		_dash(_at(5.0, 6.8))
		if not await _until(2.57):
			return
		_run_along([_at(8.4, 5.6), _at(7.8, 2.5)], 0.9)
	if not await _until(3.0):
		return
	for burst in 3:
		if not await _until(3.0 + burst * 0.5):
			return
		_volley(yaw, 8)
		if burst == 1:
			if lead_away:
				for demon in demons:
					_pop(demon, 1.0)
				_say("Phun vào chính quân của nó.")
			else:
				_tag(wall.position + Vector3.UP * 2.0, "Thành −140", Color(1.0, 0.3, 0.22))
				Fx.blast(_stage, wall.position + Vector3(0, 0, 0.8), 3.0)
				_say("Né được cho mình, nhưng núi đang quay về thành nên thành lãnh đủ.")
	glow.queue_free()
	if not await _until(4.8):
		return
	_say("Phun xong rỗng hơi, gục thở 4 giây, ăn thêm sát thương.")
	for puff in 6:
		if not await _until(4.8 + puff * 0.35):
			return
		Fx.dust(_stage, _crater_mouth(), 0.9, 8, Fx.SMOKE)
	if not await _until(7.1):
		return
	_again()


func _ngoi_no(way: int) -> void:
	var through := way == 0
	_camera_on(Vector3(0, 0.6, 1.5), 27.0)
	_make_hero(_at(0, 5.0))
	_boss_play("ngoi_no")
	_say("Ngòi Nổ: cắm tay xuống đất, magma bò theo đúng dấu chân hero trong 5 giây.")
	if not await _until(1.2):
		return
	Fx.cracks(_stage, _at(1.1, 2.0), 1.5, 3.0)
	Fx.cracks(_stage, _at(-1.2, 2.0), 1.5, 3.0)
	var path: Array
	if through:
		path = [_at(3.8, 3.4), _at(3.0, 0.4), _at(1.2, -2.6), _at(-2.8, -2.4), _at(-5.6, 0.6)]
		_say("Hero chạy vòng sát chân nó, kéo ngòi nổ đi theo, rồi dừng bên hông.")
		for spot: Vector2 in [Vector2(-1.8, 8.0), Vector2(1.6, 9.5), Vector2(0.0, 11.5)]:
			_fuse_demons.append(_monster("ash_wolf", _at(spot.x, spot.y), "walk"))
			_face(_fuse_demons.back(), _home)
	else:
		path = [_at(3.8, 4.6), _at(5.4, 7.4), _at(2.0, 10.0), _at(-3.0, 9.6), _at(-5.0, 6.4), _at(-2.0, 4.8)]
		_say("Hero chạy tránh xa nó: ngòi sẽ đuổi tới chân hero.")
	_run_along(path, 4.8)
	var trail: Array[MeshInstance3D] = []
	var points: Array[Vector3] = [_hero.position]
	var dim := CaveFx.glow_material(Color(1.0, 0.35, 0.05, 0.4))
	while _time < 6.05:
		var last: Vector3 = points.back()
		if last.distance_to(_hero.position) > 0.55:
			var piece := MeshInstance3D.new()
			var strip := BoxMesh.new()
			strip.size = Vector3(0.34, 0.04, last.distance_to(_hero.position) + 0.1)
			piece.mesh = strip
			piece.material_override = dim
			_stage.add_child(piece)
			piece.position = (last + _hero.position) * 0.5 + Vector3.UP * 0.05
			piece.rotation.y = atan2(_hero.position.x - last.x, _hero.position.z - last.z)
			trail.append(piece)
			points.append(_hero.position)
		if not await _until(_time + 0.001):
			return
	_say("Ngòi cháy từ đuôi lên...")
	var lit := CaveFx.glow_material(Color(1.0, 0.75, 0.2, 0.95))
	var start := _time
	for i in trail.size():
		if not await _until(start + i * 0.045):
			return
		trail[i].material_override = lit
		if i % 2 == 0:
			Fx.fire_floor(_stage, points[i + 1] - Vector3.UP * 0.05, 0.6, 1.4)
		var near := Vector2(points[i + 1].x - _home.x, points[i + 1].z - _home.z).length()
		if through and near < 3.2:
			_backfire()
			return
	_hurt(35, "Ngòi đuổi kịp: phải dash đúng lúc nó tới chân.")
	Fx.blast(_stage, _hero.position, 1.2)
	if not await _until(_time + 1.6):
		return
	_again()


## The fuse reaching its feet: the mountain goes off at once, the way it is already facing.
func _backfire() -> void:
	_say("Lửa bén ngược vào núi: nó phun NGAY theo hướng đang quay. Hero chọn được lúc phun.")
	Fx.blast(_stage, _at(0, 0, 0.2), 2.4)
	Fx.flash(_stage, _crater_mouth(), Fx.GOLD, 5.0, 0.35)
	var start := _time
	_boss_play("phun_trao")
	_boss_anim.seek(2.4, true)
	var yaw := _boss.rotation.y
	_warn_sector(_home, yaw, 15.5, 90.0, 0.6)
	for burst in 3:
		if not await _until(start + 0.62 + burst * 0.5):
			return
		_volley(yaw, 8)
		if burst == 1:
			for demon in _fuse_demons:
				_pop(demon, 1.0)
	if not await _until(start + 4.6):
		return
	_again()


# ---------------------------------------------------------------- Viêm Long

## Its mouth, from the head bone, in the model's own units.
const MOUTH := Vector3(0, -44, 28)
## The beam: a dark red rod with a hot heart, its skin crawling away from the mouth.
const BEAM := "shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, shadows_disabled, depth_draw_always;
uniform sampler2D noise_map : repeat_enable;
uniform float fade = 1.0;
uniform float reach = 10.0;
uniform float hot = 0.0;
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grain = texture(noise_map, vec2(UV.x * 2.0, UV.y * reach * 0.16 + TIME * 4.0)).r;
	float core = smoothstep(0.72, 0.98, facing + (grain - 0.5) * 0.25);
	float body = smoothstep(0.1, 0.55, facing + (grain - 0.5) * 0.5);
	vec3 red = mix(vec3(0.06, 0.0, 0.004), vec3(0.24, 0.0, 0.006), body);
	red *= 1.0 + hot * 1.6;
	vec3 heart = mix(vec3(0.58, 0.03, 0.02), vec3(1.0, 0.1, 0.05), hot);
	float thread = smoothstep(0.9, 1.0, facing + (grain - 0.5) * 0.12) * hot;
	ALBEDO = (mix(red, heart, core) + vec3(0.1, 0.42, 0.3) * thread) * body * fade;
	ALPHA = body * fade * mix(0.7, 0.95, core);
	if (body < 0.2) {
		discard;  // it leaves its depth, so what hangs round it shows only in front of it
	}
}"
## The red air round a beam from the ground, over the same rod grown thicker, torn along its way.
const BEAM_GLOW := "shader_type spatial;
render_mode unshaded, blend_add, cull_back, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float fade = 1.0;
uniform float reach = 10.0;
uniform float grow = 0.5;
void vertex() { VERTEX.xz += normalize(NORMAL.xz) * grow; }  // across only: the rod is stretched along its way
void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float grain = texture(noise_map, vec2(UV.x * 3.0, UV.y * reach * 0.09 + TIME * 5.0)).r;
	ALBEDO = vec3(0.95, 0.03, 0.02) * facing * facing * (0.25 + grain * 0.7) * fade;
}"
const BLOOD := Color(0.6, 0.01, 0.02)
## The ground burnt open, after the hole the laser cannon burns (tower_laser_hole on week16/tower-skills): a dark
## pit with glowing cracks and a molten rim. `spread` opens it from the middle out, `heat` over one makes it flare.
const PIT := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform float radius = 5.0;
uniform float spread = 0.0;
uniform float heat = 0.4;
uniform float fade = 1.0;
varying vec2 spot;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 s = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), s.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), s.x), s.y);
}
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float ragged = 0.07 * noise(spot * 2.2) + 0.05 * noise(spot * 5.0);
	float r = length(spot) / radius + ragged;
	float open = max(spread, 0.001);
	float inside = 1.0 - smoothstep(open - 0.03, open, r);
	float rim = smoothstep(open - 0.2, open - 0.03, r) * inside;
	float n = noise(spot * 1.5 + vec2(0.0, TIME * 0.25));
	float fine = noise(spot * 3.6 + vec2(TIME * 0.3, 7.0));
	float crack = max(1.0 - smoothstep(0.0, 0.075, abs(n - 0.5)), (1.0 - smoothstep(0.0, 0.06, abs(fine - 0.5))) * 0.6);
	float glow = 0.3 * smoothstep(0.24, 0.0, abs(n - 0.5));
	float hot = clamp((rim * (0.55 + 0.7 * n) + (crack * 0.85 + glow) * inside) * (0.45 + 0.75 * heat), 0.0, 1.0);
	vec3 molten = mix(vec3(0.75, 0.07, 0.01), mix(vec3(1.0, 0.36, 0.06), vec3(1.0, 0.84, 0.48), hot * hot), smoothstep(0.1, 0.6, hot));
	ALBEDO = mix(vec3(0.028, 0.01, 0.008), molten, smoothstep(0.02, 0.5, hot) * mix(0.3, 1.0, fade));
	ALPHA = inside * mix(0.93, 1.0, hot) * smoothstep(0.0, 0.4, fade);
}"
## The dragon's own fire on the ground: deep red, long slow tongues over charred earth.
const BURNT_GROUND := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float radius = 1.0;
uniform float fade = 1.0;
varying vec2 spot;
varying vec2 place;
void vertex() {
	spot = VERTEX.xz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;  // patches side by side burn as one
}
void fragment() {
	vec2 q = place * 0.13;
	float swell = texture(noise_map, q + vec2(TIME * 0.02, 0.0)).r;
	float a = texture(noise_map, q * 1.9 + swell * 0.3 - vec2(0.0, TIME * 0.07)).r;
	float b = texture(noise_map, q * 4.3 - swell * 0.4 + vec2(TIME * 0.05, -TIME * 0.12)).r;
	float body = a * 0.65 + b * 0.35;
	float tongue = pow(clamp(1.0 - abs(body - 0.5) * 5.0, 0.0, 1.0), 1.6);
	float inside = 1.0 - smoothstep(0.6, 0.86, length(spot) / radius + (b - 0.5) * 0.55);
	vec3 fire = mix(vec3(0.07, 0.003, 0.003), vec3(0.5, 0.012, 0.006), smoothstep(0.25, 0.6, body));
	fire = mix(fire, vec3(0.95, 0.075, 0.012), tongue);
	fire = mix(fire, vec3(1.0, 0.34, 0.06), smoothstep(0.78, 1.0, tongue) * smoothstep(0.45, 0.8, b));
	ALBEDO = fire;
	ALPHA = inside * fade * 0.96;
}"
## A thin torn wave of heat running outward over a disc one metre in radius.
const SHOCK := "shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D noise_map : repeat_enable;
uniform float run = 0.0;
uniform vec3 deep = vec3(1.0, 0.25, 0.03);
uniform vec3 bright = vec3(1.0, 0.8, 0.45);
varying vec2 spot;
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float angle = atan(spot.y, spot.x) / 6.2831853;
	float torn = texture(noise_map, vec2(angle * 4.0, run * 0.4)).r;
	float back = run - length(spot) - (torn - 0.5) * 0.07;
	float line = smoothstep(-0.012, 0.0, back) * exp(-max(back, 0.0) * 26.0);
	float trail = smoothstep(-0.012, 0.0, back) * exp(-max(back, 0.0) * 7.0) * torn * 0.4;
	float seen = (line + trail) * (1.0 - run * run) * step(length(spot), 1.0);
	ALBEDO = mix(deep, bright, line) * seen;
	ALPHA = seen * 0.6;
}"
## A clear shell of fire, the same as its wings of fire, over a body of rings from the nose (UV.y 0) back (1).
const COMET := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	float back = UV.y;
	float a = UV.x * 6.28318;
	vec2 round_ = vec2(cos(a), sin(a));
	float swell = noise(vec3(round_ * 1.5, back * 4.0 - TIME * 4.0)) - 0.5;
	float n = noise(vec3(round_ * 2.6 + swell * 0.8, back * 6.0 - TIME * 8.0)) * 0.58
		+ noise(vec3(round_ * 6.0 - swell, back * 12.0 - TIME * 14.0)) * 0.42;
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	// Whole over the point, burning through along the sides, torn into tongues behind.
	float left = n + mix(0.42, 0.12, smoothstep(0.0, 0.4, back)) - 0.62 * smoothstep(0.5, 1.0, back);
	float flame = smoothstep(0.4, 0.66, left);
	vec3 fire = mix(vec3(0.6, 0.03, 0.005), vec3(1.0, 0.24, 0.02), smoothstep(0.42, 0.7, left));
	ALBEDO = mix(fire, vec3(1.0, 0.7, 0.24), smoothstep(0.74, 1.0, left));
	ALPHA = flame * fade * mix(0.5, 0.75, rim) * smoothstep(0.0, 0.25, 1.0 - rim) * smoothstep(1.0, 0.88, back);
}"
## A wing of nothing but fire. UV.x runs over the fingers, one unit from each to the next and one more to the body;
## UV.y from the wrist out past the tips.
const FIRE_WING := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
float hash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
varying vec3 spot;
void vertex() { spot = VERTEX; }
void fragment() {
	float out_ = UV.y;
	// One fire burning upward through the whole wing, not a tongue to each finger.
	vec3 rise = spot - vec3(0.0, TIME * 3.4, 0.0);
	vec3 bent = rise + (noise(spot * 0.8 - vec3(0.0, TIME * 1.5, 0.0)) - 0.5) * 1.4;
	float n = noise(bent * vec3(1.3, 0.75, 1.3)) * 0.6 + noise(bent * vec3(3.2, 1.7, 3.2) - vec3(0.0, TIME * 2.0, 0.0)) * 0.4;
	float finger = abs(UV.x - round(UV.x));
	float bone = exp(-finger * 9.0) * smoothstep(0.95, 0.4, out_) * step(UV.x, 3.4);
	float left = n + 0.34 - 0.85 * out_ * out_ + bone * 0.16;
	float flame = smoothstep(0.36, 0.62, left);
	vec3 fire = mix(vec3(0.6, 0.03, 0.005), vec3(1.0, 0.27, 0.02), smoothstep(0.4, 0.66, left));
	ALBEDO = mix(fire, vec3(1.0, 0.75, 0.28), smoothstep(0.72, 1.05, left));
	ALPHA = flame * fade * 0.7 * smoothstep(1.0, 0.88, out_);
}"
## A red circle hung across the beam's way: a hard rim, a thin one inside it and marks running round between them.
const HALO := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float seen = 0.0;
uniform float flare = 0.0;
uniform float turn = 1.0;
varying vec2 spot;
void vertex() { spot = VERTEX.xz; }
void fragment() {
	float r = length(spot);
	float angle = atan(spot.y, spot.x) / 6.2831853 + TIME * 0.22 * turn;
	float rim = exp(-abs(r - 0.93) * 55.0) + 0.45 * exp(-abs(r - 0.93) * 11.0);
	float inner = exp(-abs(r - 0.7) * 80.0) * step(0.18, fract(angle * 3.0));
	float marks = smoothstep(0.42, 0.5, abs(fract(angle * 24.0) - 0.5)) * smoothstep(0.73, 0.76, r) * smoothstep(0.88, 0.85, r);
	float lit = (rim + inner * 0.9 + marks * 0.7) * step(r, 1.0);
	ALBEDO = mix(vec3(0.8, 0.012, 0.02), vec3(1.0, 0.3, 0.22), clamp(rim * 0.4 + flare * 0.4, 0.0, 1.0));
	ALPHA = clamp(lit, 0.0, 1.0) * seen;
}"
## When each shot goes off in the clips laser_air and laser (dragon_anims.AIR_SHOTS and GROUND_SHOT).
const AIR_SHOTS := [1.2, 1.85, 2.5]
const GROUND_SHOT := 2.0
## The raking beam (dragon_anims.RAKE).
const RAKE := {"lit": 1.5, "across": 3.3, "turn": 3.6, "back": 5.4, "spent": 5.7, "again": 8.7, "shot": 11.0}
## The burning wing's shape at its widest, the left one: the ways of the arm, the forearm and the four fingers, and
## how long each is in the model's units (after dragon_stand's own wing).
const WING_WAYS := [Vector3(0.74, 0.62, 0.05), Vector3(0.74, 0.66, -0.05), Vector3(0.66, 0.6, -0.45), Vector3(0.6, 0.24, -0.76),
	Vector3(0.44, -0.08, -0.9), Vector3(0.22, -0.3, -0.93)]
const WING_LENGTHS := [98.0, 91.0, 250.0, 248.0, 215.0, 190.0]


## The first form's moves are the second's clips: their bones are the same, and its model is the game's own.
func _lend_clips() -> void:
	var from: AnimationPlayer = _holders[_names.find(BOSS_NAMES["viem_long_p2"])].find_children("*", "AnimationPlayer", true, false)[0]
	var to: AnimationPlayer = _holders[_names.find(BOSS_NAMES["rock_dragon"])].find_children("*", "AnimationPlayer", true, false)[0]
	for clip: String in ["claw", "roar_rise", "sky_roar", "fire_breath"]:
		if not to.has_animation(clip):
			to.get_animation_library(&"").add_animation(clip, from.get_animation(clip))


## A flat disc on the ground, or over it, drawn by one of the shaders above.
func _disc(at: Vector3, radius: float, material: ShaderMaterial, unit := false) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * (2.0 if unit else radius * 2.0)
	var disc := MeshInstance3D.new()
	disc.mesh = plane
	disc.material_override = material
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(disc)
	disc.position = at
	if unit:
		disc.scale = Vector3(radius, 1.0, radius)
	return disc


func _shock(at: Vector3, radius: float, seconds: float, facing := Vector3.UP, red := false) -> void:
	var material := _shaded(SHOCK)
	material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter(&"run", 0.0)
	if red:
		material.set_shader_parameter(&"deep", Vector3(0.7, 0.0, 0.02))
		material.set_shader_parameter(&"bright", Vector3(1.0, 0.22, 0.16))
	var disc := _disc(at, radius, material, true)
	disc.basis = Basis(Quaternion(Vector3.UP, facing.normalized())) * disc.basis
	var run := disc.create_tween()
	run.tween_property(material, "shader_parameter/run", 1.0, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	run.tween_callback(disc.queue_free)


## A patch of its fire left on the ground.
func _burn_ground(at: Vector3, radius: float, seconds: float) -> void:
	var material := _shaded(BURNT_GROUND)
	material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter(&"radius", radius * 1.2)
	material.set_shader_parameter(&"fade", 0.0)
	var patch := _disc(at * Vector3(1, 0, 1) + Vector3.UP * randf_range(0.055, 0.075), radius * 1.2, material)
	var sparks := Fx.rising(radius * 0.6, 7, Color(0.95, 0.13, 0.03), 0.9, 0.12)
	patch.add_child(sparks)
	var burn := patch.create_tween()
	burn.tween_property(material, "shader_parameter/fade", 1.0, 0.14)
	burn.tween_interval(maxf(0.0, seconds - 0.7))
	burn.tween_property(material, "shader_parameter/fade", 0.0, 0.55)
	burn.tween_callback(patch.queue_free)


## The ground opening under it: cracks spread from its feet until `till`, still dim.
func _open_pit(at: Vector3, radius: float, till: float) -> ShaderMaterial:
	var material := _shaded(PIT)
	material.set_shader_parameter(&"radius", radius)
	material.set_shader_parameter(&"spread", 0.0)
	material.set_shader_parameter(&"heat", 0.15)
	material.set_shader_parameter(&"fade", 1.0)
	_disc(at + Vector3.UP * 0.05, radius * 1.05, material)
	_stage.create_tween().tween_property(material, "shader_parameter/spread", 1.0, till - _time).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	return material


## The pit flares and a storm of fire turns over the whole of it, thrown open from its feet; then it cools down.
func _eruption(at: Vector3, radius: float, seconds: float, pit: ShaderMaterial, hollow := false) -> void:
	pit.set_shader_parameter(&"heat", 1.6)
	_stage.create_tween().tween_property(pit, "shader_parameter/heat", 0.8, seconds)
	Fx.rocks(_stage, at, int(radius * 3.0), radius, 0.28, 0.0)
	_shock(at + Vector3.UP * 0.12, radius * 1.3, 0.6)
	var storm := _twister(at, [[radius * 0.9, radius * 1.0, 2.6 + radius * 0.2, 2.6], [radius * 0.66, radius * 0.86, 3.4 + radius * 0.25, 3.6],
		[radius * 0.36, radius * 0.62, 4.2 + radius * 0.3, 5.0]], radius * 0.85)
	var shells := storm.find_children("*", "MeshInstance3D", false, false)
	for shell: MeshInstance3D in shells:
		(shell.mesh as CylinderMesh).radial_segments = 64
	if hollow:  # leaves its burning wings in sight
		shells[1].queue_free()
		shells[2].queue_free()
	if not await _until(_time + seconds):
		return
	_end_twister(storm)
	var cool := _stage.create_tween()
	cool.tween_property(pit, "shader_parameter/heat", 0.0, 0.5)
	cool.parallel().tween_property(pit, "shader_parameter/fade", 0.0, 0.9)


## Lays a skin over rows of points, each row as long as the first. UV.x runs along a row up to `wide`, UV.y over the
## rows.
func _skin(mesh: ImmediateMesh, rows: Array[PackedVector3Array], wide: float, material: Material) -> void:
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	var across := rows[0].size()
	for i in rows.size() - 1:
		for j in across - 1:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var r := i + corner.x
				var c := j + corner.y
				var along := rows[mini(r + 1, rows.size() - 1)][c] - rows[maxi(r - 1, 0)][c]
				var over := rows[r][mini(c + 1, across - 1)] - rows[r][maxi(c - 1, 0)]
				var normal := over.cross(along)
				mesh.surface_set_normal(normal.normalized() if normal.length_squared() > 1e-9 else Vector3.UP)
				mesh.surface_set_uv(Vector2(wide * c / (across - 1), float(r) / (rows.size() - 1)))
				mesh.surface_add_vertex(rows[r][c])
	mesh.surface_end()


func _skin_node() -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = ImmediateMesh.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(node)
	return node


## A bullet of clear fire round the whole of it as it dives. The front of it is held to the body; behind the body it
## is a rope of its own that is dragged along, keeps a little of its swing and stretches with the speed, so it bends
## through every turn a moment after the dragon. Nothing hurts it meanwhile.
func _fireball(from: float, till: float) -> void:
	if not await _until(from):
		return
	var knots := 26
	var held := 13
	var step := 0.52
	var points := PackedVector3Array()
	var before := PackedVector3Array()
	var across := Vector3(cos(_boss.rotation.y), 0, -sin(_boss.rotation.y))
	var shell := _skin_node()
	var material := _shaded(COMET)
	material.set_shader_parameter(&"fade", 0.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.42, 0.1)
	light.light_energy = 3.0
	light.omni_range = 11.0
	_stage.add_child(light)
	var dying := till + 0.26
	while _time < dying:
		var delta := clampf(get_process_delta_time(), 0.001, 0.033)
		# Straight down its length, whatever the neck and the tail do inside.
		var ahead := (_bone("head") - _bone("hips")).normalized()
		var nose_at := _bone("head") + ahead * 2.0
		var length := nose_at.distance_to(_bone("hips")) + 1.6
		if points.is_empty():
			for i in knots:
				points.append(nose_at - ahead * length * i / held)
			before = points.duplicate()
		for i in knots:
			if i < held:
				before[i] = points[i]
				points[i] = nose_at - ahead * length * i / held
				continue
			var swing := (points[i] - before[i]) * pow(0.004, delta)
			before[i] = points[i]
			points[i] += swing + Vector3.UP * 5.0 * delta * delta
		for pass_ in 4:
			for i in range(held, knots):
				# Bends a little at each knot, never in one place.
				var straight := (points[i - 1] - points[i - 2]).normalized()
				var way := points[i] - points[i - 1]
				way = way.lerp(straight * maxf(way.length(), step), 0.45)
				points[i] = points[i - 1] + way
				var far := way.length()
				if far > step * 1.35:
					points[i] = points[i - 1] + way / far * step * 1.35
				elif far < step * 0.35:
					points[i] = points[i - 1] + (way / far if far > 0.001 else Vector3.UP) * step * 0.35
		var alive := clampf((_time - from) / 0.16, 0.0, 1.0) * clampf((dying - _time) / 0.26, 0.0, 1.0)
		var rows: Array[PackedVector3Array] = []
		var side := across
		for i in knots:
			var share := float(i) / (knots - 1)
			var along := points[mini(i + 1, knots - 1)] - points[maxi(i - 1, 0)]
			along = along.normalized() if along.length_squared() > 1e-6 else Vector3.BACK
			# Carried on from the ring in front, so the skin does not wring itself where the body stands upright.
			side = (side - along * side.dot(along)).normalized()
			var top := side.cross(along)
			# A bullet: a rounded point, then straight sides, closing a little where it tears into flames.
			var nose := clampf(share / 0.4, 0.0, 1.0)
			var wide := 2.1 * pow(nose * (2.0 - nose), 0.8) * lerpf(1.0, 0.7, smoothstep(0.5, 1.0, share)) * lerpf(0.6, 1.0, alive)
			var row := PackedVector3Array()
			for j in 33:
				var angle := TAU * j / 32.0
				row.append(points[i] + (side * cos(angle) + top * sin(angle)) * wide)
			rows.append(row)
		_skin(shell.mesh, rows, 1.0, material)
		material.set_shader_parameter(&"fade", alive)
		light.position = points[5]
		light.light_energy = 3.0 * alive
		if not await _until(_time + 0.001):
			return
	shell.queue_free()
	light.queue_free()


## Wings of fire over what is left of its own: far larger, clear enough to see through, thrown open from the stumps
## and beating slowly, between two moments.
func _fire_wings(from: float, till: float, size := 1.6) -> void:
	if not await _until(from):
		return
	var unit := _on_bone("hips", Vector3.RIGHT).distance_to(_on_bone("hips", Vector3.ZERO))
	var wings: Array[MeshInstance3D] = [_skin_node(), _skin_node()]
	var material := _shaded(FIRE_WING)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.4, 0.1)
	light.omni_range = 10.0
	_stage.add_child(light)
	while _time < till + 0.5:
		var open := smoothstep(0.0, 0.55, _time - from)
		var alive := clampf((_time - from) / 0.2, 0.0, 1.0) * clampf((till + 0.5 - _time) / 0.5, 0.0, 1.0)
		material.set_shader_parameter(&"fade", alive)
		var facing := Basis(Vector3.UP, _boss.rotation.y)
		for w in 2:
			var side := "L" if w == 0 else "R"
			var flip := Vector3(1.0 if w == 0 else -1.0, 1, 1)
			var beat := sin(_time * 3.4) * 0.13
			var ways: Array[Vector3] = []
			for k in 6:
				var wide: Vector3 = WING_WAYS[k]
				# Shut, everything trails straight back; it opens outward and up from there.
				var way := Vector3(0.12, 0.3, -0.95).slerp(wide.normalized(), clampf(open * 1.15 - (0.0 if k < 2 else 0.1), 0.0, 1.0))
				way = way.rotated(Vector3.BACK, beat * (0.6 if k < 2 else 1.0))
				ways.append(facing * (way * flip) * WING_LENGTHS[k] * unit * size * lerpf(0.55, 1.0, open))
			var shoulder := _on_bone("wingarm_" + side, Vector3.ZERO)
			var elbow := shoulder + ways[0]
			var wrist := elbow + ways[1]
			var tips: Array[Vector3] = [wrist + ways[2], wrist + ways[3], wrist + ways[4], wrist + ways[5],
				_on_bone("hips", Vector3(0, 20, 0)) + facing * Vector3(0, 0, -0.6)]
			var rows: Array[PackedVector3Array] = []
			for r in 11:
				var row := PackedVector3Array()
				for c in 33:
					var over := c / 8.0
					var k := mini(int(over), 3)
					var part := over - k
					var base := wrist
					if k == 3:
						base = wrist.lerp(elbow, part * 2.0) if part < 0.5 else elbow.lerp(shoulder, part * 2.0 - 1.0)
					var edge := tips[k].lerp(tips[k + 1], part)
					edge = edge.lerp(base, 0.2 * sin(part * PI))
					# The flames reach past the wing's own edge.
					row.append(base.lerp(edge, 1.35 * r / 10.0))
				rows.append(row)
			_skin(wings[w].mesh, rows, 4.0, material)
		light.position = _bone("chest") + Vector3.UP * 2.5
		light.light_energy = 5.0 * alive
		if not await _until(_time + 0.001):
			return
	for wing in wings:
		wing.queue_free()
	light.queue_free()


## Fire poured from its mouth between two moments, wherever its head points, onto the ground `reach` off.
func _breathe(from: float, till: float, reach: float) -> void:
	if not await _until(from):
		return
	var jet := _licks(260, 0.55, Vector2(2.1, 2.1), 0.16, 1.0, 1.1, false)
	jet.spread = 8.0
	jet.initial_velocity_min = reach / 0.5
	jet.initial_velocity_max = reach / 0.42
	var widen := Curve.new()
	widen.add_point(Vector2(0.0, 0.25))
	widen.add_point(Vector2(1.0, 1.3))
	jet.scale_amount_curve = widen
	jet.position = _on_bone("head", MOUTH)
	jet.direction = Vector3(sin(_head_way()), -0.25, cos(_head_way())).normalized()
	_stage.add_child(jet)
	_glows.append([jet, "head", MOUTH])
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.45, 0.12)
	light.light_energy = 4.0
	light.omni_range = 9.0
	_stage.add_child(light)
	var burnt := 0.0
	while _time < till:
		var way := _head_way()
		var struck := _boss.position + Vector3(sin(way), 0, cos(way)) * reach
		var mouth := _on_bone("head", MOUTH)
		jet.direction = (struck + Vector3.UP * 0.4 - mouth).normalized()
		light.position = mouth.lerp(struck, 0.6) + Vector3.UP
		if _time > burnt:
			burnt = _time + 0.09
			_burn_ground(_boss.position + Vector3(sin(way), 0, cos(way)) * reach * randf_range(0.45, 1.0), 1.1, 1.3)
		if not await _until(_time + 0.001):
			return
	jet.emitting = false
	light.create_tween().tween_property(light, "light_energy", 0.0, 0.3)


## The way its head points over the ground.
func _head_way() -> float:
	var ahead := (_bones.global_transform.basis * _bones.get_bone_global_pose(_bones.find_bone("head")).basis).z
	return atan2(ahead.x, ahead.z)


## The red light gathering in its mouth before a shot.
func _gather_beam(till: float) -> void:
	var ball := _ball(Vector3.ZERO, 0.3, _shaded(BEAM))
	(ball.material_override as ShaderMaterial).set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	_glows.append([ball, "head", MOUTH])
	ball.scale = Vector3.ONE * 0.05
	ball.create_tween().tween_property(ball, "scale", Vector3.ONE, till - _time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if not await _until(till + 0.05):
		return
	ball.create_tween().tween_property(ball, "scale", Vector3.ONE * 0.02, 0.15)


## A rod between two spots, in the beam's own look.
func _rod(from: Vector3, to: Vector3, rod: MeshInstance3D) -> void:
	var way := to - from
	rod.position = (from + to) * 0.5
	rod.basis = Basis(Quaternion(Vector3.UP, way.normalized())) * Basis.from_scale(Vector3(1, way.length(), 1))


func _make_rod(radius: float, material: Material) -> MeshInstance3D:
	var rod := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = 1.0
	tube.cap_top = false
	tube.cap_bottom = false
	rod.mesh = tube
	material.render_priority = -1  # before the rings round it and the marks on the ground
	rod.material_override = material
	_stage.add_child(rod)
	return rod


## Makes a beam burn hotter and light the air round it.
func _stoke(material: ShaderMaterial, reach: float, grow: float) -> void:
	var glow := _shaded(BEAM_GLOW)
	glow.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	glow.set_shader_parameter(&"fade", 1.0)
	glow.set_shader_parameter(&"reach", reach)
	glow.set_shader_parameter(&"grow", grow)
	material.set_shader_parameter(&"hot", 1.0)
	glow.render_priority = -1
	material.next_pass = glow


## One shot of the beam, straight at the hero. A thin line follows them from `from`; at `lock` it stays where it
## is, and at `fire` the beam goes down it, through them if they are still there. It never bends after them.
## might: 0 from the sky, 1 aimed from the ground, 2 all it has, with red circles hung down the beam's way.
func _snipe(from: float, lock: float, fire: float, girth: float, harm: int, note: String, might := 0) -> void:
	if not await _until(from):
		return
	var sight := _flat(BLOOD)
	sight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sight.albedo_color = Color(0.75, 0.02, 0.03, 0.4)
	var line := _make_rod(0.03, sight)
	_gather_beam(fire)
	var chest := _hero.position + Vector3.UP * 0.9
	var locked := false
	var struck := Vector3.ZERO
	var halos: Array[MeshInstance3D] = []
	if might == 2:
		for i in 8:
			halos.append(_halo(i))
	while _time < fire:
		if _time < lock:
			chest = _hero.position + Vector3.UP * 0.9
			var way := chest - _boss.position
			_boss.rotation.y = lerp_angle(_boss.rotation.y, atan2(way.x, way.z), 1.0 - exp(-9.0 * get_process_delta_time()))
		elif not locked:
			locked = true
			struck = _down_line(chest)  # and there it lands, however its head jerks
			sight.albedo_color = Color(1.0, 0.04, 0.04, 0.95)
			(line.mesh as CylinderMesh).top_radius = 0.06
			(line.mesh as CylinderMesh).bottom_radius = 0.06
			_warn_ring(struck, 1.0, fire - lock)
		if not locked:
			struck = _down_line(chest)
		var muzzle := _on_bone("head", MOUTH)
		_rod(muzzle, struck, line)
		_hang_halos(halos, Geometry3D.get_closest_point_to_segment(chest, muzzle, struck), (_time - from) / (lock - from))
		if not await _until(_time + 0.001):
			return
	line.queue_free()
	var mouth := _on_bone("head", MOUTH)
	var material := _shaded(BEAM)
	material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter(&"fade", 1.0)
	material.set_shader_parameter(&"reach", mouth.distance_to(struck))
	if might > 0:
		_stoke(material, mouth.distance_to(struck), girth * 1.3)
	var rod := _make_rod(girth, material)
	_rod(mouth, struck, rod)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.08, 0.06)
	light.light_energy = 6.0
	light.omni_range = 7.0
	light.position = struck + Vector3.UP * 0.8
	_stage.add_child(light)
	Fx.flash(_stage, mouth, BLOOD, [2.6, 4.5, 8.0][might])
	_shock(struck + Vector3.UP * 0.1, [2.2, 3.6, 8.0][might], [0.35, 0.45, 0.8][might], Vector3.UP, true)
	_cut(struck, [0.9, 1.5, 3.2][might])
	if might > 0:
		_recoil((struck - mouth).normalized(), might)
	for i in halos.size():
		_burst_halo(halos[i], i * 0.025)
	var body := _hero.position + Vector3.UP * 0.9
	if Geometry3D.get_closest_point_to_segment(body, mouth, struck).distance_to(body) < girth + 0.55:
		_hurt(harm, note)
		var away := Vector3(struck.x - mouth.x, 0, struck.z - mouth.z).normalized()
		_lob_hero(_hero.position + away * 2.0, 0.4, 0.9)
	# It holds for a blink, its foot on the same spot, while the kick throws the head back.
	var hold: float = [0.16, 0.24, 0.65][might]
	while _time < fire + hold:
		if might == 2:
			# It swells and trembles for as long as it pours.
			var full := girth * (1.0 + 0.12 * sin(_time * 70.0))
			(rod.mesh as CylinderMesh).top_radius = full
			(rod.mesh as CylinderMesh).bottom_radius = full * 0.7
			_camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.16
		_rod(_on_bone("head", MOUTH), struck, rod)
		if not await _until(_time + 0.001):
			return
	var dying := rod.create_tween().set_parallel()
	dying.tween_property(material, "shader_parameter/fade", 0.0, 0.14)
	if material.next_pass != null:
		dying.tween_property(material.next_pass, "shader_parameter/fade", 0.0, 0.14)
	dying.tween_property(light, "light_energy", 0.0, 0.25)
	dying.chain().tween_callback(rod.queue_free)


## What the shot does behind its mouth: red fire thrown back round its head and neck, rings of pressure across the
## beam's way, dust from its feet as they are driven back.
func _recoil(way: Vector3, might: int) -> void:
	var mouth := _on_bone("head", MOUTH)
	var strong := 1.0 if might == 1 else 1.9
	for i in 3:
		_shock(mouth - way * (0.2 + i * 0.75) * strong, (2.0 + i * 0.7) * strong, 0.32 + i * 0.09, way, true)
	for shell in 2:
		var side := CylinderMesh.new()
		side.bottom_radius = (0.35 + shell * 0.2) * strong
		side.top_radius = (1.5 + shell * 0.6) * strong
		side.height = (3.0 + shell * 0.6) * strong
		side.radial_segments = 32
		side.rings = 12
		side.cap_top = false
		side.cap_bottom = false
		var material := _shaded(TWISTER)
		material.set_shader_parameter(&"spin", 9.0 - shell * 3.0)
		material.set_shader_parameter(&"fade", 1.3)
		material.set_shader_parameter(&"deep", Vector3(0.55, 0.0, 0.015))
		material.set_shader_parameter(&"bright", Vector3(1.0, 0.2, 0.1))
		var cone := MeshInstance3D.new()
		cone.mesh = side
		cone.material_override = material
		_stage.add_child(cone)
		var turned := Basis(Quaternion(Vector3.UP, -way))
		cone.basis = turned * Basis.from_scale(Vector3(0.4, 0.1, 0.4))
		cone.position = mouth
		var blow := cone.create_tween()
		blow.tween_method(func(u: float) -> void:
			cone.basis = turned * Basis.from_scale(Vector3(lerpf(0.4, 1.0, u), lerpf(0.1, 1.0, u), lerpf(0.4, 1.0, u)))
			cone.position = mouth - way * side.height * 0.5 * lerpf(0.1, 1.0, u), 0.0, 1.0, 0.16).set_ease(Tween.EASE_OUT)
		blow.tween_property(material, "shader_parameter/fade", 0.0, 0.22 + 0.2 * (might - 1))
		blow.tween_callback(cone.queue_free)
	_shock(_boss.position + Vector3.UP * 0.12, 4.5 * strong, 0.5)
	for bone: String in ["hand_L", "hand_R", "foot_L", "foot_R"]:
		Fx.dust(_stage, _bone(bone) * Vector3(1, 0, 1), 0.8 * strong, 6)
	_camera.position += way * 0.8 * strong
	var flat := Vector3(way.x, 0, way.z).normalized()
	var shove := _stage.create_tween()
	shove.tween_property(_boss, "position", _boss.position - flat * 0.55 * strong, 0.14).set_ease(Tween.EASE_OUT)
	shove.tween_property(_boss, "position", _boss.position, 0.9).set_delay(0.5).set_trans(Tween.TRANS_SINE)


func _halo(index: int) -> MeshInstance3D:
	var material := _shaded(HALO)
	material.set_shader_parameter(&"seen", 0.0)
	material.set_shader_parameter(&"flare", 0.0)
	material.set_shader_parameter(&"turn", 1.0 + index * 0.35 if index % 2 == 0 else -1.0 - index * 0.35)
	return _disc(Vector3.ZERO, 1.0, material, true)


## Hangs the circles across the line from its mouth to the hero, large at the mouth and small at the hero. They light
## one after another, each closing in to its size.
func _hang_halos(halos: Array[MeshInstance3D], chest: Vector3, gone: float) -> void:
	var mouth := _on_bone("head", MOUTH)
	var way := (chest - mouth).normalized()
	for i in halos.size():
		var share := float(i) / (halos.size() - 1)
		var lit := clampf(gone * 1.15 * halos.size() - i, 0.0, 1.0)
		var wide := lerpf(2.9, 0.6, pow(share, 0.8)) * lerpf(1.7, 1.0, smoothstep(0.0, 1.0, lit))
		halos[i].position = mouth.lerp(chest, lerpf(0.06, 1.0, share))
		halos[i].basis = Basis(Quaternion(Vector3.UP, way)) * Basis.from_scale(Vector3(wide, 1.0, wide))
		(halos[i].material_override as ShaderMaterial).set_shader_parameter(&"seen", lit)


func _burst_halo(halo: MeshInstance3D, delay: float) -> void:
	var material := halo.material_override as ShaderMaterial
	material.set_shader_parameter(&"flare", 1.0)
	var burst := halo.create_tween().set_parallel()
	burst.tween_property(halo, "scale", halo.scale * Vector3(1.7, 1.0, 1.7), 0.5).set_delay(delay + 0.12).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	burst.tween_property(material, "shader_parameter/seen", 0.0, 0.45).set_delay(delay + 0.2)
	burst.chain().tween_callback(halo.queue_free)


## Where the line from its mouth through a spot comes to the ground.
func _down_line(through: Vector3) -> Vector3:
	var mouth := _on_bone("head", MOUTH)
	var way := through - mouth
	return mouth + way * minf(mouth.y / maxf(-way.y, 0.01), 3.0)


## The spot the beam struck: a burst, and a hole burnt into the ground.
func _cut(at: Vector3, radius := 0.9) -> void:
	Fx.embers(_stage, at + Vector3.UP * 0.2, int(10 * radius), 5.0 + radius * 2.0, BLOOD, 0.45)
	Fx.blast(_stage, at, radius)
	var hole := _open_pit(at, radius * 1.25, _time + 0.12)
	hole.set_shader_parameter(&"heat", 1.4)
	if not await _until(_time + 0.9):
		return
	var cool := _stage.create_tween()
	cool.tween_property(hole, "shader_parameter/heat", 0.0, 0.6)
	cool.parallel().tween_property(hole, "shader_parameter/fade", 0.0, 1.0)


## Phase 1, plain blow: one fore paw, then the other.
func _long_cao(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.2, 1.6), 15.0)
	_make_hero(_at(0.2, 3.1))
	_boss_play("claw")
	_say("Cào: vuốt phải rồi vuốt trái, quét ngang trước mặt.")
	_warn_sector(_home, 0.0, 3.9, 130.0, 0.74)
	_blade_trail(0.62, 0.9, 0.25, "hand_R", Vector3(0, 0, 0), Vector3(0, -8, 42))
	_blade_trail(1.34, 1.64, 0.25, "hand_L", Vector3(0, 0, 0), Vector3(0, -8, 42))
	if dodges:
		if not await _until(0.48):
			return
		_dash(_at(0.4, 5.4))
	if not await _until(0.74):
		return
	Fx.dust(_stage, _at(0, 2.8), 1.2, 8)
	if not dodges:
		_hurt(12, "Vuốt phải trúng.")
	_warn_sector(_home, 0.0, 3.9, 130.0, 0.7)
	if not await _until(1.47):
		return
	Fx.dust(_stage, _at(0, 2.8), 1.2, 8)
	if dodges:
		_say("Lùi khỏi tầm vuốt, xong nhịp hai thì áp vào.")
		_run(_at(0.5, 3.3), 0.35)
		for hit in 2:
			if not await _until(1.95 + hit * 0.35):
				return
			_face(_hero, _boss.position)
			_hero_play(CHOP, 0.3)
			_boss_struck("trúng")
	else:
		_hurt(12, "Đứng yên thì ăn luôn vuốt trái.")
		_lob_hero(_hero.position + Vector3(0.6, 0, 1.8), 0.35, 0.5)
	if not await _until(3.0):
		return
	_again()


## Phase 1, plain blow: the bite.
func _long_can(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.2, 1.8), 15.0)
	_make_hero(_at(0.1, 3.2))
	_boss_play("attack")
	_say("Cắn: rụt cổ lại rồi phóng tới.")
	_warn_ring(_at(0, 3.1), 1.3, 0.98)
	if not await _until(0.72):
		return
	if dodges:
		_dash(_at(2.7, 2.7))
	if not await _until(1.0):
		return
	Fx.flash(_stage, _at(0, 3.0, 0.9), Fx.GOLD, 1.8)
	Fx.dust(_stage, _at(0, 3.1), 1.0, 8)
	if dodges:
		_say("Né ngang: đầu nó còn thò ra, chém vào đầu.")
		_run(_at(1.5, 3.0), 0.2)
		for hit in 2:
			if not await _until(1.28 + hit * 0.32):
				return
			_face(_hero, _at(0, 2.6))
			_hero_play(CHOP, 0.3)
			_boss_struck("trúng đầu")
	else:
		_hurt(24, "Bị ngoạm rồi hất ra.")
		_lob_hero(_at(-1.6, 5.6), 0.5, 1.4)
	if not await _until(2.7):
		return
	_again()


## Phase 1: the roar that sets the ground under it off. Phase 3: the same, far wider.
func _long_gam(way: int) -> void:
	_roar_fire(way, "sky_roar", 5.4, 1.35, 1.7, 40)


func _long_gam_lon(way: int) -> void:
	_fire_wings(0.75, 3.7)
	_roar_fire(way, "roar", 8.2, 1.6, 2.1, 55)


func _roar_fire(way: int, clip: String, radius: float, burst: float, seconds: float, harm: int) -> void:
	var runs := way == 0
	_camera_on(Vector3(0, 1.2, 0.8), 17.0 + radius * 1.6)
	_make_hero(_at(1.4, 3.4))
	_boss_play(clip)
	_say("Gầm: đất dưới chân nó nứt đỏ, sắp phun trào.")
	_warn_ring(_home, radius, burst)
	var pit := _open_pit(_home, radius, burst)
	if runs:
		if not await _until(0.35):
			return
		var out := Vector3(0.45, 0, 0.9).normalized() * (radius + 1.2)
		_run(_home + out * 0.72, burst - 0.75)
		if not await _until(burst - 0.38):
			return
		_dash(_home + out)
	else:
		for hit in 2:
			if not await _until(0.4 + hit * 0.4):
				return
			_hero_play(CHOP, 0.3)
			_boss_struck("tham đòn")
	if not await _until(burst):
		return
	_eruption(_home, radius, seconds, pit, clip == "roar")
	for wave in 3:
		_shock(_on_bone("head", MOUTH) + Vector3.UP * 0.4, 3.0 + wave, 0.5)
		if wave == 0 and not runs:
			_hurt(harm, "Tham chém thêm hai nhát: cả vòng phun trào.")
			_lob_hero(_home + Vector3(0.45, 0, 0.9).normalized() * (radius + 0.8), 0.6, 2.2)
		if not await _until(burst + 0.3 * (wave + 1)):
			return
	if runs:
		_say("Chạy ra khỏi vòng, chờ lửa tắt mới vào lại.")
	if not await _until(burst + seconds + 1.0):
		return
	_again()


## Phase 1: the breath, poured from side to side.
func _long_phun(way: int) -> void:
	var flank := way == 0
	_camera_on(Vector3(0, 0.8, 3.0), 24.0)
	_make_hero(_at(-0.6, 5.0))
	_boss_play("fire_breath")
	_say("Phun Lửa: chồm lên hít hơi, rồi phun quét hai bên.")
	_warn_sector(_home, 0.0, 9.0, 96.0, 1.4)
	_breathe(1.4, 2.72, 8.2)
	if not await _until(0.55):
		return
	if flank:
		_run(_at(-4.0, 2.4), 0.6)
		if not await _until(1.16):
			return
		_dash(_at(-3.4, -0.6))
		if not await _until(1.7):
			return
		_say("Áp vào hông: lửa không quay tới được.")
		_run(_at(-1.9, -0.7), 0.3)
		for hit in 4:
			if not await _until(2.05 + hit * 0.35):
				return
			_face(_hero, _at(0, -0.7))
			_hero_play(CHOP, 0.3)
			_boss_struck("trúng hông")
	else:
		_run(_at(-0.8, 6.4), 0.7)
		if not await _until(1.56):
			return
		_hurt(18, "Lùi thẳng vẫn nằm trong tầm lửa.")
		if not await _until(2.2):
			return
		_hurt(18, "Lửa quét qua lần nữa.")
	if not await _until(4.0):
		return
	_again()


## The end of phase 1: a roar like no other, and up into the sky.
func _long_bay(_way: int) -> void:
	_camera_on(Vector3(0, 1.6, 1.0), 20.0)
	_make_hero(_at(1.0, 4.4))
	_boss_play("roar_rise", "hover")
	_say("Hết phase 1: nó gầm lần nữa...")
	if not await _until(1.35):
		return
	_say("...CỰC KỲ TO.")
	_camera_on(Vector3(0, 2.6, 0.8), 13.0)
	_hero_play(HURT, 0.6)
	_stage.create_tween().tween_property(_hero, "position", _at(2.6, 9.0), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	Fx.flash(_stage, _on_bone("head", MOUTH), Fx.GOLD, 5.0, 0.4)
	var pit := _open_pit(_home, 6.0, 1.9)
	pit.set_shader_parameter(&"heat", 0.9)
	var storm: Node3D
	for wave in 9:
		if not await _until(1.35 + wave * 0.18):
			return
		_shock(_home + Vector3.UP * 0.14, 9.0 + wave, 0.65)
		_shock(_on_bone("head", MOUTH) + Vector3.UP * 0.5, 4.0 + wave * 0.4, 0.45)
		if wave == 1:
			storm = _twister(_home, [[4.6, 5.4, 3.6, 3.0], [3.2, 4.4, 4.6, 4.4]], 4.5)
		Fx.dust(_stage, _home, 3.5, 6)
		# The whole picture shakes with it.
		_camera.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.45
	if not await _until(3.3):
		return
	_camera_on(Vector3(0, 3.0, 1.0), 22.0)
	if not await _until(4.05):
		return
	_say("Rồi bay vút lên trời. Từ giờ kiếm với trụ không với tới, chỉ máy bắn đá bắn được.")
	Fx.blast(_stage, _home, 3.0)
	_shock(_home + Vector3.UP * 0.14, 11.0, 0.8)
	_end_twister(storm)
	var wake := _twister(_home, [[0.8, 2.2, 9.0, 9.0], [1.3, 3.2, 10.0, 6.5]], 2.0)
	_stage.create_tween().tween_property(pit, "shader_parameter/fade", 0.0, 1.6)
	Fx.dust(_stage, _home, 3.0, 26)
	_stage.create_tween().tween_property(_boss, "position:y", 34.0, 1.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_camera_on(Vector3(0, 7.0, 1.0), 27.0)
	if not await _until(5.1):
		return
	_end_twister(wake)
	if not await _until(6.4):
		return
	_again()


## Phase 2: three quick shots of the beam, each straight at where the hero is when it locks.
func _long_laser(way: int) -> void:
	_boss.position.y = 3.6
	_camera_on(Vector3(0, 3.4, 4.0), 31.0)
	_make_hero(_at(-1.6, 7.0))
	_boss_play("laser_air", "hover")
	_say("Laser: vạch đỏ mảnh ngắm theo người, sáng lên là đã khóa.")
	var from := 0.3
	for fire: float in AIR_SHOTS:
		_snipe(from, fire - 0.34, fire, 0.2, 22, "Lăn sớm quá, nó chưa khóa: trúng.")
		from = fire + 0.22
	_run(_at(0.2, 7.2), 0.8)
	for shot in 3:
		var side := 1.0 if shot % 2 == 0 else -1.0
		if way != 0 and shot == 1:
			# Rolls before the lock, and stands where it then aims.
			if not await _until(AIR_SHOTS[1] - 0.62):
				return
			_dash(_at(0.2, 7.0))
			continue
		if not await _until(AIR_SHOTS[shot] - 0.27):
			return
		_dash(_hero.position + Vector3(2.7 * side, 0, -0.2))
		if way == 0 and shot == 0:
			_say("Khóa rồi mới lăn ngang: tia bắn thẳng, không bẻ theo.")
	if not await _until(4.4):
		return
	_again()


## Phase 2: the dive, and a long run along the ground out of it. Nothing hurts it until it is up again.
func _long_bo_nhao(way: int) -> void:
	var dodges := way == 0
	_boss.position = _at(0, -7.0, 1.6)
	_camera_on(Vector3(0, 1.2, 3.4), 33.0)
	_make_hero(_at(0.2, 4.6))
	_boss_play("dive", "hover")
	_say("Bổ Nhào: nó ngóc lên lấy đà, vạch đỏ là cả đường nó sẽ cày qua.")
	_fireball(0.48, 0.95)
	_warn_box(_at(0, -3.0), 0.0, 21.0, 5.0, 0.74)
	if not await _until(0.46):
		return
	var run := _stage.create_tween()
	run.tween_property(_boss, "position", _at(0, -2.2), 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	run.tween_property(_boss, "position", _at(0, 13.5), 0.45)
	run.tween_property(_boss, "position", _at(0, 20.0, 1.6), 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	if not await _until(0.5):
		return
	if dodges:
		_dash(_at(4.2, 4.4))
	if not await _until(0.74):
		return
	_say("Chạm đất rồi vẫn lao tiếp một đường dài, còn vỏ lửa hình viên đạn là còn BẤT TỬ.")
	_shock(_boss.position + Vector3.UP * 0.12, 5.0, 0.5)
	Fx.dust(_stage, _boss.position, 2.4, 20)
	Fx.rocks(_stage, _boss.position, 12, 2.6, 0.26, 0.0)
	var stone := _ball(_at(-13.0, 6.0, 1.0), 0.45, _flat(Color(0.42, 0.38, 0.36)))
	_stage.create_tween().tween_method(func(u: float) -> void:
		stone.position = _at(-13.0, 6.0, 1.0).lerp(_at(-0.8, 4.4, 1.7), u) + Vector3.UP * 9.0 * u * (1.0 - u), 0.0, 1.0, 0.17)
	var burnt := -2.0
	var struck := false
	var bounced := false
	while _time < 1.19:
		var here := _boss.position.z - _home.z
		while burnt < here - 0.6:
			_burn_ground(_at(randf_range(-0.5, 0.5), burnt), 1.3, 2.4)
			burnt += 1.25
		if not dodges and not struck and here > 1.9:
			struck = true
			_hurt(38, "Đứng trên đường cày: bị vuốt lôi đi.")
			_lob_hero(_at(2.6, 9.6), 0.55, 1.8)
		if not bounced and _time > 0.91:
			bounced = true
			_tag(stone.position + Vector3.UP * 1.4, "0 · miễn sát thương", Color(0.75, 0.8, 0.9))
			Fx.embers(_stage, stone.position, 12, 5.0, Fx.GOLD)
			_lob(stone, _at(-5.5, 8.0), 0.6, 1.6, func() -> void: pass)
		if not await _until(_time + 0.001):
			return
	_camera_on(Vector3(0, 2.6, 13.0), 34.0)
	_say("Cuối đường cày lửa tắt, nó bay lên: giờ bắn mới ăn." if dodges else "Phải né ngang, chạy dọc theo là nó đuổi kịp.")
	if not await _until(3.2):
		return
	_again()


## Phase 3: one shot, aimed for long, far harder and thicker than those from the sky.
func _long_laser_dat(way: int) -> void:
	_camera_on(Vector3(0, 1.0, 5.4), 27.0)
	_make_hero(_at(-2.6, 7.4))
	_boss_play("laser")
	_say("Laser bắn tỉa: hạ người xuống ngắm lâu, vạch đỏ bám theo người.")
	_snipe(0.4, GROUND_SHOT - 0.4, GROUND_SHOT, 0.34, 45, "Lăn trước lúc khóa: ăn trọn phát bắn.", 1)
	_run(_at(1.2, 7.0), 1.1)
	if not await _until(GROUND_SHOT - (0.32 if way == 0 else 0.76)):
		return
	_dash(_hero.position + Vector3(2.8, 0, -0.4))
	if way == 0:
		_say("Vạch sáng lên là khóa: lăn ngang ngay lúc đó.")
		if not await _until(2.35):
			return
		_say("Bắn xong nó giật lùi, áp vào chém.")
		_run(_at(1.2, 3.4), 0.55)
		for hit in 2:
			if not await _until(2.95 + hit * 0.35):
				return
			_face(_hero, _boss.position)
			_hero_play(CHOP, 0.3)
			_boss_struck("trúng")
	if not await _until(4.4):
		return
	_again()


## The beam held in its mouth and swept wherever the head turns, low over the ground and far out. It burns the ground
## where it ends and hits whoever it passes over, unless they roll through it.
func _rake(from: float, till: float, reach: float, harm: int, note: String) -> void:
	_gather_beam(from)
	if not await _until(from):
		return
	var material := _shaded(BEAM)
	material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
	material.set_shader_parameter(&"fade", 1.0)
	material.set_shader_parameter(&"reach", reach)
	_stoke(material, reach, 0.5)
	var rod := _make_rod(0.36, material)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.08, 0.06)
	light.light_energy = 6.0
	light.omni_range = 8.0
	_stage.add_child(light)
	Fx.flash(_stage, _on_bone("head", MOUTH), BLOOD, 4.5)
	var scarred := Vector3.INF
	var pulse := from
	var hurt_at := -9.0
	while _time < till:
		var way := _head_way()
		var struck := _boss.position + Vector3(sin(way), 0, cos(way)) * reach
		var mouth := _on_bone("head", MOUTH)
		_rod(mouth, struck, rod)
		light.position = struck + Vector3.UP * 0.8
		if scarred.distance_to(struck) > 0.85:
			scarred = struck
			_burn_ground(struck, 1.0, 2.2)
			Fx.embers(_stage, struck + Vector3.UP * 0.2, 6, 6.0, BLOOD, 0.45)
		if _time > pulse:
			pulse = _time + 0.28
			_shock(mouth, 1.7, 0.3, struck - mouth, true)
		var body := _hero.position + Vector3.UP * 0.9
		if _time > _roll_till and _time > hurt_at + 1.5 and Geometry3D.get_closest_point_to_segment(body, mouth, struck).distance_to(body) < 0.8:
			hurt_at = _time
			_hurt(harm, note)
			_lob_hero(_hero.position + Vector3(sin(way), 0, cos(way)) * 1.6, 0.45, 1.0)
		if not await _until(_time + 0.001):
			return
	var dying := rod.create_tween().set_parallel()
	dying.tween_property(material, "shader_parameter/fade", 0.0, 0.2)
	dying.tween_property(material.next_pass, "shader_parameter/fade", 0.0, 0.2)
	dying.tween_property(light, "light_energy", 0.0, 0.3)
	dying.chain().tween_callback(rod.queue_free)


## Phase 3 only: the beam raked slowly across everything before it and back, three seconds spent, then one shot
## with all it has left.
func _long_laser_quet(way: int) -> void:
	var clean := way == 0
	_camera_on(Vector3(0, 1.0, 5.0), 31.0)
	_make_hero(_at(-0.4, 7.4))
	_boss_play("raking_beam")
	_say("Laser Quét: gom ánh đỏ, sắp quét ngang cả vùng trước mặt.")
	_warn_sector(_home, 0.0, 14.0, 104.0, RAKE["lit"])
	_rake(RAKE["lit"], RAKE["back"] + 0.05, 13.5, 30, "Bị tia quét trúng, cháy và văng ra.")
	if not await _until(2.27):
		return
	_dash(_at(2.4, 7.2))
	if not await _until(2.7):
		return
	_say("Lăn XUYÊN qua tia, ngược chiều quét. Nó còn quét về!")
	if not await _until(4.27):
		return
	if clean:
		_dash(_at(-0.6, 7.0))
	else:
		_run(_at(4.4, 7.4), 0.9)
	if not await _until(RAKE["spent"]):
		return
	_say("Quét xong nó kiệt sức 3 giây: lúc này áp vào chém thoải mái.")
	_run(_at(0.9, 3.3), 0.7)
	for hit in 5:
		if not await _until(6.5 + hit * 0.42):
			return
		_face(_hero, _boss.position)
		_hero_play(CHOP, 0.32)
		_boss_struck("trúng")
	if not await _until(RAKE["again"]):
		return
	_say("Nó sạc lại. Vòng đỏ xếp từ mồm nó tới chỗ mày: phát này cực mạnh!")
	_camera_on(Vector3(0, 1.4, 4.4), 27.0)
	_fire_wings(RAKE["again"] + 0.2, RAKE["shot"] + 0.6)
	_snipe(RAKE["again"] + 0.3, RAKE["shot"] - 0.42, RAKE["shot"], 0.85, 85, "Đứng lại trong vòng đỏ: gần như bay sạch máu.", 2)
	_run(_at(-0.8, 8.6), 1.3)
	if not await _until(RAKE["shot"] - 0.34):
		return
	if clean:
		_dash(_hero.position + Vector3(3.4, 0, -0.3))
	if not await _until(RAKE["shot"] + 0.7):
		return
	if clean:
		_say("Vòng khóa rồi mới lăn ngang, lăn sớm là nó ngắm theo.")
	if not await _until(13.2):
		return
	_again()


## Phase 3: every plain blow burns. Both paws, then the bite, one after another.
func _long_cao_can_lua(way: int) -> void:
	var dodges := way == 0
	_camera_on(Vector3(0, 1.0, 2.2), 18.0)
	_make_hero(_at(0.2, 3.1))
	_boss_play("claw", "attack")
	_boss_anim.queue("idle")
	_say("Phase 3: cào nào cũng kéo theo lửa, đất cháy lại phía sau.")
	_warn_sector(_home, 0.0, 4.6, 140.0, 0.74)
	_blade_trail(0.62, 0.9, 0.35, "hand_R", Vector3(0, 0, 0), Vector3(0, -8, 58))
	_blade_trail(1.34, 1.64, 0.35, "hand_L", Vector3(0, 0, 0), Vector3(0, -8, 58))
	if dodges:
		if not await _until(0.46):
			return
		_dash(_at(0.4, 6.0))
	for rake in 2:
		if not await _until(0.74 + rake * 0.73):
			return
		for i in 6:
			var angle := deg_to_rad((-60.0 + i * 24.0) * (1.0 if rake == 0 else -1.0))
			_burn_ground(_at(sin(angle) * 3.6, cos(angle) * 3.6), 1.0, 1.5)
		Fx.embers(_stage, _at(0, 3.2, 0.5), 18, 6.0)
		if rake == 0:
			_warn_sector(_home, 0.0, 4.6, 140.0, 0.7)
		if not dodges:
			_hurt(15, "Trúng vuốt, dính cháy.")
			if rake == 1:
				_lob_hero(_at(0.6, 5.0), 0.35, 0.5)
				_tag(_hero.position + Vector3.UP * 4.4, "cháy −4% × 3", Color(1.0, 0.55, 0.15))
	if not await _until(2.3):
		return
	_say("Rồi lao tới cắn, cú cắn nổ lửa.")
	_warn_ring(_at(0, 5.2), 2.0, 0.98)
	_stage.create_tween().tween_property(_boss, "position", _at(0, 2.2), 0.5).set_delay(0.45).set_trans(Tween.TRANS_SINE)
	if not await _until(3.0):
		return
	if dodges:
		_dash(_at(3.4, 5.0))
	if not await _until(3.3):
		return
	Fx.blast(_stage, _at(0, 5.2), 2.0)
	_burn_ground(_at(0, 5.2), 2.0, 1.6)
	if dodges:
		_say("Né ngang cú cắn rồi chém vào cổ.")
		_run(_at(2.3, 3.8), 0.25)
		for hit in 2:
			if not await _until(3.65 + hit * 0.34):
				return
			_face(_hero, _at(0, 3.8))
			_hero_play(CHOP, 0.3)
			_boss_struck("trúng cổ")
	else:
		_hurt(28, "Cắn trúng: nổ lửa, hất văng.")
		_lob_hero(_at(-2.2, 8.4), 0.55, 1.8)
	if not await _until(5.0):
		return
	_again()
