extends "res://ui/screens/reward_drawer.gd"
## F6 sandbox. No changes to the run or player wallet.
const CARD := preload("res://ui/screens/reward_card.tscn")
const ACTIVE := ["whirlwind", "firebomb", "sword_wave"]
const PASSIVE := ["sharpness", "armored", "lifesteal"]
var ranks: Array[Label] = []
var cards: Array[RewardCard] = []
var gold := 100
var price := 0
var fee := 0
var deal := 0

func _ready() -> void:
	var bg := TextureRect.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if ResourceLoader.exists("res://itch_page/screenshot/1.png"):
		bg.texture = load("res://itch_page/screenshot/1.png")
	bg.gui_input.connect(_outside)
	super()
	roll.pressed.connect(_reroll)
	for i in 3:
		var slot := Control.new()
		tray.add_child(slot)
		slot.position = Vector2(24 + i * 288, 26)
		slot.scale = Vector2.ONE * 0.8
		var card := CARD.instantiate() as RewardCard
		slot.add_child(card)
		card.size = Vector2(340, 440)
		card.chosen.connect(_pick)
		cards.append(card)
		var rank := Label.new()
		slot.add_child(rank)
		rank.position = Vector2(12, 14)
		rank.size = Vector2(40, 38)
		rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank.mouse_filter = MOUSE_FILTER_IGNORE
		rank.add_theme_font_size_override("font_size", 24)
		ranks.append(rank)
	_refresh()

func _outside(event: InputEvent) -> void:
	if opened and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_toggle(false)

func _pick(_data: Dictionary) -> void:
	if not opened or gold < price:
		return
	gold -= price
	price = 20
	fee = 5
	deal += 1
	_refresh.call_deferred()

func _reroll() -> void:
	if not opened or gold < fee or (spin and spin.is_running()):
		return
	spin = create_tween().set_ignore_time_scale(true)
	spin.tween_method(_spin_frame, 0.0, 1.0, 0.48)
	gold -= fee
	fee = 5
	deal += 1
	_refresh()

func _refresh() -> void:
	if not opened:
		tab.accessibility_name = "Chọn thưởng"
	wallet.text = "%d Gold\n\n%s" % [gold, "Chọn · 0" if price == 0 else "Chọn · 20"]
	cost.text = "Đổi bài\n%s" % ("Miễn phí" if fee == 0 else "5 Gold")
	available = gold >= price
	roll.disabled = gold < fee
	tab.queue_redraw()
	for i in 3:
		var id: String = ACTIVE[(deal + i) % 3] if i < 2 else PASSIVE[deal % 3]
		var skill := load("res://data/skills/%s.tres" % id) as SkillData
		cards[i].show_card({"id": skill.id, "data": skill, "kind": &"ACTIVE" if i < 2 else &"PASSIVE",
			"is_new": true, "level": 0, "next_level": 1})
		cards[i].disabled = gold < price
		# Sample C/B tiers for the preview only.
		var rare := (deal + i) % 3 == 1
		var trim := StyleBoxFlat.new()
		trim.bg_color = Color("255877") if rare else Color("53504a")
		trim.set_corner_radius_all(9)
		trim.border_color = Color("8edfff") if rare else Color("d2c8b4")
		trim.set_border_width_all(2)
		ranks[i].text = "B" if rare else "C"
		ranks[i].add_theme_stylebox_override("normal", trim)
		ranks[i].add_theme_color_override("font_color", Color.WHITE)
