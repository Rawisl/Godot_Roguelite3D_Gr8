extends "res://tools/inferno/boss_preview.gd"
## Viêm Long's mind in dragon_fight.tscn. The moves look and are timed as in the boss preview, whose
## effects this borrows; here they are aimed at the real commander, who is hurt by them and can strike back.

const BOSS := preload("res://tools/inferno/dragon_boss.tscn")
const InfernoGame := preload("res://levels/inferno/inferno_game.gd")
const Catapult := preload("res://levels/inferno/siege_catapult.gd")
const DragonBody := preload("res://tools/inferno/dragon_boss.gd")
const START := Vector3(2.0, 0.0, 0.0)
const HOVER := 3.6
## It waits until the commander is this near, so there is time to pick a skill.
const WAKES_AT := 11.0
const WALK_SPEED := 2.6
## Stones that bring it down, and seconds until a spent thrower is whole again.
const STONES := 4
const MEND_AFTER := 8.0
const HELPERS: Array[StringName] = [&"cinder_spider", &"ash_wolf", &"fire_slime"]
const HELPERS_MOST := 5
const HELPERS_EVERY := 7.0
## The field it may dive over, as (x, z).
const FIELD := Rect2(-14.0, -23.0, 56.0, 46.0)
const WRECK := preload("res://levels/inferno/inferno_scenery.gd").WRECK

var body: DragonBody
var phase := 0
var stones := 0
var over := false
## Burning ground that hurts: {at, radius, till, harm, next}.
var _fires: Array[Dictionary] = []
var _helpers: Array[Enemy] = []
var _helpers_at := 0.0
var _spent: Dictionary = {}
var _last := &""
var _bar: Node


func _ready() -> void:
	_hero = get_tree().get_first_node_in_group(&"commander")
	_camera = Camera3D.new()  # never in the tree: the effects push it, and the push becomes a shake
	_new_stage()
	_make_note()
	body = BOSS.instantiate()
	body.position = START
	add_child(body)
	_boss = body
	Enemy.invalidate_node_cache()
	body.phase1_over.connect(_take_off)
	body.stone_hit.connect(_on_stone)
	body.fallen.connect(_die)
	for bar in get_tree().root.find_children("*", "Control", true, false):
		if bar.has_method(&"_show_boss"):
			_bar = bar
	_take_bones()
	_boss_play("idle")
	body.untouchable = true
	_say("Chọn kỹ năng xong thì lại gần Viêm Long để bắt đầu\nF2 F3 F4: vào thẳng phase 1 2 3   F5: đánh lại từ đầu")


func _exit_tree() -> void:
	_camera.free()


func _make_note() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	_note = Label.new()
	_note.add_theme_font_size_override(&"font_size", 24)
	_note.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_note.add_theme_constant_override(&"outline_size", 6)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_note.offset_top = 150.0
	layer.add_child(_note)


func _process(delta: float) -> void:
	_time += delta
	for i in range(_glows.size() - 1, -1, -1):
		if is_instance_valid(_glows[i][0]):
			_glows[i][0].global_position = _on_bone(_glows[i][1], _glows[i][2])
		else:
			_glows.remove_at(i)
	var push := _camera.position.length()
	if push > 0.05:
		EventBus.screen_shake_requested.emit(clampf(push * 0.35, 0.05, 0.5), &"viem_long")
	_camera.position = Vector3.ZERO
	_burn_hero()
	if phase == 0 and _away().length() < WAKES_AT:
		begin(1)
	if phase == 2 and not over:
		_tend_field(delta)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_F2, KEY_F3, KEY_F4:
			if not over:
				begin(key.physical_keycode - KEY_F2 + 1)
		KEY_F5:
			get_tree().reload_current_scene()


# ---------------------------------------------------------------- the phases

