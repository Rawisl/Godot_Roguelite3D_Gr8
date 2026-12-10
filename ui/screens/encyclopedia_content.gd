extends VBoxContainer
## Typeset the pinned sheet with live controls so text wraps and tables can scroll.
signal view_requested(index: int)

const FACE := preload("res://ui/theme/fonts/castle_serif_vi.tres")
const DRAG_SCROLL := preload("res://ui/screens/drag_scroll.gd")
const BookIndex := preload("res://ui/screens/encyclopedia_index.gd")
const INK := Color("#382318")
const RED := Color("#772e23")
## Ink for emphasized phrases and values on each paper category.
const HIGHLIGHT_INK: Dictionary[String, Color] = {
	"encyclopedia.huong_dan_choi": Color("#1f6fa8"),
	"encyclopedia.tien_te": Color("#b06d00"),
	"controls.group.build": Color("#3f7d2a"),
	"encyclopedia.quan_dich": Color("#c0431f"),
	"hud.offscreen.boss": Color("#b02a63"),
	"encyclopedia.ky_nang": Color("#7a45b8"),
	"panel.weapon.title": Color("#3a5fb0"),
	"encyclopedia.thoi_tiet": Color("#138078"),
	"encyclopedia.modifier_dot": Color("#8a6420"),
	"encyclopedia.debuff": Color("#9a3f80"),
	"encyclopedia.bo_bai_dot_quai": Color("#5a4fa0"),
}
## Game nouns worth catching the eye in body text, in any letter case.
const TERMS_ANY_CASE: Array[String] = ["quân đoàn ác mộng", "quân địch", "kẻ địch", "quái", "boss", "wave", "đợt",
	"tường thành", "tháp", "công trình", "đổ nát", "vị trí chỉ huy", "chỉ huy", "tiền tuyến", "hazard trial",
	"hazard", "vàng", "mithril", "uy tín", "danh vọng", "xp", "thẻ kỹ năng", "kỹ năng chủ động", "kỹ năng bị động",
	"kỹ năng", "thẻ nguyền rủa", "vũ khí", "giáp", "lõi", "chiến trường", "hud", "thời tiết", "lối chính",
	"quân bay", "quân mặt đất", "quân cận chiến", "kho máu", "máu tối đa", "vùng cháy", "vũng độc", "đòn kiếm",
	"đòn cuối", "sát thương cơ bản", "trạm", "mặt đất", "bản sao", "nâng cấp vĩnh viễn", "lượt sửa thành",
	"lượt chơi", "con đi đầu", "mục tiêu", "tầm bắn", "tầm đánh", "tầm kiếm", "tầm", "quân"]
## Terms that are also everyday words in lower case, so only their capitalized form counts.
const TERMS_EXACT: Array[String] = ["Thành", "Chuẩn bị", "Sửa thành", "Cuồng nộ", "Khiêu khích",
	"Xuyên", "Nổ", "Chém", "Phép", "Bẫy", "Chuẩn", "Mưa", "Sương mù", "Bão cát", "Trăng máu"]
## Words that say how many of a noun, kept in the same marked phrase as the noun.
const QUANTIFIERS: Array[String] = ["mọi", "tất cả", "toàn bộ", "cả hai", "kể cả", "cả", "từng", "hai", "ba",
	"một", "nhiều", "mỗi"]
## Classifier words that may sit between a quantity word and its noun, as in "mọi tòa tháp".
const CLASSIFIERS: Array[String] = ["tòa", "con", "cây", "loại", "cú", "lá", "thanh", "đội", "nhóm"]
const NUMBER_LEADS: Array[String] = ["tối đa", "tổng", "mỗi", "từ", "dưới", "trên", "gấp", "cấp", "wave", "đợt", "lv", "x"]
const UNITS: Array[String] = ["giây", "s", "m", "lần", "lượt", "cấp", "wave", "đợt", "con", "phát", "hướng",
	"trạm", "ô", "vàng", "mithril", "xp", "uy tín", "sát thương"]
## What happens in play: effects, changes and outcomes.
const EFFECTS: Array[String] = ["làm chậm", "chậm đi", "chậm lại", "bắn chậm", "làm choáng", "miễn choáng",
	"choáng", "miễn nhiễm", "miễn đẩy lùi", "đẩy lùi", "hất văng", "bất tử", "tàng hình", "hồi sinh",
	"hồi đầy máu", "hồi máu", "thiêu đốt", "phát nổ", "nổ lan", "sét lan", "cận chiến", "bắn nhanh", "bắn xa",
	"chạy nhanh nhất", "nhanh hơn", "mạnh hơn", "chậm hơn", "xa hơn", "ngắn hơn", "một nửa", "làm mới thời gian",
	"không cộng dồn", "cộng dồn", "không ảnh hưởng", "không giới hạn", "không đổi", "hoàn đủ", "miễn phí", "nhận thưởng", "nhận đủ", "thua", "chiến thắng",
	"hồi phục", "hút", "đỡ đòn", "phá giáp", "giáp vỡ", "báo trước", "ghép được thành", "ghép",
	"xung quanh", "trên đường bay", "trong vùng", "tại chỗ", "ngẫu nhiên", "lúc nào cũng được", "ngay lập tức",
	"sát thương chém", "sát thương xuyên", "sát thương nổ", "sát thương phép", "sát thương bẫy", "sát thương chuẩn",
	"sát thương mỗi giây", "trở xuống", "trở lên"]
