extends VBoxContainer
## Typeset the pinned sheet with live controls so text wraps and tables can scroll.
signal boss_tab_requested(second: bool)

const FACE := preload("res://ui/theme/fonts/castle_serif_vi.tres")
const CONTROLS := preload("res://ui/screens/control_list.gd")
const INK := Color("#382318")
const RED := Color("#772e23")
const OCHRE := Color("#ceb083")
const DARK := Color("#684b36")
const PALE := Color("#fff0d4")
const EMPTY := "—"
var category := ""
var entry := ""
var attacks := false
var face := FACE.duplicate() as FontVariation

func _ready() -> void:
	face.variation_embolden = 0.45

func populate(group: String, page: String) -> void:
	category = group
	entry = page
	attacks = false
	_render()

func _render() -> void:
	for old in get_children():
		remove_child(old)
		old.queue_free()
	if entry.is_empty():
		return
	_label(self, category if category != entry else "encyclopedia.bach_khoa_toan_thu", 26, RED)
	_label(self, entry, 52)
	add_child(HSeparator.new())
	match category:
		"encyclopedia.huong_dan_choi": _guide()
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

func _guide() -> void:
	if entry == "encyclopedia.bang_phim":
		var grid := _grid(self,3)
		for header: String in ["encyclopedia.nhom","encyclopedia.phim","encyclopedia.hanh_dong"]:
			_cell(grid,header,DARK,true)
		for group: String in CONTROLS.GROUPS:
			for action: Array in CONTROLS.GROUPS[group]:
				var keys := PackedStringArray()
				for key: String in action.slice(1):
					keys.append(CONTROLS.binding(key))
				_cell(grid,group,OCHRE)
				_cell(grid," / ".join(keys),Color("#5c5040"),true)
				_cell(grid,action[0],Color("#e8d1aa"))
		return
	_hero("encyclopedia.minh_hoa","encyclopedia.giai_thich")
	match entry:
		"encyclopedia.vong_mot_dot": _fields(["hud.state.prep","hud.state.combat","hud.state.summary","hud.state.reward_pick"])
		"encyclopedia.hai_che_do_chi_huy": _table(["hud.mode.frontline","hud.mode.commander"],[[EMPTY,EMPTY]])
		"encyclopedia.boss_va_cuong_no": _fields(["encyclopedia.giap","encyclopedia.choang","encyclopedia.loi","encyclopedia.cuong_no"])
		"encyclopedia.loai_sat_thuong": _table(["encyclopedia.loai_sat_thuong","encyclopedia.nguon_gay_ra"],_blank_rows(6,2))
	_label(self,"encyclopedia.phim_lien_quan")
	var keys := _grid(self,2)
	_cell(keys,CONTROLS.binding("mode_switch"),DARK,true)
	_label(keys,"controls.mode_switch")
	_cell(self,tr("encyclopedia.meo")+"\n"+EMPTY,OCHRE)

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

func _rewards() -> void:
	_label(self,"encyclopedia.thuong")
	var row := _grid(self,3)
	for pair in [["●","summary.row.gold"],["◆","encyclopedia.uy_tin"],["✦","encyclopedia.xp"]]:
		_cell(row,pair[0]+"  "+tr(pair[1])+"  "+EMPTY,OCHRE)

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
	_badge("●  "+tr("encyclopedia.dac_tinh")+"  "+EMPTY,DARK)
	_hero("encyclopedia.minh_hoa","encyclopedia.lore")
	_fields(["encyclopedia.mau","tower.stat.damage","encyclopedia.loai_sat_thuong","encyclopedia.toc_do","encyclopedia.tam_danh","encyclopedia.uu_tien_muc_tieu"])
	_rewards()
	_cell(self,tr("encyclopedia.cach_doi_pho")+"  "+EMPTY,OCHRE)

func _boss() -> void:
	_label(self,tr("encyclopedia.danh_hieu")+"  "+EMPTY,30,RED)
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
		button.button_pressed = (i == int(attacks))
		tabs.add_child(button)
		button.pressed.connect(func():
			button.set_pressed_no_signal(i == int(attacks))
			if i != int(attacks):
				boss_tab_requested.emit(i == 1)
		)
	if attacks:
		_table(["encyclopedia.ten_don","encyclopedia.mo_ta","encyclopedia.mo_tu_lan"],_blank_rows(4 if entry == "enemy.bulwark" else 6,3))
		_fields(["encyclopedia.pha_hai","encyclopedia.cuong_no"])
		_cell(self,tr("encyclopedia.chien_thuat")+"  "+EMPTY,OCHRE)
		return
	_hero("encyclopedia.minh_hoa","encyclopedia.lore")
	_fields(["encyclopedia.dot_xuat_hien"])
	for bar in [["encyclopedia.mau_giap",Color("#64615d")],["encyclopedia.mau_loi",Color("#8c453a")]]:
		_cell(self,tr(bar[0])+"  "+EMPTY,bar[1],true)
	_badge("⊘  "+tr("encyclopedia.mien_nhiem_pha_giap"),DARK)
	_table(["damage.pierce","damage.blast","damage.slash","damage.magic","damage.trap","damage.true"],[["encyclopedia.mien_nhiem",EMPTY,"encyclopedia.khang_mot_phan",EMPTY,EMPTY,EMPTY]])
	_rewards()

func show_boss_tab(second: bool) -> void:
	attacks = second
	_render()
	(get_parent() as ScrollContainer).scroll_vertical = 0
	var tabs := find_children("*","Button",true,false)
	(tabs[int(second)] as Button).grab_focus()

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
