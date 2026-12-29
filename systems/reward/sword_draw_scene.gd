class_name SwordDrawScene
extends Node
## The commander pulls a sword out of the ground, staged: the battle stands still and the view goes down before the fox
## between two black bars. A greatsword is hard work: it pulls in vain, pulls again, and when the blade gives at last it
## throws the fox over backwards, which gets up and heaves it on its shoulder. Two light blades it plucks out one after
## the other, twirls them and puts them behind its back. Others it walks up to slowly and draws with its right hand
## alone, looks along the blade held level before it and raises it to the sky (the clips of bake_sword_draw.gd). The
## name of the sword comes up, the view goes back and the battle goes on, the sword in hand.
## The pause goes through TimeManager, the scene runs at x1 and the chosen speed comes back after; it waits while
## anything else (the pause menu) holds the game. Esc or a tap skips it. The reduced_motion setting leaves the view
## where it is and hands the sword over at once; screen_shake and reduce_flash tone it down.

## The hands have closed round the grip: the sword is the commander's from here on.
signal gripped
signal finished

const COMMANDER := preload("res://entities/commander/commander.gd")
## Places on the fox and the sword on its shoulder that have to be seen: metres to the side and over the ground.
const SEEN: Array[Vector2] = [Vector2(0.0, 0.35), Vector2(-0.45, 0.8), Vector2(0.45, 0.8), Vector2(0.0, 1.3),
		Vector2(-0.8, 1.5), Vector2(0.5, 1.6)]
## And the rest of the picture, in shares of half of it: nothing may stand close before the lens there, up to NEAR of
## the way to the fox. That counts for less than something before the fox itself.
const REST: Array[Vector2] = [Vector2(-0.85, -0.5), Vector2(-0.45, -0.5), Vector2(0.45, -0.5), Vector2(0.85, -0.5), Vector2(-0.85, 0.2),
		Vector2(-0.45, 0.2), Vector2(0.45, 0.2), Vector2(0.85, 0.2), Vector2(-0.6, 0.8), Vector2(0.6, 0.8)]
const NEAR := 0.6
const DRAW_CLIP := "combo/"
const WALK_CLIP := &"move/Fox_Walk"
## Metres of the fox's own space the walk clip covers in a second.
const WALK_STRIDE := 0.48
const SEEN_COUNTS := 3

## Seconds: the way in and the way out.
@export var way_in := 0.4
@export var way_out := 0.45
## The way in while the fox walks up to the sword, and how long it takes to come up to its pace and out of it.
@export var way_in_walking := 0.9
@export var walk_ease := 0.25
## Seconds before a press can skip it, so one already on its way does not.
@export var skip_after := 0.6
@export_group("View")
## Degrees round from the fox's front, looked down (up, below zero), metres shown top to bottom and metres over the
## ground looked at: as it takes hold, as the blade comes out, while the fox is thrown back, and as it stands at the end.
## All from the side of its sword hand, below zero.
@export var view_yaw := Vector4(-52.0, -36.0, -64.0, -30.0)
@export var view_pitch := Vector4(12.0, 5.0, 7.0, -4.0)
@export var view_shown := Vector4(4.0, 3.0, 4.2, 3.7)
@export var view_height := Vector4(0.85, 0.85, 1.05, 1.15)
## The same for a sword it walks up to: as it walks and takes hold, as the blade comes out, while it looks along it, and
## with the blade up in the sky. The metres of the last are in heights of the raised blade.
@export var quiet_yaw := Vector4(-58.0, -46.0, -46.0, -44.0)
@export var quiet_pitch := Vector4(9.0, 3.0, -3.0, -8.0)
@export var quiet_shown := Vector4(3.4, 3.1, 2.8, 1.38)
@export var quiet_height := Vector4(0.80, 0.88, 0.90, 0.43)
## Degrees the fox turns to its sword hand, to the lens, as it brings the blade level.
@export var quiet_turn := -34.0
@export var field_of_view := 48.0
## The view turns by the first of these from which the least stands between it and the fox.
@export var other_sides: Array[float] = [0.0, 15.0, -15.0, 35.0, -30.0, 60.0, 90.0, -50.0, 120.0]
## Each black bar's share of the screen.
@export_range(0.0, 0.3) var bar_share := 0.11
@export_group("Feel")
@export var shade := 0.8
@export var flash := 0.55
@export var flash_time := 0.35
## Shake of the view with a greatsword (a light blade shakes it by its weight): while the fox pulls, as the blade comes
## out, as the fox sits down, and the seconds that takes to settle.
@export var rumble := 0.035
@export var burst_shake := 0.24
@export var fall_shake := 0.16
@export var shake_time := 0.5
## Seconds everything holds as the blade comes out.
@export var hold := 0.1
## Units standing this near the line from the fox to the lens, or this near the fox, are hidden.
@export var clear_width := 1.8
## A boss that still lies there falling apart, up to so far off, is not in the picture.
@export var fallen_width := 14.0