## Stats that rise or fall after "tăng" or "giảm".
const STATS: Array[String] = ["sát thương kiếm", "sát thương", "giáp", "máu tối đa", "máu", "tốc độ đánh",
	"tốc độ hồi máu", "tốc độ", "tầm bắn", "tầm đánh", "tầm"]
## Height of the shop list's own scroll area inside its frame.
const SHOP_LIST_HEIGHT := 250
const SHOP_ITEM_INDENT := 24
const HIGHLIGHT_GROW := 3
const HIGHLIGHT_OUTLINE := 3
## Extra space between letters of a marked phrase so the outline does not join them.
const HIGHLIGHT_SPACING := 1
const OCHRE := Color("#ceb083")
const DARK := Color("#684b36")
const PALE := Color("#fff0d4")
## Reading fonts for the sheet; the small-caps FACE stays for the sheet title.
const BODY := preload("res://ui/theme/fonts/BeVietnamPro-Regular.ttf")
const HEAD := preload("res://ui/theme/fonts/BeVietnamPro-SemiBold.ttf")
const HEADING_PX := 26
const SECTION_GAP := 6
const BODY_INDENT := 28
const DOT_ICON := preload("res://art/icons/ui/dot_icon.svg")
const RING_ICON := preload("res://art/icons/ui/ring_icon.svg")
const IMMUNE_ICON := preload("res://art/icons/ui/immune_icon.svg")
const DOT_SIZE := 16
const BADGE_ICON_SIZE := 16
## Share of the page width the stroke runs across, from the left edge.
const STROKE_SHARE := 0.38
const STROKE_HEIGHT := 4.0
## Model shots taken in tools/showcase, one file per unit, building tier or weapon.
const PICTURE := "res://contents/assets/encyclopedia/%s.png"
## Gameplay pictures of the guide pages, one per page of an entry: <guide id>_<page from 1>.
## Taken with tests/guide_shots.tscn.
const GUIDE_PICTURE := "res://contents/assets/encyclopedia/guide/%s_%d.jpg"
const CURRENCY_IDS := {"summary.row.gold": "gold", "hud.mithril": "mithril", "encyclopedia.uy_tin": "reputation",
	"summary.row.prestige": "prestige", "encyclopedia.xp": "xp", "menu.meta_shop": "shop"}
const CURRENCY_ICONS := {"gold": "res://art/icons/gold_icon.png", "mithril": "res://art/icons/mithril_icon.png"}
const GUIDE_IDS := {"encyclopedia.muc_tieu": "goal", "encyclopedia.vong_mot_dot": "wave",
	"panel.build.title": "build", "hud.hazard.title": "hazard",
	"encyclopedia.boss_va_cuong_no": "boss", "encyclopedia.loai_sat_thuong": "damage", "encyclopedia.bang_phim": "keys"}
## Pages without entries: their blocks, read from bestiary.world.<page>.<block>.title and .text.
const WORLD := {
	"encyclopedia.thoi_tiet": ["weather", ["intro", "rain", "fog", "sandstorm", "blood_moon", "note"]],
	"encyclopedia.modifier_dot": ["curse", ["intro", "swift", "armored", "note"]],
	"encyclopedia.debuff": ["status", ["intro", "slow", "stun", "tower_slow"]],
	"encyclopedia.bo_bai_dot_quai": ["deck", ["cards", "boss", "spawn", "curse", "old"]],
}
const WORLD_ICONS := {"curse.swift": "res://art/icons/curse_swift_icon.png", "curse.armored": "res://art/icons/curse_armored_icon.png"}
const CLIP := preload("res://ui/screens/encyclopedia_clip.gd")
const REWARD_CONFIG := preload("res://data/config/reward_config.tres")
const COMMANDER_STATS := preload("res://data/config/commander_stats.tres")
## Letters of RewardConfig.Tier.
const TIER_NAMES: Array[String] = ["C", "B", "A", "S"]
## Weapon params stored as fractions that the pages show as percents; every other param shows as is.
const PERCENT_PARAMS: Array[StringName] = [&"burn_total_pct", &"chain_damage_pct", &"frost_slow_pct",
	&"rampage_hp_hi", &"rampage_hp_mid", &"rampage_hp_lo", &"rampage_bonus_hi", &"rampage_bonus_mid", &"rampage_bonus_lo"]
## Tutorial titles in reading order; one indicator per page. Accepts translation keys or text.
@export var tutorial_pages: Array[String] = ["controls.group.play", "controls.group.camera",
	"controls.group.character", "controls.group.build", "controls.group.other"]

