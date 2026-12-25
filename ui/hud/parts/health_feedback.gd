extends RefCounted
## One target's feedback, independent of which pooled bar currently displays it.

const HOLD := 0.24
const SHAKE_TIME := 0.15
const HEAL_TIME := 0.46
var started := -INF
var before := 0.0
var after := 0.0
var duration := 0.0
var healing := false

func play(old_ratio: float, new_ratio: float, drain := 0.36) -> void:
	if is_equal_approx(old_ratio, new_ratio):
		return
	var now := TimeManager.pausable_real_time
	var previous := edge(now)
	healing = new_ratio > old_ratio
	before = old_ratio if healing else maxf(old_ratio, previous)
	after = new_ratio
	started = now
	duration = HEAL_TIME if healing else HOLD + drain

func edge(now: float) -> float:
	var age := now - started
	if age < 0.0 or age >= duration:
		return 0.0
	var hold := 0.0 if healing else HOLD
	var t := clampf((age - hold) / (duration - hold), 0.0, 1.0)
	return lerpf(before, after, t * (2.0 - t))

func offset(now: float, pixels: float) -> Vector2:
	var t := (now - started) / SHAKE_TIME
	if healing or t < 0.0 or t >= 1.0:
		return Vector2.ZERO
	return Vector2(0.35, -1.0) * pixels * cos(t * TAU * 1.5) * (1.0 - t)

func paint(canvas: Control, now: float, join_fill := false) -> void:
	var age := now - started
	if age < 0.0 or age >= duration:
		return
	var moving := edge(now)
	var color := Color("57efa4") if healing else Color("ffca64")
	var width := canvas.size.x
	var start := minf(moving, after) * width
	var length := absf(moving - after) * width
	if length > 0.1:
		if join_fill:
			# ProgressBar rounds its fill to pixels. Overlap the seam at fractional HUD scales.
			var end := start + length
			start = maxf(0.0, floorf(start) - 1.0)
			length = end - start
		canvas.draw_rect(Rect2(start, 0, length, canvas.size.y), color)
	# A short glint makes even a subpixel HP loss readable on a boss.
	var t := minf(age / HEAL_TIME, 1.0)
	var span := minf(after * width, minf(96.0, width * 0.32))
	var head := after * width - span * (1.0 - t if healing else t)
	if join_fill and not healing:
		head = after * width
	var radius := minf(15.0, width * 0.07)
	var left := maxf(0, head - radius)
	var right := minf(after * width, head + radius)
	if right > left and t < 1.0:
		color.a = 0.82 * (1.0 - t)
		canvas.draw_rect(Rect2(left, 0, right - left, canvas.size.y), color)

static func overlay(parent: Control) -> Control:
	var canvas := Control.new()
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return canvas

static func enabled() -> bool:
	return not bool(GameState.get_setting(&"reduced_motion", false)) and not bool(GameState.get_setting(&"reduce_flash", false))
