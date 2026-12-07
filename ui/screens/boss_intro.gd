extends Control
## Boss intro card: the boss name and what it is immune to in its first phase. Shown while the
## wave is in BOSS_INTRO. It never takes the mouse, so Pause and the camera pan stay usable.

## Bosses the card can show; the first one stands in until the wave says which boss it is.
@export var bosses: Array[BossData] = []

const BULWARK_SPLASH := preload("res://ui/screens/bulwark_intro/intro.tscn")

const CENTIPEDE_ART := preload("res://ui/screens/bulwark_intro/centipede.png")
const CENTIPEDE_TITLE := preload("res://ui/screens/bulwark_intro/centipede_title.png")

var _splash: Control
var _boss_id := &""

@onready var _name: Label = %BossName
@onready var _immune_row: HBoxContainer = %ImmuneRow
@onready var _immune: Label = %Immune

func _ready() -> void:
	visible = false
	EventBus.boss_intro_started.connect(_on_boss_intro_started)
	EventBus.state_changed.connect(_on_state_changed.unbind(1))
	EventBus.run_started.connect(_reset)
	EventBus.run_ended.connect(_reset.unbind(2))

func _reset() -> void:
	_boss_id = &""
	_on_state_changed(&"")

func _on_boss_intro_started(boss_id: StringName, _wave_index: int) -> void:
	_boss_id = boss_id
	if visible:
		_fill()
		if boss_id in [&"bulwark", &"skeletal_centipede"] and not is_instance_valid(_splash):
			_splash = BULWARK_SPLASH.instantiate()
			if boss_id == &"skeletal_centipede":
				var portrait: Sprite2D = _splash.get_node("Artwork/Bulwark")
				portrait.texture = CENTIPEDE_ART
				portrait.position = Vector2(850, 30)
				portrait.scale = Vector2.ONE * 1140.0 / CENTIPEDE_ART.get_width()
				var title: Sprite2D = _splash.get_node("Artwork/Title")
				title.texture = CENTIPEDE_TITLE
				title.position = Vector2(85, 325)
				title.scale = Vector2.ONE * 760.0 / CENTIPEDE_TITLE.get_width()
			add_child(_splash)
			$Top.hide()
			_splash.play(maxf(GameConfig.boss_intro_duration, 0.01))

func _on_state_changed(new_state: StringName) -> void:
	visible = new_state == &"BOSS_INTRO"
	if not visible:
		if is_instance_valid(_splash):
			_splash.hide()
			_splash.queue_free()
			_splash = null
		$Top.show()
	if visible:
		_fill()

func _fill() -> void:
	var data := BossInfo.find(bosses, _boss_id)
	_name.text = tr(data.display_name_key) if data != null else ""
	var names := BossInfo.immune_text(data, Enums.BossPhase.ARMORED)
	_immune_row.visible = names != ""
	_immune.text = UiFormat.tr_fmt(&"hud.boss.immune", {"types": names})