@export var guide_pages: Dictionary[String, Array] = {
	"encyclopedia.vong_mot_dot": ["bestiary.page.clock","hud.state.prep","bestiary.page.reward","bestiary.page.deck"],
	"encyclopedia.boss_va_cuong_no": ["encyclopedia.giap","encyclopedia.choang","encyclopedia.loi","encyclopedia.cuong_no"],
	"encyclopedia.loai_sat_thuong": ["damage.pierce","damage.blast","damage.slash","damage.magic","damage.trap","damage.true"],
}
var category := ""
var entry := ""
var view_index := 0
## Set by the encyclopedia for a temporary reading-layout preview. Does not write discoveries.
var preview_all_pages := false
var _pattern_cache: Array[RegEx] = []
var _marked_font: FontVariation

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
	if not preview_all_pages and not BookDiscovery.known(category, entry):
		_label(self,"???",52,INK,true)
		_unknown_page()
		return
	if category == "encyclopedia.huong_dan_choi":
		_tutorial()
		return
	_label(self, category if category != entry else "encyclopedia.bach_khoa_toan_thu", 22, RED, true)
	_label(self, entry, 47, INK, true)
	_stroke(self)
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
	label.add_theme_font_override("font", FACE if title else HEAD)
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

func _badge(caption: String, color: Color, icon: Texture2D = null) -> void:
	var row := HBoxContainer.new()
	add_child(row)
	var badge := _cell(row,caption,color,true,22)
	badge.size_flags_horizontal = SIZE_SHRINK_BEGIN
	badge.autowrap_mode = TextServer.AUTOWRAP_OFF
	if icon == null:
		return
	var box := badge.get_theme_stylebox("normal") as StyleBoxFlat
	var left := box.content_margin_left
	box.content_margin_left = left + BADGE_ICON_SIZE + 8
	var mark := TextureRect.new()
	mark.texture = icon
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.mouse_filter = MOUSE_FILTER_IGNORE
	mark.self_modulate = PALE
	mark.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	mark.offset_left = left
	mark.offset_right = left + BADGE_ICON_SIZE
	mark.offset_top = -BADGE_ICON_SIZE * 0.5
	mark.offset_bottom = BADGE_ICON_SIZE * 0.5
	badge.add_child(mark)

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
	_picture(row, _texture(GUIDE_PICTURE % [GUIDE_IDS.get(entry, ""), view_index + 1]), Vector2(0, 275))
	if titles.size() > 1:
		_tutorial_button(row, "›", (view_index + 1) % titles.size(), false)
	var dots := HBoxContainer.new()
	dots.name = "TutorialDots"
	dots.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(dots)
	for i in titles.size():
		_tutorial_button(dots, "", i, true)
	var description := DRAG_SCROLL.new()
	description.name = "TutorialDescription"
	description.size_flags_vertical = SIZE_EXPAND_FILL
	description.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Drag or the wheel still scroll it; the bar stays hidden so only the frame shows.
	description.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var frame := StrokeBox.new()
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(frame)
	frame.add_child(description)
	frame.watch(description)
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
	if dot:
		var current := destination == view_index
		button.icon = DOT_ICON if current else RING_ICON
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", DOT_SIZE)
		for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
			button.add_theme_color_override(state, RED if current else INK)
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
		var frame := StrokeBox.new()
		_section(self,"bestiary.currency.shop.items").add_child(frame)
		# The list scrolls inside its own frame, like the guide text, so the page stays one screen.
		var list := DRAG_SCROLL.new()
		list.custom_minimum_size.y = SHOP_LIST_HEIGHT
		list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		list.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		frame.add_child(list)
		frame.watch(list)
		var items := VBoxContainer.new()
		items.size_flags_horizontal = SIZE_EXPAND_FILL
		items.add_theme_constant_override("separation",14)
		list.add_child(items)
		for i in MetaUpgrades.ITEMS.size():
			var item = MetaUpgrades.ITEMS[i]
			if i > 0:
				_item_rule(items)
			var lines := VBoxContainer.new()
			lines.add_theme_constant_override("separation",4)
			items.add_child(lines)
			_item_name(lines,item.name_key)
			# The description sits under the name, indented past the diamond.
			var body := MarginContainer.new()
			body.add_theme_constant_override("margin_left",SHOP_ITEM_INDENT)
			lines.add_child(body)
			var column := VBoxContainer.new()
			body.add_child(column)
			var slug := String(item.name_key).trim_prefix("shop.").trim_suffix(".name")
			_text(column,_fmt("bestiary.currency.shop.%s" % slug))
		return
	_text(_section(self,"encyclopedia.pham_vi"),_lore("scope"))
	_text(_section(self,"encyclopedia.kiem_tu_dau"),_lore("sources"))
	if entry in ["hud.mithril", "summary.row.prestige"]:
		_text(_section(self,"encyclopedia.cong_dung"),_lore("uses"))
	_text(_section(self,"encyclopedia.meo"),_lore("tips"),21,true)

