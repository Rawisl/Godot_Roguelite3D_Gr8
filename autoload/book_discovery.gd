extends Node
## Discoveries belong to the active save profile and survive the end of a run.
signal changed

## Test cheat: every page reads as known. Never saved.
var reveal_all := false:
	set(value):
		reveal_all = value
		changed.emit()

## Always available, including for profiles created before the encyclopedia existed.
const STARTING_PAGES := [
	"encyclopedia.tien_te/summary.row.gold",
	"encyclopedia.tien_te/encyclopedia.xp",
	"encyclopedia.tien_te/summary.row.prestige",
	"encyclopedia.tien_te/menu.meta_shop",
	"panel.weapon.title/weapon.sword_base.name",
]
## Known once the build tutorial is done; every run starts with them, so they are never unread.
const STARTER_TOWERS := ["controls.group.build/tower.arrow", "controls.group.build/tower.cannon"]
const INDEX := preload("res://ui/screens/encyclopedia_index.gd").INDEX

func _build_tutorial_done() -> bool:
	return SaveManager.get_section(SaveManager.FLAGS).get("tutorial_done", false)

func _is_given(key: String) -> bool:
	return key in STARTING_PAGES or (key in STARTER_TOWERS and _build_tutorial_done())

## Old saves can hold keys the index no longer has; they never count.
func _counts(key: String) -> bool:
	var parts := key.split("/", true, 1)
	if parts.size() != 2 or not INDEX.has(parts[0]) or (parts[1] != parts[0] and not parts[1] in INDEX[parts[0]]):
		return false
	return not _is_given(key) and (not key.begins_with("controls.group.build/") or _build_tutorial_done())

func known(group: String, entry: String) -> bool:
	if reveal_all:
		return true
	if group == "controls.group.build" and not _build_tutorial_done():
		return false
	var key := group + "/" + entry
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	return _is_given(key) or profile.get("book_discoveries", {}).has(key)

func record(group: String, entry: String) -> void:
	if not INDEX.has(group) or (entry != group and not entry in INDEX[group]):
		return
	if group == "controls.group.build" and not _build_tutorial_done():
		return
	if not SaveManager.can_write or known(group, entry):
		return
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	if not profile.has("book_discoveries"):
		profile["book_discoveries"] = {}
	profile["book_discoveries"][group + "/" + entry] = false
	SaveManager.request_save()
	changed.emit()

func discovered_count() -> int:
	var pages: Dictionary = SaveManager.get_section(SaveManager.PROFILE).get("book_discoveries", {})
	var total := STARTING_PAGES.size() + (STARTER_TOWERS.size() if _build_tutorial_done() else 0)
	for key in pages:
		if _counts(str(key)):
			total += 1
	return total

func unread_count() -> int:
	var pages: Dictionary = SaveManager.get_section(SaveManager.PROFILE).get("book_discoveries", {})
	var unread := 0
	for key in pages:
		if _counts(str(key)) and pages[key] == false:
			unread += 1
	return unread

func mark_read(group: String, entry: String) -> void:
	# The reveal cheat is a preview: reading a page there leaves the save as it was.
	if reveal_all or not SaveManager.can_write:
		return
	var pages: Dictionary = SaveManager.get_section(SaveManager.PROFILE).get("book_discoveries", {})
	var key := group + "/" + entry
	if pages.get(key, true) == false:
		pages[key] = true
		SaveManager.request_save()
		changed.emit()

func currency(key: String) -> void:
	record("encyclopedia.tien_te", key)

func world(key: String) -> void:
	record(key, key)

func weapon(id: StringName) -> void:
	if id != &"":
		record("panel.weapon.title", "weapon.%s.name" % id)

func skill(id: StringName) -> void:
	if id != &"":
		record("encyclopedia.ky_nang", "skill.%s.name" % id)

func _on_enemy_spawned(unit: Variant) -> void:
	if not unit is Enemy or unit.data == null:
		return
	record("encyclopedia.quan_dich", "enemy.%s" % unit.data.id)
	# The combat lesson turns its whole second wave elite; that is a drill, not a meeting.
	if unit.get("is_elite") == true and not _in_tutorial():
		world("encyclopedia.quai_tinh_anh")


func _in_tutorial() -> bool:
	var run_state := get_tree().get_first_node_in_group(&"run_state") as RunState if is_inside_tree() else null
	return run_state != null and run_state.is_tutorial


func _ready() -> void:
	EventBus.tutorial_completed.connect(changed.emit)
	EventBus.tower_built.connect(func(_slot, type):
		var id := str(type).to_lower()
		record("controls.group.build", "tower." + id))
	EventBus.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.boss_intro_started.connect(func(id, _wave):
		record("hud.offscreen.boss", "enemy.%s" % id))
	EventBus.gold_changed.connect(func(value):
		if value > 0: currency("summary.row.gold"))
	EventBus.mithril_changed.connect(func(value, _delta):
		if value > 0: currency("hud.mithril"))
	EventBus.xp_gained.connect(func(value, _source):
		if value > 0: currency("encyclopedia.xp"))
	EventBus.prestige_pending_changed.connect(func(value):
		if value > 0: currency("encyclopedia.uy_tin"))
	EventBus.prestige_balance_changed.connect(func(value):
		if value > 0: currency("summary.row.prestige"))
	EventBus.weapon_gained.connect(weapon)
	EventBus.weapon_equipped.connect(weapon)
	EventBus.reward_picked.connect(func(id, _kind, level):
		if level > 0: skill(id))
	EventBus.skill_granted.connect(func(id, _kind, _level, _slot): skill(id))
	EventBus.weather_changed.connect(func(id, _wave):
		if id != &"": world("encyclopedia.thoi_tiet"))
	EventBus.status_effect_changed.connect(func(_kind, _id, _effect, active, _duration):
		if active: world("encyclopedia.debuff"))
	EventBus.wave_preview_ready.connect(func(_wave, _comp, _boss, modifier):
		world("encyclopedia.bo_bai_dot_quai")
		if modifier != &"": world("encyclopedia.modifier_dot"))
