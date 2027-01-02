extends "res://levels/inferno/bosses/boss_stage.gd"
## Viêm Long's mind (dragon_boss.gd). Three phases: on the ground; in the air, where only the stones of
## the two throwers hurt it; on the ground again, burning. In a run it flies in from where bosses come,
## and when the commander is down or hides in the fortress it turns on the gate.
## On a co-op server it goes for one player after another; on a player's machine it has no mind and only follows (follow).
## tools/inferno/dragon_fight.tscn fights it alone, from any phase.

const Catapult := preload("res://levels/inferno/siege_catapult.gd")
const DragonBody := preload("res://levels/inferno/bosses/dragon_boss.gd")
const Sight := preload("res://levels/inferno/sight/siege_sight.gd")
const Bolt := preload("res://levels/inferno/sight/siege_bolt.gd")
const RiseScene := preload("res://levels/inferno/bosses/breaks/dragon_rise.gd")
const FallScene := preload("res://levels/inferno/bosses/breaks/dragon_fall.gd")
## What a stone loosed by hand can meet of it: bone, size in metres, whether it is the head.
const SHOT_PARTS := [["head", 0.7, true], ["chest", 1.1, false], ["hips", 0.9, false]]
## Seconds a player on a thrower sees what their stone did before it dives and they are put off the arm.
const SEEN := 0.6
const START := Vector3(2.0, 0.0, 0.0)
const HOVER := 3.6
const WALK_SPEED := 2.6
## Stones that bring it down.
const STONES := 4
## Its moves in phase 1 and in phase 3.
const FIRST_MOVES: Array[StringName] = [&"claw", &"bite", &"roar", &"breath"]
const LAST_MOVES: Array[StringName] = [&"claws", &"roar", &"laser", &"rake"]
## Seconds the demons keep a thrower they took while it flies, and that a wrecked one waits to be whole again.
const TAKEN_LASTS := 3.0
const WRECK_WAITS := 20.0
## It hangs so high that the ground under the cursor lies metres behind it, so a thrower pointed at its body
## locks on: within this share of the screen's height of it.
const LOCK := 0.16
const HELPERS: Array[PackedScene] = [
	preload("res://levels/inferno/enemies/units/cinder_spider.tscn"),
	preload("res://levels/inferno/enemies/units/ash_wolf.tscn"),
	preload("res://levels/inferno/enemies/units/fire_slime.tscn"),
]
const HELPERS_MOST := 4
const HELPERS_EVERY := 9.0
## The field it may dive over, as (x, z).
const FIELD := Rect2(-14.0, -23.0, 56.0, 46.0)
## With nobody to fight for this long it goes for the gate: where it stands to burn it, what of the wall
## it burns, and when in the clip its fire bites.
const GIVES_UP := 2.5
const BEFORE_GATE := Vector3(-9.6, 0.0, 0.0)
const GATE := Vector3(-18.0, 2.2, 0.0)
const GATE_BITES := [1.7, 2.3]
## The front of the fortress wall. Behind it nothing the dragon does reaches the commander.
const WALL_FACE := preload("res://levels/inferno/inferno_camp.gd").FACE
## The ground that bursts open around the great roar: how many patches at most, and how far out.
const BLOOMS := 44
const BLOOM_REACH := 17.5
## The burning pit of the preview, grown together out of patches: each its place and how wide it is by now.
const BLOOM := preload("res://levels/inferno/bosses/shaders/bloom.gdshader")
## Seconds it lies spent after the raking laser, and the share of health touching its burning body takes.
const SPENT := 2.0
const TOUCH := 15
## The fire of its wings laid close over its body.
const FIRE_BODY := preload("res://levels/inferno/bosses/shaders/fire_body.gdshader")
const STONE_GOLD := Color(1.0, 0.76, 0.12)
const WRECK := preload("res://levels/inferno/inferno_scenery.gd").WRECK

## Somebody to look at while the field of a co-op run is empty.
class Nobody extends Node3D:
	var is_dead := true
	var health := HealthComponent.new()

	func _init() -> void:
		add_child(health)

	func take_damage(_info: Variant) -> void:
		pass


var body: DragonBody
var _nobody: Nobody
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
var _lock: Label3D
## Phase 2's health: a yellow notch for each stone it can still take, over the boss bar.
var _stone_bar: ProgressBar
## When the last stone thrown at it comes down: it does not set off on a dive before.
var _stone_lands := 0.0
## It hangs in one place: only then can a stone be locked on it.
var _hangs := false
## A stone has just hit it: wrapped in fire, it comes down on the commander before it can be hit again.
var _angry := false
## Scales it and its helpers to its wave.
var waves: WaveManager
## Stones left in each thrower at the last tick.
var _loads: Dictionary = {}
## Seconds with nobody out there to fight.
var _alone := 0.0
var _shot := preload("res://levels/inferno/sight/siege_sight.tres") as Sight.Settings
## Where it is on its ring over the field, radians.
var _round := PI
## Co-op: in the middle of a move, which goes for the same player to its end.
var _busy := false
## Its next move in the air is a dive.
var _dives := false
## Gathering fire for its shots in the air: a stone in the head breaks that off.
var _charging := false


