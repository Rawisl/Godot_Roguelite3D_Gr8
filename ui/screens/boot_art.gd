extends Control
## Map 1 runs at 24 fps. The combat repeats three times per 30-second panorama.
## It is made for a picture of 1280 by 720, which stays in the middle at the same size on any screen. A wider screen sees
## more of the land on both sides (_side), and whoever comes in does so from its real edge: the enemies have the baked way
## in lengthened (_draw_enemies), the house and the fox start that much farther out. On such a screen the fox keeps a third
## of its width behind it and the house stops with the door two thirds across (_fox_shift, _house_lead).

## The fox is about to run in, the one part that must not stutter; and it is there.
signal run_in_started
signal run_in_ended

const INTRO := preload("res://contents/branding/runner/arrival_frames.gd").FRAMES
const SPLASH := Color(0.14, 0.14, 0.14)
const ENTER := 117
const STRIDE := 20
const RUN := ENTER + STRIDE * 4
## Poses before the fox runs in at which run_in_started is sent, so what the boot screen had begun is done by then.
const REST_AHEAD := 6
const SLIDE_SECONDS := 0.42
const HOME_FRAMES := preload("res://contents/branding/runner/homecoming_frames.gd").FRAMES
const IMPACT := 0.68
const HIT_STOP := 0.60
const KICK_POINT := Vector2(340, 352)
const FLIGHT := 0.15
const BLAST_FRAMES := 20
const FPS := 24.0
const ROAD_CYCLES := 5
const HOUSE_LEAD := 31 # At contact the doorway is about 77% across the picture (DOOR_AT).
const HOUSE := 33
const FLIGHT_START := 34
const EXIT_SECONDS := IMPACT + HIT_STOP + FLIGHT + BLAST_FRAMES / FPS
const FADE_SECONDS := 0.6
const POSES := preload("res://contents/branding/runner/combat_frames.gd").FRAMES
const FONT := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
const GOLD := Color("ffc371")
const PAPER := Color("fff0ce")
const WIDTH := 1280
const FRAMES := 720
## The encounters baked in POSES, first frame and the one after the last. In between the fox runs alone.
const ENCOUNTERS: Array[Vector2i] = [Vector2i(0, 67), Vector2i(80, 144), Vector2i(160, 229)]
## Pixels an enemy comes nearer in each frame of its way in.
const ENEMY_STEP := 21
## Pixels left of its mark the fox starts from when it runs in, just outside the picture.
const RUN_IN := 518.0
## Where the feet of the fox and the doorway at the kick are in the picture itself, and the pixels on either side from which
## a screen counts as wide.
const FOX_AT := 375.0
const DOOR_AT := 985.0
const WIDE_SIDE := 140.0

## The pictures, 77 MB on the graphics card. Loaded by the node and not by the script: what a script preloads stays for the
## whole launch, and these go with the boot screen.
var logo: Texture2D = load("res://contents/branding/godot_splash.png")
var arrival: Texture2D = load("res://contents/branding/runner/arrival.png")
var linework: Texture2D = load("res://contents/branding/runner/linework.png")
var closeup: Texture2D = load("res://contents/branding/runner/closeup.png")
var home: Texture2D = load("res://contents/branding/runner/homecoming.png")
var blast: Texture2D = load("res://contents/branding/runner/door_blast.png")
var combat: Texture2D = load("res://contents/branding/runner/combat.png")
var sky: Texture2D = load("res://contents/branding/runner/sky.png")
var peaks: Texture2D = load("res://contents/branding/runner/peaks.png")
var pines: Texture2D = load("res://contents/branding/runner/pines.png")
var fortress: Texture2D = load("res://contents/branding/runner/fortress.png")
var river: Texture2D = load("res://contents/branding/runner/river.png")
var ruins: Texture2D = load("res://contents/branding/runner/ruins.png")
var road: Texture2D = load("res://contents/branding/runner/road.png")
var brush: Texture2D = load("res://contents/branding/runner/brush.png")

