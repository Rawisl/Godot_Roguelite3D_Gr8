class_name LordFinisher
extends Node
## The Demon Lord has the commander: the battle stands still and he does with it what he will, before the lens. In his
## rite it is hung in chains, drawn in and cut down; in his true body it is torn off the ground, bitten by the jaws in his
## breast and thrown down again. The pause goes through TimeManager, Esc or a tap skips it. With motion reduced, or with
## nothing to see it by, it is over at once. However it ends the commander is let go on open ground and pays once.

signal finished

const CAUGHT := preload("res://contents/assets/characters/fox_commander/animations/fox_caught.res")
const LIBRARY := &"caught"
const LINKS := preload("res://entities/enemy/demon/boss/demon_lord/lord_links.tscn")
const BAR_SHARE := 0.11
## Seconds before a press can skip it.
const SKIP_AFTER := 0.5
## What is nearer the lens than this far short of what it looks at is cut away: rock in the way.
const CLEARANCE := 6.5
const LENS_LIGHT := 2.2
## Pieces of the map lower than this or wider than that are ground, and stay; metres kept free round a line of sight.
const LOW := 0.8
const HUGE := 20.0
const ROOM := 0.9
const IN := 0.12
## Metres from its feet to the middle of the commander.
const HERO_MIDDLE := 0.75

## In chains. Seconds: the chains are taut, he has it before him, the sword falls, it strikes the ground, all is over.
const TAUT := 0.45
const DRAWN := 1.35
const CUT := 1.95
const CUT_DOWN := 2.5
const CHAINS_END := 3.2
const LINK_LONG := 0.56
## In his fist: he leaves the ground, bites, throws, it strikes the ground, all is over.
const RISES := 0.55
const BITES := 1.4
const THROWS := 2.05
const THROWN_DOWN := 2.35
const FIST_END := 3.2
const RISE_TO := 7.5
## Metres before him it is cut down to and thrown to.
const CUT_FLIES := 6.5
const THROWN_AT := 5.0

## Seconds, then where the lens is and what it looks at, both in metres to his right, up and ahead of him, at the start and
## at the end of the shot, and its angle. For a body of the size it was made in.
const CHAIN_SHOTS := [
	[0.0, Vector3(2.8, 1.3, 2.4), Vector3(0.0, 1.8, 7.0), Vector3(2.3, 1.7, 1.6), Vector3(0.0, 3.0, 6.4), 42.0],
	[0.95, Vector3(1.5, 3.3, 9.4), Vector3(0.0, 3.6, 0.5), Vector3(1.1, 3.0, 8.4), Vector3(0.0, 4.2, 0.5), 50.0],
	[1.85, Vector3(9.5, 2.2, 5.2), Vector3(0.0, 2.2, 4.6), Vector3(10.4, 2.0, 7.0), Vector3(0.0, 1.4, 6.6), 48.0],
]
const FIST_SHOTS := [
	[0.0, Vector3(3.6, 2.6, 5.4), Vector3(-0.6, 3.4, 1.6), Vector3(3.0, 2.0, 5.6), Vector3(-0.6, 4.0, 1.6), 44.0],
	[0.6, Vector3(5.5, 0.7, 8.5), Vector3(0.0, 5.0, 1.0), Vector3(4.8, 0.7, 8.0), Vector3(0.0, 11.0, 1.0), 52.0],
	[1.3, Vector3(2.6, 11.2, 6.2), Vector3(0.0, 11.3, 1.0), Vector3(1.9, 11.0, 5.2), Vector3(0.0, 11.4, 1.0), 46.0],
	[2.02, Vector3(8.6, 1.5, 9.6), Vector3(0.0, 4.4, 4.0), Vector3(8.2, 1.2, 9.2), Vector3(0.0, 1.0, 4.8), 54.0],
]

var lord: DemonLord
var hero: Node3D
var playing := false

