extends Control
## Boss intro card: the boss name and the damage types it resists. Shown while the
## wave is in BOSS_INTRO. It never takes the mouse, so Pause and the camera pan stay usable.

## Bosses the card can show; the first one stands in until the wave says which boss it is.
@export var bosses: Array[BossData] = []

# Loaded when a boss first shows, not with the HUD: the splash's full-screen art is tens of MB,
# too much to hold from the start of a run in a phone browser.
const BULWARK_SPLASH := "res://ui/screens/bulwark_intro/intro.tscn"

const CENTIPEDE_ART := "res://ui/screens/bulwark_intro/centipede.png"
const CENTIPEDE_TITLE := "res://ui/screens/bulwark_intro/centipede_title.png"
const NECROMANCER_ART := "res://ui/screens/bulwark_intro/necromancer.png"
const NECROMANCER_TITLE := "res://ui/screens/bulwark_intro/necromancer_title.png"
## The Necromancer stands larger and higher: its staff reaches over the red band at the top.
const NECROMANCER_AT := Vector2(745, -92)
const NECROMANCER_WIDTH := 1290.0
## The cave's bosses: rendered whole by tools/cave/boss_splash.tscn, lettering by name.
const CAVE_ART := "res://ui/screens/bulwark_intro/cave/%s.png"
const CAVE_TITLE := "res://ui/screens/bulwark_intro/cave/%s_title.png"
const CAVE_BOSSES: Array[StringName] = [&"ice_golem", &"cave_jailer", &"cave_shield", &"cave_priest",
		&"cave_crystal", &"cave_abyss"]
const CAVE_AT := Vector2(800, -40)
const CAVE_WIDTH := 1180.0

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
		if (boss_id in [&"bulwark", &"skeletal_centipede", &"necromancer"] or boss_id in CAVE_BOSSES) \
				and not is_instance_valid(_splash):
			_splash = (load(BULWARK_SPLASH) as PackedScene).instantiate()
			add_child(_splash)
			var art := splash_art(boss_id)
			if boss_id == &"necromancer":
				_splash.use_centipede_art(load(art[0]), load(art[1]), NECROMANCER_AT, NECROMANCER_WIDTH)
			elif boss_id in CAVE_BOSSES:
				_splash.use_centipede_art(load(art[0]), load(art[1]), CAVE_AT, CAVE_WIDTH)
			elif art.size() == 2:
				_splash.use_centipede_art(load(art[0]), load(art[1]))
			%Top.hide()
			_splash.play(maxf(GameConfig.boss_intro_duration, 0.01))

## Paths of the portrait and title lettering the splash swaps in for a boss, loaded when it shows;
## empty keeps the Bulwark's own.
static func splash_art(boss_id: StringName) -> PackedStringArray:
	match boss_id:
		&"skeletal_centipede":
			return PackedStringArray([CENTIPEDE_ART, CENTIPEDE_TITLE])
		&"necromancer":
			return PackedStringArray([NECROMANCER_ART, NECROMANCER_TITLE])
	if boss_id in CAVE_BOSSES:
		return PackedStringArray([CAVE_ART % boss_id, CAVE_TITLE % boss_id])
	return PackedStringArray()

func _on_state_changed(new_state: StringName) -> void:
	visible = new_state == &"BOSS_INTRO"
	if not visible:
		if is_instance_valid(_splash):
			_splash.hide()
			_splash.queue_free()
			_splash = null
		%Top.show()
	if visible:
		_fill()

func _fill() -> void:
	var data := BossInfo.find(bosses, _boss_id)
	_name.text = tr(data.display_name_key) if data != null else ""
	var names := BossInfo.resist_text(data)
	_immune_row.visible = names != ""
	_immune.text = UiFormat.tr_fmt(&"hud.boss.resist", {"types": names})