## Drops whatever is going on and starts a phase from its beginning.
func begin(number: int) -> void:
	if phase == 0:
		EventBus.state_changed.emit(&"BOSS_COMBAT", &"PREP")
		if _bar != null:
			_bar.call(&"_show_boss", body.data)
		# The skill cards fold away: they would hide the health bar.
		var cards := get_tree().root.find_child("RewardPick", true, false)
		if cards != null and cards.has_method(&"collapse"):
			cards.call(&"collapse")
	_cut_off()
	_clear_helpers()
	phase = number
	stones = 0
	body.wear(number - 1)
	body.begin_phase(number)
	body.rotation = Vector3.ZERO
	body.position = START
	_take_bones()
	_face_hero(1.0)
	match number:
		1:
			_say("Phase 1")
			_ground_fight([&"claw", &"bite", &"roar", &"breath"])
		2:
			_boss_play("hover", "")
			_fly()
		3:
			_say("Phase 3")
			_ground_fight([&"claws", &"roar", &"laser", &"rake"])


func _take_bones() -> void:
	_boss_anim = body.anim_player
	_bones = body.look.find_children("*", "Skeleton3D", true, false)[0]


## Stops the running move; its effects go with their stage.
func _cut_off() -> void:
	_token += 1
	_glows.clear()
	_fires.clear()
	if body.flying or phase == 2:
		body.position.y = maxf(body.position.y, 0.0)
	_new_stage(0.0)


## Each move has a stage of its own to hang its effects on; the last one's go when they have burnt out.
func _new_stage(linger := 6.0) -> void:
	var old := _stage
	_stage = Node3D.new()
	add_child(_stage)
	if old == null:
		return
	if linger <= 0.0:
		old.queue_free()
	else:
		old.create_tween().tween_callback(old.queue_free).set_delay(linger)


func _wait(seconds: float) -> bool:
	return await _until(_time + seconds)


## On the ground: goes for the commander, strikes, breathes a moment, again.
func _ground_fight(moves: Array[StringName]) -> void:
	_boss_play("idle")
	if not await _wait(1.2):
		return
	while true:
		if _hero.get(&"is_dead"):
			_boss_play("idle")
			if not await _wait(0.5):
				return
			continue
		var pick := _choose(moves)
		if pick == &"":
			if not await _walk_up():
				return
			continue
		_last = pick
		_new_stage()
		if not await _do(pick):
			return
		_boss_play("idle")
		var rest := _time + (0.9 if phase == 1 else 0.7)
		while _time < rest:
			_face_hero(_ease(3.0))
			if not await _wait(0.001):
				return


## A move that reaches the commander from here, not the one it just did; none when they are too far.
func _choose(moves: Array[StringName]) -> StringName:
	var far := _away().length()
	var weights := {}
	for move in moves:
		var weight := 0.0
		match move:
			&"claw", &"claws":
				weight = 3.0 if far < 4.4 else 0.0
			&"bite":
				weight = 3.0 if far > 2.2 and far < 4.6 else 0.0
			&"roar":
				weight = 1.4 if far < 5.0 else 0.0
			&"breath":
				weight = 2.0 if far > 3.0 and far < 9.0 else 0.0
			&"laser":
				weight = 2.0 if far > 4.0 else 0.4
			&"rake":
				weight = 1.2 if far < 13.0 else 0.0
		weights[move] = 0.0 if move == _last else weight
	var total := 0.0
	for weight: float in weights.values():
		total += weight
	var roll := randf() * total
	for move: StringName in weights:
		roll -= weights[move]
		if weights[move] > 0.0 and roll <= 0.0:
			return move
	return &""


func _do(move: StringName) -> bool:
	match move:
		&"claw":
			return await _claws(false)
		&"claws":
			return await _claws(true)
		&"bite":
			return await _bite()
		&"roar":
			return await _roar()
		&"breath":
			return await _breath()
		&"laser":
			return await _laser()
	return await _raking()