@onready var bar: ProgressBar = %ProgressBar
@onready var status: Label = %StatusLabel
var _frame := 0
var _intro := -1
var _hold := 0.0
var _released := false
var _elapsed := 0.0
var _slide_time := 0.0
var _shown := 0.0
var _complete := false
var _solo := false
var _outro := 0.0
var _house_ticks := 0
## Frames since the fox took its mark, below 0 while it runs in, and the one from which it runs alone to the house.
var _tick := ENTER - RUN
var _solo_from := 0
## Pixels of the picture a screen wider than it shows on either side.
var _side := 0.0
var _cover := Color.BLACK


func begin_arrival() -> void:
	_released = true


func _process(delta: float) -> void:
	if _intro < 0:
		_hold += delta
		if not _released or _hold < 0.65:
			return
		_intro = 0
	# Hold the next pose after a long compile instead of skipping the sword contact.
	_elapsed += minf(delta, 1.0 / FPS)
	if _elapsed >= 1.0 / FPS:
		_elapsed -= 1.0 / FPS
		if _intro < RUN:
			_intro += 1
			_tick = _intro - RUN
			if _intro == ENTER - REST_AHEAD:
				run_in_started.emit()
			elif _intro == RUN:
				run_in_ended.emit()
		elif _outro < IMPACT:
			# Lock the whole panorama on contact. The kick and flight use _outro.
			_frame = (_frame + 1) % FRAMES
			_tick += 1
			if _complete:
				_house_ticks += 1
		queue_redraw()
	elif _intro < RUN or _slide_time < SLIDE_SECONDS:
		# Interpolate position at the display rate between 24 fps poses.
		queue_redraw()
	if _intro == RUN:
		var step := minf(delta, 1.0 / FPS)
		# Each baked attack ends with just the shadow and fox. Stay in stride
		# from that point, even if the fade crosses into the next encounter.
		if _complete and _tick >= _solo_from:
			_solo = true
		if _slide_time < SLIDE_SECONDS:
			_slide_time += step
		elif _solo:
			var target := 1.0 if _house_ticks >= _house_lead() else 0.99
			_shown = move_toward(_shown, target, 1.6 * step)
			if _shown == 1.0:
				_outro += step
			queue_redraw()
		else:
			# Start from zero, then catch up to work already done behind the logo.
			var target := clampf(bar.ratio, _shown, 0.99)
			_shown = lerpf(_shown, target, 1.0 - exp(-0.32 * step))


func finish_loading(cover := Color.BLACK) -> void:
	_cover = cover
	_complete = true
	# An enemy already in sight is fought; the next one does not come. With none in sight the fox runs on alone.
	_solo_from = _end_of_fight(_tick)
	_solo = _tick >= _solo_from
	# The house comes from outside the screen, and its approach starts during the last encounter whenever possible.
	_house_ticks = mini(-ceili(_side / _pixels_per_tick()), _house_lead() - (_solo_from - maxi(_tick, 0)))
	while _outro < EXIT_SECONDS + FADE_SECONDS:
		await get_tree().process_frame
	await WarmupView.frame_drawn(get_tree())


func _pixels_per_tick() -> float:
	return road.get_width() * ROAD_CYCLES / float(FRAMES)


func _wideness() -> float:
	return clampf(_side / WIDE_SIDE, 0.0, 1.0)


## Pixels the fox, and all that is baked round it, stands right of its place in the picture.
func _fox_shift() -> float:
	return roundf(((WIDTH + _side * 2.0) / 3.0 - _side - FOX_AT) * _wideness())


## Frames the house is on its way, from the picture's edge, before the fox may be kicked at it.
func _house_lead() -> int:
	var door := lerpf(DOOR_AT, (WIDTH + _side * 2.0) * 2.0 / 3.0 - _side, _wideness())
	return HOUSE_LEAD + roundi((DOOR_AT - door) / _pixels_per_tick())


## Frames an enemy of an encounter is in sight before the picture's own edge, where its baked way begins.
func _lead(encounter: Vector2i) -> int:
	var nearest := INF
	for part: Array in POSES[encounter.x].slice(1, -1):
		nearest = minf(nearest, part[4] + _fox_shift())
	return maxi(ceili((WIDTH + _side - nearest) / ENEMY_STEP), 0)