## Shop item name in plain ink, so it does not read as a marked phrase, after a small red diamond.
func _item_name(parent: Control, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	parent.add_child(row)
	var diamond := Control.new()
	diamond.custom_minimum_size = Vector2(SHOP_ITEM_INDENT - 10, 0)
	diamond.size_flags_vertical = SIZE_FILL
	diamond.draw.connect(func() -> void:
		var c := Vector2(diamond.size.x * 0.5, diamond.size.y * 0.5)
		diamond.draw_colored_polygon(PackedVector2Array([c + Vector2(0,-7), c + Vector2(7,0), c + Vector2(0,7), c + Vector2(-7,0)]), RED)
	)
	row.add_child(diamond)
	_label(row,key,26,INK)

## Short faded stroke between two shop items.
func _item_rule(parent: Control) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var stroke := SectionStroke.new()
	stroke.color = Color(RED, 0.45)
	stroke.custom_minimum_size.y = 3
	stroke.size_flags_horizontal = SIZE_EXPAND_FILL
	stroke.size_flags_stretch_ratio = 0.3
	stroke.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(stroke)
	var rest := Control.new()
	rest.size_flags_horizontal = SIZE_EXPAND_FILL
	rest.size_flags_stretch_ratio = 0.7
	row.add_child(rest)

func _tower() -> void:
	var frames := _grid(self,3)
	frames.set_meta(&"block", true)
	for tier in range(1,4):
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		frames.add_child(column)
		_picture(column,_texture(PICTURE % ("building_%s_tier%d" % [_entry_id().trim_prefix("tower."),tier])),Vector2(0,190))
		_label(column,UiFormat.tr_fmt(&"encyclopedia.bac_d",{"tier": tier}),20,DARK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var origin := _section(self,"bestiary.origin")
	origin.set_meta(&"story", true)
	_text(origin,_lore("lore"))
	_text(_section(self,"encyclopedia.vai_tro"),_lore("role"))
	_text(_section(self,"encyclopedia.meo"),_lore("tips"),21,true)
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
		_badge(UiFormat.tr_fmt(&"encyclopedia.dac_tinh",{"traits": unit_trait}),DARK,DOT_ICON)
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
		"tower_slow": roundi(data.tower_fire_slow_pct*100.0),
		"tower_slow_time": UiFormat.num(data.tower_fire_slow_duration),
	}))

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
	_badge(UiFormat.tr_fmt(&"encyclopedia.mien_nhiem_pha_giap",{"types": ", ".join(immune)}),DARK,IMMUNE_ICON)
	_lore_block(_texture(PICTURE % ("enemy_" + _entry_id())))
	_text(_section(self,"encyclopedia.dot_xuat_hien"),_lore("appear"))

## Attacks and tactics tab: one card per attack, then phase two, Enrage and tactics.
func _boss_attacks() -> void:
	var i := 1
	while not _lore("skill_%d.name" % i).is_empty():
		var card := _section(self,"")
		card.set_meta(&"indent_body", true)
		var head := HBoxContainer.new()
		card.add_child(head)
		_heading(head,_lore("skill_%d.name" % i))
		var unlock := _label(head,_lore("skill_%d.from" % i),20,DARK)
		unlock.autowrap_mode = TextServer.AUTOWRAP_OFF
		unlock.size_flags_horizontal = SIZE_SHRINK_END
		unlock.size_flags_vertical = SIZE_SHRINK_CENTER
		_text(card,_lore("skill_%d.desc" % i))
		i += 1

func _boss_tactics() -> void:
	_text(_section(self,"bestiary.section.phase_two"),_lore("phase_two"))
	_text(_section(self,"encyclopedia.cuong_no"),tr("bestiary.boss.enrage"))
	_text(_section(self,"encyclopedia.chien_thuat"),_lore("tactics"))

