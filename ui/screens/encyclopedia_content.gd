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
const EMPTY := "—"
## Reading font for bestiary body text; the small-caps FACE stays for headings and labels.
const BODY := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
const PAPER := Color("#ead4b0")
const PAPER_DARK := Color("#e1c699")
## Tutorial titles in reading order; one indicator per page. Accepts translation keys or text.
@export var tutorial_pages: Array[String] = ["controls.group.play", "controls.group.camera",
	"controls.group.character", "controls.group.build", "controls.group.other"]

@export var guide_pages: Dictionary[String, Array] = {
	"encyclopedia.vong_mot_dot": ["hud.state.prep","hud.state.combat","hud.state.summary","hud.state.reward_pick"],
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
	if category == "encyclopedia.huong_dan_choi":
		_tutorial()
		return
	_label(self, category if category != entry else "encyclopedia.bach_khoa_toan_thu", 26, RED)
	_label(self, entry, 52)
	add_child(HSeparator.new())
	match category:
		"encyclopedia.tien_te": _currency()
		"controls.group.build": _tower()
		"encyclopedia.quan_dich": _enemy()
		"hud.offscreen.boss": _boss()
		"encyclopedia.ky_nang": _skill()
		"panel.weapon.title":
			_badge("encyclopedia.ten_hieu_ung", DARK)
			_hero("encyclopedia.minh_hoa","encyclopedia.mo_ta_hieu_ung")
			_fields(["encyclopedia.tam_so_voi_kiem_thuong","encyclopedia.cach_nhan","encyclopedia.do_ben"])
		_:
			_hero("encyclopedia.bieu_tuong","encyclopedia.mo_ta")
			_fields(["encyclopedia.tac_dung","encyclopedia.khi_nao_xuat_hien","encyclopedia.thoi_luong","encyclopedia.meo"])

func _label(parent: Control, caption: String, px := 29, color := INK) -> Label:
	var label := Label.new()
	label.text = tr(caption)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_theme_font_override("font", face)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color.BLACK)
	label.add_theme_constant_override("outline_size",3 if color == PALE else 1)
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

func _hero(picture: String, description: String, tiers := false) -> void:
	var grid := _grid(self,2)
	var frames := _grid(grid,3 if tiers else 1)
	for i in frames.columns:
		var caption := tr("encyclopedia.bac_d") % (i+1) if tiers else picture
		var image := _cell(frames,caption,OCHRE)
		image.custom_minimum_size.y = 120
		image.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cell(grid,tr(description)+"\n"+EMPTY,Color("#ead4b0"))

func _fields(names: Array) -> void:
	var grid := _grid(self,3)
	for field: String in names:
		_cell(grid,tr(field)+"  "+EMPTY,Color("#e1c699"))

func _badge(caption: String, color: Color) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var badge := _cell(row,caption,color,true)
	badge.size_flags_horizontal = SIZE_SHRINK_BEGIN
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF

func _table(columns: Array, rows: Array) -> void:
	var grid := _grid(self,columns.size())
	for header: String in columns:
		_cell(grid,header,DARK,true)
	for row: Array in rows:
		for value: String in row:
			var tint := Color("#e1c699")
			if value == "encyclopedia.mien_nhiem":
				tint = Color("#a24b3e")
			elif value == "encyclopedia.khang_mot_phan":
				tint = Color("#686461")
			_cell(grid,value,tint,value in ["encyclopedia.mien_nhiem","encyclopedia.khang_mot_phan"])

func _blank_rows(count: int, width: int) -> Array:
	var rows := []
	for i in count:
		var row := []
		row.resize(width)
		row.fill(EMPTY)
		rows.append(row)
	return rows

func tutorial_titles() -> Array:
	return tutorial_pages if entry == "encyclopedia.bang_phim" else guide_pages.get(entry, [entry])