## The frame the last encounter in sight at tick ends at, tick itself with none.
func _end_of_fight(tick: int) -> int:
	var end := tick
	var cycle := floori(float(tick) / POSES.size())
	for encounter in ENCOUNTERS:
		for turn: int in [cycle, cycle + 1]:
			var start := encounter.x + turn * POSES.size()
			if start >= 0 and start - _lead(encounter) <= tick:
				end = maxi(end, start + encounter.y - encounter.x)
	return end


## Every enemy in sight, its shadow before it. One on its way to the picture takes the same steps as in it: the baked run
## comes round every STRIDE frames.
func _draw_enemies() -> void:
	var cycle := floori(float(_tick) / POSES.size())
	for encounter in ENCOUNTERS:
		for turn: int in [cycle, cycle + 1]:
			var start := encounter.x + turn * POSES.size()
			var at := _tick - start
			if start < 0 or at < -_lead(encounter) or at >= encounter.y - encounter.x or (_complete and start >= _solo_from):
				continue
			var step := at if at >= 0 else posmod(at, STRIDE)
			for part: Array in POSES[encounter.x + step].slice(1, -1):
				_draw_part(part, (step - at) * ENEMY_STEP + _fox_shift())


## The white line atlas uses the same bounds and scroll phase as each colour layer.
func _strip(texture: Texture2D, ink_y: int, y: int, start: int, cycles: int, opacity: float) -> void:
	var width := texture.get_width()
	var phase := float(_intro - ENTER + _frame)
	var x := -roundi(fmod(start + width * cycles * float(phase) / FRAMES, width))
	var reveal := smoothstep(0, 17, phase + _elapsed * FPS)
	var source := Rect2(Vector2(0, ink_y), texture.get_size())
	while x > -_side:
		x -= width
	while x < WIDTH + _side:
		if opacity < 1.0:
			var rect := Rect2(Vector2(x, y), source.size)
			draw_texture_rect_region(linework, rect, source, Color(1, 1, 1, reveal))
		if opacity > 0.0:
			draw_texture(texture, Vector2(x, y), Color(1, 1, 1, opacity))
		x += width


func _draw() -> void:
	var unit := minf(size.x / WIDTH, size.y / 720.0)
	if unit <= 0.0:
		return
	var f := _intro + _elapsed * FPS
	var backdrop := SPLASH.lerp(Color("14151e"), smoothstep(ENTER + 18, RUN, f))
	draw_rect(Rect2(Vector2.ZERO, size), backdrop)
	var top_left := (size - Vector2(WIDTH, 720) * unit) * 0.5
	_side = top_left.x / unit
	draw_set_transform(top_left, 0.0, Vector2.ONE * unit)
	if f < ENTER + 16:
		_logo(f)
	if f < ENTER:
		# The other appearances are anchored to the physical edges, even on ultrawide.
		_screen_peeks(f, unit)
		return
	var screen := Transform2D(0.0, Vector2.ONE * unit, 0.0, top_left)
	var camera := screen
	var hit_time := _outro - IMPACT
	if hit_time > 0.0 and hit_time < HIT_STOP:
		# Ease back to the wide shot just before the fox takes off.
		var punch := smoothstep(0.0, 0.075, hit_time) * (1.0 - smoothstep(HIT_STOP - 0.12, HIT_STOP - 0.02, hit_time))
		var lens := Transform2D(deg_to_rad(-2.5) * punch, Vector2.ONE * (1.0 + 0.36 * punch), 0.0, Vector2.ZERO)
		var kick_point := KICK_POINT + Vector2(_fox_shift(), 0)
		lens.origin = kick_point + Vector2(88, -8) * punch - lens * kick_point
		camera = screen * lens
		draw_set_transform_matrix(camera)
	_panorama(f - ENTER, camera)
	draw_set_transform_matrix(screen)
	if top_left.y > 0.0:
		var border := top_left.y / unit
		draw_rect(Rect2(0, -border, WIDTH, border), backdrop)
		draw_rect(Rect2(0, 720, WIDTH, border), backdrop)
	if _intro == RUN:
		var offset := 80.0 * (1.0 - smoothstep(0, SLIDE_SECONDS, _slide_time))
		draw_set_transform(top_left + Vector2(0, offset * unit), 0.0, Vector2.ONE * unit)
		_draw_loading()
		if top_left.y > 0:
			draw_rect(Rect2(0, 720 - offset, WIDTH, offset), backdrop)
		if _outro > EXIT_SECONDS:
			draw_set_transform(Vector2.ZERO)
			var fade := smoothstep(0.0, FADE_SECONDS, _outro - EXIT_SECONDS)
			draw_rect(Rect2(Vector2.ZERO, size), Color(_cover, fade))