var playing := false

var _hero: COMMANDER
var _sword: PlantedSword
var _player: AnimationPlayer
var _time := 0.0
## Seconds into the clip.
var _clip := 0.0
var _way := Vector3.BACK
var _stood := Vector3.ZERO
var _looked := Vector3.BACK
var _has_it := false
var _is_out := false
var _plucked := false
var _pulls := 0
var _has_landed := false
## How hard it all is, 0 to 1, and metres of the world the fox can be thrown back before something is in its way.
var _weight := 1.0
var _thrown := 0.0
## It walks up to the sword first: metres of the world it has to go, back if below zero, and has gone.
var _walks := false
var _way_to_go := 0.0
var _walked := 0.0
## The moments of the view for this sword.
var _yaws := Vector4.ZERO
var _pitches := Vector4.ZERO
var _showns := Vector4.ZERO
var _heights := Vector4.ZERO
var _is_up := false
var _out_at := INF
var _shake := 0.0
var _shake_scale := 1.0
var _flashes := true
var _speed := 1
var _held := false
var _hidden: Array[Node] = []
var _previous: Camera3D
## The game's own picture, to start from and go back to.
var _from: Dictionary = {}
var _turned := 0.0

@onready var _camera := %Camera as Camera3D
@onready var _screen := %Screen as CanvasLayer
@onready var _tint := (%Tint as ColorRect).material as ShaderMaterial
@onready var _top := %Top as ColorRect
@onready var _bottom := %Bottom as ColorRect
@onready var _name := %SwordName as Label
@onready var _effect := %SwordEffect as Label
@onready var _pull_sound := %PullSound as AudioStreamPlayer
@onready var _out_sound := %OutSound as AudioStreamPlayer
@onready var _up_sound := %UpSound as AudioStreamPlayer
@onready var _fall_sound := %FallSound as AudioStreamPlayer
@onready var _out_pitch := _out_sound.pitch_scale
@onready var _pull_loudness := _pull_sound.volume_db


func _ready() -> void:
	_screen.hide()


## Never leaves the battle frozen or changed behind it.
func _exit_tree() -> void:
	if playing:
		playing = false
		_give_back()