## A few steps toward the commander.
func _walk_up() -> bool:
	if _boss_anim.current_animation != "walk":
		_boss_play("walk", "")
	_last = &""
	var till := _time + 0.4
	while _time < till and _away().length() > 3.2:
		var delta := get_process_delta_time()
		_face_hero(_ease(4.0))
		body.position += _ahead() * WALK_SPEED * delta
		if not await _wait(0.001):
			return false
	return await _wait(0.001)


## Phase 1 is over: the roar like no other, and up into the sky.
func _take_off() -> void:
	_cut_off()
	phase = 2
	stones = 0
	var from := _time
	var home := body.position
	_boss_play("roar_rise", "hover")
	_say("Nó gầm...")
	if not await _until(from + 1.35):
		return
	_say("...CỰC KỲ TO.")
	Fx.flash(_stage, _on_bone("head", MOUTH), Fx.GOLD, 5.0, 0.4)
	var pit := _open_pit(home, 6.0, from + 1.9)
	pit.set_shader_parameter(&"heat", 0.9)
	if _away().length() < 9.0:
		_strike(1, 7.0)  # blown back, hardly hurt
	var storm: Node3D
	for wave in 9:
		if not await _until(from + 1.35 + wave * 0.18):
			return
		_shock(home + Vector3.UP * 0.14, 9.0 + wave, 0.65)
		_shock(_on_bone("head", MOUTH) + Vector3.UP * 0.5, 4.0 + wave * 0.4, 0.45)
		if wave == 1:
			storm = _twister(home, [[4.6, 5.4, 3.6, 3.0], [3.2, 4.4, 4.6, 4.4]], 4.5)
		Fx.dust(_stage, home, 3.5, 6)
		_camera.position += Vector3.UP
	if not await _until(from + 4.05):
		return
	Fx.blast(_stage, home, 3.0)
	_shock(home + Vector3.UP * 0.14, 11.0, 0.8)
	_end_twister(storm)
	var wake := _twister(home, [[0.8, 2.2, 9.0, 9.0], [1.3, 3.2, 10.0, 6.5]], 2.0)
	_stage.create_tween().tween_property(pit, "shader_parameter/fade", 0.0, 1.6)
	Fx.dust(_stage, home, 3.0, 26)
	_stage.create_tween().tween_property(body, "position:y", 34.0, 1.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if not await _until(from + 5.1):
		return
	_end_twister(wake)
	if not await _until(from + 6.2):
		return
	body.wear(1)
	_take_bones()
	_boss_play("hover", "")
	_fly()


## In the air: the laser and the dive by turns, over ground its helpers hold. Only stones hurt it.
func _fly() -> void:
	body.flying = true
	body.untouchable = true
	_helpers_at = 0.0
	_mend()
	body.position = Vector3(START.x, maxf(body.position.y, 20.0), START.z)
	_show_stones()
	if not await _glide(START + Vector3.UP * HOVER, 1.8):
		return
	body.untouchable = false
	var dives := false
	while true:
		var rest := _time + 2.6  # hanging still: the time to lay a stone on it
		while _time < rest or _hero.get(&"is_dead"):
			_face_hero(_ease(3.0))
			if not await _wait(0.001):
				return
		_new_stage()
		var done: bool
		if dives:
			done = await _dive()
		else:
			done = await _air_laser()
		if not done:
			return
		dives = not dives
		_boss_play("hover", "")


func _glide(to: Vector3, seconds: float) -> bool:
	var from := body.position
	var began := _time
	while _time < began + seconds:
		body.position = from.lerp(to, smoothstep(0.0, 1.0, (_time - began) / seconds))
		_face_hero(_ease(4.0))
		if not await _wait(0.001):
			return false
	body.position = to
	return true


func _on_stone() -> void:
	if over or phase != 2:
		return
	stones += 1
	Fx.blast(self, _bone("chest"), 1.6)
	Fx.rocks(self, body.position * Vector3(1, 0, 1), 10, 1.6, 0.26, 0.0)
	_boss_flash(HIT_FLASH)
	get_tree().create_timer(0.1, false).timeout.connect(_boss_flash.bind(null))
	_show_stones()
	if stones >= STONES:
		_shot_down()


func _show_stones() -> void:
	_say("Phase 2  ·  Kiếm không với tới: lên máy bắn đá mà bắn nó  (%d/%d)" % [stones, STONES])


## The last stone: it drops out of the sky, lies open for a while, then stands up burning.
func _shot_down() -> void:
	_cut_off()
	_clear_helpers()
	phase = 3
	body.flying = false
	body.untouchable = true
	_say("Nó rơi rồi!")
	_boss_play("land", "idle")
	var floor_at := body.position * Vector3(1, 0, 1)
	_stage.create_tween().tween_property(body, "position", floor_at, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if not await _wait(0.7):
		return
	Fx.blast(_stage, floor_at, 3.0)
	Fx.dust(_stage, floor_at, 3.0, 26)
	_shock(floor_at + Vector3.UP * 0.14, 9.0, 0.7)
	_camera.position += Vector3.UP * 1.5
	if not await _wait(1.8):
		return
	body.wear(2)
	body.untouchable = false
	body._on_transition_finished()
	_take_bones()
	_say("Phase 3")
	_new_stage()
	if not await _roar():
		return
	_last = &"roar"
	_ground_fight([&"claws", &"roar", &"laser", &"rake"])


func _die() -> void:
	_cut_off()
	_clear_helpers()
	over = true
	body.position.y = 0.0
	_boss_play("death", "")
	Fx.blast(_stage, body.position, 2.4)
	_say("Hạ được Viêm Long!   F5: đánh lại")


# ---------------------------------------------------------------- where things are

## From it to the commander, over the ground.
func _away() -> Vector3:
	return (_hero.global_position - body.position) * Vector3(1, 0, 1)


func _ahead() -> Vector3:
	return Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))


