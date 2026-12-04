extends VBoxContainer
## Typeset the pinned sheet with live controls so text wraps and tables can scroll.
signal view_requested(index: int)

const FACE := preload("res://ui/theme/fonts/castle_serif_vi.tres")
const DRAG_SCROLL := preload("res://ui/screens/drag_scroll.gd")
const INK := Color("#382318")
const RED := Color("#772e23")
const OCHRE := Color("#ceb083")
const DARK := Color("#684b36")
const PALE := Color("#fff0d4")
## Reading fonts for the sheet; the small-caps FACE stays for the sheet title.
const BODY := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
const HEAD := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
const PAPER := Color("#ead4b0")
const PAPER_DARK := Color("#e1c699")
## Model shots taken in tools/showcase, one file per unit, building tier or weapon.
const PICTURE := "res://contents/assets/encyclopedia/%s.png"
const CURRENCY_IDS := {"summary.row.gold": "gold", "hud.mithril": "mithril", "encyclopedia.uy_tin": "reputation",
	"summary.row.prestige": "prestige", "encyclopedia.xp": "xp", "menu.meta_shop": "shop"}
const CURRENCY_ICONS := {"gold": "res://art/icons/gold_icon.png", "mithril": "res://art/icons/mithril_icon.png"}
const GUIDE_IDS := {"encyclopedia.muc_tieu": "goal", "encyclopedia.vong_mot_dot": "wave",
	"encyclopedia.hai_che_do_chi_huy": "modes", "panel.build.title": "build", "hud.hazard.title": "hazard",
	"encyclopedia.boss_va_cuong_no": "boss", "encyclopedia.loai_sat_thuong": "damage", "encyclopedia.bang_phim": "keys"}
## Pages without entries: their blocks, read from bestiary.world.<page>.<block>.title and .text.
const WORLD := {
	"encyclopedia.thoi_tiet": ["weather", ["intro", "rain", "fog", "sandstorm", "blood_moon", "note"]],
	"encyclopedia.modifier_dot": ["curse", ["intro", "swift", "armored", "note"]],
	"encyclopedia.debuff": ["status", ["intro", "slow", "stun", "tower_slow"]],
	"encyclopedia.bo_bai_dot_quai": ["deck", ["cards", "boss", "spawn", "curse", "old"]],
}
const WORLD_ICONS := {"curse.swift": "res://art/icons/curse_swift_icon.png", "curse.armored": "res://art/icons/curse_armored_icon.png"}
const SKILL_MERGE := ["skill.whirlwind.name", "skill.sword_wave.name", "skill.blade_tempest.name"]
## Weapon params stored as fractions that the pages show as percents; every other param shows as is.
const PERCENT_PARAMS: Array[StringName] = [&"burn_total_pct", &"chain_damage_pct", &"frost_slow_pct",
	&"rampage_hp_hi", &"rampage_hp_mid", &"rampage_hp_lo", &"rampage_bonus_hi", &"rampage_bonus_mid", &"rampage_bonus_lo"]
## Tutorial titles in reading order; one indicator per page. Accepts translation keys or text.
@export var tutorial_pages: Array[String] = ["controls.group.play", "controls.group.camera",
	"controls.group.character", "controls.group.build", "controls.group.other"]

@export var guide_pages: Dictionary[String, Array] = {
	"encyclopedia.vong_mot_dot": ["bestiary.page.clock","hud.state.prep","bestiary.page.reward","bestiary.page.deck"],
	"encyclopedia.hai_che_do_chi_huy": ["hud.mode.frontline","hud.mode.commander"],
	"encyclopedia.boss_va_cuong_no": ["encyclopedia.giap","encyclopedia.choang","encyclopedia.loi","encyclopedia.cuong_no"],
	"encyclopedia.loai_sat_thuong": ["damage.pierce","damage.blast","damage.slash","damage.magic","damage.trap","damage.true"],
}
var category := ""
var entry := ""
var view_index := 0
var face := FACE.duplicate() as FontVariation