func _ready() -> void:
	add_to_group(Sight.TARGET_GROUP)
	_pick_hero()
	waves = get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	_camera = Camera3D.new()  # never in the tree: the effects push it, and the push becomes a shake
	_new_stage()
	# After the throwers have laid their aim, before the commander's attack key looses a stone at it.
	process_physics_priority = -1
	for engine: Catapult in get_tree().get_nodes_in_group(&"siege_catapult"):
		engine.process_physics_priority = -2
	_lock = _plate(Vector3.ZERO, tr(&"inferno.dragon.lock"))
	_lock.reparent(self)
	_lock.visible = false
	_boss = body
	Enemy.invalidate_node_cache()
	if CoopMode.is_client():
		_find_bar()
		_take_bones()
		return
	body.phase1_over.connect(_take_off)
	body.stone_hit.connect(_on_stone)
	body.fallen.connect(_die)
	_find_bar()
	_take_bones()
	body.untouchable = true
	_arrive()


func _find_bar() -> void:
	for bar in get_tree().root.find_children("*", "Control", true, false):
		if bar.has_method(&"_show_boss"):
			_bar = bar
	_make_stone_bar()


## Whom it fights: the commander, and of several the nearest that is up. With nobody on the field at all it has a
## NOBODY to look at, who is down.
func _pick_hero() -> void:
	var heroes := Heroes.all(get_tree())
	if not CoopMode.is_on() and not heroes.is_empty():
		_hero = heroes[0]
		return
	var up := heroes.filter(func(hero: Node) -> bool: return hero.get(&"is_dead") != true and not (hero is CoopHeroProxy and hero.is_away()))
	_hero = Heroes.pick(up if not up.is_empty() else heroes, body.global_position if body.is_inside_tree() else START, _hero)
	if _hero == null:
		if _nobody == null:
			_nobody = Nobody.new()
			add_child(_nobody)
		_hero = _nobody


#region Co-op
## Server: for follow() on the players' machines, whenever something of it changes.
func pack() -> Array:
	return [body.shape, phase, stones, _hangs, body.flying, body.untouchable, over, _pack_act()]


## Client: as the server has it at the moment shown.
func follow(state: Array) -> void:
	if int(state[0]) != body.shape:
		body.wear(state[0])
		_take_bones()
	var was := phase
	phase = state[1]
	_hangs = state[3]
	body.flying = state[4]
	body.untouchable = state[5]
	over = state[6]
	if _stone_bar != null:
		_stone_bar.visible = is_sight_target()
	if phase == 2 and was != 2:
		stones = 0
		if _stone_bar != null:
			_stone_bar.value = STONES
	if int(state[2]) > stones and was == 2:
		stones = state[2]
		_show_stone_hit()
	stones = state[2]
	if not _follow_act(state[7]):
		return
	_token += 1
	_glows.clear()
	_new_stage(0.0 if _act_name == &"" else 6.0)
	_play_over(_act_name)


## Copy: one of its acts, from its beginning.
func _play_over(act: StringName) -> void:
	_begin_act(act)
	match act:
		&"":
			pass
		&"touch_down":
			_touch_down(START, 2.6, 22, 8.0)
		&"crash_down":
			_touch_down(body.position * Vector3(1, 0, 1), 3.0, 26, 9.0)
		&"roar_up":
			_roar_up()
		&"burn_gate":
			_fire_on_gate()
		&"shoot_gate":
			_beam_on_gate()
		&"air_laser":
			_air_laser()
		&"swoop":
			_swoop(Vector3.ZERO, Vector3.ZERO)
		_:
			_do(act)


## Copy: it is dead.
func show_end() -> void:
	_token += 1
	_glows.clear()
	_new_stage(0.0)
	over = true
	if _stone_bar != null:
		_stone_bar.hide()
	Fx.blast(_stage, body.position, 2.4)
#endregion


func _exit_tree() -> void:
	_camera.free()
	if is_instance_valid(_stone_bar):
		_stone_bar.queue_free()
	for engine: Catapult in get_tree().get_nodes_in_group(&"siege_catapult"):
		engine.process_physics_priority = 0
		engine.show_mending(0.0, 0.0)


## Whether its death ends a wave and pays, as in a run.
func ends_wave() -> bool:
	return true


## In a run it says nothing but what _tell shows.
func _say(_text: String) -> void:
	pass


## What the commander has to know, on the banner.
func _tell(key: StringName) -> void:
	EventBus.alert_requested.emit(int(Enums.AlertTier.T1), key, {})