func play(hero: COMMANDER, sword: PlantedSword) -> void:
	_hero = hero
	_sword = sword
	_sword.take_hold()
	_previous = get_viewport().get_camera_3d()
	# The fight of a co-op run goes on: no time for a scene.
	if _previous == null or GameState.get_setting(&"reduced_motion", false) == true or CoopMode.is_on():
		gripped.emit()
		_sword.hand_over()
		_sword.burst()
		_sword.let_go()
		finished.emit.call_deferred()
		return
	playing = true
	_shake_scale = clampf(float(GameState.get_setting(&"screen_shake", 1.0)), 0.0, 1.0)
	_flashes = GameState.get_setting(&"reduce_flash", false) != true
	_speed = TimeManager.get_time_scale()
	TimeManager.set_time_scale(TimeManager.SCALE_MIN)
	TimeManager.request_pause(TimeManager.REASON_SWORD_DRAW)
	_stood = hero.global_position
	_looked = hero.model_facing()
	_way = sword.global_position - _stood
	_way.y = 0.0
	_way = _way.normalized() if _way.length() > 0.05 else _looked
	_weight = _about(&"weight")
	_thrown = _room_behind(_about(&"thrown", 0.0) * sword.size)
	_out_sound.pitch_scale = lerpf(1.35, _out_pitch, _weight)
	_pull_sound.volume_db = _pull_loudness + linear_to_db(maxf(_weight, 0.1))
	_player = hero.begin_sword_draw()
	_choose_view()
	var to_go := sword.stand_point(_way) - _stood
	to_go.y = 0.0
	_way_to_go = to_go.length() * (1.0 if to_go.dot(_way) >= 0.0 else -1.0)
	_walks = sword.walk_speed() > 0.0 and absf(_way_to_go) > 0.1
	if _walks:
		_player.play(WALK_CLIP, 0.15)
	else:
		_play_clip(0.0)
	_name.text = tr(sword.weapon.name_key)
	_name.add_theme_color_override(&"font_color", sword.color.lerp(Color.WHITE, 0.45))
	_effect.text = tr(StringName("weapon.effect." + String(sword.weapon.effect_id)))
	_tint.set_shader_parameter(&"flash_tint", sword.color.lerp(Color.WHITE, 0.7))
	_set_camera()
	_clear_the_view()
	_find_side()
	_screen.show()
	_show_moment()


## Ends the scene now: the sword is in hand and the battle runs.
func stop() -> void:
	if not playing:
		return
	playing = false
	_grip()
	if not _is_out:
		_sword.burst()
	# A run reset under the scene has dropped its hold, and its speed is not to be brought back.
	var ours := TimeManager.has_pause_reason(TimeManager.REASON_SWORD_DRAW)
	_give_back()
	if ours:
		TimeManager.restore_time_scale(_speed)
	if is_instance_valid(_previous) and _previous.is_inside_tree():
		_previous.make_current()
	finished.emit()


func _give_back() -> void:
	if is_instance_valid(_hero):
		_hero.end_sword_draw()
	if is_instance_valid(_sword):
		_sword.let_go()
	for node in _hidden:
		if is_instance_valid(node):
			node.call(&"show")
	_hidden.clear()
	_screen.hide()
	TimeManager.release_pause(TimeManager.REASON_SWORD_DRAW)


## The scene has the controls while it runs. Esc or a tap skips it, but not in its first moment. A click does not: it is
## the attack button.
func _input(event: InputEvent) -> void:
	if not playing or not event.is_pressed() or ScreenManager.has_dialog() \
			or TimeManager.is_paused_besides(TimeManager.REASON_SWORD_DRAW):
		return
	var esc := event.is_action_pressed(&"pause")
	if esc and _time < skip_after:
		return
	get_viewport().set_input_as_handled()
	if _time >= skip_after and (esc or event is InputEventScreenTouch):
		stop()


func _process(delta: float) -> void:
	if not playing:
		return
	if not is_instance_valid(_hero) or not is_instance_valid(_sword) or _hero.is_dead \
			or not TimeManager.has_pause_reason(TimeManager.REASON_SWORD_DRAW) or _clip >= _sword.clip.length + way_out:
		stop()
		return
	if TimeManager.is_paused_besides(TimeManager.REASON_SWORD_DRAW) != _held:
		_held = not _held
		_screen.visible = not _held
		_player.speed_scale = 0.0 if _held else 1.0
	if _held:
		return
	_time += delta
	if _is_walking():
		_walk(delta)
		_show_moment()
		return
	_shake = maxf(0.0, _shake - delta * burst_shake / shake_time)
	if _is_out and _time - _out_at < hold * _weight:
		_show_moment()
		return
	_player.speed_scale = 1.0
	_clip += delta
	if not _has_it and _clip >= _about(&"grip_time"):
		_grip()
	var pulls: Array = _sword.clip.get_meta(&"pull_times", [])
	if _pulls < pulls.size() and _clip >= float(pulls[_pulls]):
		_pull_sound.pitch_scale = 0.85 + 0.12 * _pulls
		_pull_sound.play()
		_pulls += 1
	if not _plucked and _clip >= _about(&"pluck_time", INF):
		_plucked = true
		_sword.pluck()
		_out_sound.play()
	if not _is_out and _clip >= _about(&"out_time"):
		_tear_out()
	if not _has_landed and _clip >= _about(&"land_time", INF):
		_has_landed = true
		_shake = fall_shake
		_sword.thud(_hero.global_position - _way * 0.2)
		_fall_sound.play()
	if not _is_up and _clip >= _about(&"up_time"):
		_is_up = true
		_up_sound.play()
		_hero.flare_sword()
	_show_moment()


