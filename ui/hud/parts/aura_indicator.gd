extends HBoxContainer
## The Frontline aura badge: shown while the commander is an aura source.

@onready var _aura: Control = %AuraBadge

func _ready() -> void:
	_aura.tooltip_text = UiFormat.tr_fmt(&"hud.aura.tip", {
		"pct": roundi(GameConfig.frontline_aura_dmg_bonus * 100.0),
		"radius": String.num(GameConfig.frontline_aura_radius, 1)})
	_aura.visible = false
	EventBus.aura_changed.connect(func(active: bool) -> void: _aura.visible = active)
	EventBus.run_started.connect(func() -> void: _aura.visible = false)