func _tutorial() -> void:
	var titles := tutorial_titles()
	if titles.is_empty():
		_label(self, entry, 48)
		return
	_label(self, titles[view_index], 48)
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
	var sample := tr("encyclopedia.tutorial_sample") % tr(titles[view_index])
	_cell(description, sample, Color("#ead4b0"))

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
	if entry == "menu.meta_shop":
		_label(self,tr("encyclopedia.mo_ta")+"  "+EMPTY)
		var rows := []
		for item in ["shop.fort_hp.name","shop.gold_pct.name","shop.cmd_hp.name","shop.cmd_level_cap.name","shop.emg_repair.name"]:
			rows.append(["◇",item,EMPTY,EMPTY,EMPTY])
		_table(["encyclopedia.bieu_tuong","encyclopedia.ten_mon","encyclopedia.hieu_ung_moi_cap","encyclopedia.so_cap_toi_da","encyclopedia.gia_tung_cap"],rows)
	else:
		_hero("encyclopedia.bieu_tuong","encyclopedia.mo_ta")
		_fields(["encyclopedia.pham_vi","encyclopedia.kiem_tu_dau","encyclopedia.cong_dung","encyclopedia.meo"])

func _tower() -> void:
	_hero("encyclopedia.minh_hoa","encyclopedia.lore",true)
	_fields(["encyclopedia.vai_tro","encyclopedia.loai_sat_thuong","encyclopedia.muc_tieu_bay","encyclopedia.noi_dat","encyclopedia.gia_xay","encyclopedia.dieu_kien_mo_bac","encyclopedia.meo"])
	var columns := ["panel.heal.level"]
	if entry in ["tower.arrow","tower.cannon"]:
		columns.append_array(["tower.stat.damage","tower.stat.rate","tower.stat.range"])
	if entry == "tower.cannon":
		columns.append("encyclopedia.vung_no")
	columns.append("panel.heal.store" if entry == "skill.heal_station.name" else "encyclopedia.mau")
	columns.append("encyclopedia.gia_nang")
	var rows := _blank_rows(4,columns.size())
	for i in 4:
		rows[i][0] = ["1","12","24","36"][i]
	_table(columns,rows)

func _enemy() -> void:
	if entry == "encyclopedia.chua_gap":
		var shade := _cell(self,"",Color("#b99a71"),true,52)
		shade.custom_minimum_size.y = 210
		shade.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		shade.draw.connect(func():
			var center := shade.size*0.5
			shade.draw_circle(center-Vector2(0,31),40,Color("#221d1a"))
			shade.draw_colored_polygon(PackedVector2Array([center+Vector2(-90,75),center+Vector2(-52,8),center+Vector2(52,8),center+Vector2(90,75)]),Color("#221d1a"))
		)
		var question := _label(shade,"?",52,PALE)
		question.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		question.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	var data := load("res://data/enemies/%s.tres" % _entry_id()) as EnemyData
	if data == null:
		return
	var unit_trait := _lore("trait")
	if not unit_trait.is_empty():
		_badge("●  "+tr("encyclopedia.dac_tinh")+"  "+unit_trait,DARK)
	_lore_block()
	_label(self,"bestiary.section.stats",26,RED)
	var stats := _grid(self,3)
	_stat(stats,"encyclopedia.mau",str(data.base_hp))
	_stat(stats,"tower.stat.damage",UiFormat.tr_fmt(&"bestiary.fmt.per_hit",{"value": data.base_damage}))
	_stat(stats,"bestiary.stat.attack_rate",UiFormat.tr_fmt(&"bestiary.fmt.every",{"value": UiFormat.num(data.attack_interval)}))
	_stat(stats,"encyclopedia.loai_sat_thuong",tr(_damage_key(data.damage_type)))
	_stat(stats,"encyclopedia.toc_do",UiFormat.tr_fmt(&"bestiary.fmt.speed",{"value": UiFormat.num(data.move_speed)}))
	_stat(stats,"encyclopedia.tam_danh",UiFormat.tr_fmt(&"bestiary.fmt.ranged" if data.is_ranged else &"bestiary.fmt.melee",{"value": UiFormat.num(data.attack_range)}))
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
	var reward := _section(self,"bestiary.section.reward")
	_text(reward,UiFormat.tr_fmt(&"bestiary.fmt.reward",{"gold": data.gold_reward,"prestige": data.prestige_reward,"xp": data.xp_value}))
	# Grunt and Archer use the basic Mithril chance, every other unit the higher one.
	var chance: float = GameConfig.mithril_drop_pct_basic if data.id in [&"grunt",&"archer"] else GameConfig.mithril_drop_pct_other
	_text(reward,UiFormat.tr_fmt(&"bestiary.fmt.last_hit",{"pct": roundi(GameConfig.tower_last_hit_gold_pct*100.0)}),true)
	_text(reward,UiFormat.tr_fmt(&"bestiary.fmt.mithril",{"pct": UiFormat.num(chance*100.0)}),true)

