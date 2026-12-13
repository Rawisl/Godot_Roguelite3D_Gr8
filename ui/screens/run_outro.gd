class_name RunOutro
extends CanvasLayer
## The last picture of a run that is lost or abandoned, over the frozen battlefield: everything blurs
## into black, and in its own light stands the number of runs played, drawn as in the intro film. It
## goes up by one, its changed digits golden, and the screen goes black for the run summary.

@export var close_seconds := 1.4
@export var number_from := 0.9
@export var number_fade := 0.4
## When the number goes up; it rolls as at the start of the intro film.
@export var count_at := 2.1
@export var count_seconds := 0.25
@export var black_from := 3.9
@export var black_seconds := 0.8
## Light of the number before it goes up, against 1 after.
@export_range(0.0, 1.0) var first_light := 0.5

var time := 0.0
## Runs played before this one, 0 for a new player.
var runs_before := 0

@onready var _screen: ColorRect = %Screen
@onready var _number: LoopNumber = %Number
@onready var _black: ColorRect = %Black


## Ends in black and stays until the battlefield is freed.
func play() -> void:
	for node in get_parent().find_children("*", "CanvasLayer", true, false):
		if node != self:
			(node as CanvasLayer).hide()
	show_at(0.0)
	# One frame first, so the save has counted this run.
	await get_tree().process_frame
	var stats: Dictionary = SaveManager.get_section(SaveManager.PROFILE)["stats"]
	runs_before = maxi(int(stats["total_runs"]) - 1, 0)
	var seconds := black_from + black_seconds
	var tween := create_tween().set_ignore_time_scale(true)
	tween.tween_method(show_at, 0.0, seconds, seconds)
	await tween.finished


## The run is over: nothing pressed now reaches the battlefield.
func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()


func show_at(moment: float) -> void:
	if time < count_at and moment >= count_at:
		EventBus.sfx_requested.emit(&"film_tick", Vector3.ZERO, -1)
		EventBus.sfx_requested.emit(&"film_toll", Vector3.ZERO, -1)
	time = moment
	var counted := smoothstep(count_at, count_at + count_seconds, time)
	_number.before = runs_before
	_number.value = runs_before + counted
	_number.alpha = smoothstep(number_from, number_from + number_fade, time)
	var material := _screen.material as ShaderMaterial
	material.set_shader_parameter(&"closed", smoothstep(0.0, close_seconds, time))
	material.set_shader_parameter(&"light", _number.alpha * lerpf(first_light, 1.0, counted))
	_number.queue_redraw()
	_black.color.a = smoothstep(black_from, black_from + black_seconds, time)
