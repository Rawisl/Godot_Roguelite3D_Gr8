extends Control

const SLOPE := 0.32
const DESIGN := Vector2(1920, 1080)
@onready var artwork: Node2D = $Artwork
@onready var upper: Sprite2D = $Artwork/UpperPanel
@onready var lower: Sprite2D = $Artwork/LowerPanel
@onready var boss: Sprite2D = $Artwork/Bulwark
@onready var ink: Sprite2D = $Artwork/Ink
@onready var title: Sprite2D = $Artwork/Title
var rest: Dictionary = {}
var sequence: Tween

func _ready() -> void:
	for layer in [upper, lower, boss, ink, title]:
		rest[layer] = layer.position
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	artwork.scale = size / DESIGN

func _move(value: float) -> void:
	$Dim.modulate.a = 1.0 - smoothstep(0.0, 0.85, value)
	var drift := DESIGN * Vector2(0.65, -SLOPE)
	var travel := DESIGN * Vector2(0.65, -SLOPE) * value
	upper.position = rest[upper] + travel
	lower.position = rest[lower] - travel
	boss.position = rest[boss] + drift * minf(1, value * 1.45)
	ink.position = rest[ink] - drift * minf(1.2, value * 1.8)
	title.position = rest[title] - drift * minf(1, value * 2.6)

func _glitch(t: float) -> void:
	var strength := sin(PI * t) if t < 1.0 else 0.0
	(boss.material as ShaderMaterial).set_shader_parameter("burst", strength)

func _process(_delta: float) -> void:
	if sequence == null or not sequence.is_valid():
		return
	for reason in TimeManager.REASONS:
		if reason != TimeManager.REASON_BOSS_INTRO and TimeManager.has_pause_reason(reason):
			sequence.pause()
			return
	sequence.play()

func play(duration: float) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_glitch(0.0)
	_move(1.0)
	var reduced: bool = GameState.get_setting(&"reduced_motion", false) == true
	if reduced:
		_move(0.0)
		return
	var slide_in := duration * 0.24
	var slide_out := duration * 0.20
	var burst := minf(0.18, duration * 0.1)
	sequence = create_tween().set_ignore_time_scale(true)
	sequence.finished.connect(func() -> void: sequence = null)
	sequence.tween_method(_move, 1.0, 0.0, slide_in).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sequence.tween_method(_glitch, 0.0, 1.0, burst)
	sequence.tween_interval(duration * 0.98 - slide_in - slide_out - burst)
	sequence.tween_method(_move, 0.0, 1.0, slide_out).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