func _weapon() -> void:
	var id := _entry_id().trim_prefix("weapon.")
	var data := load("res://data/weapons/%s.tres" % id) as WeaponData
	if data == null:
		return
	_lore_block(_texture(PICTURE % ("weapon_" + id)))
	var swing := _section(self,"encyclopedia.khi_vung_kiem")
	_clip(swing,"weapon_" + id,Vector2(0,300))
	var values := {"range": roundi(data.range_mult*100.0), "durability": roundi(data.get_param(&"max_durability")),
		"repair": GameConfig.weapon_repair_per_mithril, "swap": UiFormat.num(GameConfig.weapon_swap_cooldown)}
	for key: StringName in data.params:
		var value: float = data.params[key]
		values[String(key)] = roundi(value*100.0) if key in PERCENT_PARAMS else UiFormat.num(value)
	var description := _section(self,"")
	description.set_meta(&"indent_body", true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	description.add_child(row)
	var heading := _heading(row,tr(&"encyclopedia.mo_ta_hieu_ung"))
	heading.size_flags_horizontal = SIZE_SHRINK_BEGIN
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	var pill := _cell(row,_lore("effect"),Color("#942b29"),true,23)
	pill.size_flags_horizontal = SIZE_SHRINK_BEGIN
	pill.size_flags_vertical = SIZE_SHRINK_CENTER
	pill.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text(description,_fmt("bestiary.%s.desc" % _entry_id(),values))
	var notes := _lore("notes")
	if not notes.is_empty():
		_text(_section(self,"encyclopedia.dac_diem"),notes)
	if data.effect_id == &"none":
		_text(_section(self,"encyclopedia.cach_nhan"),_lore("obtain"))
	else:
		_text(_section(self,"encyclopedia.cach_nhan"),tr("bestiary.weapon.obtain"))
		_text(_section(self,"encyclopedia.do_ben"),_fmt("bestiary.weapon.durability",values))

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
	_separate(self)
	add_child(button)
	var rules := _section(self,"")
	rules.set_meta(&"indent_body", true)
	_text(rules,body)
	var panel := rules.get_parent() as Control
	panel.hide()
	button.toggled.connect(func(on: bool) -> void:
		panel.visible = on
		button.text = tr("bestiary.section.rules.hide" if on else "bestiary.section.rules.show"))

func _skill() -> void:
	var data := load("res://data/skills/%s.tres" % _entry_id().trim_prefix("skill.")) as SkillData
	if data == null:
		return
	var active := data.kind == SkillData.Kind.ACTIVE
	var low := REWARD_CONFIG.tier_of(data.id)
	var kind := "reward.slots.active"
	var tint := Color("#805136")
	var when := "bestiary.skill.when.active"
	if data.tower_type != &"":
		kind = "encyclopedia.the_thap"
		tint = Color("#5d6b3a")
		when = "bestiary.skill.when.tower_upgrade" if data.tower_upgrade else "bestiary.skill.when.tower"
	elif data.kind == SkillData.Kind.STAT:
		kind = "reward.kind.stat"
		tint = Color("#506863")
		when = "bestiary.skill.when.stat"
	elif data.kind == SkillData.Kind.PASSIVE:
		kind = "reward.slots.passive"
		tint = Color("#506540")
		when = "bestiary.skill.when.passive"
	# An active skill comes at the low tier of its pair or the one above; other cards have one tier.
	var tiers := TIER_NAMES[low] + (" / " + TIER_NAMES[low + 1] if active else "")
	_badge("%s · %s" % [tr(kind), UiFormat.tr_fmt(&"encyclopedia.bac_d", {"tier": tiers})], tint)
	var body := tr(data.description_key)
	if active:
		body += "
" + UiFormat.tr_fmt(&"bestiary.skill.damage",{"type": tr(_damage_key(data.damage_type))})
	_lore_block(data.icon,"encyclopedia.mo_ta",body)
	if active:
		# The skill cast on an empty pad at each tier of its card, as recorded in the skill lab.
		var clips := _grid(self,2)
		clips.set_meta(&"block", true)
		clips.add_theme_constant_override("h_separation",14)
		for high: bool in [false, true]:
			var column := VBoxContainer.new()
			column.size_flags_horizontal = SIZE_EXPAND_FILL
			clips.add_child(column)
			_clip(column,"%s_%s" % [data.id, "high" if high else "low"],Vector2(0,236))
			_label(column,UiFormat.tr_fmt(&"encyclopedia.bac_d",{"tier": TIER_NAMES[low + int(high)]}),20,DARK).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text(_section(self,"encyclopedia.bac_cao"),UiFormat.tr_fmt(&"bestiary.skill.high_tier",
			{"low": TIER_NAMES[low], "high": TIER_NAMES[low + 1], "change": _lore("high")}))
	_text(_section(self,"encyclopedia.dieu_kien_xuat_hien"),tr(when))
	_text(_section(self,"encyclopedia.dac_diem"),_lore("notes"))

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
			column.set_meta(&"indent_body", true)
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
		"cycle": UiFormat.num(GameConfig.cycle_length/60.0),
		"flags": GameConfig.boss_wave_interval-1,
		"clear": roundi(GameConfig.cycle_clear_ratio*100.0),
		"post_boss": UiFormat.num(GameConfig.post_boss_prep),
		"revive_cost": roundi(GameConfig.revive_fortress_cost_pct*100.0),
		"revive_time": UiFormat.num(GameConfig.revive_countdown),
		"buff_time": UiFormat.num(GameConfig.revive_buff_duration),
		"placements": GameConfig.tower_placements_base,
		"placements_max": GameConfig.tower_placements_max,
		"card_min": REWARD_CONFIG.card_price(0),
		"card_max": REWARD_CONFIG.card_price(TIER_NAMES.size()-1),
		"max_level": GameConfig.skill_max_level,
		"active_slots": GameConfig.skill_slots_active,
		"passive_slots": GameConfig.skill_slots_passive,
		"hazard_chance": roundi(GameConfig.hazard_event_chance*100.0),
		"hazard_hits": GameConfig.hazard_trigger_hits,
		"hazard_range": UiFormat.num(GameConfig.hazard_trigger_range),
		"pillars": GameConfig.hazard_pillar_count,
		"pillar_hp": roundi(GameConfig.hazard_pillars_boss_hp_pct*100.0),
		"pillar_stun": UiFormat.num(GameConfig.hazard_pillars_boss_stun),
		"arena_slow": roundi(1.0/maxf(0.01,GameConfig.hazard_arena_time_scale)),
		"fall": roundi(COMMANDER_STATS.fall_damage_pct*100.0),
	}
	shared.merge(values,true)
	return UiFormat.tr_fmt(StringName(key),shared)