## A spot on the ground, to its side and ahead of it.
func _spot(side: float, ahead: float) -> Vector3:
	return body.position * Vector3(1, 0, 1) + Vector3(side, 0, ahead).rotated(Vector3.UP, body.rotation.y)


func _ease(rate: float) -> float:
	return 1.0 - exp(-rate * get_process_delta_time())


func _face_hero(share: float) -> void:
	var way := _away()
	if way.length() > 0.3:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(way.x, way.z), share)


## Follows the commander with its body until a moment.
func _aim_until(till: float, rate := 5.0) -> bool:
	while _time < till:
		_face_hero(_ease(rate))
		if not await _wait(0.001):
			return false
	return true


func _in_front(reach: float, arc: float) -> bool:
	var way := _away()
	return way.length() < reach + 0.35 and (way.length() < 0.8 or rad_to_deg(_ahead().angle_to(way)) < arc * 0.5)


# ---------------------------------------------------------------- hurting the commander

## Takes a share of the commander's health, in percent; a dodge, a shield or armour answers it as any blow.
func _strike(percent: int, knock := 0.0) -> void:
	if _hero.get(&"is_dead"):
		return
	var way := _away()
	var harm := maxi(1, roundi(_hero.health.max_hp * percent / 100.0))
	_hero.take_damage(DamageInfo.new(harm, Enums.DamageType.PHYSICAL, body, knock,
			way.normalized() if way.length() > 0.1 else _ahead()))


## The preview's own beams call these two.
func _hurt(percent: int, _why: String) -> void:
	_strike(percent, 4.0)


func _lob_hero(_to: Vector3, _seconds: float, _height: float) -> void:
	pass


## Every patch of its fire hurts while it burns.
func _burn_ground(at: Vector3, radius: float, seconds: float) -> void:
	super(at, radius, seconds)
	_add_fire(at, radius * 0.85, seconds - 0.4, 3)


func _add_fire(at: Vector3, radius: float, seconds: float, harm: int) -> void:
	_fires.append({"at": at * Vector3(1, 0, 1), "radius": radius, "till": _time + seconds, "from": _time + 0.2, "harm": harm})