func _ready() -> void:
	face.variation_embolden = 0.45

func populate(group: String, page: String) -> void:
	category = group
	entry = page
	view_index = 0
	_render()

func _render() -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	if entry.is_empty():
		return
	if not BookDiscovery.known(category, entry):
		_label(self,"???",52,INK,true)
		_unknown_page()
		return
	if category == "encyclopedia.huong_dan_choi":
		_tutorial()
		return
	_label(self, category if category != entry else "encyclopedia.bach_khoa_toan_thu", 26, RED, true)
	_label(self, entry, 52, INK, true)
	add_child(HSeparator.new())
	match category:
		"encyclopedia.tien_te": _currency()
		"controls.group.build": _tower()
		"encyclopedia.quan_dich": _enemy()
		"hud.offscreen.boss": _boss()
		"encyclopedia.ky_nang": _skill()
		"panel.weapon.title": _weapon()
		_: _world()

## A label in the heading font; `title` switches to the small-caps face of the sheet title.
func _label(parent: Control, caption: String, px := 29, color := INK, title := false) -> Label:
	var label := Label.new()
	label.text = tr(caption)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_theme_font_override("font", face if title else HEAD)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",(3 if color == PALE else 1) if title else 0)
	parent.add_child(label)
	return label

func _grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",4)
	parent.add_child(grid)
	return grid

func _cell(parent: Control, caption: String, fill: Color, light := false, px := 26) -> Label:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.content_margin_left = 9
	box.content_margin_right = 9
	box.content_margin_top = 5
	box.content_margin_bottom = 6
	box.border_width_bottom = 2
	box.border_color = Color("#a3835d")
	var label := _label(parent,caption,px,PALE if light else INK)
	label.size_flags_vertical = SIZE_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_stylebox_override("normal",box)
	return label

func _badge(caption: String, color: Color) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var badge := _cell(row,caption,color,true,22)
	badge.size_flags_horizontal = SIZE_SHRINK_BEGIN
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF

func tutorial_titles() -> Array:
	return tutorial_pages if entry == "encyclopedia.bang_phim" else guide_pages.get(entry, [entry])

func _tutorial() -> void:
	var titles := tutorial_titles()
	if titles.is_empty():
		_label(self, entry, 48, INK, true)
		return
	_label(self, titles[view_index], 48, INK, true)
	var row := HBoxContainer.new()
	row.name = "TutorialCarousel"
	row.add_theme_constant_override("separation", 22)
	add_child(row)
	if titles.size() > 1:
		_tutorial_button(row, "‹", posmod(view_index - 1, titles.size()), false)
	var image := _cell(row, "encyclopedia.minh_hoa", OCHRE)
	image.custom_minimum_size.y = 275
	image.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if titles.size() > 1:
		_tutorial_button(row, "›", (view_index + 1) % titles.size(), false)
	var dots := HBoxContainer.new()
	dots.name = "TutorialDots"
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(dots)
	for i in titles.size():
		_tutorial_button(dots, "●" if i == view_index else "○", i, true)
	var description := DRAG_SCROLL.new()
	description.name = "TutorialDescription"
	description.size_flags_vertical = SIZE_EXPAND_FILL
	description.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	description.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(description)
	var page := _section(description, "")
	page.add_theme_constant_override("separation", 12)
	_text(page, _fmt("bestiary.guide.%s.%d" % [GUIDE_IDS.get(entry, ""), view_index + 1]))

func _tutorial_button(parent: Control, glyph: String, destination: int, dot: bool) -> void:
	var button := Button.new()
	button.text = glyph
	button.flat = true
	button.set_meta("view", destination)
	button.tooltip_text = tr(tutorial_titles()[destination])
	button.accessibility_name = button.tooltip_text
	button.custom_minimum_size.x = 40 if dot else 58
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	button.add_theme_color_override("font_color", RED if dot and destination == view_index else INK)
	button.add_theme_font_size_override("font_size", 27 if dot else 46)
	button.toggle_mode = dot
	button.button_pressed = dot and destination == view_index
	parent.add_child(button)
	button.pressed.connect(func():
		button.set_pressed_no_signal(dot and destination == view_index)
		view_requested.emit(destination)
	)