var _in_chains := true
var _time := 0.0
var _end := 0.0
var _hold := 0.0
var _cues: Array[Array] = []
var _shots: Array = []
var _side := 1.0
## Where he stands, the way to the commander, and his right.
var _origin := Vector3.ZERO
var _ahead := Vector3.FORWARD
var _right := Vector3.RIGHT
var _from := Vector3.ZERO
var _land := Vector3.ZERO
var _thrown_from := Vector3.ZERO
var _shake := 0.0
var _speed := 1
var _player: AnimationPlayer
var _player_mode := Node.PROCESS_MODE_INHERIT
var _model_mode := Node.PROCESS_MODE_INHERIT
var _rates := Vector2.ZERO
var _kept: Array[Array] = []
var _hidden: Array[CanvasLayer] = []
## [KitPieces, number of the piece] of the rock taken off the picture.
var _taken: Array[Array] = []
var _voices: Array = []
var _chains: Array[LordLinks] = []
var _camera: Camera3D
var _previous: Camera3D
var _light := OmniLight3D.new()
var _bars := CanvasLayer.new()
var _top := ColorRect.new()
var _bottom := ColorRect.new()
var _flash := ColorRect.new()
var _dark: DarknessRule


## He has it: grab() has answered yes.
func take(p_lord: DemonLord, p_hero: Node3D, in_chains: bool) -> void:
	name = "Finisher"
	process_mode = Node.PROCESS_MODE_ALWAYS
	lord = p_lord
	hero = p_hero
	_in_chains = in_chains
	_origin = lord.feet()
	_ahead = lord._way_to(hero)
	lord.face(hero.global_position)
	_right = _ahead.cross(Vector3.UP)
	_from = hero.global_position
	_land = lord.floor_spot(_origin + _ahead * (CUT_FLIES if in_chains else THROWN_AT) * lord.big())
	_previous = get_viewport().get_camera_3d()
	if _previous == null or TimeManager.is_paused or GameState.get_setting(&"reduced_motion", false) == true:
		_let_go()
		return
	_begin()


func _exit_tree() -> void:
	if playing:
		playing = false
		_give_back()


#region Stage
func _begin() -> void:
	playing = true
	_speed = TimeManager.get_time_scale()
	TimeManager.set_time_scale(TimeManager.SCALE_MIN)
	TimeManager.request_pause(TimeManager.REASON_BOSS_BREAK)
	get_tree().call_group(HitReactionManager.GROUP, &"end_flashes")
	var model := lord.get_node(^"Model") as Node3D
	_model_mode = model.process_mode
	model.process_mode = Node.PROCESS_MODE_ALWAYS
	lord.be_filmed(true)
	lord.get_parent().child_entered_tree.connect(_keep_running)
	_rates = Vector2(lord.model().rise_rate, lord.model().fall_rate)
	_player = _find_player()
	if _player != null:
		_player_mode = _player.process_mode
		_player.process_mode = Node.PROCESS_MODE_ALWAYS
		_player.speed_scale = 1.0
		if not _player.has_animation_library(LIBRARY):
			_player.add_animation_library(LIBRARY, CAUGHT)
	# In the chains it looks at him, in his hand it is held out to the lens.
	hero.call(&"face_toward", -_ahead if _in_chains else _ahead)
	_dark = DarknessRule.find(get_tree())
	if _dark != null:
		_dark.lift_for_shot(1.0)
	_shots = _for_its_size(CHAIN_SHOTS if _in_chains else FIST_SHOTS)
	_side = _open_side()
	_clear_rock()
	_set_picture()
	_voices.append_array(AudioManager.keep_voices_through_pause())
	if _in_chains:
		_end = CHAINS_END
		_lay_chains()
	else:
		_end = FIST_END
		_lay_fist()
	_run(0.0)


## The shots stand off as it is larger, but for the first of the chains: that one is on the commander.
func _for_its_size(shots: Array) -> Array:
	var sized := []
	for shot: Array in shots:
		var much := 1.0 if _in_chains and sized.is_empty() else lord.big()
		sized.append([shot[0], shot[1] * much, shot[2] * much, shot[3] * much, shot[4] * much, shot[5]])
	return sized


func _find_player() -> AnimationPlayer:
	for node in hero.find_children("*", "AnimationPlayer", true, false):
		if (node as AnimationPlayer).has_animation(&"general/Idle_A"):
			return node as AnimationPlayer
	return null


## The side with less rock between the lens and what it shows.
func _open_side() -> float:
	var space := lord.get_world_3d().direct_space_state
	var blocked := [0, 0]
	for i in 2:
		_side = 1.0 if i == 0 else -1.0
		for shot: Array in _shots:
			var ray := PhysicsRayQueryParameters3D.create(_place(shot[2]), _place(shot[1]), Tower.SHOT_BLOCKER_LAYER)
			if not space.intersect_ray(ray).is_empty():
				blocked[i] += 1
	return 1.0 if blocked[0] <= blocked[1] else -1.0