func _is_walking() -> bool:
	return _walks and _walked < absf(_way_to_go)


## Up to the sword at the pace its clip wants, the steps in time with it; then it takes hold.
func _walk(delta: float) -> void:
	var pace := _sword.walk_speed()
	var left := absf(_way_to_go) - _walked
	pace *= clampf(minf(_time, left / pace) / walk_ease, 0.35, 1.0)
	_player.speed_scale = signf(_way_to_go) * pace / (WALK_STRIDE * _sword.size)
	_walked += pace * delta
	if not _is_walking():
		_play_clip(0.2)


func _play_clip(blend: float) -> void:
	_player.speed_scale = 1.0
	_player.play(DRAW_CLIP + _sword.clip_name, blend)
	_player.seek(0.0, true)


## What the clip says about itself (bake_sword_draw.gd).
func _about(what: StringName, otherwise := 1.0) -> float:
	return float(_sword.clip.get_meta(what, otherwise))


## Metres the fox can go back from where it pulls, up to so many: walls and stones stop it.
func _room_behind(wanted: float) -> float:
	if wanted <= 0.0:
		return 0.0
	var spot := _sword.stand_point(_way)
	spot.y = _stood.y + 0.05
	var hit := KinematicCollision3D.new()
	if _hero.test_move(Transform3D(_hero.global_basis, spot), -_way * wanted, hit):
		return maxf(hit.get_travel().length() - 0.1, 0.0)
	return wanted


func _grip() -> void:
	if _has_it:
		return
	_has_it = true
	gripped.emit()
	if is_instance_valid(_hero):
		_hero.hold_up(_sword.weapon)
	_sword.hand_over()


func _tear_out() -> void:
	_is_out = true
	_out_at = _time
	_player.speed_scale = 0.0 if _weight > 0.5 else 1.0
	_shake = burst_shake * _weight
	_sword.burst()
	_hero.flare_sword()
	_out_sound.play()


## Everything as it is at this moment: where the fox stands, the sword it pulls at, the view, the bars and the name.
func _show_moment() -> void:
	var length := _sword.clip.length
	var going := smoothstep(length, length + way_out, _clip)
	var near := smoothstep(0.0, way_in, _time)
	var k := smoothstep(0.0, way_in_walking if _walks else way_in, _time) * (1.0 - going)
	var out_time := _about(&"out_time")
	var flown := clampf((_clip - out_time) / (_about(&"still_time", out_time + 1.0) - out_time), 0.0, 1.0)
	var spot := _sword.stand_point(_way) - _way * _thrown * (1.0 - pow(1.0 - flown, 2.2))
	spot.y = _stood.y
	_hero.global_position = _stood.lerp(spot, clampf(_walked / absf(_way_to_go), 0.0, 1.0) if _walks else near)
	var faced := _looked.slerp(_way, near) if _looked.dot(_way) > -0.99 else _way
	if _sword.clip.has_meta(&"look_time"):
		faced = faced.rotated(Vector3.UP, deg_to_rad(quiet_turn + _turned) * smoothstep(out_time, _about(&"look_time") - 0.1, _clip))
	_hero.face_toward(faced)
	if not _has_it:
		_sword.turn_to(_way, near)
	var pulled := smoothstep(0.45, out_time, _clip)
	if not _is_out:
		_sword.strain(pulled * _weight)
	var up_time := _about(&"up_time")
	var falling := smoothstep(out_time, out_time + 0.35, _clip) if _thrown > 0.0 else 0.0
	var free := smoothstep(maxf(up_time - 0.9, out_time), up_time + 0.1, _clip)
	if _sword.clip.has_meta(&"look_time"):
		falling = smoothstep(out_time, _about(&"look_time") + 0.2, _clip)
		free = smoothstep(_about(&"rise_time") - 0.1, up_time + 0.2, _clip)
	_top.anchor_bottom = bar_share * k
	_bottom.anchor_top = 1.0 - bar_share * k
	_tint.set_shader_parameter(&"shade", shade * k * (0.6 + 0.4 * pulled - 0.35 * free))
	_tint.set_shader_parameter(&"flash", flash * _weight * pow(clampf(1.0 - (_time - _out_at) / flash_time, 0.0, 1.0), 2.0) \
			if _is_out and _flashes else 0.0)
	_show_name(clampf((_clip - up_time) / 0.25, 0.0, 1.0) * (1.0 - going))
	_show_view(k, Vector3(pulled, falling, free))


