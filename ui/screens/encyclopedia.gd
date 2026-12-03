extends Control
## Encyclopedia: an index on the left, a pinned sheet on the right. Opened over the main menu (on
## the dialog layer) or over Pause (on the pause layer, with the run frozen); Back, Esc and
## cancel() take the sheet down and free it.

signal transition_finished
signal closed

const OAK := preload("res://ui/icons/wood/noticeboard_grain.png")
const STONE := preload("res://contents/assets/environment/menu_room/textures/wall.png")
const TYPE := preload("res://ui/theme/fonts/castle_serif_vi.tres")
# Edited from xkeril's CC0 recording "Turning page (heavy paper)", freesound.org/s/856497.
const PLACE := preload("res://audio/sfx/paper_place.wav")
const FALL := preload("res://audio/sfx/paper_fall.wav")
const STRIKE := preload("res://audio/sfx/nail_strike.wav")
const PULL := preload("res://audio/sfx/nail_pull.wav")

# Only index terms belong here. Page values stay blank until the content is written.
const INDEX := {
	"encyclopedia.huong_dan_choi": ["encyclopedia.muc_tieu", "encyclopedia.vong_mot_dot", "encyclopedia.hai_che_do_chi_huy", "panel.build.title", "hud.hazard.title", "encyclopedia.boss_va_cuong_no", "encyclopedia.loai_sat_thuong", "encyclopedia.bang_phim"],
	"encyclopedia.tien_te": ["summary.row.gold", "Mithril", "encyclopedia.uy_tin", "summary.row.prestige", "encyclopedia.xp", "menu.meta_shop"],
	"controls.group.build": ["tower.arrow", "tower.cannon", "tower.barricade", "skill.heal_station.name"],
	"encyclopedia.quan_dich": ["enemy.grunt", "enemy.archer", "enemy.sniper", "enemy.rider", "enemy.assassin", "enemy.suicide_squad", "enemy.captain", "enemy.knight", "enemy.undead", "enemy.brute", "encyclopedia.chua_gap"],
	"hud.offscreen.boss": ["enemy.bulwark", "enemy.skeletal_centipede"],
	"encyclopedia.ky_nang": ["skill.whirlwind.name", "skill.sword_wave.name", "skill.firebomb.name", "skill.blade_tempest.name", "skill.sharpness.name", "skill.armored.name", "skill.lifesteal.name", "skill.heal_station.name", "skill.vitality.name", "skill.mastery.name"],
	"panel.weapon.title": ["weapon.sword_base.name", "weapon.frost.name", "weapon.chain_lightning.name", "weapon.burn.name", "weapon.rampage.name", "weapon.swift.name"],
	"encyclopedia.thoi_tiet": [], "encyclopedia.modifier_dot": [], "encyclopedia.debuff": [], "encyclopedia.bo_bai_dot_quai": [],
}

@onready var sheet = %Sheet
@onready var entries: VBoxContainer = %Entries
var index_font := TYPE.duplicate() as FontVariation
var expanded := ""
var target := ""
var target_group := ""
var target_view := 0
var moving := false
var leaving := false
var groups := {}
var lists := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	index_font.variation_embolden = 0.8
	$Title.text = tr(&"encyclopedia.bach_khoa_toan_thu")
	$Back.text = tr(&"menu.back")
	$Back.pressed.connect(go_back)
	sheet.content.view_requested.connect(_pick_view)
	for group: String in INDEX:
		var parent := _button(group, false)
		entries.add_child(parent)
		groups[group] = parent
		parent.pressed.connect(_pick_group.bind(group))
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 1)
		%SubEntries.add_child(list)
		lists[group] = list
		list.hide()
		for item: String in INDEX[group]:
			var child := _button(item, true)
			list.add_child(child)
			child.pressed.connect(_pick_leaf.bind(group, item))
	_update_index()
	groups["encyclopedia.huong_dan_choi"].grab_focus()