## What stands between the lens and what it shows is not drawn until the film is over. The ground stays.
func _clear_rock() -> void:
	for node in lord.get_parent().find_children("*", "MultiMeshInstance3D", true, false):
		var pieces := node as KitPieces
		if pieces == null or pieces.multimesh == null:
			continue
		var box := pieces.multimesh.mesh.get_aabb()
		if box.size.y < LOW or maxf(box.size.x, box.size.z) > HUGE:
			continue
		for i in pieces.multimesh.instance_count:
			# One that has fallen is out of the picture already.
			if pieces.multimesh.get_instance_transform(i).basis.get_scale().y < 0.01 or not _is_in_the_way(pieces.global_transform * pieces.place(i), box):
				continue
			pieces.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.DOWN * 5.0))
			_taken.append([pieces, i])


func _is_in_the_way(stands: Transform3D, box: AABB) -> bool:
	var back := stands.affine_inverse()
	var room := box.grow(ROOM / maxf(stands.basis.get_scale().x, 0.01))
	for shot: Array in _shots:
		for ends: Array in [[shot[1], shot[2]], [shot[3], shot[4]]]:
			var lens := back * _place(ends[0])
			if room.has_point(lens) or room.intersects_segment(lens, back * _place(ends[1])) != null:
				return true
	return false


func _place(at: Vector3) -> Vector3:
	return _origin + _right * at.x * _side + Vector3.UP * at.y + _ahead * at.z


func _set_picture() -> void:
	for node in (get_tree().current_scene if get_tree().current_scene != null else get_tree().root).find_children("*", "CanvasLayer", true, false):
		if (node as CanvasLayer).visible:
			(node as CanvasLayer).hide()
			_hidden.append(node)
	_bars.layer = 120
	add_child(_bars)
	for bar: ColorRect in [_flash, _top, _bottom]:
		bar.color = Color.BLACK
		bar.anchor_right = 1.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bars.add_child(bar)
	_flash.anchor_bottom = 1.0
	_flash.color = Color(1.0, 0.9, 0.95, 0.0)
	_top.anchor_bottom = BAR_SHARE
	_bottom.anchor_top = 1.0 - BAR_SHARE
	_bottom.anchor_bottom = 1.0
	_camera = Camera3D.new()
	add_child(_camera)
	_camera.environment = _previous.environment
	_camera.attributes = _previous.attributes
	_camera.far = _previous.far
	_camera.make_current()
	_light.light_color = Color(1.0, 0.72, 0.8)
	_light.omni_range = 16.0
	_light.light_energy = LENS_LIGHT
	_light.shadow_enabled = false
	add_child(_light)


## Effects born meanwhile run although the battle stands.
func _keep_running(node: Node) -> void:
	_kept.append([node, node.process_mode])
	node.process_mode = Node.PROCESS_MODE_ALWAYS


func _input(event: InputEvent) -> void:
	if not playing or not event.is_pressed() or ScreenManager.has_dialog() or TimeManager.is_paused_besides(TimeManager.REASON_BOSS_BREAK):
		return
	var esc := event.is_action_pressed(&"pause")
	if esc and _time < SKIP_AFTER:
		return
	get_viewport().set_input_as_handled()
	if _time >= SKIP_AFTER and (esc or event is InputEventScreenTouch):
		stop()


func _process(delta: float) -> void:
	if not playing or TimeManager.is_paused_besides(TimeManager.REASON_BOSS_BREAK):
		return
	if not is_instance_valid(lord) or not is_instance_valid(hero) or not TimeManager.has_pause_reason(TimeManager.REASON_BOSS_BREAK):
		stop()
		return
	_shake = maxf(_shake - delta * 0.6, 0.0)
	_flash.color.a = maxf(_flash.color.a - delta * 3.0, 0.0)
	# A held picture as the blow bites.
	if _hold > 0.0:
		_hold -= delta
		_aim()
		return
	_time += delta
	_run(delta)
	if _time >= _end:
		stop()


func _run(delta: float) -> void:
	while not _cues.is_empty() and _cues[0][0] <= _time:
		(_cues.pop_front()[1] as Callable).call()
	if delta > 0.0:
		lord.film_pose(delta)
		lord.model().film(delta)
	if _in_chains:
		_move_in_chains()
	else:
		_move_in_fist()
	_aim()