func _boss() -> void:
	var data := load("res://data/bosses/%s_boss.tres" % _entry_id()) as BossData
	_label(self,tr("encyclopedia.danh_hieu")+"  "+_lore("title"),30,RED)
	var tabs := _grid(self,2)
	for i in 2:
		var button := Button.new()
		button.text = tr(["encyclopedia.tong_quan","encyclopedia.don_danh_va_chien_thuat"][i])
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_override("font",face)
		button.add_theme_font_size_override("font_size",27)
		button.add_theme_constant_override("outline_size",4)
		for state in ["font_color","font_pressed_color","font_focus_color","font_hover_color","font_hover_pressed_color"]:
			button.add_theme_color_override(state,PALE)
		button.add_theme_color_override("font_outline_color",Color.BLACK)
		button.toggle_mode = true
		button.button_pressed = (i == view_index)
		tabs.add_child(button)
		button.pressed.connect(func():
			button.set_pressed_no_signal(i == view_index)
			view_requested.emit(i)
		)
	if data == null:
		return
	if view_index == 1:
		_boss_attacks(data)
		return
	_lore_block()
	_text(_section(self,"encyclopedia.dot_xuat_hien"),_lore("appear"))
	var bars := _grid(self,2)
	_stat(bars,"encyclopedia.mau_giap",UiFormat.tr_fmt(&"bestiary.fmt.hp_base",{"value": data.armor_hp}))
	_stat(bars,"encyclopedia.mau_loi",UiFormat.tr_fmt(&"bestiary.fmt.hp_base",{"value": data.core_hp}))
	var immune := PackedStringArray()
	var row := []
	for type in [Enums.DamageType.PIERCE,Enums.DamageType.BLAST,Enums.DamageType.SLASH,Enums.DamageType.MAGIC,Enums.DamageType.TRAP,Enums.DamageType.TRUE]:
		var factor := data.get_resist(type,Enums.BossPhase.ARMORED)
		if factor <= 0.0:
			immune.append(tr(_damage_key(type)))
			row.append("encyclopedia.mien_nhiem")
		elif factor < 1.0:
			row.append("encyclopedia.khang_mot_phan")
		else:
			row.append("%d%%" % roundi(factor*100.0))
	_badge("⊘  "+tr("encyclopedia.mien_nhiem_pha_giap")+"  "+", ".join(immune),DARK)
	_table(["damage.pierce","damage.blast","damage.slash","damage.magic","damage.trap","damage.true"],[row])
	var reward := _section(self,"bestiary.section.reward")
	_text(reward,UiFormat.tr_fmt(&"bestiary.fmt.boss_reward",{"gold": data.boss_gold,"prestige": data.boss_prestige,"mithril": GameConfig.boss_mithril_drop}))
	_text(reward,tr("bestiary.boss.reward_extra"),true)