func _button(caption: String, child: bool) -> Button:
	var b := Button.new()
	b.set_meta("caption", caption)
	b.text = tr(caption)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 58
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", index_font)
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_color_override("font_outline_color", Color.BLACK)
	b.add_theme_color_override("font_color", Color("#fff1d9"))
	b.add_theme_color_override("font_focus_color", Color("#ffe3a5"))
	b.add_theme_color_override("font_pressed_color", Color("#fff0d5"))
	b.add_theme_color_override("font_hover_color", Color("#ffe19a"))
	b.draw.connect(func():
		var y := b.size.y - 4
		if b.is_hovered() or b.has_focus() or b.button_pressed:
			b.draw_rect(Rect2(Vector2.ZERO, b.size), Color("#ffc58112"))
		var inset := 16 if child else 3
		var groove := PackedVector2Array([Vector2(inset,y), Vector2(b.size.x*0.31,y-1),
			Vector2(b.size.x*0.67,y), Vector2(b.size.x-4,y-1)])
		b.draw_polyline(groove, Color("#170e09"), 4 if child else 6, true)
		b.draw_set_transform(Vector2(0, 2 if child else 3))
		b.draw_polyline(groove, Color("#957048"), 1.5, true)
		b.draw_set_transform(Vector2.ZERO)
	)
	b.mouse_entered.connect(b.queue_redraw)
	b.mouse_exited.connect(b.queue_redraw)
	return b

func _pick_group(group: String) -> void:
	if leaving:
		return
	if INDEX[group].is_empty():
		expanded = ""
		_pick_leaf(group, group)
	else:
		expanded = "" if expanded == group else group
		$SubIndex.scroll_vertical = 0
		_update_index()

func _pick_leaf(group: String, item: String) -> void:
	if leaving:
		return
	if target != item or target_group != group:
		target_view = 0
	target = item
	target_group = group
	_update_index()
	_transition()

func _update_index() -> void:
	for group: String in INDEX:
		var open := group == expanded
		var active := open or (expanded.is_empty() and group == target_group)
		groups[group].add_theme_color_override("font_color", Color("#ffcf78") if active else Color("#f6e5c9"))
		lists[group].visible = open
		for child: Button in lists[group].get_children():
			var item: String = child.get_meta("caption")
			var chosen := target_group == group and target == item
			child.add_theme_color_override("font_color", Color("#ffcf78") if chosen else Color("#fff1d9"))

func _transition() -> void:
	if moving or _at_selected_page():
		return
	moving = true
	if not sheet.visible:
		sheet.scroll.modulate.a = 0.0
		sheet.show()
		await _slide(true)
		for i in 2:
			_sound(STRIKE)
			await _pin(i, 1.0)
	while not leaving and not _at_selected_page():
		if sheet.scroll.modulate.a > 0.0:
			await _fade_content(0.0, 0.12)
		if leaving:
			break
		if sheet.page != target or sheet.group != target_group:
			sheet.set_page(target_group, target)
		if sheet.content.view_index != target_view:
			sheet.content.show_view(target_view)
		await _fade_content(1.0, 0.18)
	moving = false
	transition_finished.emit()

func _at_selected_page() -> bool:
	return sheet.page == target and sheet.group == target_group and sheet.content.view_index == target_view

func _fade_content(opacity: float, duration: float) -> void:
	var distance := 0.0 if GameState.get_setting(&"reduced_motion", false) else 24.0
	var entering := opacity > 0.0
	sheet.content_shift = distance if entering else 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(sheet, "content_shift", 0.0 if entering else -distance, duration)
	tween.tween_property(sheet.scroll, "modulate:a", opacity, duration)
	await tween.finished

func _pick_view(index: int) -> void:
	if leaving:
		return
	target_group = sheet.group
	target = sheet.page
	target_view = index
	_update_index()
	_transition()

func _pin(index: int, value: float) -> void:
	var tween := create_tween()
	tween.tween_method(sheet.set_pin.bind(index), float(sheet.pins[index]), value, 0.32 if value == 0.0 else 0.25)
	await tween.finished