var _burnt_at := -9.0


## One burn at a time however many patches lie over each other.
func _burn_hero() -> void:
	var worst := 0
	var at := _hero.global_position * Vector3(1, 0, 1)
	for i in range(_fires.size() - 1, -1, -1):
		var fire := _fires[i]
		if _time > fire.till:
			_fires.remove_at(i)
		elif _time > fire.from and at.distance_to(fire.at) < fire.radius:
			worst = maxi(worst, fire.harm)
	if worst > 0 and _time > _burnt_at + 0.5:
		_burnt_at = _time
		_strike(worst)


# ---------------------------------------------------------------- the moves on the ground

## Both paws. In phase 3 fire follows them, and the bite comes right after.
func _claws(burning: bool) -> bool:
	var from := _time
	var reach := 4.6 if burning else 3.9
	var arc := 140.0 if burning else 130.0
	var tip := Vector3(0, -8, 58 if burning else 42)
	_boss_play("claw")
	_blade_trail(from + 0.62, from + 0.9, 0.3, "hand_R", Vector3.ZERO, tip)
	_blade_trail(from + 1.34, from + 1.64, 0.3, "hand_L", Vector3.ZERO, tip)
	for paw in 2:
		var lands := from + 0.74 + paw * 0.73
		# It turns after them as it draws back, then strikes where it looks.
		if not await _aim_until(lands - 0.45, 9.0):
			return false
		_warn_sector(_spot(0, 0), body.rotation.y, reach, arc, 0.45)
		if not await _until(lands):
			return false
		if _in_front(reach, arc):
			_strike(15 if burning else 12, 2.0 * paw)
		Fx.dust(_stage, _spot(0, 2.8), 1.2, 8)
		if burning:
			for i in 6:
				var angle := deg_to_rad((-60.0 + i * 24.0) * (1.0 if paw == 0 else -1.0))
				_burn_ground(_spot(sin(angle) * 3.6, cos(angle) * 3.6), 1.0, 1.5)
			Fx.embers(_stage, _spot(0, 3.2) + Vector3.UP * 0.5, 18, 6.0)
	if not await _until(from + 2.3):
		return false
	return await _bite(true) if burning else true


func _bite(burning := false) -> bool:
	var from := _time
	_boss_play("attack")
	if not await _aim_until(from + 0.35, 9.0):
		return false
	# The burning one leaps after them.
	var leap := clampf(_away().length() - 3.0, 0.0, 2.6) if burning else 0.0
	var at := _spot(0, 3.1 + leap)
	var radius := 2.0 if burning else 1.3
	_warn_ring(at, radius, 0.63)
	if burning:
		_stage.create_tween().tween_property(body, "position", _spot(0, leap), 0.4).set_delay(0.18).set_trans(Tween.TRANS_SINE)
	if not await _until(from + 0.98):
		return false
	Fx.flash(_stage, at + Vector3.UP * 0.9, Fx.GOLD, 1.8)
	Fx.dust(_stage, at, 1.0, 8)
	if (_hero.global_position * Vector3(1, 0, 1)).distance_to(at) < radius + 0.3:
		_strike(28 if burning else 24, 5.0)
	if burning:
		Fx.blast(_stage, at, 2.0)
		_burn_ground(at, 2.0, 1.6)
	return await _until(from + 2.0)


## The ground under it bursts into fire. In phase 3 far wider, with the wings of fire over it.
func _roar() -> bool:
	var great := phase == 3
	var from := _time
	var at := _spot(0, 0)
	var radius := 8.2 if great else 5.4
	var burst := from + (1.6 if great else 1.35)
	var seconds := 2.1 if great else 1.7
	if great:
		_fire_wings(from + 0.75, from + 3.7)
	_boss_play("roar" if great else "sky_roar")
	_warn_ring(at, radius, burst - from)
	var pit := _open_pit(at, radius, burst)
	if not await _until(burst):
		return false
	_eruption(at, radius, seconds, pit, great)
	_camera.position += Vector3.UP
	if _away().length() < radius:
		_strike(55 if great else 40, 6.0)
	_add_fire(at, radius * 0.95, seconds, 6)
	for wave in 3:
		_shock(_on_bone("head", MOUTH) + Vector3.UP * 0.4, 3.0 + wave, 0.5)
		if not await _until(burst + 0.3 * (wave + 1)):
			return false
	return await _until(burst + seconds + 0.5)