func _panorama(age: float, camera: Transform2D) -> void:
	# Each depth plane gains colour over its whole width. The nearest planes lead.
	_draw_sky(smoothstep(47, 78, age))
	_strip(peaks, 0, 56, 443, 1, smoothstep(43, 76, age))
	_strip(pines, 311, 124, 152, 1, smoothstep(39, 72, age))
	_strip(fortress, 563, 68, 381, 1, smoothstep(34, 67, age))
	_strip(river, 880, 332, 210, 2, smoothstep(29, 61, age))
	_strip(ruins, 978, 205, 186, 2, smoothstep(26, 57, age))
	_strip(road, 1182, 382, 110, ROAD_CYCLES, smoothstep(20, 49, age))
	if _intro < RUN:
		_draw_enemies()
		_run_in(age)
	else:
		if _complete:
			_homecoming(camera)
		if not _solo:
			var pose: Array = POSES[_frame % POSES.size()]
			_draw_part(pose[0], _fox_shift())
			_draw_enemies()
			_draw_part(pose[-1], _fox_shift())
	_strip(brush, 1442, 488, 110, ROAD_CYCLES, smoothstep(20, 49, age))


## The sky stands still and is as wide as the picture; on either side it goes on mirrored, so no seam shows.
func _draw_sky(opacity: float) -> void:
	var extent := sky.get_size()
	var tiles := ceili(_side / extent.x)
	for i in range(-tiles, tiles + 1):
		# A width below 0 turns the picture over.
		draw_texture_rect(sky, Rect2(i * extent.x, 0, extent.x if i % 2 == 0 else -extent.x, extent.y), false, Color(1, 1, 1, opacity))


func _home_sprite(index: int, pivot: Vector2) -> void:
	var p: Array = HOME_FRAMES[index]
	var source := Rect2(p[0], p[1], p[2], p[3])
	var dest := pivot + Vector2(p[4], p[5])
	if index == HOUSE and dest.y < 0:
		source.position.y -= dest.y
		source.size.y += dest.y
		dest.y = 0
	draw_texture_rect_region(home, Rect2(dest, source.size), source)