func _damage_key(type: Enums.DamageType) -> String:
	return "damage." + String(Enums.DamageType.keys()[type]).to_lower()

## A block written straight on the paper, with an optional name in large red on the left and the
## text under it; returns the column to fill. No box: two blocks in a row are parted by a stroke.
func _section(parent: Control, heading: String) -> VBoxContainer:
	_separate(parent)
	var space := MarginContainer.new()
	space.set_meta(&"block", true)
	space.add_theme_constant_override("margin_top",SECTION_GAP)
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(space)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	space.add_child(column)
	if not heading.is_empty():
		column.set_meta(&"indent_body", true)
		_heading(column,heading)
	return column

## Name of a block: large red text on the left.
func _heading(parent: Control, caption: String) -> Label:
	return _label(parent,caption,HEADING_PX,RED)

## A stroke in the middle of the page when the last thing in `parent` is a block, so it only ever
## sits between two blocks.
func _separate(parent: Control) -> void:
	var count := parent.get_child_count()
	if count > 0 and parent.get_child(count - 1).has_meta(&"block"):
		_stroke(parent)

func _stroke(parent: Control) -> void:
	# The next block keeps SECTION_GAP above it, so the same space above the stroke centres it.
	var space := MarginContainer.new()
	space.add_theme_constant_override("margin_top",SECTION_GAP)
	space.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(space)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",0)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	space.add_child(row)
	var stroke := SectionStroke.new()
	stroke.color = RED
	stroke.custom_minimum_size.y = STROKE_HEIGHT
	stroke.size_flags_horizontal = SIZE_EXPAND_FILL
	stroke.size_flags_stretch_ratio = STROKE_SHARE
	stroke.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(stroke)
	var rest := Control.new()
	rest.size_flags_horizontal = SIZE_EXPAND_FILL
	rest.size_flags_stretch_ratio = 1.0 - STROKE_SHARE
	rest.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(rest)

## Only the guide adds a blank gap between paragraphs; numbered lists count their lines from 1.
func _text(parent: Control, text: String, px := 21, numbered := false) -> void:
	var lines := text.replace("\r", "").split("\n", false)
	var count := 0
	for i in lines.size():
		var line := lines[i].strip_edges()
		if line.is_empty():
			continue
		count += 1
		var paragraph := MarginContainer.new()
		paragraph.size_flags_horizontal = SIZE_EXPAND_FILL
		if parent.has_meta(&"indent_body"):
			paragraph.add_theme_constant_override("margin_left", BODY_INDENT)
		var guide := category == "encyclopedia.huong_dan_choi"
		if guide and i > 0:
			paragraph.add_theme_constant_override("margin_top", 12)
		parent.add_child(paragraph)
		_accent_body(paragraph, line, px, "%d. " % count if numbered else "", parent.has_meta(&"story"))

## Mark the phrases a reader can skim to get the sentence: who or what, how many, and what happens.
func _accent_body(parent: Control, caption: String, px: int, number := "", story := false) -> void:
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.add_theme_font_override("normal_font", BODY)
	label.add_theme_font_size_override("normal_font_size", px)
	label.add_theme_color_override("default_color", INK)
	label.add_theme_constant_override("line_separation", 5)
	parent.add_child(label)
	if not number.is_empty():
		label.push_font(HEAD, px)
		label.add_text(number)
		label.pop()
	var highlight: Color = HIGHLIGHT_INK.get(category, RED)
	var at := 0
	for span in _spans(caption, story):
		label.add_text(caption.substr(at, span.x - at))
		_mark(label, caption.substr(span.x, span.y - span.x), px, highlight)
		at = span.y
	label.add_text(caption.substr(at))

## Start and end of each marked phrase, sorted; phrases one space apart join into one.
func _spans(caption: String, story := false) -> Array[Vector2i]:
	var lower := caption.to_lower()
	if lower.length() != caption.length():
		lower = caption
	# Each hit is (start, end, priority): 3 says what happens or how much, 2 names a thing, 1 is a bare noun.
	var found: Array[Vector3i] = []
	var lead := _lead_end(caption)
	if lead > 0:
		found.append(Vector3i(0, lead, 4))
	for pattern in _patterns():
		var source := caption if pattern.has_meta(&"exact") else lower
		for hit in (pattern as RegEx).search_all(source):
			if hit.get_end() > hit.get_start():
				var rank: int = pattern.get_meta(&"rank", 3)
				if rank == 1 and QUANTIFIERS.has(hit.get_string().get_slice(" ", 0)):
					rank = 2
				found.append(Vector3i(hit.get_start(), hit.get_end(), rank))
	found.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.x < b.x or (a.x == b.x and a.y > b.y))
	var merged: Array[Vector3i] = []
	for span in found:
		if not merged.is_empty():
			var last := merged[-1]
			var gap := caption.substr(last.y, maxi(span.x - last.y, 0))
			# A list of values such as "wave 5, 15 và 25" reads as one phrase.
			var listed := last.z >= 3 and caption[span.x].is_valid_int() and gap in [", ", " và ", " hoặc ", " đến ", " / "]
			if span.x <= last.y or gap == " " or listed:
				merged[-1] = Vector3i(last.x, maxi(last.y, span.y), maxi(last.z, span.z))
				continue
		merged.append(span)
	if story:
		# Story text keeps only the names of people, places and things.
		merged = merged.filter(func(s: Vector3i) -> bool: return s.z == 2)
	return _keep_few(caption, merged, story)