func _breath() -> bool:
	var from := _time
	_boss_play("fire_breath")
	if not await _aim_until(from + 0.6):
		return false
	_warn_sector(_spot(0, 0), body.rotation.y, 9.0, 96.0, 0.8)
	_breathe(from + 1.4, from + 2.72, 8.2)
	if not await _until(from + 1.4):
		return false
	var hurt_at := -9.0
	while _time < from + 2.72:
		var way := _away()
		var pours := Vector3(sin(_head_way()), 0, cos(_head_way()))
		if _time > hurt_at + 0.6 and way.length() > 1.4 and way.length() < 8.8 and rad_to_deg(pours.angle_to(way)) < 13.0:
			hurt_at = _time
			_strike(18)
		if not await _wait(0.001):
			return false
	return await _until(from + 3.4)


## One shot, aimed for long and far harder than those from the sky.
func _laser() -> bool:
	var from := _time
	_boss_play("laser")
	_snipe(from + 0.4, from + GROUND_SHOT - 0.4, from + GROUND_SHOT, 0.34, 45, "", 1)
	return await _until(from + 3.7)


## The beam raked across and back, three seconds spent, then one shot with all it has.
func _raking() -> bool:
	var from := _time
	_boss_play("raking_beam")
	if not await _aim_until(from + 0.8):
		return false
	_warn_sector(_spot(0, 0), body.rotation.y, 14.0, 104.0, RAKE["lit"] - 0.8)
	_rake(from + RAKE["lit"], from + RAKE["back"] + 0.05, 13.5, 30, "")
	if not await _until(from + RAKE["spent"]):
		return false
	_say("Phase 3  ·  Nó kiệt sức: áp vào chém!")
	if not await _until(from + RAKE["again"]):
		return false
	_say("Phase 3  ·  Nó sạc lại: phát này CỰC MẠNH")
	_fire_wings(from + RAKE["again"] + 0.2, from + RAKE["shot"] + 0.6)
	_snipe(from + RAKE["again"] + 0.3, from + RAKE["shot"] - 0.42, from + RAKE["shot"], 0.85, 85, "", 2)
	if not await _until(from + 12.4):
		return false
	_say("Phase 3")
	return true


# ---------------------------------------------------------------- the moves in the air

func _air_laser() -> bool:
	var from := _time
	_boss_play("laser_air", "hover")
	var sight := from + 0.3
	for shot: float in AIR_SHOTS:
		_snipe(sight, from + shot - 0.34, from + shot, 0.2, 22, "")
		sight = from + shot + 0.22
	return await _until(from + 3.5)