func _currency() -> void:
	var icon := _texture(CURRENCY_ICONS.get(_entry_id().trim_prefix("currency."), ""))
	if icon != null:
		_lore_block(icon,"encyclopedia.mo_ta",_lore("desc"))
	else:
		_text(_section(self,"encyclopedia.mo_ta"),_lore("desc"))
	if entry == "menu.meta_shop":
		var items := _section(self,"bestiary.currency.shop.items")
		for item in MetaUpgrades.ITEMS:
			var card := _section(items,"",PAPER_DARK)
			_label(card,item.name_key,23,RED)
			var slug := String(item.name_key).trim_prefix("shop.").trim_suffix(".name")
			_text(card,_fmt("bestiary.currency.shop.%s" % slug))
		return
	_text(_section(self,"encyclopedia.pham_vi"),_lore("scope"))
	_text(_section(self,"encyclopedia.kiem_tu_dau"),_lore("sources"),true)
	_text(_section(self,"encyclopedia.cong_dung"),_lore("uses"),true)
	_text(_section(self,"encyclopedia.meo"),_lore("tips"),true)

func _tower() -> void:
	var frames := _grid(self,3)
	for tier in range(1,4):
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		frames.add_child(column)
		_picture(column,_texture(PICTURE % ("building_%s_tier%d" % [_entry_id().trim_prefix("tower."),tier])),Vector2(0,190))
		_label(column,UiFormat.tr_fmt(&"encyclopedia.bac_d",{"tier": tier}),20,DARK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(_section(self,"bestiary.origin"),_lore("lore"))
	_text(_section(self,"encyclopedia.vai_tro"),_lore("role"),true)
	_text(_section(self,"encyclopedia.meo"),_lore("tips"),true)
	_rules_button(_fmt("bestiary.tower.rules"))

func _unknown_page() -> void:
	var shade := _cell(self,"",Color("#b99a71"),true,52)
	shade.custom_minimum_size.y = 210
	shade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if category not in ["encyclopedia.quan_dich", "hud.offscreen.boss"]:
		var picture := TextureRect.new()
		picture.texture = preload("res://ui/icons/unknown_picture.svg")
		picture.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.add_child(picture)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	shade.draw.connect(func():
		var center := shade.size*0.5
		shade.draw_circle(center-Vector2(0,31),40,Color("#221d1a"))
		shade.draw_colored_polygon(PackedVector2Array([center+Vector2(-90,75),center+Vector2(-52,8),center+Vector2(52,8),center+Vector2(90,75)]),Color("#221d1a"))
	)
	var question := _label(shade,"?",52,PALE)
	question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _enemy() -> void:
	if entry == "encyclopedia.chua_gap":
		_unknown_page()
		return
	var data := load("res://data/enemies/%s.tres" % _entry_id()) as EnemyData
	if data == null:
		return
	var unit_trait := _lore("trait")
	if not unit_trait.is_empty():
		_badge(UiFormat.tr_fmt(&"encyclopedia.dac_tinh",{"traits": unit_trait}),DARK)
	_lore_block(_texture(PICTURE % ("enemy_" + _entry_id())))
	var target := _section(self,"encyclopedia.uu_tien_muc_tieu")
	if data.is_charger:
		_text(target,tr("bestiary.target.charger"))
	elif data.is_ranged:
		_text(target,tr("bestiary.target.ranged"))
		_text(target,tr("bestiary.target.ranged_note"))
	else:
		_text(target,tr("bestiary.target.melee"))
		_text(target,tr("bestiary.target.melee_aggro"))
	var notes := _section(self,"encyclopedia.dac_diem")
	_text(notes,UiFormat.tr_fmt(StringName("bestiary.%s.notes" % _entry_id()),{
		"windup": UiFormat.num(data.explode_windup),
		"threshold": roundi(data.invuln_hp_threshold*100.0),
		"duration": UiFormat.num(data.invuln_duration),
		"delay": UiFormat.num(data.revive_delay),
		"mult": UiFormat.num(data.revive_dmg_mult),
	}),true)

func _boss() -> void:
	var data := load("res://data/bosses/%s_boss.tres" % _entry_id()) as BossData
	_label(self,UiFormat.tr_fmt(&"encyclopedia.danh_hieu",{"title": _lore("title")}),30,RED)
	var tabs := _grid(self,3)
	for i in 3:
		var button := Button.new()
		button.text = tr(["encyclopedia.tong_quan","bestiary.attacks","encyclopedia.chien_thuat"][i])
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_override("font",HEAD)
		button.add_theme_font_size_override("font_size",24)
		button.add_theme_constant_override("outline_size",4)
		for state in ["font_color","font_pressed_color","font_focus_color","font_hover_color","font_hover_pressed_color"]:
			button.add_theme_color_override(state,PALE)
		button.add_theme_color_override("font_outline_color",Color.BLACK)
		button.toggle_mode = true
		button.button_pressed = (i == view_index)
		for state in ["normal","hover","pressed","hover_pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color("#68251f") if i == view_index else (Color("#245451") if state == "hover" else Color("#493326"))
			style.set_content_margin_all(6)
			button.add_theme_stylebox_override(state,style)
		button.add_theme_font_size_override("font_size",28 if i == view_index else 24)
		button.add_theme_color_override("font_pressed_color",Color("#fff0ae"))
		tabs.add_child(button)
		button.pressed.connect(func():
			button.set_pressed_no_signal(i == view_index)
			view_requested.emit(i)
		)
	if data == null:
		return
	if view_index == 1:
		_boss_attacks()
		return
	if view_index == 2:
		_boss_tactics()
		return
	var immune := PackedStringArray()
	for type in [Enums.DamageType.PIERCE,Enums.DamageType.BLAST,Enums.DamageType.SLASH,Enums.DamageType.MAGIC,Enums.DamageType.TRAP,Enums.DamageType.TRUE]:
		if data.get_resist(type,Enums.BossPhase.ARMORED) <= 0.0:
			immune.append(tr(_damage_key(type)))
	_badge(UiFormat.tr_fmt(&"encyclopedia.mien_nhiem_pha_giap",{"types": ", ".join(immune)}),DARK)
	_lore_block(_texture(PICTURE % ("enemy_" + _entry_id())))
	_text(_section(self,"encyclopedia.dot_xuat_hien"),_lore("appear"))

## Attacks and tactics tab: one card per attack, then phase two, Enrage and tactics.
func _boss_attacks() -> void:
	var i := 1
	while not _lore("skill_%d.name" % i).is_empty():
		var card := _section(self,"",PAPER_DARK)
		var head := HBoxContainer.new()
		card.add_child(head)
		_label(head,_lore("skill_%d.name" % i),23,RED)
		var unlock := _label(head,_lore("skill_%d.from" % i),20,DARK)
		unlock.autowrap_mode = TextServer.AUTOWRAP_OFF
		unlock.size_flags_horizontal = SIZE_SHRINK_END
		_text(card,_lore("skill_%d.desc" % i))
		i += 1

func _boss_tactics() -> void:
	_text(_section(self,"bestiary.section.phase_two"),_lore("phase_two"),true)
	_text(_section(self,"encyclopedia.cuong_no"),tr("bestiary.boss.enrage"),true)
	_text(_section(self,"encyclopedia.chien_thuat"),_lore("tactics"),true)

func _weapon() -> void:
	var id := _entry_id().trim_prefix("weapon.")
	var data := load("res://data/weapons/%s.tres" % id) as WeaponData
	if data == null:
		return
	_lore_block(_texture(PICTURE % ("weapon_" + id)))
	var values := {"range": roundi(data.range_mult*100.0), "durability": roundi(data.get_param(&"max_durability")),
		"repair": GameConfig.weapon_repair_per_mithril, "swap": UiFormat.num(GameConfig.weapon_swap_cooldown)}
	for key: StringName in data.params:
		var value: float = data.params[key]
		values[String(key)] = roundi(value*100.0) if key in PERCENT_PARAMS else UiFormat.num(value)
	var description := _section(self,"")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",20)
	description.add_child(row)
	var heading := _label(row,tr(&"encyclopedia.mo_ta_hieu_ung"),23,RED)
	heading.size_flags_horizontal = SIZE_SHRINK_BEGIN
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	if data.effect_id == &"none":
		# No effect: plain text, not a red pill.
		_label(row,_lore("effect"),23,DARK)
	else:
		var pill := _cell(row,_lore("effect"),Color("#942b29"),true,23)
		pill.size_flags_horizontal = SIZE_SHRINK_BEGIN
		pill.size_flags_vertical = SIZE_SHRINK_CENTER
		pill.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text(description,_fmt("bestiary.%s.desc" % _entry_id(),values))
	var notes := _lore("notes")
	if not notes.is_empty():
		_text(_section(self,"encyclopedia.dac_diem"),notes,true)
	if data.effect_id == &"none":
		_text(_section(self,"encyclopedia.cach_nhan"),_lore("obtain"))
	else:
		_text(_section(self,"encyclopedia.cach_nhan"),tr("bestiary.weapon.obtain"))
		_text(_section(self,"encyclopedia.do_ben"),_fmt("bestiary.weapon.durability",values),true)

	_rules_button(_fmt("bestiary.weapon.rules",values))

## General rules fold out at the bottom of the page, so opening them never moves the header.
func _rules_button(body: String) -> void:
	var button := Button.new()
	button.name = "RulesToggle"
	button.text = tr("bestiary.section.rules.show")
	button.toggle_mode = true
	button.flat = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font",HEAD)
	button.add_theme_font_size_override("font_size",23)
	for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,RED if state == "font_color" else DARK)
	add_child(button)
	var rules := _section(self,"")
	_text(rules,body,true)
	var panel := rules.get_parent() as Control
	panel.hide()
	button.toggled.connect(func(on: bool) -> void:
		panel.visible = on
		button.text = tr("bestiary.section.rules.hide" if on else "bestiary.section.rules.show"))

func _skill() -> void:
	var data := load("res://data/skills/%s.tres" % _entry_id().trim_prefix("skill.")) as SkillData
	if data == null:
		return
	var kind := "reward.slots.active"
	var tint := Color("#805136")
	var when := "bestiary.skill.when.active"
	if entry == "skill.blade_tempest.name":
		kind = "encyclopedia.ghep"
		tint = Color("#71507b")
		when = "bestiary.skill.when.merge"
	elif data.kind == SkillData.Kind.STAT:
		kind = "reward.kind.stat"
		tint = Color("#506863")
		when = "bestiary.skill.when.stat"
	elif data.kind == SkillData.Kind.PASSIVE:
		kind = "reward.slots.passive"
		tint = Color("#506540")
		when = "bestiary.skill.when.passive"
	if not data.requires_flag.is_empty():
		when = "bestiary.skill.when.heal_station"
	_badge(kind,tint)
	var body := tr(data.description_key)
	if data.kind == SkillData.Kind.ACTIVE:
		body += "\n" + UiFormat.tr_fmt(&"bestiary.skill.damage",{"type": tr(_damage_key(data.damage_type))})
	_lore_block(data.icon,"encyclopedia.mo_ta",body)
	_text(_section(self,"encyclopedia.dieu_kien_xuat_hien"),tr(when))
	_text(_section(self,"encyclopedia.dac_diem"),_lore("notes"),true)
	if entry in SKILL_MERGE:
		var recipe := _section(self,"encyclopedia.cong_thuc_ghep")
		var row := _grid(recipe,5)
		for token: String in [SKILL_MERGE[0],"+",SKILL_MERGE[1],"=",SKILL_MERGE[2]]:
			var part := token in SKILL_MERGE
			var slot := _cell(row,token,DARK if part else OCHRE,part,21)
			slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			slot.size_flags_horizontal = SIZE_EXPAND_FILL if part else SIZE_FILL
			slot.custom_minimum_size.x = 0.0 if part else 36.0
		_text(recipe,tr("bestiary.skill.merge_note"))

## Pages without entries (weather, wave curses, status effects, the wave deck): headed text blocks.
func _world() -> void:
	if not WORLD.has(entry):
		return
	var page: String = WORLD[entry][0]
	var values := _world_values()
	for block: String in WORLD[entry][1]:
		var key := "bestiary.world.%s.%s" % [page,block]
		var title := tr(key + ".title")
		var column := _section(self,"" if title == key + ".title" else title)
		var icon := _texture(WORLD_ICONS.get(page + "." + block, ""))
		if icon != null:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation",12)
			column.add_child(row)
			_picture(row,icon,Vector2(72,72))
			column = VBoxContainer.new()
			column.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(column)
		_text(column,_fmt(key + ".text",values))

## Numbers the world pages quote, read from GameConfig and the weather and curse data.
func _world_values() -> Dictionary:
	var values := {"start": GameConfig.weather_start_wave, "interval": GameConfig.weather_interval,
		"min_wave": GameConfig.curse_min_wave, "chance": roundi(GameConfig.curse_chance*100.0)}
	var rain := load("res://data/weather/rain.tres") as WeatherData
	var fog := load("res://data/weather/fog.tres") as WeatherData
	var sand := load("res://data/weather/sandstorm.tres") as WeatherData
	var moon := load("res://data/weather/blood_moon.tres") as WeatherData
	var swift := load("res://data/waves/curse_swift.tres") as WaveModifierData
	var armored := load("res://data/waves/curse_armored.tres") as WaveModifierData
	# A missing resource leaves its placeholders as they are instead of stopping the page.
	if rain != null:
		values["burn"] = roundi(rain.burn_duration_mult*100.0)
	if fog != null:
		values["range"] = roundi((1.0-fog.tower_range_mult)*100.0)
	if sand != null:
		values["arrow"] = roundi((1.0-sand.arrow_range_mult)*100.0)
		values["slow"] = roundi((1.0-sand.enemy_speed_mult)*100.0)
	if moon != null:
		values["fast"] = roundi((moon.enemy_speed_mult-1.0)*100.0)
		values["damage"] = roundi((moon.enemy_damage_mult-1.0)*100.0)
	if swift != null:
		values["speed"] = roundi((swift.speed_mult-1.0)*100.0)
	if armored != null:
		values["tower"] = roundi((1.0-armored.taken_mult_other)*100.0)
		values["hero"] = roundi((1.0-armored.taken_mult_commander)*100.0)
	return values

## Key of the open entry inside bestiary.*: grunt, tower.arrow, weapon.frost, skill.whirlwind,
## currency.gold. The Heal Station is both a building and a skill, so the group decides.
func _entry_id() -> String:
	if category == "encyclopedia.tien_te":
		return "currency." + CURRENCY_IDS.get(entry, "")
	var id := entry.trim_prefix("enemy.").trim_suffix(".name")
	if category == "controls.group.build":
		id = "tower." + id.get_slice(".",1)
	return id

## Bestiary text of the open entry, bestiary.<id>.<field>, with the shared numbers filled in;
## empty when there is none.
func _lore(field: String) -> String:
	var key := "bestiary.%s.%s" % [_entry_id(),field]
	var text := _fmt(key)
	return "" if text == key else text

## A translation with {named} values filled: the given ones, then the shared GameConfig numbers.
func _fmt(key: String, values := {}) -> String:
	var shared := {
		"last_hit": roundi(GameConfig.tower_last_hit_gold_pct*100.0),
		"sell": roundi(GameConfig.sell_refund_pct*100.0),
		"reclaim": UiFormat.num(GameConfig.reclaim_window),
		"tier2": GameConfig.tower_tier2_level, "tier3": GameConfig.tower_tier3_level,
		"gate2": GameConfig.tower_gate_tier2, "gate3": GameConfig.tower_gate_tier3,
		"boss_mithril": GameConfig.boss_mithril_drop,
		"mithril_basic": UiFormat.num(GameConfig.mithril_drop_pct_basic*100.0),
		"mithril_other": UiFormat.num(GameConfig.mithril_drop_pct_other*100.0),
		"repair": roundi(GameConfig.emg_repair_base_heal_pct*100.0),
		"repair_cooldown": UiFormat.num(GameConfig.emergency_repair_cooldown),
		"charges": GameConfig.emg_repair_charges_max,
		"weapon_repair": GameConfig.weapon_repair_per_mithril,
		"xp_cmd": roundi(GameConfig.xp_commander_pct*100.0),
		"xp_tower": roundi(GameConfig.xp_tower_only_pct*100.0),
		"countdown": UiFormat.num(GameConfig.opening_countdown),
		"clock_extra": UiFormat.num(GameConfig.wave_clock_extra),
	}
	shared.merge(values,true)
	return UiFormat.tr_fmt(StringName(key),shared)

func _damage_key(type: Enums.DamageType) -> String:
	return "damage." + String(Enums.DamageType.keys()[type]).to_lower()

## Paper block with an optional heading; returns the column to fill.
func _section(parent: Control, heading: String, fill := PAPER) -> VBoxContainer:
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 8
	box.content_margin_bottom = 10
	box.border_width_bottom = 2
	box.border_color = Color("#a3835d")
	panel.add_theme_stylebox_override("panel",box)
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",4)
	panel.add_child(column)
	if not heading.is_empty():
		_label(column,heading,23,RED)
	return column

## Body text in the reading font, one label per line; bulleted when `bullets`.
func _text(parent: Control, text: String, bullets := false, px := 21) -> void:
	if not bullets and text.contains("\n"):
		text = text.replace("\n","\n\n")
	for line in text.split("\n",bullets == false):
		var label := Label.new()
		label.text = ("•  "+line) if bullets else line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.add_theme_font_override("font",BODY)
		label.add_theme_font_size_override("font_size",px)
		label.add_theme_color_override("font_color",INK)
		parent.add_child(label)

func _texture(path: String) -> Texture2D:
	return load(path) as Texture2D if not path.is_empty() and ResourceLoader.exists(path) else null

## Picture on an ochre frame; the "Minh họa" placeholder when there is no picture yet.
func _picture(parent: Control, texture: Texture2D, min_size: Vector2) -> void:
	if texture == null:
		var image := _cell(parent,"encyclopedia.minh_hoa",OCHRE)
		image.custom_minimum_size = min_size
		image.size_flags_horizontal = SIZE_FILL if min_size.x > 0.0 else SIZE_EXPAND_FILL
		image.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	var frame := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = OCHRE
	box.set_content_margin_all(8)
	box.border_width_bottom = 2
	box.border_color = Color("#a3835d")
	frame.add_theme_stylebox_override("panel",box)
	frame.custom_minimum_size = min_size
	frame.size_flags_horizontal = SIZE_FILL if min_size.x > 0.0 else SIZE_EXPAND_FILL
	parent.add_child(frame)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(rect)

## Picture beside a text block: the lore by default.
func _lore_block(texture: Texture2D, heading := "encyclopedia.lore", body := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	add_child(row)
	_picture(row,texture,Vector2(230,230))
	_text(_section(row,heading),body if not body.is_empty() else _lore("lore"))

func show_view(index: int) -> void:
	view_index = index
	_render()
	(get_parent() as ScrollContainer).scroll_vertical = 0
	var tabs := find_children("*","Button",true,false)
	for button: Button in tabs:
		if button.button_pressed:
			button.grab_focus()
			break