## Keep the strongest phrases of each sentence so the marks stay few: two, three for a plain list of
## nouns, and one in story text; key labels before a colon always stay.
func _keep_few(caption: String, spans: Array[Vector3i], story := false) -> Array[Vector2i]:
	var kept: Array[Vector2i] = []
	var sentence: Array[Vector3i] = []
	for i in spans.size():
		sentence.append(spans[i])
		var done := i == spans.size() - 1 or _sentence_break(caption, spans[i].y, spans[i + 1].x)
		if not done:
			continue
		var only_nouns := sentence.all(func(s: Vector3i) -> bool: return s.z <= 1)
		var budget := 1 if story else (3 if only_nouns else 2)
		var ranked := sentence.duplicate()
		ranked.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.z > b.z or (a.z == b.z and a.x < b.x))
		for j in ranked.size():
			if j < budget or ranked[j].z >= 4:
				kept.append(Vector2i(ranked[j].x, ranked[j].y))
		sentence.clear()
	kept.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
	return kept

## True when a sentence ends between two marks; a dot inside a number such as 1.5 does not count.
func _sentence_break(caption: String, from: int, to: int) -> bool:
	for k in range(from, to):
		if ".!?;".contains(caption[k]) and (k + 1 >= caption.length() or caption[k + 1] == " "):
			return true
	return false

## Compiled once: game nouns with their quantity words, entry names, numbers with units, effects, and limits.
func _patterns() -> Array[RegEx]:
	if not _pattern_cache.is_empty():
		return _pattern_cache
	var names: Array[String] = TERMS_EXACT.duplicate()
	for group in BookIndex.INDEX:
		if group == "encyclopedia.huong_dan_choi":
			continue
		for key in BookIndex.INDEX[group]:
			var title := tr(key)
			if title != key and not names.has(title):
				names.append(title)
	var nouns := _alternation(TERMS_ANY_CASE)
	var rules := [
		"(?:(?:%s)\\s+(?:(?:%s)\\s+)?)?(?:%s)" % [_alternation(QUANTIFIERS), _alternation(CLASSIFIERS), nouns],
		"(?:(?:%s)\\s*)?[+\\-−x]?\\d+(?:[.,]\\d+)?%%?(?:\\s*/\\s*\\d+(?:[.,]\\d+)?%%?)*(?:\\s+(?:%s))?" % [_alternation(NUMBER_LEADS), _alternation(UNITS)],
		"(?:%s)" % _alternation(EFFECTS),
		"(?:tăng|giảm)(?:\\s+(?:%s))?" % _alternation(STATS),
		"(?:không thể|không bao giờ|không|chỉ còn|chỉ(?! huy))\\s+[\\p{L}\\p{N}%]+(?:\\s+được)?",
	]
	for rule in rules:
		_pattern_cache.append(_word_regex(rule))
	_pattern_cache[0].set_meta(&"rank", 1)
	var exact := _word_regex("(?:%s)" % _alternation(names))
	exact.set_meta(&"exact", true)
	exact.set_meta(&"rank", 2)
	_pattern_cache.append(exact)
	return _pattern_cache

func _word_regex(body: String) -> RegEx:
	var pattern := RegEx.new()
	pattern.compile("(?<![\\p{L}\\p{N}])" + body + "(?![\\p{L}\\p{N}])")
	return pattern

## Longest first, so the regex prefers "Tháp cung" over "Tháp".
func _alternation(words: Array) -> String:
	var sorted := words.duplicate()
	sorted.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	var escaped: Array[String] = []
	for word in sorted:
		var safe := ""
		for c in String(word):
			safe += "\\" + c if ".+*?()[]{}|^$\\/".contains(c) else c
		escaped.append(safe.replace(" ", "\\s+"))
	return "|".join(escaped)

func _mark(label: RichTextLabel, text: String, px: int, highlight: Color) -> void:
	if _marked_font == null:
		_marked_font = FontVariation.new()
		_marked_font.base_font = HEAD
		_marked_font.spacing_glyph = HIGHLIGHT_SPACING
	label.push_font(_marked_font, px + HIGHLIGHT_GROW)
	label.push_outline_size(HIGHLIGHT_OUTLINE)
	label.push_outline_color(highlight.darkened(0.78))
	label.push_color(highlight)
	label.add_text(text)
	label.pop()
	label.pop()
	label.pop()
	label.pop()

