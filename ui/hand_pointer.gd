class_name HandPointer
extends TextureRect
## A hand that points at a place and taps toward it: the fingertip rests on point_at, the hand
## comes from below (or from above when the place is low on the screen, then turned over). Used
## where the player must act: the tutorial steps and the menu's first lesson. Ignores the mouse.

const TEXTURE := preload("res://ui/icons/hand_pointer.svg")
## Where the fingertip is in the texture, as a share of its size.
const TIP := Vector2(50.0 / 128.0, 6.0 / 148.0)

## Width of the hand in pixels, how far it taps and how many taps a second.
@export var hand_width := 84.0
@export var tap_distance := 16.0
@export var taps_per_second := 1.4

## The place pointed at, in the parent's coordinates; INF hides the hand.
var point_at := Vector2.INF
## True to come from above, pointing down.
var from_above := false
## Menu row: point left and tap horizontally toward the caption.
var from_right := false


func _ready() -> void:
	texture = TEXTURE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_SCALE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 10


func _process(_delta: float) -> void:
	visible = point_at.is_finite()
	if not visible:
		return
	size = Vector2(hand_width, hand_width * TEXTURE.get_height() / TEXTURE.get_width())
	pivot_offset = size * TIP
	rotation = -PI / 2.0 if from_right else (PI if from_above else 0.0)
	# A tap: a quick push toward the place, then back.
	var phase := fmod(TimeManager.real_time * taps_per_second, 1.0)
	var push := (1.0 - absf(phase * 2.0 - 1.0)) * tap_distance
	var gap := tap_distance - push
	position = point_at - pivot_offset + Vector2.DOWN.rotated(rotation) * gap


func _draw() -> void:
	if from_right:
		draw_arc(size * TIP + Vector2.UP * 3.0, hand_width * 0.14, 0.0, TAU, 32, Color("#ffd456"), 3.0, true)