func _aim() -> void:
	var i := 0
	while i < _shots.size() - 1 and _time >= _shots[i + 1][0]:
		i += 1
	var shot: Array = _shots[i]
	var until: float = _shots[i + 1][0] if i < _shots.size() - 1 else _end
	var share := smoothstep(0.0, 1.0, clampf((_time - shot[0]) / maxf(until - shot[0], 0.01), 0.0, 1.0))
	var at := _place((shot[1] as Vector3).lerp(shot[3], share))
	var looked := _place((shot[2] as Vector3).lerp(shot[4], share))
	_camera.global_position = at
	_camera.look_at(looked)
	_camera.fov = shot[5]
	_camera.near = maxf(0.05, at.distance_to(looked) - CLEARANCE)
	var strength := _shake * clampf(float(GameState.get_setting(&"screen_shake", 1.0)), 0.0, 1.0)
	_camera.h_offset = sin(_time * 71.0) * strength
	_camera.v_offset = sin(_time * 53.0) * strength
	_light.global_position = at.lerp(looked, 0.35) + Vector3.UP * 1.5


## A blow before the lens: the picture holds, flashes and shakes.
func _bite(hold: float, shake: float) -> void:
	_hold = hold
	_shake = maxf(_shake, shake)
	if GameState.get_setting(&"reduce_flash", false) != true:
		_flash.color.a = 0.55


func _cue(seconds: float, act: Callable) -> void:
	_cues.append([seconds, act])


func _show(clip: StringName, blend: float = 0.1) -> void:
	if _player != null:
		_player.play("%s/%s" % [LIBRARY, clip], blend)


## Ends it now, wherever it is.
func stop() -> void:
	if not playing:
		return
	playing = false
	var ours := TimeManager.has_pause_reason(TimeManager.REASON_BOSS_BREAK)
	_give_back()
	if ours:
		TimeManager.restore_time_scale(_speed)
	_let_go()


func _give_back() -> void:
	for chain in _chains:
		if is_instance_valid(chain):
			chain.queue_free()
	if is_instance_valid(lord):
		var level := lord.get_parent()
		if level != null and level.child_entered_tree.is_connected(_keep_running):
			level.child_entered_tree.disconnect(_keep_running)
		lord.lift = 0.0
		lord.model().rise_rate = _rates.x
		lord.model().fall_rate = _rates.y
		(lord.get_node(^"Model") as Node).process_mode = _model_mode
		lord.be_filmed(false)
	for entry in _kept:
		if is_instance_valid(entry[0]):
			entry[0].process_mode = entry[1]
	_kept.clear()
	if is_instance_valid(_player):
		_player.process_mode = _player_mode
		if _player.current_animation.begins_with(String(LIBRARY)) and _player.has_animation(&"general/Idle_A"):
			_player.play(&"general/Idle_A", 0.2)
	if is_instance_valid(_dark):
		_dark.lift_for_shot(0.0)
	for piece in _taken:
		if is_instance_valid(piece[0]):
			(piece[0] as KitPieces).multimesh.set_instance_transform(piece[1], (piece[0] as KitPieces).place(piece[1]))
	_taken.clear()
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.show()
	_hidden.clear()
	AudioManager.give_voices_back(_voices)
	_voices.clear()
	if is_instance_valid(_previous) and _previous.is_inside_tree():
		_previous.make_current()
	TimeManager.release_pause(TimeManager.REASON_BOSS_BREAK)


## The commander stands on open ground again and has paid for it.
func _let_go() -> void:
	if is_instance_valid(hero) and hero.is_inside_tree():
		hero.global_position = Vector3(_land.x, _land.y + 0.05, _land.z)
		if hero.call(&"is_grabbed"):
			hero.call(&"release_grab")
		var health := hero.get(&"health") as HealthComponent
		if health != null and is_instance_valid(lord):
			var price := DamageInfo.true_damage(maxi(1, roundi(health.max_hp * lord.own().finisher_share)), lord)
			hero.call(&"take_damage", price)
	# Its rest begins now: the film has gone on with the time of its move.
	if is_instance_valid(lord) and lord.move != null:
		lord.finish_in(lord.own().finisher_rest)
	finished.emit()
	queue_free()