func _show_name(share: float) -> void:
	for label: Label in [_name, _effect]:
		label.modulate.a = share
	_name.offset_transform_scale = Vector2.ONE * lerpf(1.35, 1.0, 1.0 - pow(1.0 - share, 3.0))


## k: how far the view is the scene's own; gone: how far it has gone to its second, third and last moment.
func _show_view(k: float, gone: Vector3) -> void:
	var at := _hero.global_position
	if _is_walking():
		# The sword it walks up to is in the picture too.
		var spot := _sword.stand_point(_way)
		at = at.lerp(Vector3(spot.x, at.y, spot.z), 0.5)
	at += Vector3.UP * _along(_heights, gone) * _sword.size
	var front := atan2(_way.x, _way.z)
	var yaw := lerp_angle(_from.yaw, front + deg_to_rad(_along(_yaws, gone) + _turned), k)
	var pitch := lerpf(_from.pitch, deg_to_rad(_along(_pitches, gone)), k)
	var shown := _along(_showns, gone) * _sword.size
	var distance := lerpf(_from.distance, _distance(_along(_showns, gone)), k)
	var height := lerpf(_from.height, shown, k)
	at = (_from.at as Vector3).lerp(at, k)
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	_camera.global_position = at + back * distance
	_camera.look_at(at)
	_camera.fov = rad_to_deg(2.0 * atan(height * 0.5 / distance))
	var trembling := (_shake + (0.0 if _is_out else rumble * _weight * gone.x * k)) * _shake_scale
	_camera.h_offset = _previous.h_offset * (1.0 - k) + sin(_time * 71.0) * trembling
	_camera.v_offset = _previous.v_offset * (1.0 - k) + sin(_time * 53.0) * trembling


static func _along(moments: Vector4, gone: Vector3) -> float:
	return lerpf(lerpf(lerpf(moments.x, moments.y, gone.x), moments.z, gone.y), moments.w, gone.z)


## The moments of the view: a quiet draw has its own.
func _choose_view() -> void:
	var quiet := _sword.clip.has_meta(&"look_time")
	_yaws = quiet_yaw if quiet else view_yaw
	_pitches = quiet_pitch if quiet else view_pitch
	_showns = quiet_shown if quiet else view_shown
	_heights = quiet_height if quiet else view_height
	if quiet:
		_showns.w *= _about(&"tall")
		_heights.w *= _about(&"tall")


## The scene's own camera starts on the game's picture. It is drawn in perspective from the start, narrow enough at the
## game's distance to look as the game does.
func _set_camera() -> void:
	_camera.environment = _previous.environment
	_camera.attributes = _previous.attributes
	_camera.near = _previous.near
	_camera.far = _previous.far
	_camera.keep_aspect = _previous.keep_aspect
	var back := _previous.global_basis.z.normalized()
	var distance := maxf((_previous.global_position - _sword.global_position).dot(back), 1.0)
	var height := _previous.size
	if _previous.projection == Camera3D.PROJECTION_PERSPECTIVE:
		height = 2.0 * distance * tan(deg_to_rad(_previous.fov) * 0.5)
	_from = {"at": _previous.global_position - back * distance, "yaw": atan2(back.x, back.z),
			"pitch": asin(clampf(back.y, -1.0, 1.0)), "height": height, "distance": distance}
	_camera.make_current()


