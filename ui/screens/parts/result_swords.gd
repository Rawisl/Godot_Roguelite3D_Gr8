extends Control
## Both results share the entrance. Landing sounds, flashes and the fall use one clock.
## The screens drop their boxes FRAME_GAP apart, each over FRAME_TIME, and start the words after
## the wait start() returns, so the words follow the second impact on either screen.

## Every sound the entrance asks for, as it asks for it.
signal cue_played(id: StringName)

const DEFEAT_CUE := &"defeat_sting"
const BLADE := preload("res://contents/assets/encyclopedia/weapon_sword_base.png")
const SKULL := preload("res://art/ui/hud/hud_parts/white_skull.png")
const FIRST := 0.50
const SECOND := FIRST + 0.46
const FALL := SECOND + 0.36
const FLIGHT := 0.44
const END := FALL + 1.0
## The boxes of the opening: how long each one falls, and the wait between two of them.
const FRAME_TIME := 0.32
const FRAME_GAP := 0.1

var _won := false
var _time := 0.0
var _motion: Tween


## Starts the entrance once the screen has dropped its first box, and returns how long the words
## wait after the last box: until the second impact, or one box fall with reduced motion.
func start(won: bool, frame_count: int) -> float:
	settle()
	_won = won
	_time = 0.0
	show()
	if GameState.get_setting(&"reduced_motion", false) == true:
		_land()
		return FRAME_TIME
	_motion = create_tween().set_ignore_time_scale()
	_motion.tween_method(_advance, 0.0, END, END)
	return maxf(FRAME_TIME, SECOND - frame_count * FRAME_GAP)


## A skip settles the crest immediately. Never play a pair of late impacts over the buttons.
func settle() -> void:
	if _motion == null:
		return
	_motion.kill()
	_motion = null
	_land()


## The crest as it ends. A loss that has not heard its cue yet hears it now, once.
func _land() -> void:
	if not _won and _time < FALL:
		_cue(DEFEAT_CUE)
	_time = END
	queue_redraw()


func _advance(t: float) -> void:
	if _time < FIRST and t >= FIRST:
		_cue(&"result_clash_left")
	if _time < SECOND and t >= SECOND:
		_cue(&"result_clash_right")
	if not _won and _time < FALL and t >= FALL:
		_cue(DEFEAT_CUE)
	_time = t
	queue_redraw()


func _cue(id: StringName) -> void:
	cue_played.emit(id)
	if id == DEFEAT_CUE:
		AudioManager.play_defeat_sting()
	else:
		AudioManager.play(id)


func _draw() -> void:
	var crest := Vector2(size.x * 0.5, 78)
	var falling := not _won and _time >= FALL
	var tint := Color("#2aa894") if _won else Color("#cc4a3b")
	draw_circle(crest, 69, Color("#130f19"), true, -1, true)
	draw_circle(crest, 66, Color("#e2b56a"), true, -1, true)
	draw_circle(crest, 62, tint.darkened(0.65), true, -1, true)
	draw_arc(crest, 54, 0, TAU, 56, tint, 2.5, true)
	if falling:
		var fade := clampf((_time - FALL) * 4.0, 0, 1)
		draw_texture_rect(SKULL, Rect2(crest - Vector2(40, 40), Vector2(80, 80)), false, Color(Color.WHITE, fade))
	if falling and _time >= END:
		return
	for i in 2:
		var elapsed := _time - (FIRST if i == 0 else SECOND)
		if elapsed < -FLIGHT:
			continue
		var side := 1.0 if i == 0 else -1.0
		var left := clampf(-elapsed / FLIGHT, 0, 1)
		var angle := deg_to_rad(22.0) + left * 0.75
		var point := crest
		if left > 0:
			# Enter from beyond either edge of the actual viewport, including ultrawide displays.
			var travel := get_viewport_rect().size.x * 0.5 + 190
			point += Vector2(-side * travel * left, 300.0 * left * left)
			draw_line(point, point + Vector2(-side * 215, 115 * left), Color(1, 0.78, 0.35, 0.32), 6, true)
		elif falling:
			var dt := _time - FALL
			# Kick apart, then accelerate under gravity. Each sword tumbles about its centre.
			point += Vector2(-side * (465.0 + i * 60.0) * dt, (1900.0 * dt - 92.0) * dt)
			angle -= dt * (4.5 + i * 0.65)
		else:
			point.y += 9.0 * exp(-elapsed * 15.0) * sin(elapsed * 31.0)
		draw_set_transform(point, angle * side, Vector2(side, 1) * 0.44)
		var rect := Rect2(-BLADE.get_size() * 0.5, BLADE.get_size())
		draw_texture_rect(BLADE, Rect2(rect.position + Vector2(3, 9), rect.size), false, Color(0, 0, 0, 0.48))
		draw_texture_rect(BLADE, rect, false)
		draw_set_transform(Vector2.ZERO)
	if _won and _time >= SECOND:
		draw_circle(crest, 16.0, Color("#573316"), true, -1, true)
		draw_circle(crest, 13.0, Color("#ffe19a"), true, -1, true)
		draw_circle(crest, 8.0, tint, true, -1, true)
		draw_circle(crest - Vector2(2, 2), 3.5, Color("#d4ffee"), true, -1, true)
	_sparks(crest, _time - FIRST, 10)
	_sparks(crest, _time - SECOND, 24)


func _sparks(at: Vector2, elapsed: float, count: int) -> void:
	if elapsed < 0 or elapsed >= 0.36:
		return
	var u := elapsed / 0.36
	draw_circle(at, 42.0 * (1.0 - u), Color(1.0, 0.92, 0.6, (1.0 - u) ** 4), true, -1, true)
	for i in count:
		var ray := Vector2.from_angle(i * 2.4) * Vector2(1.4, 0.8)
		var pos := at + ray * (20 + u * (80 + (i * 13 % 90))) + Vector2.DOWN * (u * u * 64)
		draw_line(pos, pos - ray * (23.0 * (1.0 - u)), Color(1, 0.84, 0.42, 1.0 - u), 3.0, true)
