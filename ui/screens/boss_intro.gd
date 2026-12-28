extends Control
## Boss intro card, for a boss whose entrance is not staged (entities/enemy/cutscene/boss_entrance.gd): the boss name and the damage types it resists. Shown while the
## wave is in BOSS_INTRO. It never takes the mouse, so Pause and the camera pan stay usable.

## Bosses the card can show; the first one stands in until the wave says which boss it is.
@export var bosses: Array[BossData] = []

# Loaded when a boss first shows, not with the HUD: the splash's full-screen art is tens of MB,
# too much to hold from the start of a run in a phone browser.
const BULWARK_SPLASH := "res://ui/screens/bulwark_intro/intro.tscn"

## The campaign's bosses, by look (BossLooks): rendered by tools/boss_looks/pictures.tscn, lettering by
## finish_pictures.py. The Necromancer keeps his comic art.
const LOOK_ART := "res://ui/screens/bulwark_intro/looks/%s.png"
const LOOK_TITLE := "res://ui/screens/bulwark_intro/looks/%s_title.png"
const LOOK_AT := Vector2(790, -30)
const LOOK_WIDTH := 1180.0
const NECROMANCER_ART := "res://ui/screens/bulwark_intro/necromancer.png"
## The Necromancer stands larger and higher: its staff reaches over the red band at the top.
const NECROMANCER_AT := Vector2(745, -92)
const NECROMANCER_WIDTH := 1290.0
## The cave's bosses (CaveBossData): rendered whole by tools/cave/boss_splash.tscn, lettering by id.
const CAVE_ART := "res://ui/screens/bulwark_intro/cave/%s.png"
const CAVE_TITLE := "res://ui/screens/bulwark_intro/cave/%s_title.png"
## The dark point's bosses have only their lettering, for their entrance (tools/boss_looks/demon_titles.py).
const DEMON_TITLE := "res://ui/screens/bulwark_intro/demon/%s_title.png"
const CAVE_AT := Vector2(800, -40)
const CAVE_WIDTH := 1180.0

var _splash: Control
var _boss_id := &""
var _wave := 0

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

func _on_boss_intro_started(boss_id: StringName, wave_index: int) -> void:
	_boss_id = boss_id
	_wave = wave_index
	if visible:
		_fill()
		# The boss is put on the map after this signal, in the same frame, and its entrance starts then.
		_show_splash.call_deferred(boss_id, wave_index)

func _show_splash(boss_id: StringName, wave_index: int) -> void:
	if visible and boss_id == _boss_id:
		if _is_staged():
			%Top.hide()
			return
		# Every boss has its splash, with its own art swapped in; one without art yet keeps the name card.
		if splash_art(boss_id, wave_index).is_empty() and boss_id != &"bulwark":
			return
		if BossData.is_boss_id(boss_id) and not is_instance_valid(_splash):
			_splash = (load(BULWARK_SPLASH) as PackedScene).instantiate()
			add_child(_splash)
			var art := splash_art(boss_id, wave_index)
			if boss_id == &"necromancer":
				_splash.use_centipede_art(load(art[0]), load(art[1]), NECROMANCER_AT, NECROMANCER_WIDTH)
			elif _is_cave_boss(boss_id):
				_splash.use_centipede_art(load(art[0]), load(art[1]), CAVE_AT, CAVE_WIDTH)
			elif art.size() == 2:
				_splash.use_centipede_art(load(art[0]), load(art[1]), LOOK_AT, LOOK_WIDTH)
			%Top.hide()
			_splash.play(maxf(GameConfig.boss_intro_duration, 0.01))

func _is_staged() -> bool:
	var stage := get_tree().get_first_node_in_group(&"boss_entrance_stage")
	return stage != null and stage.get(&"playing") == true

## Paths of the portrait and title lettering the splash swaps in for a boss, loaded when it shows;
## empty keeps what the splash has.
static func splash_art(boss_id: StringName, wave := 0) -> PackedStringArray:
	var look := BossLooks.of(boss_id, wave)
	if look != &"":
		return PackedStringArray([NECROMANCER_ART if boss_id == &"necromancer" else LOOK_ART % look, LOOK_TITLE % look])
	if _is_cave_boss(boss_id):
		return PackedStringArray([CAVE_ART % boss_id, CAVE_TITLE % boss_id])
	return PackedStringArray()

## Path of a boss's lettering alone, empty for one that has none.
static func title_art(boss_id: StringName, wave := 0) -> String:
	if DemonScene.has(boss_id):
		return DEMON_TITLE % boss_id
	var art := splash_art(boss_id, wave)
	return art[1] if art.size() == 2 else ""

static func _is_cave_boss(boss_id: StringName) -> bool:
	return BossData.find(boss_id) is CaveBossData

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
	_name.text = tr(BossLooks.name_key(data, _wave))
	var names := BossInfo.resist_text(data)
	_immune_row.visible = names != ""
	_immune.text = UiFormat.tr_fmt(&"hud.boss.resist", {"types": names})