## Flies off to have room, then comes down along a line through the commander and skims on far past them.
func _dive() -> bool:
	var way := _dive_way()
	if way == Vector3.ZERO:
		return await _air_laser()
	var start := _hero.global_position * Vector3(1, 0, 1) - way * 11.6
	if not await _glide(start + Vector3.UP * 1.6, 1.0):
		return false
	# The commander has moved on since: it turns to where they are now, if there is room that way.
	var now := _away().normalized()
	if _open_line(start, now):
		way = now
	start = body.position * Vector3(1, 0, 1)
	body.rotation.y = atan2(way.x, way.z)
	var from := _time
	_boss_play("dive", "hover")
	_fireball(from + 0.48, from + 0.95)
	_warn_box(start + way * 4.0, body.rotation.y, 21.0, 5.0, 0.74)
	if not await _until(from + 0.46):
		return false
	body.untouchable = true
	var run := _stage.create_tween()
	run.tween_property(body, "position", start + way * 4.8, 0.28).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	run.tween_property(body, "position", start + way * 20.5, 0.45)
	run.tween_property(body, "position", start + way * 27.0 + Vector3.UP * 1.6, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	if not await _until(from + 0.74):
		return false
	_shock(body.position + Vector3.UP * 0.12, 5.0, 0.5)
	Fx.dust(_stage, body.position, 2.4, 20)
	Fx.rocks(_stage, body.position, 12, 2.6, 0.26, 0.0)
	_camera.position += Vector3.UP
	var struck := false
	var burnt := 4.0
	var was := 3.0
	while _time < from + 1.21:
		var here := (body.position - start).dot(way)
		while burnt < here - 0.6:
			_burn_ground(start + way * burnt, 1.3, 2.4)
			burnt += 1.25
		var off := _hero.global_position - start
		var along := off.dot(way)
		var aside := absf(off.dot(way.cross(Vector3.UP)))
		# Everything it swept over since the last frame, not only where it is now.
		if not struck and aside < 2.4 and along > was - 1.5 and along < here + 2.0:
			struck = true
			_strike(38, 7.0)
		was = here
		if not await _wait(0.001):
			return false
	body.untouchable = false
	if not await _until(from + 2.4):
		return false
	return await _glide(START + Vector3.UP * HOVER, 1.3)


## The way of a dive through the commander with room before and behind them, the nearest to how it hangs now;
## none when they stand in a corner.
func _dive_way() -> Vector3:
	var hero := _hero.global_position * Vector3(1, 0, 1)
	var best := Vector3.ZERO
	var near := -2.0
	for i in 24:
		var way := Vector3.BACK.rotated(Vector3.UP, TAU * i / 24.0)
		var like := way.dot(_away().normalized())
		if like > near and _open_line(hero - way * 11.6, way):
			near = like
			best = way
	return best


## Whether a dive from here that way stays on the field and clear of the fallen boiler.
func _open_line(start: Vector3, way: Vector3) -> bool:
	var a := Vector2(start.x, start.z)
	var b := a + Vector2(way.x, way.z) * 27.0
	if not FIELD.has_point(a) or not FIELD.has_point(b):
		return false
	return Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), PackedVector2Array(WRECK)).is_empty()


# ---------------------------------------------------------------- the field in phase 2

## Keeps the two throwers in stones and the ground busy.
func _tend_field(delta: float) -> void:
	for engine: Catapult in get_tree().get_nodes_in_group(&"siege_catapult"):
		if engine.stage != Catapult.Stage.BROKEN:
			_spent.erase(engine)
			continue
		_spent[engine] = _spent.get(engine, 0.0) + delta
		if _spent[engine] > MEND_AFTER:
			engine._mend()
	if not body.flying:
		return
	_helpers = _helpers.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and not unit.is_dead)
	_helpers_at -= delta
	if _helpers_at > 0.0 or _helpers.size() >= HELPERS_MOST:
		return
	_helpers_at = HELPERS_EVERY
	for i in 2:
		var unit := InfernoGame.UNITS[HELPERS.pick_random()].instantiate() as Enemy
		unit.position = START + Vector3(4.0, 0.05, -5.0 if i == 0 else 5.0)
		unit.chase_commander_only = true
		add_child(unit)
		unit.apply_wave_scale(1.5, 1.0, 1.0, 5)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		_helpers.append(unit)
	Enemy.invalidate_node_cache()


func _mend() -> void:
	for engine: Catapult in get_tree().get_nodes_in_group(&"siege_catapult"):
		if engine.stage == Catapult.Stage.BROKEN:
			engine._mend()


func _clear_helpers() -> void:
	for unit: Variant in _helpers:
		if is_instance_valid(unit) and not unit.is_dead and not unit.cull(&"DRAGON"):
			unit.queue_free()
	_helpers.clear()
	Enemy.invalidate_node_cache()
