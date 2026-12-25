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
}
const DEMO_HELP := """
DIỄN THỬ ĐÒN (mỗi đòn tự lặp, lần lượt: hero xử lý được / không xử lý được)
Vạc Lửa        Q  Nạp Lò         W  Nung Đất      E  Nổ Lò
Thiết Quyền    A  Đe và Búa      S  Đóng Đinh     D  Quyền Trắng
Hỏa Sơn        Z  Phun Trào      X  Ngòi Nổ
Xích Kiếm      T  Chém Kiếm      Y  Bổ Kiếm
               U  Dậm Đất        I  Cắm Kiếm
Tàn Kỳ         F  Quét Cờ        G  Đâm Cờ
               H  Triệu Quân     J  Gọi Lốc       K  Cờ Tàn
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
var _borrowed: Array[Node] = []  # nodes a move hangs on the boss itself
var _extras: Array[Node3D] = []  # the labels and the grunt, out of the way during a move
var _warnings: TelegraphFxManager
var _note: Label
var _fuse_demons: Array[Node3D] = []
var _look := Vector3.ZERO
var _reach := 14.0
var _around := 0.9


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


# ---------------------------------------------------------------- Xích Kiếm

## Fire turning about its own middle, for the side of a CylinderMesh.
const TWISTER := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float spin = 7.0;
uniform float fade = 1.0;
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
	ALBEDO = mix(vec3(0.75, 0.07, 0.01), vec3(1.0, 0.72, 0.22), smoothstep(0.5, 0.85, n + 0.15 * (1.0 - up)));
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
	if not await _until(1.5):
		return
	_say("Lá cờ bốc cháy, nó gầm lên: từ giờ đánh nhanh hơn.")
	Fx.ring(_stage, _home, 4.0, Fx.FIRE, 0.5, 0.5)
	Fx.flash(_stage, _on_bone("banner1", Vector3(0, -0.6, 0)), Fx.GOLD, 3.0)
	if not await _until(2.2):
		return
	var target := _hero.position
	var struck := _at(0.3, 7.6)
	_warn_ring(struck, 2.4, 1.1)
	if not await _until(2.66):
		return
	_stage.create_tween().tween_property(_boss, "position", _at(0.3, 2.6), 0.62).set_trans(Tween.TRANS_SINE)
	_blade_trail(3.02, 3.34, 0.4, "standard", POLE_MID, POLE_TIP)
	if not await _until(2.95):
		return
	if dodges:
		_dash(target + Vector3(3.6, 0, -0.6))
		_say("Nó nhảy tới bổ cờ: dash ngang ra khỏi vòng.")
	if not await _until(3.3):
		return
	Fx.blast(_stage, struck, 2.0)
	Fx.cracks(_stage, struck, 2.8, 2.4)
	Fx.rocks(_stage, struck, 16, 2.6, 0.26, 0.0)
	for i in 5:
		Fx.fire_floor(_stage, _at(0.3, 4.2 + i * 0.95), 0.9, 1.8)
	if not dodges:
		_hurt(40, "Ăn trọn cú bổ cờ.")
		_stage.create_tween().tween_property(_hero, "position", target + Vector3(0.6, 0, 2.4), 0.3).set_ease(Tween.EASE_OUT)
	if not await _until(4.4):
		return
	_say("Rồi nối luôn một cú Quét Cờ nhanh gấp rưỡi.")
	var here := _boss.position
	_boss_play("quet_co")
	_boss_anim.speed_scale = 1.5
	_warn_sector(here, 0.0, 5.4, 170.0, 0.68)
	_blade_trail(4.99, 5.21, 0.3, "standard", POLE_MID, POLE_TIP)
	if not await _until(4.75):
		return
	if dodges:
		_dash(_at(4.6, 9.2))
	if not await _until(5.8):
		return
	_say("Quét xong nó mới chịu dừng: lúc phản công.")
	if not await _until(6.8):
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
