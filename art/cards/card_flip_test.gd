extends Control
## Test scene for the card flip: a row of placeholder wave cards that flip one by one, as the wave
## card deck will. Sliders change the angle by hand and the perspective; "Chậm"
## plays everything at a quarter of the speed. Nothing here runs in the game.

const BOSS_ICON := preload("res://art/icons/boss_icon.png")
## Title, count, traits line, kind.
const CARDS := [
	["Grunt", 8, "Cận chiến", FlipCard.Kind.ENEMY],
	["Archer", 5, "Bắn xa", FlipCard.Kind.ENEMY],
	["Brute", 2, "Lao tới", FlipCard.Kind.ENEMY],
	["Bulwark", 1, "Rơi vũ khí khi bị hạ", FlipCard.Kind.BOSS],
	["Linh hoạt", 0, "Quân của wave này chạy nhanh hơn 25%", FlipCard.Kind.CURSE],
]
## Seconds between two cards turning, as in the wave deck plan.
@export var flip_gap := 0.45

var _cards: Array[FlipCard] = []


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Color(0.11, 0.1, 0.12)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", -70)
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	add_child(row)
	for data in CARDS:
		var card := FlipCard.new()
		card.title = data[0]
		card.count = data[1]
		card.traits = data[2]
		card.kind = data[3]
		card.wave = 22
		if card.kind == FlipCard.Kind.BOSS:
			card.portrait = BOSS_ICON
		row.add_child(card)
		_cards.append(card)
	row.position = (get_viewport_rect().size - row.get_combined_minimum_size()) * 0.5
	_build_controls()


func _build_controls() -> void:
	var box := VBoxContainer.new()
	box.position = Vector2(16, 16)
	add_child(box)
	_button(box, "Lật lần lượt", func() -> void:
		for i in _cards.size():
			_cards[i].flip_up(i * flip_gap))
	_button(box, "Úp lại", func() -> void:
		for card in _cards:
			card.flip_down())
	var slow := CheckBox.new()
	slow.text = "Chậm (1/4)"
	slow.toggled.connect(func(on: bool) -> void: Engine.time_scale = 0.25 if on else 1.0)
	box.add_child(slow)
	_slider(box, "Góc", 0.0, 180.0, 180.0, func(v: float) -> void:
		for card in _cards:
			card.angle = v
			card.lift = sin(deg_to_rad(v)))
	_slider(box, "Phối cảnh", 1.2, 6.0, 2.6, func(v: float) -> void:
		for card in _cards:
			card.set_shader_value(&"eye_distance", v))


func _button(box: VBoxContainer, text: String, pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	box.add_child(button)


func _slider(box: VBoxContainer, text: String, low: float, high: float, start: float,
		changed: Callable) -> void:
	var label := Label.new()
	label.text = text
	box.add_child(label)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.1
	slider.value = start
	slider.custom_minimum_size = Vector2(200, 0)
	slider.value_changed.connect(changed)
	box.add_child(slider)