## Out of the sky, from where bosses come to the middle of the field.
func _arrive() -> void:
	phase = 1
	var from := body.position
	body.position = from + Vector3.UP * HOVER
	_boss_play("fly", "")
	var to := START + Vector3.UP * HOVER
	var seconds := maxf(1.2, from.distance_to(START) / 11.0)
	var began := _time
	body.rotation.y = atan2(START.x - from.x, START.z - from.z)
	while _time < began + seconds:
		body.position = (from + Vector3.UP * HOVER).lerp(to, smoothstep(0.0, 1.0, (_time - began) / seconds))
		if not await _wait(0.001):
			return
	_boss_play("land", "idle")
	_stage.create_tween().tween_property(body, "position", START, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if not await _wait(0.7):
		return
	_begin_act(&"touch_down")
	_touch_down(START, 2.6, 22, 8.0)
	body.spawn_grace = false
	body.is_in_spawn_zone = false
	body.untouchable = false
	_ground_fight(FIRST_MOVES)


func _touch_down(at: Vector3, size: float, dust: int, wave: float) -> void:
	Fx.blast(_stage, at, size)
	Fx.dust(_stage, at, 3.0, dust)
	_shock(at + Vector3.UP * 0.14, wave, 0.7)
	_camera.position += Vector3.UP * 1.5


func _process(delta: float) -> void:
	if is_copy:
		if not is_instance_valid(_hero):
			_token += 1
			_pick_hero()
		_time += delta * TimeManager.arena_scale_for(body)
		_carry_glows()
		_camera.position = Vector3.ZERO
		return
	if CoopMode.is_on() and (not _busy or not is_instance_valid(_hero) or not (_hero == _nobody or _hero.is_in_group(Heroes.GROUP))):
		_pick_hero()
	_time += delta * TimeManager.arena_scale_for(body)
	_carry_glows()
	var push := _camera.position.length()
	if push > 0.05:
		EventBus.screen_shake_requested.emit(clampf(push * 0.35, 0.05, 0.5), &"viem_long")
	_camera.position = Vector3.ZERO
	_burn_hero()
	_alone = _alone + delta if _hero.get(&"is_dead") or _sheltered() else 0.0
	if not over:
		# For whoever asks what it is after: the bot, the arrows at the edge of the screen.
		body.current_target = get_tree().get_first_node_in_group(&"fortress") if _alone > GIVES_UP and _storms() else _hero
		_tend_field(delta)


func _carry_glows() -> void:
	for i in range(_glows.size() - 1, -1, -1):
		if is_instance_valid(_glows[i][0]):
			_glows[i][0].global_position = _on_bone(_glows[i][1], _glows[i][2])
		else:
			_glows.remove_at(i)


func _take_bones() -> void:
	_boss_anim = body.anim_player
	_bones = body.look.find_children("*", "Skeleton3D", true, false)[0]


## Stops the running move; its effects go with their stage.
func _cut_off() -> void:
	_token += 1
	_begin_act(&"")
	_charging = false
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
		if _alone > GIVES_UP and _storms():
			if not await _burn_gate():
				return
			continue
		if _hero.get(&"is_dead") or _sheltered():
			if _boss_anim.current_animation != "idle":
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
		_busy = true
		_begin_act(pick)
		var went_on := await _do(pick)
		_busy = false
		if not went_on:
			return
		_boss_play("idle")
		var rest := _time + (0.9 if phase == 1 else 0.7)
		while _time < rest:
			_face_hero(_ease(3.0))
			if not await _wait(0.001):
				return


## Whether it goes for the gate with nobody to fight.
func _storms() -> bool:
	return true


## Up to the gate and fire on it, until somebody comes out.
func _burn_gate() -> bool:
	_last = &""
	var way := (BEFORE_GATE - body.position) * Vector3(1, 0, 1)
	if way.length() > 0.6:
		if _boss_anim.current_animation != "walk":
			_boss_play("walk", "")
		var delta := get_process_delta_time()
		body.rotation.y = lerp_angle(body.rotation.y, atan2(way.x, way.z), _ease(4.0))
		body.position += way.normalized() * minf(WALK_SPEED * delta, way.length())
		return await _wait(0.001)
	_new_stage()
	_begin_act(&"burn_gate")
	return await _fire_on_gate()


func _fire_on_gate() -> bool:
	var from := _time
	_boss_play("fire_breath")
	_breathe(from + 1.4, from + 2.72, 8.2)
	while _time < from + 1.2:
		var to := GATE - body.position
		_turn(lerp_angle(body.rotation.y, atan2(to.x, to.z), _ease(5.0)))
		if not await _wait(0.001):
			return false
	for bite: float in GATE_BITES:
		if not await _until(from + bite):
			return false
		_strike_gate(GATE + Vector3(0, -1.2, _dice.randf_range(-2.0, 2.0)))
	if not await _until(from + 3.4):
		return false
	_boss_play("idle")
	return await _wait(0.9)


## The same from the air: its beams, on the wall.
func _shoot_gate() -> bool:
	_begin_act(&"shoot_gate")
	return await _beam_on_gate()


func _beam_on_gate() -> bool:
	var from := _time
	_boss_play("laser_air", "hover")
	for shot: float in AIR_SHOTS:
		while _time < from + shot:
			var to := GATE - body.position
			_turn(lerp_angle(body.rotation.y, atan2(to.x, to.z), _ease(5.0)))
			if not await _wait(0.001):
				return false
		var at := GATE + Vector3(0, _dice.randf_range(-1.0, 0.6), _dice.randf_range(-4.0, 4.0))
		var mouth := _on_bone("head", MOUTH)
		var material := _shaded(BEAM)
		material.set_shader_parameter(&"noise_map", preload("res://art/textures/dragon_noise.png"))
		material.set_shader_parameter(&"fade", 1.0)
		material.set_shader_parameter(&"reach", mouth.distance_to(at))
		var rod := _make_rod(0.2, material)
		super._rod(mouth, at, rod)
		var dying := rod.create_tween()
		dying.tween_property(material, "shader_parameter/fade", 0.0, 0.2).set_delay(0.14)
		dying.tween_callback(rod.queue_free)
		Fx.flash(_stage, mouth, BLOOD, 2.6)
		_strike_gate(at)
	return await _until(from + 3.5)


func _strike_gate(at: Vector3) -> void:
	Fx.blast(_stage, at, 1.6)
	if is_copy:
		return
	EventBus.sfx_requested.emit(&"inf_blast", at, -1)
	var fortress := get_tree().get_first_node_in_group(&"fortress")
	if fortress != null:
		var harm: int = body.scaled_damage if body.scaled_damage > 0 else body.data.base_damage
		fortress.take_damage(DamageInfo.new(roundi(harm * body.data.structure_damage_mult), Enums.DamageType.PHYSICAL, body))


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
	while _time < till and _away().length() > 3.2 and not _sheltered():
		var delta := get_process_delta_time()
		_face_hero(_ease(4.0))
		body.position += _ahead() * WALK_SPEED * delta
		if not await _wait(0.001):
			return false
	return await _wait(0.001)


## Waits out a change of shape the stage has taken; false when this run of the fight was cut off.
func _filmed_out() -> bool:
	while body.is_filmed():
		if not await _wait(0.001):
			return false
	return true


## Phase 1 is over: the roar like no other, and up into the sky. A scene when the stage takes it
## (breaks/dragon_rise.gd), otherwise played here in the fight.
func _take_off() -> void:
	_cut_off()
	phase = 2
	stones = 0
	# The blow that did it may still be being dealt.
	if not await _wait(0.001):
		return
	if body.film(RiseScene):
		if not await _filmed_out():
			return
		_take_bones()
		_boss_play("hover", "")
		_fly()
		return
	_begin_act(&"roar_up")
	if not await _roar_up():
		return
	body.wear(1)
	_take_bones()
	_boss_play("hover", "")
	_fly()


## The roar like no other, and the leap into the sky.
func _roar_up() -> bool:
	var from := _time
	var home := body.position
	_boss_play("roar_rise", "hover")
	_say("Nó gầm...")
	if not await _until(from + 1.35):
		return false
	_say("...CỰC KỲ TO.")
	Fx.flash(_stage, _on_bone("head", MOUTH), Fx.GOLD, 5.0, 0.4)
	var pit := _open_pit(home, 6.0, from + 1.9)
	pit.set_shader_parameter(&"heat", 0.9)
	if _away().length() < 9.0:
		_strike(1, 7.0)  # blown back, hardly hurt
	var storm: Node3D
	for wave in 9:
		if not await _until(from + 1.35 + wave * 0.18):
			return false
		_shock(home + Vector3.UP * 0.14, 9.0 + wave, 0.65)
		_shock(_on_bone("head", MOUTH) + Vector3.UP * 0.5, 4.0 + wave * 0.4, 0.45)
		if wave == 1:
			storm = _twister(home, [[4.6, 5.4, 3.6, 3.0], [3.2, 4.4, 4.6, 4.4]], 4.5)
		Fx.dust(_stage, home, 3.5, 6)
		_camera.position += Vector3.UP
	if not await _until(from + 4.05):
		return false
	Fx.blast(_stage, home, 3.0)
	_shock(home + Vector3.UP * 0.14, 11.0, 0.8)
	_end_twister(storm)
	var wake := _twister(home, [[0.8, 2.2, 9.0, 9.0], [1.3, 3.2, 10.0, 6.5]], 2.0)
	_stage.create_tween().tween_property(pit, "shader_parameter/fade", 0.0, 1.6)
	Fx.dust(_stage, home, 3.0, 26)
	if not is_copy:
		_stage.create_tween().tween_property(body, "position:y", 34.0, 1.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if not await _until(from + 5.1):
		return false
	_end_twister(wake)
	return await _until(from + 6.2)


## Up into the air: only stones hurt it from here.
func _fly() -> void:
	body.flying = true
	body.untouchable = true
	_hangs = false
	_angry = false
	_dives = false
	_round = PI
	_helpers_at = 0.0
	_mend()
	if _stone_bar != null:
		_stone_bar.value = STONES
		_stone_bar.show()
	body.position = Vector3(START.x, maxf(body.position.y, 20.0), START.z)
	_say("Phase 2  ·  Kiếm không với tới: lên máy bắn đá (E), giữ chuột trái kéo tời, thả để bắn, nhớ đón đầu")
	_tell(&"inferno.dragon.flies")
	if not await _glide(_station(), 1.8):
		return
	body.untouchable = false
	_sky_loop()


## The laser and the dive by turns, over ground its helpers hold.
func _sky_loop() -> void:
	while true:
		if not _angry:
			body.untouchable = false
		_hangs = true
		# The time to lay a stone on it, or to lead one into it, shorter with every one it has taken.
		var rest := _time + _rest()
		while (_time < rest and not _angry) or _hero.get(&"is_dead"):
			if _alone > GIVES_UP and _storms():
				_new_stage()
				if not await _shoot_gate():
					return
				_boss_play("hover", "")
				rest = _time + 1.2
				continue
			if _sheltered():
				rest = _time + 1.2  # it waits for them to come out
			_bide(get_process_delta_time() * TimeManager.arena_scale_for(body))
			if not await _wait(0.001):
				return
		_new_stage()
		var done: bool
		_busy = true
		if _dives or _angry:
			_dives = true
			_angry = false
			done = await _dive()
		else:
			done = await _air_laser()
		_busy = false
		if not done:
			return
		_dives = not _dives
		_boss_play("hover", "")


## By hand it has to be out in the sky to be aimed at; a phone keeps it hanging low for its lock.
func _rings() -> bool:
	return not PhoneInput.enabled


## Where it waits between its moves.
func _station() -> Vector3:
	if not _rings():
		return START + Vector3.UP * HOVER
	return START + Vector3(cos(_round) * _shot.ring_radius, _shot.ring_height, sin(_round) * _shot.ring_radius)


## The same, on the side of the ring it is nearest: the short way back.
func _near_station() -> Vector3:
	var off := (body.position - START) * Vector3(1, 0, 1)
	if not off.is_zero_approx():
		_round = atan2(off.z, off.x)
	return _station()


func _rest() -> float:
	if not _rings():
		return 2.6 - 0.35 * stones
	return _shot.ring_rest - _shot.ring_rest_less * stones


## One frame of its wait: on round the ring, or turned to the commander where it hangs.
func _bide(delta: float) -> void:
	if not _rings():
		_face_hero(_ease(3.0))
		return
	if _boss_anim.current_animation != "fly":
		_boss_play("fly", "")
	_round = wrapf(_round + _shot.ring_speed / _shot.ring_radius * delta, 0.0, TAU)
	body.position = _station()
	body.rotation.y = lerp_angle(body.rotation.y, atan2(-sin(_round), cos(_round)), _ease(6.0))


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
	if stones < STONES:
		_angry = true
		body.untouchable = true
		_hangs = false
		_say("Nó nổi điên, bọc lửa lao xuống: xuống máy mà né!")
	if stones >= STONES:
		_shot_down()  # first: it clears the stage the rest is hung on
	_show_stone_hit()


func _show_stone_hit() -> void:
	var chest := _bone("chest")
	Fx.blast(_stage, chest, 3.0)
	Fx.flash(_stage, chest, STONE_GOLD, 5.0, 0.3)
	Fx.rocks(_stage, body.position * Vector3(1, 0, 1), 14, 2.0, 0.3, 0.0)
	var camera := get_viewport().get_camera_3d()
	_shock(chest, 5.0, 0.5, camera.global_basis.z if camera != null else Vector3.BACK)
	if not CoopMode.is_client():
		EventBus.sfx_requested.emit(&"siege_break", body.global_position, -1)
	_camera.position += Vector3.UP * 1.2
	_boss_flash(HIT_FLASH)
	get_tree().create_timer(0.22, false).timeout.connect(_boss_flash.bind(null))
	# It is knocked back in the air and swings into place again.
	var look := body.look
	var jolt := look.create_tween()
	jolt.tween_property(look, "position", Vector3(0, 0.5, -1.3), 0.07)
	jolt.parallel().tween_property(look, "rotation:x", -0.4, 0.07)
	jolt.tween_property(look, "position", Vector3.ZERO, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	jolt.parallel().tween_property(look, "rotation:x", 0.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if _stone_bar != null:
		var fill := _stone_bar.get_theme_stylebox(&"fill") as StyleBoxFlat
		fill.bg_color = Color.WHITE
		var drop := _stone_bar.create_tween().set_parallel()
		drop.tween_property(_stone_bar, "value", STONES - stones, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		drop.tween_property(fill, "bg_color", STONE_GOLD, 0.45)


## Lies over the red bar while it flies, cut into a notch for each stone.
func _make_stone_bar() -> void:
	if _bar == null:
		return
	var bars: Control = _bar.get(&"_bars")
	_stone_bar = ProgressBar.new()
	_stone_bar.max_value = STONES
	_stone_bar.step = 0.0
	_stone_bar.show_percentage = false
	_stone_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.09, 0.07, 0.04)
	back.set_corner_radius_all(7)
	var fill := back.duplicate() as StyleBoxFlat
	fill.bg_color = STONE_GOLD
	_stone_bar.add_theme_stylebox_override(&"background", back)
	_stone_bar.add_theme_stylebox_override(&"fill", fill)
	bars.add_child(_stone_bar)
	_stone_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in range(1, STONES):
		var cut := ColorRect.new()
		cut.color = Color(0.05, 0.05, 0.06)
		cut.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cut.anchor_left = float(i) / STONES
		cut.anchor_right = cut.anchor_left
		cut.anchor_bottom = 1.0
		cut.offset_left = -2.0
		cut.offset_right = 2.0
		_stone_bar.add_child(cut)
	_stone_bar.hide()


## The last stone: it drops out of the sky, lies open for a while, then stands up burning.
func _shot_down() -> void:
	_cut_off()
	_clear_helpers()
	phase = 3
	body.flying = false
	body.untouchable = true
	_say("Nó rơi rồi!")
	# Off the throwers' arms, so the scene begins and ends on the game's own view.
	get_tree().call_group(Sight.GROUP, &"eject")
	if not await _wait(0.001):
		return
	# The last stone's white and its effects would hang frozen in the scene.
	_boss_flash(null)
	_new_stage(0.0)
	if body.film(FallScene):
		if not await _filmed_out():
			return
		_rise_again()
		_last = &"roar"
		_ground_fight(LAST_MOVES)
		return
	_boss_play("land", "idle")
	var floor_at := body.position * Vector3(1, 0, 1)
	_stage.create_tween().tween_property(body, "position", floor_at, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if not await _wait(0.7):
		return
	_begin_act(&"crash_down")
	_touch_down(floor_at, 3.0, 26, 9.0)
	if not await _wait(1.8):
		return
	body.wear(2)
	_rise_again()
	_begin_act(&"roar")
	if not await _roar():
		return
	_last = &"roar"
	_ground_fight(LAST_MOVES)


## Up in its third shape, to be fought on the ground again.
func _rise_again() -> void:
	if _stone_bar != null:
		_stone_bar.hide()
	body.untouchable = false
	body._on_transition_finished()
	_take_bones()
	_say("Phase 3")
	_new_stage()


func _die() -> void:
	_cut_off()
	_clear_helpers()
	over = true
	for engine: Catapult in get_tree().get_nodes_in_group(&"siege_catapult"):
		engine.show_mending(0.0, 0.0)  # nothing counts its wait from here on
	if _stone_bar != null:
		_stone_bar.hide()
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
	if is_copy:
		return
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
	if is_copy or _hero.get(&"is_dead") or _sheltered():
		return
	var way := _away()
	var harm := maxi(1, roundi(_hero.health.max_hp * percent / 100.0))
	_hero.take_damage(DamageInfo.new(harm, Enums.DamageType.PHYSICAL, body, knock,
			way.normalized() if way.length() > 0.1 else _ahead()))


## The commander is in the fortress.
func _sheltered() -> bool:
	return _behind_wall(_hero.global_position)


func _behind_wall(at: Vector3) -> bool:
	var out := absf(at.z)
	for i in WALL_FACE.size() - 1:
		if out <= WALL_FACE[i + 1].x:
			return at.x < lerpf(WALL_FACE[i].y, WALL_FACE[i + 1].y, clampf(inverse_lerp(WALL_FACE[i].x, WALL_FACE[i + 1].x, out), 0.0, 1.0))
	return at.x < WALL_FACE[-1].y


## Where a line from it to a spot meets the front of the wall; the spot itself when the wall is not between them.
func _to_wall(from: Vector3, to: Vector3) -> Vector3:
	if not _behind_wall(to) or _behind_wall(from):
		return to
	var near := 0.0
	var far := 1.0
	for i in 10:
		var half := (near + far) * 0.5
		if _behind_wall(from.lerp(to, half)):
			far = half
		else:
			near = half
	return from.lerp(to, near)


## Its beams stop at the wall, and what they do to the ground stays outside.
func _rod(from: Vector3, to: Vector3, rod: MeshInstance3D) -> void:
	super(from, _to_wall(from, to), rod)


func _down_line(through: Vector3) -> Vector3:
	return _to_wall(_on_bone("head", MOUTH), super(through))


func _cut(at: Vector3, radius := 0.9) -> void:
	if at.y > 0.3:
		Fx.embers(_stage, at, int(10 * radius), 5.0 + radius * 2.0, BLOOD, 0.45)
		Fx.blast(_stage, at, radius)
	else:
		super(at, radius)


## The preview's own beams call these two.
func _hurt(percent: int, _why: String) -> void:
	_strike(percent, 4.0)


func _lob_hero(_to: Vector3, _seconds: float, _height: float) -> void:
	pass


## Every patch of its fire hurts while it burns.
func _burn_ground(at: Vector3, radius: float, seconds: float) -> void:
	if _behind_wall(at + Vector3.LEFT * radius * 0.5):
		return
	super(at, radius, seconds)
	_add_fire(at, radius * 0.85, seconds - 0.4, 3)


func _add_fire(at: Vector3, radius: float, seconds: float, harm: int) -> void:
	if not is_copy:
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
	var told: Variant = await _came_to("bite", _spot(0, 3.1 + leap))
	if told == null:
		return false
	var at: Vector3 = told
	var radius := 2.0 if burning else 1.3
	_warn_ring(at, radius, 0.63)
	if burning and not is_copy:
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
	var pit := _open_bloom(at, radius, burst) if great else _open_pit(at, radius, burst)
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


## The great roar's pit: the round one, out of whose edge the ground goes on bursting open, never twice the same
## way. What opens late only burns; the blow of the roar stays with the ring.
func _open_bloom(at: Vector3, radius: float, burst: float) -> ShaderMaterial:
	var material := _shaded(BLOOM)
	material.set_shader_parameter(&"heat", 0.15)
	material.set_shader_parameter(&"fade", 1.0)
	_disc(at + Vector3.UP * 0.05, BLOOM_REACH + 1.0, material)
	# Each: where, how wide, when it opens.
	var spots: Array[Vector3] = [Vector3.ZERO]
	var widths: Array[float] = [radius]
	var opens: Array[float] = [burst]
	var turn := _dice.randf() * TAU
	for i in BLOOMS - 1:
		var first := i < 12
		var from := 0 if first else _dice.randi_range(1, spots.size() - 1)
		var wide := _dice.randf_range(1.3, 2.8)
		var way := turn + TAU * i / 12.0 + _dice.randf_range(-0.25, 0.25)
		if not first:
			way = atan2(spots[from].x, spots[from].z) + _dice.randf_range(-0.9, 0.9)
		var spot := spots[from] + Vector3(sin(way), 0, cos(way)) * (widths[from] + wide * _dice.randf_range(0.2, 0.6))
		if spot.length() + wide > BLOOM_REACH or _behind_wall(at + spot + Vector3.LEFT * wide):
			continue
		spots.append(spot)
		widths.append(wide)
		opens.append((burst if first else opens[from]) + _dice.randf_range(0.05, 0.35))
	_grow_bloom(material, at, spots, widths, opens)
	return material


func _grow_bloom(material: ShaderMaterial, at: Vector3, spots: Array[Vector3], widths: Array[float], opens: Array[float]) -> void:
	var began := _time
	var warned := 1  # the ring of the roar itself is out already
	var opened := 1
	var order := range(1, spots.size())
	order.sort_custom(func(a: int, b: int) -> bool: return opens[a] < opens[b])
	var last := opens[order[-1]] + 0.4 if not order.is_empty() else opens[0]
	while _time < last:
		var now := PackedVector3Array()
		now.resize(BLOOMS)
		now[0] = Vector3(0, 0, widths[0] * smoothstep(began, opens[0], _time))
		for i in range(1, spots.size()):
			var grown := clampf((_time - opens[i]) / 0.38, 0.0, 1.0)
			now[i] = Vector3(spots[i].x, spots[i].z, widths[i] * (1.0 - pow(1.0 - grown, 3.0)))
		material.set_shader_parameter(&"blooms", now)
		while warned <= order.size() and _time > opens[order[warned - 1]] - 0.55:
			_warn_ring(at + spots[order[warned - 1]], widths[order[warned - 1]], 0.55)
			warned += 1
		while opened <= order.size() and _time > opens[order[opened - 1]]:
			var i: int = order[opened - 1]
			Fx.rocks(_stage, at + spots[i], int(widths[i] * 2.0), widths[i], 0.22, 0.0)
			_add_fire(at + spots[i], widths[i] * 0.85, opens[0] + 2.1 - _time, 5)
			opened += 1
		if not await _wait(0.001):
			return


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
	# The clip lies there for longer than it is given: it breathes faster, then goes on from where it wakes.
	if not is_copy:
		_boss_anim.speed_scale = (RAKE["again"] - RAKE["spent"]) / SPENT
	var again: float = from + RAKE["spent"] + SPENT
	var rested := await _until(again)
	if not is_copy:
		_boss_anim.speed_scale = 1.0
	if not rested:
		return false
	_skip_clip_to(RAKE["again"])
	var shot: float = again + RAKE["shot"] - RAKE["again"]
	_say("Phase 3  ·  Nó sạc lại, cả người rực lửa: đừng chạm vào nó, phát này CỰC MẠNH")
	_fire_wings(again + 0.2, shot + 0.6)
	_burn_body(again, shot + 0.6)
	_snipe(again + 0.3, shot - 0.42, shot, 0.85, 85, "", 2)
	if not await _until(shot + 1.4):
		return false
	_say("Phase 3")
	return true


## Its whole body burns with the fire of its wings, and whoever touches it burns too.
func _burn_body(from: float, till: float) -> void:
	var fire := _shaded(FIRE_BODY)
	fire.set_shader_parameter(&"fade", 0.0)
	var meshes := body.look.find_children("*", "MeshInstance3D", true, false)
	var touched := -9.0
	while _time < till + 0.4:
		var lit := smoothstep(from, from + 0.45, _time) * (1.0 - smoothstep(till, till + 0.4, _time))
		fire.set_shader_parameter(&"fade", lit)
		for mesh: MeshInstance3D in meshes:
			if mesh.material_overlay == null:  # the white flash of a hit has it for a moment
				mesh.material_overlay = fire
		if _time > from + 0.45 and _time < till and _time > touched + 0.6 and _touches_it():
			touched = _time
			_strike(TOUCH, 5.0)
		if not await _wait(0.001):
			break
	for mesh: Variant in meshes:
		if is_instance_valid(mesh) and mesh.material_overlay == fire:
			mesh.material_overlay = null


## The commander stands against its body or its tail.
func _touches_it() -> bool:
	var at := _hero.global_position * Vector3(1, 0, 1)
	if Geometry3D.get_closest_point_to_segment(at, _spot(0, -0.7), _spot(0, 0.6)).distance_to(at) < 1.4:
		return true
	for i in _bones.get_bone_count():
		if _bones.get_bone_name(i).begins_with("tail"):
			var link := (_bones.global_transform * _bones.get_bone_global_pose(i)).origin
			if link.y < 1.8 and (link * Vector3(1, 0, 1)).distance_to(at) < 0.75:
				return true
	return false


# ---------------------------------------------------------------- the moves in the air

func _air_laser() -> bool:
	_begin_act(&"air_laser")
	var from := _time
	_charging = true
	_boss_play("laser_air", "hover")
	var sight := from + 0.3
	for shot: float in AIR_SHOTS:
		_snipe(sight, from + shot - 0.34, from + shot, 0.2, 22, "")
		sight = from + shot + 0.22
	var done := await _until(from + 3.5)
	_charging = false
	return done


## Flies off to have room, then comes down along a line through the commander and skims on far past them.
func _dive() -> bool:
	_hangs = false
	# Long enough for a stone loosed this very moment to be seen: by the lock's timing, or in the air by hand.
	if not await _wait(0.05) or not await _until(_stone_lands):
		return false
	while not get_tree().get_nodes_in_group(Bolt.GROUP).is_empty():
		if not await _wait(0.001):
			return false
	var way := _dive_way()
	if way == Vector3.ZERO:
		return await _air_laser()
	# Off the arm, with a moment to see what the stone did and time to get out of its way.
	if not get_tree().get_nodes_in_group(Sight.GROUP).is_empty():
		if not await _wait(SEEN):
			return false
		get_tree().call_group(Sight.GROUP, &"eject")
	var start := _hero.global_position * Vector3(1, 0, 1) - way * 11.6
	if not await _glide(start + Vector3.UP * 1.6, 1.0):
		return false
	# The commander has moved on since: it turns to where they are now, if there is room that way.
	var now := _away().normalized()
	if _open_line(start, now):
		way = now
	start = body.position * Vector3(1, 0, 1)
	body.rotation.y = atan2(way.x, way.z)
	_begin_act(&"swoop")
	if not await _swoop(start, way):
		return false
	return await _glide(_near_station(), 1.3)


## Down along a line and on far past the commander.
func _swoop(start: Vector3, way: Vector3) -> bool:
	var line: Variant = await _came_to("line", [start, way])
	if line == null:
		return false
	start = line[0]
	way = line[1]
	var from := _time
	_boss_play("dive", "hover")
	_fireball(from + 0.48, from + 0.95)
	_warn_box(start + way * 4.0, body.rotation.y, 21.0, 5.0, 0.74)
	if not await _until(from + 0.46):
		return false
	if not is_copy:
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
	if not is_copy:
		body.untouchable = false
	return await _until(from + 2.4)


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


# ---------------------------------------------------------------- the field

## Keeps the two throwers in stones all through the fight, and the ground busy in phase 2.
func _tend_field(delta: float) -> void:
	for engine: Catapult in get_tree().get_nodes_in_group(&"siege_catapult"):
		# One the demons hold is no use to the commander while it flies: it does not last.
		var taken: bool = phase == 2 and engine.stage == Catapult.Stage.THEIRS
		if engine.stage != Catapult.Stage.BROKEN and not taken:
			_spent.erase(engine)
			continue
		_spent[engine] = _spent.get(engine, 0.0) + delta
		if taken:
			if _spent[engine] > TAKEN_LASTS and is_instance_valid(engine.hull) and not engine.hull.is_dead:
				engine.hull.go_with_boss()
				_spent.erase(engine)  # the wreck then waits its own time
		elif _spent[engine] >= WRECK_WAITS:
			engine.mend()
		else:
			engine.show_mending(WRECK_WAITS - _spent[engine], WRECK_WAITS)
	if phase != 2 or not body.flying:
		return
	_helpers = _helpers.filter(func(unit: Variant) -> bool: return is_instance_valid(unit) and not unit.is_dead)
	_helpers_at -= delta
	if _helpers_at > 0.0 or _helpers.size() >= HELPERS_MOST:
		return
	_helpers_at = HELPERS_EVERY
	for i in 2:
		var unit := HELPERS.pick_random().instantiate() as Enemy
		unit.position = START + Vector3(4.0, 0.05, -5.0 if i == 0 else 5.0)
		unit.chase_commander_only = true
		unit.reward_scale = Vector4.ZERO
		waves.apply_wave_scale_to(unit, maxi(1, body.spawn_wave))
		body.get_parent().add_child(unit)
		unit.spawn_grace = false
		unit.is_in_spawn_zone = false
		_helpers.append(unit)
		if ends_wave():
			waves.register_wave_unit(unit)
			EventBus.enemy_spawned.emit(unit)
	Enemy.invalidate_node_cache()


## Lays the aim of the thrower the commander holds on the dragon, when they point at it.
func _physics_process(_delta: float) -> void:
	_lock.visible = false
	for engine: Catapult in get_tree().get_nodes_in_group(&"siege_catapult"):
		# By hand there is no lock, and the stones themselves say when they are down.
		if engine.sighted():
			_loads[engine] = engine.stones
			continue
		if engine.stones < _loads.get(engine, 0):
			_stone_lands = _time + Catapult.SWING + engine.flight_to(engine.aim).x + 0.1
		_loads[engine] = engine.stones
		if phase != 2 or not engine.manned or not body.flying or body.untouchable or not _hangs or not _points_at_it(engine):
			continue
		engine.aim = _bone("chest") * Vector3(0, 1, 0) + body.position * Vector3(1, 0, 1) + Vector3.DOWN * 0.4
		engine.draw_preview()
		_lock.visible = true
		_lock.global_position = _bone("head") + Vector3.UP * 1.6
		_lock.modulate = Catapult.AIM_COLOUR if not engine.is_loading() else Catapult.RELOAD_COLOUR


## Whether the cursor, or the middle of the screen in the third-person view, is on it or on the ground under it.
## A phone has nothing to point with, and its thrower aims at the thickest of the pack, which would leave the one
## thing only its stones can hurt: within reach, the dragon is what it aims at.
func _points_at_it(engine: Catapult) -> bool:
	var under := body.position * Vector3(1, 0, 1)
	var far := under.distance_to(engine.global_position * Vector3(1, 0, 1))
	if far < Catapult.MIN_RANGE or far > Catapult.MAX_RANGE:
		return false
	if PhoneInput.enabled:
		return true
	if (engine.aim * Vector3(1, 0, 1)).distance_to(under) < Catapult.OUR_BLAST:
		return true
	var view := get_viewport()
	var camera := view.get_camera_3d()
	var screen := view.get_visible_rect()
	var rig := get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	var at := screen.get_center() if rig != null and rig.is_third_person() else view.get_mouse_position()
	for bone: String in ["head", "chest", "hips"]:
		var spot := _bone(bone)
		if not camera.is_position_behind(spot) and camera.unproject_position(spot).distance_to(at) < screen.size.y * LOCK:
			return true
	return false


## It can be aimed at by hand (siege_sight.gd) while it is in the sky.
func is_sight_target() -> bool:
	return phase == 2 and not over and is_instance_valid(body) and body.flying


func hit_spheres() -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	for part: Array in SHOT_PARTS:
		parts.append({"at": _bone(part[0]), "radius": part[1], "head": part[2]})
	return parts


## A stone loosed by hand has met it. In the head while it gathers fire, it breaks the shot off.
func take_stone(engine: Node3D, head: bool) -> void:
	var cuts := head and _charging and not body.untouchable
	if cuts:
		_cut_off()
	body.take_damage(DamageInfo.new(1, Enums.DamageType.PHYSICAL, engine))
	if cuts and phase == 2:
		_boss_play("hover", "")
		_sky_loop()


func _mend() -> void:
	for engine: Catapult in get_tree().get_nodes_in_group(&"siege_catapult"):
		if engine.stage == Catapult.Stage.BROKEN:
			engine.mend()


func _clear_helpers() -> void:
	for unit: Variant in _helpers:
		if is_instance_valid(unit) and not unit.is_dead and not unit.cull(&"DRAGON"):
			unit.queue_free()
	_helpers.clear()
	Enemy.invalidate_node_cache()