## A short label before a colon, such as a key binding, reads as one marked phrase.
func _lead_end(caption: String) -> int:
	var colon := caption.find(":")
	return colon + 1 if colon >= 0 and colon <= 28 else 0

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

## A looping clip (encyclopedia_clip.gd) on the same ochre frame as a picture; the "Minh họa"
## placeholder when the clip has not been recorded.
func _clip(parent: Control, clip: String, min_size: Vector2) -> void:
	if not CLIP.has_clip(clip):
		_picture(parent,null,min_size)
		return
	var frame := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = OCHRE
	box.set_content_margin_all(8)
	box.border_width_bottom = 2
	box.border_color = Color("#a3835d")
	frame.add_theme_stylebox_override("panel",box)
	frame.custom_minimum_size = min_size
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(frame)
	var player: TextureRect = CLIP.new()
	frame.add_child(player)
	player.call(&"play", clip)

## Picture beside a text block: the lore by default.
func _lore_block(texture: Texture2D, heading := "encyclopedia.lore", body := "") -> void:
	_separate(self)
	var row := HBoxContainer.new()
	row.set_meta(&"block", true)
	row.add_theme_constant_override("separation",18)
	add_child(row)
	_picture(row,texture,Vector2(230,230))
	var column := _section(row,heading)
	# Beside the picture the name lines up with its top edge.
	(column.get_parent() as MarginContainer).add_theme_constant_override("margin_top",0)
	if body.is_empty():
		column.set_meta(&"story", true)
	_text(column,body if not body.is_empty() else _lore("lore"))

func show_view(index: int) -> void:
	view_index = index
	_render()
	(get_parent() as ScrollContainer).scroll_vertical = 0
	var tabs := find_children("*","Button",true,false)
	for button: Button in tabs:
		if button.button_pressed:
			button.grab_focus()
			break


## Hand-drawn stroke between two blocks: a fine point on the left that swells towards the right
## and ends rounded, with a slight wobble so it reads as ink rather than a ruled line.
class SectionStroke:
	extends Control
	var color := Color("#772e23")

	func _draw() -> void:
		var mid := size.y * 0.5
		draw_colored_polygon(SectionStroke.taper(Vector2(0, mid), Vector2(size.x, mid), size.y), color)

	## Ink stroke from a hairline at the start to its full width near the end, which rounds off.
	static func taper(from: Vector2, to: Vector2, width: float) -> PackedVector2Array:
		var steps := 40
		var along := to - from
		var normal := along.orthogonal().normalized()
		var widest := width * 0.5
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		for k in steps + 1:
			var t := float(k) / steps
			var half := 0.3 + (widest - 0.3) * pow(t, 0.75)
			# The thick end rounds off over its last few percent.
			half *= sqrt(clampf((1.0 - t) / 0.03, 0.0, 1.0)) if t > 0.97 else 1.0
			var wobble := sin(t * TAU * 1.3 + 0.4) * width * 0.03
			var point := from + along * t + normal * wobble
			top.append(point - normal * half)
			bottom.append(point + normal * half)
		bottom.reverse()
		return top + bottom

## Frame drawn with the section stroke, one stroke per side going round clockwise, padded so the
## text clears the ink.
class StrokeBox:
	extends MarginContainer
	var color := Color("#772e23")
	var width := 4.0

	func _init() -> void:
		for side in ["margin_left", "margin_right"]:
			add_theme_constant_override(side, 18)
		for side in ["margin_top", "margin_bottom"]:
			add_theme_constant_override(side, 14)
		resized.connect(queue_redraw)

	var _scroll: ScrollContainer

	## Show chevrons on the top and bottom stroke while the scroll area has more text that way,
	## since its bar stays hidden.
	func watch(scroll: ScrollContainer) -> void:
		_scroll = scroll
		# Room inside the frame for the chevrons, so they never cover text or fall outside the page.
		add_theme_constant_override("margin_top", 26)
		add_theme_constant_override("margin_bottom", 26)
		var bar := scroll.get_v_scroll_bar()
		bar.changed.connect(queue_redraw)
		bar.value_changed.connect(queue_redraw.unbind(1))

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-width * 0.5 - 1.0)
		var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
		for i in 4:
			draw_colored_polygon(SectionStroke.taper(corners[i], corners[(i + 1) % 4], width), color)
		if _scroll == null:
			return
		var bar := _scroll.get_v_scroll_bar()
		if bar.value > 1.0:
			_chevron(Vector2(size.x * 0.5, r.position.y + 12.0), -1.0)
		if bar.value + bar.page < bar.max_value - 1.0:
			_chevron(Vector2(size.x * 0.5, r.end.y - 12.0), 1.0)

	## A chevron just inside the stroke at center, pointing up (-1) or down (1).
	func _chevron(center: Vector2, way: float) -> void:
		var tip := center + Vector2(0, 7.0 * way)
		var back := center - Vector2(0, 7.0 * way)
		draw_colored_polygon(PackedVector2Array([tip, back + Vector2(-14, 0), center + Vector2(0, -1.0 * way), back + Vector2(14, 0)]), color)