func _homecoming(camera: Transform2D) -> void:
	# Keep the doorway on the same 24 fps scroll as the road, even across a loop.
	var door := Vector2(WIDTH - HOME_FRAMES[HOUSE][4] - roundf(_house_ticks * _pixels_per_tick()), 469)
	# Pause only this illustration, leaving warm-up and the game clock alone.
	var contact := _outro - IMPACT
	var beat := contact - clampf(contact, 0.0, HIT_STOP)
	_home_sprite(HOUSE, door)
	if _outro == 0.0:
		if _solo:
			_draw_stride(_frame, _fox_shift())
		return
	var opening := smoothstep(-0.16, 0.12, beat) * (1.0 - smoothstep(FLIGHT, FLIGHT + 0.09, beat))
	if opening > 0.0:
		var w := 62.0 * opening
		draw_colored_polygon(PackedVector2Array([door + Vector2(-w, -6), door + Vector2(-w, -172),
				door + Vector2(-w * 0.62, -214), door + Vector2(0, -249), door + Vector2(w * 0.62, -214),
				door + Vector2(w, -172), door + Vector2(w, -6)]), GOLD.lerp(PAPER, opening))
	var kick := clampi(12 + floori(beat * FPS), 0, HOUSE - 1)
	# Slide in behind the runner, then let the baked kick supply the last step.
	var slide := 1.0 - pow(1.0 - clampf(_outro / 0.4, 0, 1), 2)
	var base := Vector2(lerpf(-100 - _side, 12 + _fox_shift(), slide), 499)
	if beat < -0.12:
		for i in 4:
			var end := base + Vector2(12 + kick * 10, -68 - i * 25)
			draw_line(end - Vector2(124 - i * 17, 0), end, Color(PAPER, 0.72), 3)
	var foot: float = base.x + HOME_FRAMES[kick][4] + HOME_FRAMES[kick][2] * 0.48
	_draw_part(POSES[0][0], foot - 375.0)
	_home_sprite(kick, base)
	if beat < 0:
		_draw_stride(_frame, _fox_shift())
		return
	if beat >= FLIGHT:
		_door_blast(door, beat - FLIGHT)
		return
	var t := beat / FLIGHT
	var rush := t * (0.68 + 0.32 * t)
	var center := Vector2(388 + _fox_shift(), 398).lerp(door - Vector2(0, 118), rush)
	if t < 0.85:
		for i in 5:
			var end := center + Vector2(-46, -52 + i * 24)
			var tail := end - Vector2((245 + i % 2 * 116) * sin(t * PI), -23)
			draw_colored_polygon(PackedVector2Array([tail, end + Vector2.UP * 3, end + Vector2.DOWN * 3]), GOLD if i % 2 else PAPER)
	var scale_by := 1.0 - 0.5 * smoothstep(0.64, 0.94, t) - 0.5 * smoothstep(0.94, 1.0, t)
	draw_set_transform_matrix(camera * Transform2D(0.0, Vector2.ONE * scale_by, 0.0, center))
	var pose := floorf(beat * FPS) / (ceilf(FLIGHT * FPS) - 1.0)
	_home_sprite(roundi(lerpf(FLIGHT_START, HOME_FRAMES.size() - 1, pose)), Vector2.ZERO)
	draw_set_transform_matrix(camera)
	_kick_burst(t)


func _door_blast(door: Vector2, age: float) -> void:
	var frame := floori(age * FPS)
	if frame >= BLAST_FRAMES:
		return
	var cell := Vector2(frame % 5, floorf(frame / 5.0))
	var origin := door - Vector2(0, 65)
	var tile := blast.get_width() / 5.0
	draw_texture_rect_region(blast, Rect2(origin - Vector2(186, 364), Vector2(372, 448)),
			Rect2(cell * tile, Vector2.ONE * tile))
	# Scatter small cinders above the doorway.
	for i in 17:
		var t := age / (0.32 + (i % 5) * 0.063)
		if t >= 1.0:
			continue
		var ray := Vector2.LEFT.rotated(0.25 + i * 0.165)
		var speed := 210 + (i * 53) % 130
		var tip := origin + ray * speed * t + Vector2.UP * t * (165 - 140 * t)
		var radius := (7.0 + i % 3) * (1.0 - t)
		draw_rect(Rect2(tip, Vector2.ONE * radius), Color("441609"))
		draw_rect(Rect2(tip, Vector2.ONE * radius * 0.65), GOLD)


func _kick_burst(progress: float) -> void:
	var hit := KICK_POINT + Vector2(_fox_shift(), 0)
	var strength := 1.0 - progress
	var ink := Color("331d32", strength)
	var gold := Color("ffad35", strength)
	var light := Color("fffad6", strength)
	for i in 12:
		var ray := Vector2.RIGHT.rotated(i * TAU / 12 + 0.16)
		var start := hit + ray * (8 + progress * 103)
		var side := ray.orthogonal() * strength
		var tip := hit + ray * (progress * 64 + (112 if i % 2 else 70))
		draw_colored_polygon(PackedVector2Array([start - side * 13, start + side * 13, tip]), ink)
		draw_colored_polygon(PackedVector2Array([start - side * 9, start + side * 9, tip - ray * 8]), gold if i % 2 else light)
	draw_arc(hit, 26 + progress * 94, 0, TAU, 40, light, 4 * strength, true)
	draw_circle(hit, 24 * strength, gold)
	draw_circle(hit, 17 * strength, light)