#endregion


#region In chains
func _lay_chains() -> void:
	_show(&"Hang", 0.08)
	for i in 4:
		var chain := LINKS.instantiate() as LordLinks
		add_child(chain)
		chain.link_mesh = _link()
		chain.link_length = LINK_LONG * 0.74
		chain.colour(lord.look_of_fx()).strained(1.5, 0.05)
		_chains.append(chain)
	lord.take_pose(&"throw", 0.35)
	lord.sound(&"chains_take", _from)
	AbyssRupture.burst(lord.get_parent(), _from, 2.6, 7, lord.look_of_fx(), 0.8).with_stones(6, 8).smoulder(1.6)
	_cue(TAUT, func() -> void:
		lord.show_blow()
		_shake = 0.08)
	_cue(0.95, func() -> void:
		lord.take_pose(&"strike", CUT - 0.95)
		lord.fx.sword_in(lord.look_of_fx(), CUT - 0.95)
		lord.sound(&"sword_windup", lord.feet()))
	_cue(CUT, func() -> void:
		lord.show_blow()
		_bite(0.14, 0.22)
		_thrown_from = hero.global_position
		_show(&"Fall", 0.05)
		for chain in _chains:
			chain.let_go(0.25)
		lord.sound(&"chains_cut", _thrown_from)
		var middle := _thrown_from + Vector3.UP * HERO_MIDDLE
		AbyssBlade.sweep(lord.get_parent(), middle - _ahead * 1.5, _ahead, 5.0, 150.0, lord.look_of_fx(), 2.2, 1.1, 88.0, 0.1).linger(0.3).with_embers(26, 13.0)
		AbyssFlash.light(lord.get_parent(), middle, lord.look_of_fx(), 14.0, 8.0, 0.4)
		AbyssSparks.throw(lord.get_parent(), AbyssSparks.Kind.CHIP, middle, _ahead + Vector3.UP * 0.5, 20, lord.look_of_fx(), 11.0, 45.0, 0.6)
		AbyssRupture.along(lord.get_parent(), _origin + _ahead * 2.0, _ahead, 7.0, lord.look_of_fx(), 1.2, 0.14).with_stones(8, 12).smoulder(1.4))
	_cue(CUT_DOWN, _strike_ground.bind(0.12))


## A link as it looks close by: a stretched ring of iron.
static func _link() -> Mesh:
	var ring := TorusMesh.new()
	ring.outer_radius = 0.17
	ring.inner_radius = 0.09
	ring.rings = 10
	ring.ring_segments = 5
	var tool := SurfaceTool.new()
	tool.append_from(ring, 0, Transform3D(Basis.from_scale(Vector3(1.0, 1.0, LINK_LONG / (2.0 * ring.outer_radius))), Vector3.ZERO))
	return tool.commit()


## Off the ground in the chains, drawn in before the sword, and cut away.
func _move_in_chains() -> void:
	if _time < CUT:
		var up := smoothstep(0.0, TAUT, _time)
		var near := smoothstep(TAUT + 0.1, DRAWN, _time)
		var far := maxf((_from - _origin).dot(_ahead), 5.5)
		var at := _origin + _ahead * lerpf(minf(far, 7.0), 3.9 * lord.big(), near) + Vector3.UP * (2.0 * up + 0.12 * sin(_time * 7.0) * up)
		hero.global_position = _from.lerp(at, up)
	else:
		_fly(CUT, CUT_DOWN, 1.4)
	if _time >= CUT:
		return
	var hands := hero.global_position + Vector3.UP * 1.45
	for i in _chains.size():
		var side := 1.0 if i % 2 == 0 else -1.0
		var far_end := hero.global_position + _right * side * (5.0 if i < 2 else 3.6) + _ahead * (0.6 if i < 2 else 2.4)
		far_end.y = 9.0 if i < 2 else 0.0
		var held := hands + _right * side * (0.42 if i < 2 else 0.2) - Vector3.UP * (0.0 if i < 2 else 1.35)
		_chains[i].span(far_end, far_end.lerp(held, clampf(_time / 0.16, 0.05, 1.0)))
#endregion