func _slide(arriving: bool) -> void:
	$PaperSound.stream = PLACE if arriving else FALL
	$PaperSound.pitch_scale = 1.23
	$PaperSound.play()
	var reduced: bool = GameState.get_setting(&"reduced_motion", false)
	var travel := 0.68 if arriving else 1.02
	_pose(0.0, arriving, reduced)
	var tween := create_tween()
	tween.tween_method(_pose.bind(arriving, reduced), 0.0, 1.0, travel)
	await tween.finished

func _pose(t: float, arriving: bool, reduced: bool) -> void:
	var loose := 1.0 - smoothstep(0.0, 1.0, t) if arriving else t
	var drift := 0.0
	var drop := 0.0
	var twist := 0.0
	var curl := 0.0
	if not reduced:
		if arriving:
			drop = loose * 0.16
			drift = loose * 0.04
			twist = loose * -0.08
			curl = loose * 0.85 + sin(t * PI) * 0.16
		else:
			drop = t * t * 1.15
			drift = sin(t * TAU) * t * 0.09
			twist = sin(t * TAU * 1.4) * t * 0.19
			curl = t * (0.5 + 0.8 * sin(t * TAU * 1.6))
	sheet.pivot_offset = Vector2(sheet.size.x * 0.5, 0)
	sheet.rotation = twist
	sheet.scale = Vector2(1.0, 1.0 - curl * 0.22)
	sheet.curl = curl
	sheet.offset_left = size.x * drift
	sheet.offset_right = sheet.offset_left
	sheet.offset_top = size.y * drop
	sheet.offset_bottom = sheet.offset_top
	sheet.modulate.a = smoothstep(0.0, 0.26, t) if arriving else 1.0 - smoothstep(0.66, 1.0, t)

func _sound(clip: AudioStream) -> void:
	$Hardware.stream = clip
	$Hardware.volume_db = -4.0
	$Hardware.play()

func _draw() -> void:
	draw_texture_rect(STONE, Rect2(Vector2.ZERO,size), true, Color("#514d45"))
	var left := Rect2(size * Vector2(.017,.045), size * Vector2(.178,.90))
	var middle := Rect2(Vector2(left.end.x, left.position.y), Vector2.ZERO)
	middle.end = Vector2(size.x * .396, left.end.y)
	var rail := Rect2(Vector2(middle.end.x, left.position.y), Vector2.ZERO)
	rail.end = size * Vector2(.983, .27)
	for rect: Rect2 in [left, middle, rail]:
		draw_rect(Rect2(rect.position+Vector2(4,7),rect.size),Color("#160e0bbb"))
		draw_texture_rect(OAK,rect,true,Color("#a79580"))
		draw_rect(rect,Color("#39271d"),false,6)
		draw_rect(rect.grow(-9),Color("#a78253"),false,1.5)
		for x: float in [rect.position.x+18,rect.end.x-18]:
			for y: float in [rect.position.y+18,rect.end.y-18]:
				draw_circle(Vector2(x,y),5,Color("#312820"),true,-1,true)
				draw_circle(Vector2(x-1,y-1),3,Color("#ac9474"),true,-1,true)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()

func go_back() -> void:
	if leaving:
		return
	leaving = true
	if moving:
		await transition_finished
	if sheet.visible:
		for i in [1, 0]:
			_sound(PULL)
			await _pin(i, 0.0)
		await _slide(false)
		sheet.hide()
	closed.emit()
	queue_free()


## Esc on the dialog layer calls this through ScreenManager.close_top_dialog.
func cancel() -> void:
	go_back()


## Opens the sheet on one page, as if the player had picked it in the index. False when the
## page is not in the index.
func open_page(group: String, item: String) -> bool:
	if not INDEX.has(group) or (item != group and not item in INDEX[group]):
		return false
	if item != group:
		expanded = group
	_pick_leaf(group, item)
	return true