func _draw_part(part: Array, dx := 0.0) -> void:
	var src := Rect2(part[0], part[1], part[2], part[3])
	var dest := Rect2(Vector2(part[4] + dx, part[5]), src.size)
	draw_texture_rect_region(combat, dest, src, Color(1, 1, 1, part[6] / 255.0))


func _run_in(age: float) -> void:
	var remaining := RUN - ENTER - age
	var dx := -7.0 * (remaining - 6.0) if remaining >= 12.0 else -7.0 * remaining * remaining / 24.0
	# From outside a wider screen it has farther to go in the same time.
	var shift := _fox_shift()
	_draw_stride(_intro - ENTER, dx * (RUN_IN + _side + shift) / RUN_IN + shift)


func _draw_stride(frame: int, dx: float) -> void:
	# The first 20 poses contain one full stride. Draw only the fox and its shadow.
	var pose: Array = POSES[frame % STRIDE]
	_draw_part(pose[0], dx)
	_draw_part(pose[-1], dx)


func _draw_loading() -> void:
	draw_rect(Rect2(-_side, 640, WIDTH + _side * 2.0, 80), Color("14151e"))
	draw_rect(Rect2(-_side, 640, WIDTH + _side * 2.0, 2), Color("674534"))
	var fill := 1120.0 * _shown
	draw_rect(Rect2(80, 692, 1120, 5), Color("49404a"))
	draw_rect(Rect2(80, 692, fill, 5), GOLD)
	var tip := Vector2(80 + fill, 694.5)
	var x := Vector2(7, 0)
	var y := Vector2(0, 7)
	draw_colored_polygon(PackedVector2Array([tip - x, tip - y, tip + x, tip + y]), PAPER)
	draw_string(FONT, Vector2(80, 678), status.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, PAPER)
	draw_string(FONT, Vector2(1080, 678), "%d%%" % floori(_shown * 100.0),
			HORIZONTAL_ALIGNMENT_RIGHT, 120, 19, GOLD)


func _pose(index: int, pivot: Vector2, clip_bottom := 640.0) -> void:
	var part: Array = INTRO[index]
	var pos := pivot + Vector2(part[4], part[5])
	var extent := Vector2(part[2], minf(part[3], clip_bottom - pos.y))
	if extent.y > 0:
		draw_texture_rect_region(arrival, Rect2(pos, extent), Rect2(Vector2(part[0], part[1]), extent))


func _logo(f: float) -> void:
	if f >= 0 and f < 30:
		var rise := smoothstep(0, 9, f) * (1.0 - smoothstep(20, 30, f))
		var face := roundi(7 + 3 * sin(f * 0.28))
		_pose(face, Vector2(640, 333 - rise * 123), 232)
	draw_texture(logo, Vector2(240, 60), Color(1, 1, 1, 1.0 - smoothstep(ENTER, ENTER + 16, f)))


func _screen_peeks(f: float, unit: float) -> void:
	var anchor: Vector2
	var angle: float
	var zoom: float
	if f >= 32 and f < 54:
		var left := smoothstep(32, 40, f) * (1.0 - smoothstep(46, 54, f))
		anchor = Vector2(-220 * unit * (1.0 - left), size.y * 0.24)
		angle = lerpf(1.52, 1.19, left)
		zoom = lerpf(0.25, 0.36, left) * unit
	elif f >= 56 and f < 78:
		var right := smoothstep(56, 63, f) * (1.0 - smoothstep(70, 78, f))
		anchor = Vector2(size.x + 310 * unit * (1.0 - right), size.y * 0.67)
		angle = lerpf(-1.54, -1.28, right)
		zoom = lerpf(0.33, 0.53, right) * unit
	elif f >= 80 and f < ENTER:
		# Lift an already full-size face from below the window.
		var rise := smoothstep(80, 93, f) * (1.0 - smoothstep(104, ENTER, f))
		zoom = 1.17 * unit
		anchor = Vector2(size.x * 0.53, size.y + 590 * zoom * (1.0 - rise))
		angle = 0.0
	else:
		return
	if zoom <= 0.0:
		return
	draw_set_transform(anchor, angle, Vector2.ONE * zoom)
	draw_texture(closeup, Vector2(-368, -546))
