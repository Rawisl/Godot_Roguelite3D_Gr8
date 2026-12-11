extends HBoxContainer
## Gold as an icon and a number, at most GameConfig.gold_max, with room for all its digits.

@onready var _value: Label = %Value

func _ready() -> void:
	tooltip_text = tr(&"hud.gold")
	EventBus.gold_changed.connect(_on_gold_changed)

func _on_gold_changed(gold: int) -> void:
	_value.text = str(clampi(gold, 0, GameConfig.gold_max))