## Attacks and tactics tab: one card per attack, then phase two, Enrage and tactics.
func _boss_attacks(data: BossData) -> void:
	var i := 1
	while not _lore("skill_%d.name" % i).is_empty():
		var card := _section(self,"",PAPER_DARK)
		var head := HBoxContainer.new()
		card.add_child(head)
		_label(head,_lore("skill_%d.name" % i),24,RED)
		var unlock := _label(head,_lore("skill_%d.from" % i),20,DARK)
		unlock.autowrap_mode = TextServer.AUTOWRAP_OFF
		unlock.size_flags_horizontal = SIZE_SHRINK_END
		_text(card,_lore("skill_%d.desc" % i))
		i += 1
	_text(_section(self,"bestiary.section.phase_two"),_lore("phase_two"),true)
	var enrage := _section(self,"encyclopedia.cuong_no")
	_text(enrage,UiFormat.tr_fmt(&"bestiary.fmt.timer",{"value": UiFormat.num(data.boss_timer)}))
	_text(enrage,tr("bestiary.boss.enrage"),true)
	_text(_section(self,"encyclopedia.chien_thuat"),_lore("tactics"),true)

func _entry_id() -> String:
	return entry.trim_prefix("enemy.")

## Bestiary text of the open entry, bestiary.<id>.<field>; empty when there is none.
func _lore(field: String) -> String:
	var key := "bestiary.%s.%s" % [_entry_id(),field]
	var text := tr(key)
	return "" if text == key else text

func _damage_key(type: Enums.DamageType) -> String:
	return "damage." + String(Enums.DamageType.keys()[type]).to_lower()

## Paper block with an optional small-caps heading; returns the column to fill.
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
		_label(column,heading,24,RED)
	return column

## Body text in the reading font, one label per line; bulleted when `bullets`.
func _text(parent: Control, text: String, bullets := false, px := 21) -> void:
	for line in text.split("\n",false):
		var label := Label.new()
		label.text = ("•  "+line) if bullets else line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.add_theme_font_override("font",BODY)
		label.add_theme_font_size_override("font_size",px)
		label.add_theme_color_override("font_color",INK)
		parent.add_child(label)

## Stat card: small-caps caption over its value.
func _stat(grid: GridContainer, caption: String, value: String) -> void:
	var column := _section(grid,"",PAPER_DARK)
	_label(column,caption,20,DARK)
	_text(column,value,false,22)

## Picture frame beside the lore text.
func _lore_block() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	add_child(row)
	var image := _cell(row,"encyclopedia.minh_hoa",OCHRE)
	image.custom_minimum_size = Vector2(200,150)
	image.size_flags_horizontal = SIZE_FILL
	image.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text(_section(row,"encyclopedia.lore"),_lore("lore"))

func show_view(index: int) -> void:
	view_index = index
	_render()
	(get_parent() as ScrollContainer).scroll_vertical = 0
	var tabs := find_children("*","Button",true,false)
	for button: Button in tabs:
		if button.button_pressed:
			button.grab_focus()
			break

func _skill() -> void:
	var kind := "reward.slots.active"
	var tint := Color("#805136")
	if entry == "skill.blade_tempest.name":
		kind = "encyclopedia.ghep"
		tint = Color("#71507b")
	elif entry in ["skill.vitality.name","skill.mastery.name"]:
		kind = "reward.kind.stat"
		tint = Color("#506863")
	elif entry in ["skill.sharpness.name","skill.armored.name","skill.lifesteal.name","skill.heal_station.name"]:
		kind = "reward.slots.passive"
		tint = Color("#506540")
	_badge(kind,tint)
	_hero("encyclopedia.bieu_tuong","encyclopedia.mo_ta")
	_fields(["encyclopedia.loai_sat_thuong","encyclopedia.hoi_chieu","encyclopedia.dieu_kien_xuat_hien"])
	_table(["reward.kind.stat","encyclopedia.lv1","encyclopedia.lv2","encyclopedia.lv3"],_blank_rows(3,4))
	if entry in ["skill.blade_tempest.name","skill.whirlwind.name","skill.sword_wave.name"]:
		_label(self,"encyclopedia.cong_thuc_ghep")
		var recipe := _grid(self,5)
		for token: String in ["A","+","B","=","C"]:
			var slot := _cell(recipe,token,DARK if token in ["A","B","C"] else OCHRE,token in ["A","B","C"])
			slot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
