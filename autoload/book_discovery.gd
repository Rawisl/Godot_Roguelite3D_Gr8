extends Node
## Discoveries belong to the active save profile and survive the end of a run.
signal changed

## Always available, including for profiles created before the encyclopedia existed.
const STARTING_PAGES := [
	"encyclopedia.huong_dan_choi/encyclopedia.muc_tieu",
	"encyclopedia.huong_dan_choi/encyclopedia.vong_mot_dot",
	"encyclopedia.huong_dan_choi/encyclopedia.hai_che_do_chi_huy",
	"encyclopedia.huong_dan_choi/panel.build.title",
	"encyclopedia.huong_dan_choi/encyclopedia.bang_phim",
	"encyclopedia.huong_dan_choi/hud.hazard.title",
	"encyclopedia.huong_dan_choi/encyclopedia.boss_va_cuong_no",
	"encyclopedia.huong_dan_choi/encyclopedia.loai_sat_thuong",
	"encyclopedia.tien_te/summary.row.gold",
	"encyclopedia.tien_te/encyclopedia.xp",
	"encyclopedia.tien_te/summary.row.prestige",
	"encyclopedia.tien_te/menu.meta_shop",
	"panel.weapon.title/weapon.sword_base.name",
]

func _build_tutorial_done() -> bool:
	return SaveManager.get_section(SaveManager.FLAGS).get("tutorial_done", false)

func _unlock_starter_towers() -> void:
	if _build_tutorial_done():
		record("controls.group.build", "tower.arrow")
		record("controls.group.build", "tower.cannon")

func known(group: String, entry: String) -> bool:
	if group == "controls.group.build" and not _build_tutorial_done():
		return false
	var key := group + "/" + entry
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	return key in STARTING_PAGES or profile.get("book_discoveries", {}).has(key)

func record(group: String, entry: String) -> void:
	var index: Dictionary = preload("res://ui/screens/encyclopedia_index.gd").INDEX
	if not index.has(group) or (entry != group and not entry in index[group]):
		return
	if group == "controls.group.build" and not _build_tutorial_done():
		return
	if not SaveManager.can_write or known(group, entry):
		return
	var profile := SaveManager.get_section(SaveManager.PROFILE)
	if not profile.has("book_discoveries"):
		profile["book_discoveries"] = {}
	profile["book_discoveries"][group + "/" + entry] = false
	SaveManager.save()
	changed.emit()

func discovered_count() -> int:
	var pages: Dictionary = SaveManager.get_section(SaveManager.PROFILE).get("book_discoveries", {})
	var total := STARTING_PAGES.size()
	for key in pages:
		if (not str(key).begins_with("controls.group.build/") or _build_tutorial_done()) and key not in STARTING_PAGES:
			total += 1
	return total

func unread_count() -> int:
	var pages: Dictionary = SaveManager.get_section(SaveManager.PROFILE).get("book_discoveries", {})
	var unread := 0
	for key in pages:
		if (not str(key).begins_with("controls.group.build/") or _build_tutorial_done()) and key not in STARTING_PAGES and pages[key] == false:
			unread += 1
	return unread

func mark_read(group: String, entry: String) -> void:
	var pages: Dictionary = SaveManager.get_section(SaveManager.PROFILE).get("book_discoveries", {})
	var key := group + "/" + entry
	if pages.get(key, true) == false:
		pages[key] = true
		SaveManager.save()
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

func _ready() -> void:
	EventBus.tutorial_completed.connect(_unlock_starter_towers)
	SaveManager.save_loaded.connect(_unlock_starter_towers)
	_unlock_starter_towers()
	EventBus.tower_built.connect(func(_slot, type):
		var id := str(type).to_lower()
		record("controls.group.build", "skill.heal_station.name" if id == "heal_station" else "tower." + id))
	EventBus.enemy_spawned.connect(func(unit):
		if unit is Enemy and unit.data != null:
			record("encyclopedia.quan_dich", "enemy.%s" % unit.data.id))
	EventBus.boss_intro_started.connect(func(id, _wave):
		record("hud.offscreen.boss", "enemy.%s" % id))
	EventBus.gold_changed.connect(func(value):
		if value > 0: currency("summary.row.gold"))
	EventBus.mithril_changed.connect(func(value, _delta):
		if value > 0: currency("Mithril"))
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
	EventBus.status_effect_changed.connect(func(_kind, _id, _effect, active):
		if active: world("encyclopedia.debuff"))
	EventBus.wave_preview_ready.connect(func(_wave, _comp, _boss, modifier):
		world("encyclopedia.bo_bai_dot_quai")
		if modifier != &"": world("encyclopedia.modifier_dot"))