## Hides the HUD, whoever stands on the fox's spot, and the fallen boss with its dust and the chests it threw, which
## would hang in the air.
func _clear_the_view() -> void:
	var run: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	for node in run.find_children("*", "CanvasLayer", true, false):
		var layer := node as CanvasLayer
		if layer != _screen and layer.visible:
			layer.hide()
			_hidden.append(layer)
	for node in run.find_children("*", "Enemy", true, false):
		var unit := node as Enemy
		var off := _flat(unit.global_position - _sword.global_position)
		if unit.is_dead and off < fallen_width:
			# It is on its way out: it does not come back after the scene.
			unit.hide()
		elif unit.visible and off < clear_width:
			_put_away(unit)
	for kind: String in ["CPUParticles3D", "GPUParticles3D", "ChestPickup"]:
		for node in run.find_children("*", kind, true, false):
			var piece := node as Node3D
			if piece.visible and not _hero.is_ancestor_of(piece) and not _sword.is_ancestor_of(piece) \
					and _flat(piece.global_position - _sword.global_position) < fallen_width:
				_put_away(piece)


## Turns the view to the side with the least before the fox, and puts away what can be of the rest: pieces of the boss,
## loose props and the units that stand there.
func _find_side() -> void:
	var run: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	var ground := Vector3(_sword.global_position.x, _stood.y, _sword.global_position.z)
	var sight := SightLines.new(run, ground, _distance(_showns.x) + _thrown, [_hero, _sword])
	var best := INF
	for other in other_sides:
		var lost := 0
		var lines := _lines(ground, other)
		for i in lines.size():
			if sight.is_blocked(lines[i][0], lines[i][1]):
				lost += SEEN_COUNTS if i % (SEEN.size() + REST.size()) < SEEN.size() else 1
		if lost < best:
			best = lost
			_turned = other
	for line in _lines(ground, _turned):
		for piece in sight.in_the_way(line[0], line[1]):
			if piece.visible:
				_put_away(piece)
		for node in get_tree().get_nodes_in_group(&"enemy"):
			var unit := node as Node3D
			if unit != null and unit.visible \
					and Geometry3D.get_closest_point_to_segment(unit.global_position, line[0], line[1]) \
					.distance_to(unit.global_position) < clear_width:
				_put_away(unit)


## Lines from what has to be seen to the lens, at the moments of the view turned by that much.
func _lines(ground: Vector3, turned: float) -> Array[PackedVector3Array]:
	var lines: Array[PackedVector3Array] = []
	for moment in 4:
		if moment == 2 and _thrown <= 0.0 and not _sword.clip.has_meta(&"look_time"):
			continue
		var yaw := atan2(_way.x, _way.z) + deg_to_rad(_yaws[moment] + turned)
		var pitch := deg_to_rad(_pitches[moment])
		var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		var fox := ground - _way * _thrown if moment >= 2 else ground
		var lens := fox + Vector3.UP * _heights[moment] * _sword.size + back * _distance(_showns[moment])
		for place in SEEN:
			var side := Vector3(cos(yaw), 0.0, -sin(yaw)) * place.x
			lines.append(PackedVector3Array([fox + (side + Vector3.UP * place.y) * _sword.size, lens]))
		var looked := lens - back * _distance(_showns[moment])
		var half := _showns[moment] * _sword.size * 0.5
		for share in REST:
			var place := looked + Vector3(cos(yaw), 0.0, -sin(yaw)) * share.x * half * 16.0 / 9.0 + Vector3.UP * share.y * half
			lines.append(PackedVector3Array([lens.lerp(place, NEAR), lens]))
	return lines


## Metres from the lens to what it looks at, to show so many metres of the fox's own space.
func _distance(shown: float) -> float:
	return shown * _sword.size * 0.5 / tan(deg_to_rad(field_of_view) * 0.5)


func _put_away(node: Node3D) -> void:
	node.hide()
	_hidden.append(node)


static func _flat(way: Vector3) -> float:
	return Vector2(way.x, way.z).length()