#region In his fist
func _lay_fist() -> void:
	lord.model().rise_rate = 7.0
	lord.model().fall_rate = 16.0
	_show(&"Held", 0.08)
	lord.take_pose(&"hold", 0.12)
	lord.sound(&"fist_takes", _from)
	_shake = 0.12
	AbyssFlash.light(lord.get_parent(), _from + Vector3.UP, LordFx.WINGS, 10.0, 6.0, 0.35)
	_cue(RISES, func() -> void:
		lord.lift = RISE_TO * lord.big()
		_shake = 0.14
		lord.fx.take_off(false)
		lord.fx.trail_smoke(true)
		lord.sound(&"leap_air", _origin))
	_cue(BITES - 0.3, func() -> void: lord.sound(&"body_opens", lord.breast()))
	_cue(BITES, func() -> void:
		_bite(0.12, 0.2)
		lord.model().feed_core(1.0)
		lord.sound(&"maw_bites", lord.breast())
		lord.ripple(lord.breast(), 5.0, lord.look_of_fx())
		AbyssFlash.light(lord.get_parent(), lord.breast(), lord.look_of_fx(), 12.0, 8.0, 0.5)
		AbyssSparks.gather(lord.get_parent(), lord.breast(), 3.0, 0.5, 26, lord.look_of_fx())
		AbyssSparks.throw(lord.get_parent(), AbyssSparks.Kind.MOTE, lord.breast() + _ahead, _ahead, 24, LordFx.WINGS, 5.0, 80.0, 0.8))
	_cue(BITES + 0.3, func() -> void:
		lord.sound(&"soul_absorb", lord.breast())
		lord.take_pose(&"slam", THROWS - BITES - 0.3))
	_cue(THROWS, func() -> void:
		_thrown_from = hero.global_position
		lord.show_blow()
		lord.lift = 0.0
		lord.fx.trail_smoke(false)
		_show(&"Fall", 0.03)
		lord.sound(&"maw_throws", lord.global_position))
	_cue(THROWN_DOWN, func() -> void:
		_strike_ground(0.24)
		_bite(0.1, 0.26))
	_cue(THROWN_DOWN + 0.2, func() -> void:
		lord.fx.pound(LordFx.WINGS, 5.0, 1.0)
		lord.sound(&"pounce_impact", _origin))


## In his left hand, at his breast, and down.
func _move_in_fist() -> void:
	if _time >= THROWS:
		_fly(THROWS, THROWN_DOWN, 0.0)
		return
	var hand := lord.fx.part("ForeL")
	var held := (hand.to_global(LordFx.FIST_L * 1.15) if hand != null else lord.breast() + _ahead) - Vector3.UP * HERO_MIDDLE
	var bitten := lord.breast() + _ahead * 0.7 - Vector3.UP * HERO_MIDDLE
	held = held.lerp(bitten, smoothstep(BITES - 0.35, BITES, _time))
	hero.global_position = _from.lerp(held, smoothstep(0.0, 0.18, _time))
#endregion


## Through the air to where it comes down, then it lies there.
func _fly(from: float, to: float, high: float) -> void:
	var share := clampf((_time - from) / (to - from), 0.0, 1.0)
	hero.global_position = _thrown_from.lerp(_land, share) + Vector3.UP * high * sin(share * PI) if share < 1.0 else _land
	if share < 1.0 and _player != null and _player.current_animation == String(LIBRARY) + "/Fall":
		# It is on its back by the time it is down.
		_player.seek(0.62 * share, true)


func _strike_ground(shake: float) -> void:
	_shake = maxf(_shake, shake)
	var look := lord.look_of_fx() if _in_chains else LordFx.WINGS
	AbyssShock.roll(lord.get_parent(), _land + Vector3.UP * 0.05, 3.2 if _in_chains else 6.5, look, 1.0, 0.4)
	AbyssSparks.throw(lord.get_parent(), AbyssSparks.Kind.SMOKE, _land + Vector3.UP * 0.2, Vector3.UP, 9, look, 3.5, 85.0, 0.8)
	if _in_chains:
		AbyssRupture.burst(lord.get_parent(), _land, 2.2, 6, look, 0.7).with_stones(5, 7).smoulder(0.9)
	else:
		AbyssRupture.web(lord.get_parent(), _land, 6.0, 10, look, 1.4).with_stones(14, 20).smoulder(1.6)
		AbyssFire.rise(lord.get_parent(), _land, 5.0, 1.8, look, 0.6)
	lord.sound(&"fall_body", _land)
