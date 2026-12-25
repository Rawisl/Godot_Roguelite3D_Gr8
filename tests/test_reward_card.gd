extends Control
## Test for the REWARD_PICK card look: theme variations per kind, readable colours, hover / press /
## picked effects on UI time while the game is paused, the greyed state, Reduced motion, the rarity
## band naming only the kind, the tier ring, the tier rhombus, NEW and the price pill.
## Not shipped. Run with F6, prints OK/FAIL per case then quits.

const CARD_SCENE: PackedScene = preload("res://ui/screens/reward_card.tscn")
const THEME: Theme = preload("res://ui/theme/main_theme.tres")
const SKILLS := {
	&"ACTIVE": "res://data/skills/firebomb.tres",
	&"PASSIVE": "res://data/skills/sharpness.tres",
	&"STAT": "res://data/skills/vitality.tres",
}

var _pass := 0
var _fail := 0


func _ready() -> void:
	theme = THEME
	await _run()
	get_tree().paused = false
	print("[test] done: %d passed, %d failed" % [_pass, _fail])
	get_tree().quit(1 if _fail > 0 else 0)


func _card_data(kind: StringName) -> Dictionary:
	var data := load(SKILLS[kind]) as SkillData
	return {"id": data.id, "kind": kind, "data": data, "is_new": kind == &"ACTIVE", "level": 1, "next_level": 2}


func _new_card(kind: StringName) -> RewardCard:
	var card := CARD_SCENE.instantiate() as RewardCard
	add_child(card)
	card.size = card.custom_minimum_size
	card.show_card(_card_data(kind))
	return card


func _wait_real(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame


## WCAG contrast ratio between two colours.
func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _luminance(c: Color) -> float:
	var ch := func(v: float) -> float: return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * ch.call(c.r) + 0.7152 * ch.call(c.g) + 0.0722 * ch.call(c.b)


func _run() -> void:
	# Theme: one variation per part, one frame and band per kind.
	for type in [&"RewardCard", &"RewardCardTitle", &"RewardCardText", &"RewardCardLevel", &"RewardKindLabel",
			&"RewardKindLabelLight", &"RewardFrameActive", &"RewardFramePassive", &"RewardFrameStat",
			&"RewardKindActive", &"RewardKindPassive", &"RewardKindStat"]:
		_check("the theme has the %s variation" % type, THEME.get_type_variation_base(type) != &"")
	for state in [&"normal", &"hover", &"pressed", &"disabled", &"picked"]:
		_check("RewardCard has a '%s' style" % state, THEME.has_stylebox(state, &"RewardCard"))

	_check("the round icon material is a shader material", load("res://art/materials/round_icon.tres") is ShaderMaterial)
	for key in [&"reward.price", &"reward.price.free", &"reward.badge.new"]:
		_check("the locale has %s" % key, tr(key) != String(key))
	_check("Blade Tempest has the new description",
		tr(&"skill.blade_tempest.desc") == "Xoay kiếm liên tục, vừa chém kẻ địch quanh mình vừa phóng kiếm khí ra nhiều hướng.")

	var cards := {}
	for kind in SKILLS:
		cards[kind] = _new_card(kind)
	await get_tree().process_frame

	var frames := {}
	for kind: StringName in cards:
		var card: RewardCard = cards[kind]
		var frame := card.get_node("%Frame") as Panel
		var band := card.get_node("%KindBand") as PanelContainer
		_check("%s: frame and band take the kind's variations" % kind,
			frame.theme_type_variation == RewardCard.KIND_STYLES[kind][0] and band.theme_type_variation == RewardCard.KIND_STYLES[kind][1])
		var band_box := band.get_theme_stylebox(&"panel") as StyleBoxFlat
		frames[kind] = (frame.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color
		var label := card.get_node("%Kind") as Label
		var ratio := _contrast(label.get_theme_color(&"font_color"), band_box.bg_color)
		_check("%s: the kind label reads on its band (contrast %.1f)" % [kind, ratio], ratio >= 4.5)
		_check("%s: the kind is written, not only coloured" % kind, label.text != "")
	_check("the three kinds have different frame colours",
		frames[&"ACTIVE"] != frames[&"PASSIVE"] and frames[&"PASSIVE"] != frames[&"STAT"] and frames[&"ACTIVE"] != frames[&"STAT"])
	var active_frame: Color = frames[&"ACTIVE"]
	var passive_frame: Color = frames[&"PASSIVE"]
	var stat_frame: Color = frames[&"STAT"]
	_check("the active frame is red", active_frame.r > active_frame.g * 2.0 and active_frame.r > active_frame.b * 2.0)
	_check("the passive frame is green", passive_frame.g > passive_frame.r and passive_frame.g > passive_frame.b)
	_check("the stat frame is black", stat_frame.get_luminance() < 0.1)
	for kind: StringName in cards:
		var band_color := ((cards[kind] as RewardCard).get_node("%KindBand").get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color
		_check("%s: the kind band takes the frame colour" % kind, band_color.is_equal_approx(frames[kind]))

	var card: RewardCard = cards[&"PASSIVE"]
	var bg := (card.get_theme_stylebox(&"normal") as StyleBoxFlat).bg_color
	for part in [&"%Name", &"%Level", &"%Desc"]:
		var l := card.get_node(String(part)) as Label
		var ratio := _contrast(l.get_theme_color(&"font_color"), bg)
		_check("%s reads on the card (contrast %.1f)" % [part, ratio], ratio >= 4.5)

	# Effects run on UI time: the game is paused on this screen.
	get_tree().paused = true
	card.process_mode = Node.PROCESS_MODE_ALWAYS
	card.mouse_entered.emit()
	await _wait_real(0.3)
	_check("hover grows the card while the game is paused", is_equal_approx(card.scale.x, card.hover_scale))
	_check("a grown card draws over its neighbours", card.z_index > 0)
	card.mouse_exited.emit()
	await _wait_real(0.3)
	_check("leaving it settles back", is_equal_approx(card.scale.x, 1.0) and card.z_index == 0)

	var picked: Array[Dictionary] = []
	card.chosen.connect(func(c: Dictionary) -> void: picked.append(c))
	card.pressed.emit()
	await _wait_real(0.3)
	_check("pressing sends the card", picked.size() == 1 and picked[0].get("kind") == &"PASSIVE")
	_check("the picked card keeps its glow", card.is_picked() and card.get_theme_stylebox(&"disabled") == THEME.get_stylebox(&"picked", &"RewardCard"))
	_check("the picked card stays a little larger", is_equal_approx(card.scale.x, card.picked_scale))

	# The screen greys every card while it waits: the others dim, the picked one does not.
	for c: RewardCard in cards.values():
		c.disabled = true
	await get_tree().process_frame
	var other: RewardCard = cards[&"STAT"]
	_check("a greyed card dims its frame and band", (other.get_node("%Frame") as Panel).modulate.a < 1.0)
	_check("the picked card keeps its frame", (card.get_node("%Frame") as Panel).modulate.a == 1.0)
	other.mouse_entered.emit()
	await _wait_real(0.2)
	_check("a greyed card does not grow on hover", is_equal_approx(other.scale.x, 1.0))

	# The next offer resets the card.
	card.disabled = false
	card.show_card(_card_data(&"ACTIVE"))
	await get_tree().process_frame
	_check("a new offer clears the picked state", not card.is_picked() and is_equal_approx(card.scale.x, 1.0)
			and card.get_theme_stylebox(&"normal") == THEME.get_stylebox(&"normal", &"RewardCard"))

	# Reduced motion: instant changes.
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	card.mouse_entered.emit()
	_check("Reduced motion changes the size at once", is_equal_approx(card.scale.x, card.hover_scale))
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)

	get_tree().paused = false
	await _run_tier_and_price_checks()


## The tier shows on the ring and the rhombus, not on the band; the price pill reads free for 0 and
## turns light red when unaffordable.
func _run_tier_and_price_checks() -> void:
	var data := _card_data(&"ACTIVE")
	data["tier"] = 1
	var card := _new_card(&"ACTIVE")
	await get_tree().process_frame
	card.show_card(data)
	var kind_text := (card.get_node("%Kind") as Label).text
	_check("the band names only the kind", kind_text == tr(&"reward.kind.active"))
	await get_tree().process_frame

	# The icon: plain art over a ring of the card's tier; the tier rhombus on its right, NEW outside the ring.
	var skill: SkillData = data["data"]
	var icon := card.get_node("%Icon") as TextureRect
	var ring := icon.material as ShaderMaterial
	_check("the card shows the plain icon of its tier", skill.icon_plain != null and icon.texture == TierRing.plain_icon(skill, 1))
	for pair in SkillRunner.SKILLS:
		var low := TierRing.REWARD_CONFIG.tier_of(pair.id)
		_check("%s: the low tier keeps the plain icon" % pair.id, TierRing.plain_icon(pair, low) == pair.icon_plain)
		_check("%s: only a tier pair has a high icon" % pair.id, (pair.icon_high != null) != pair.single_tier)
		if not pair.single_tier:
			_check("%s: the high tier shows its own icon" % pair.id, TierRing.plain_icon(pair, low + 1) == pair.icon_high)
	_check("the ring takes the card's tier", ring != null and int(ring.get_shader_parameter(&"tier")) == 1)
	_check("each card has its own ring material", ring != TierRing.BASE)
	var badge := icon.get_node("TierBadge") as TierBadge
	var new_tag := icon.get_node("NewTag") as Label
	_check("the rhombus names the tier", badge.visible and badge.letter() == "B")
	_check("the rhombus sits right of the icon, centred on its height",
		badge.position.x >= icon.size.x and is_equal_approx(badge.position.y + badge.size.y * 0.5, icon.size.y * 0.5))
	var edge_mat := badge.get_node("Edge").material as ShaderMaterial
	var letter_mat := badge.get_node("Letter").material as ShaderMaterial
	_check("the rhombus edge takes the letter's gradient",
		edge_mat.get_shader_parameter(&"top_color") == letter_mat.get_shader_parameter(&"top_color")
		and edge_mat.get_shader_parameter(&"bottom_color") == letter_mat.get_shader_parameter(&"bottom_color"))
	_check("the rhombus face is dark with a white sheen", badge.face_color == Color("1c1f26") and badge.face_sheen.a > 0.0)
	var widths: Array[float] = []
	var glows: Array[Vector2] = []
	var sweeps: Array[bool] = []
	for t in 4:
		var sized := data.duplicate()
		sized["tier"] = t
		card.show_card(sized)
		widths.append(badge.size.x / icon.size.x)
		glows.append(badge.glow())
		sweeps.append(badge.sweeping())
	_check("every tier has the same rhombus size", widths.all(func(w: float) -> bool: return is_equal_approx(w, card.badge_ratio)))
	_check("a higher tier glows wider and brighter",
		glows[0].x < glows[1].x and glows[1].x < glows[2].x and glows[2].x < glows[3].x
		and glows[0].y < glows[1].y and glows[1].y < glows[2].y and glows[2].y < glows[3].y)
	_check("a light streak sweeps only the A and S rhombus", sweeps == [false, false, true, true])
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	_check("Reduced motion stops the streak", not badge.sweeping())
	# Where the streak touches a corner the cut can have no area at all, which cannot be drawn.
	var drawable := true
	for i in 60000:
		for piece in badge.sweep_pieces(i / 60000.0):
			drawable = drawable and not Geometry2D.triangulate_polygon(piece).is_empty()
	_check("every piece of the streak can be drawn, all the way across", drawable and badge.sweep_pieces(0.5).size() == 3)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	for t in 4:
		var sized := data.duplicate()
		sized["tier"] = t
		card.show_card(sized)
		_check("tier %s: the letter stays inside the rhombus edge" % badge.letter(), _letter_fits(badge))
	var lay := badge.layout()
	_check("the letter fills most of the rhombus", lay["cap"] >= badge.size.y * 0.3)
	_check("the letter leans right and is filled with a gradient", badge.lean > 0.0
		and (badge.get_node("Letter").material as ShaderMaterial).get_shader_parameter(&"top_color")
		!= (badge.get_node("Letter").material as ShaderMaterial).get_shader_parameter(&"bottom_color"))
	_check("the letter has a white shine", badge.shine_color.r > 0.9 and badge.shine_color.a > 0.0)
	card.show_card(data)
	_check("a new card shows NEW", new_tag.visible and new_tag.text == tr(&"reward.badge.new"))
	_check("NEW sits at the top left, slanted", new_tag.position.x + new_tag.size.x * 0.5 < icon.size.x * 0.5
			and new_tag.position.y + new_tag.size.y * 0.5 < icon.size.y * 0.5 and new_tag.rotation < 0.0)
	_check("NEW stays outside the ring", _tag_gap(new_tag, card) >= icon.size.x * 0.5)
	_check("a new card leaves out the level line", not (card.get_node("%Level") as Label).visible)
	card.pop_new()
	_check("NEW pops to twice its size", is_equal_approx(new_tag.scale.x, card.new_pop_scale) and card.new_pop_scale >= 2.0)
	var beats := 0
	var swollen := false
	var end := Time.get_ticks_msec() + int((card.new_pop_time * card.new_pop_count + 0.2) * 1000.0)
	while Time.get_ticks_msec() < end:
		await get_tree().process_frame
		var big := new_tag.scale.x > 1.5
		if big and not swollen:
			beats += 1
		swollen = big
	_check("NEW pops %d time" % card.new_pop_count, beats == card.new_pop_count and card.new_pop_count == 1)
	_check("NEW settles back to its size", new_tag.scale.is_equal_approx(Vector2.ONE))
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	card.pop_new()
	_check("Reduced motion keeps NEW still", new_tag.scale == Vector2.ONE)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	var desc_label := card.get_node("%Desc") as Label
	_check("the description is grey, left aligned and one pixel smaller than the card text",
		desc_label.get_theme_color(&"font_color") == Color(0.369, 0.353, 0.337, 1)
		and desc_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT
		and desc_label.get_theme_font_size(&"font_size") == THEME.get_font_size(&"font_size", &"RewardCardText") - 1)
	var level_up := data.duplicate()
	level_up["is_new"] = false
	card.show_card(level_up)
	_check("a stat card taken again shows its level line and no NEW",
		(card.get_node("%Level") as Label).visible and not new_tag.visible)
	var no_tier := data.duplicate()
	no_tier.erase("tier")
	card.show_card(no_tier)
	_check("a card without a tier shows no rhombus", not badge.visible)
	var tower := _card_data(&"STAT")
	tower["data"] = load("res://data/skills/tower_frost.tres")
	tower["is_new"] = true
	card.show_card(tower)
	_check("NEW stays clear of a square frame's corner",
		_tag_gap(new_tag, card) >= icon.size.x * 0.5 * TierRing.corner_reach(icon.texture))

	# The price pill.
	card.set_price(0, true)
	var pill := card.get_node("Price") as Control
	var price := card.get_node("Price/Row/Amount") as Label
	var coin := card.get_node("Price/Row/Coin") as TextureRect
	_check("a free card reads free", pill.visible and price.text == tr(&"reward.price.free") and not coin.visible)
	card.set_price(250, false)
	_check("the pill shows the price and a coin", price.text == "250" and coin.visible)
	_check("the price reads larger than the card text", price.get_theme_font_size(&"font_size") > THEME.get_font_size(&"font_size", &"RewardCardText"))
	var grey := card.get_node("Grey") as ColorRect
	card.disabled = true
	await get_tree().process_frame
	_check("a card the gold cannot pay is locked and turns black and white",
		card.is_locked() and grey.visible and card.get_node("GreyCopy").visible)
	_check("a locked card keeps its colours' brightness instead of fading",
		(card.get_node("%Frame") as Panel).modulate == Color.WHITE
		and card.get_theme_stylebox(&"disabled") == card.get_theme_stylebox(&"normal"))
	_check("the black and white layer covers the whole card", grey.get_index() == card.get_child_count() - 1
		and grey.size.is_equal_approx(card.size))
	_check("an unaffordable price reads in the short colour",
		price.get_theme_color(&"font_color") == card.price_short_color)
	var locked_new := card.get_node("%Icon/NewTag") as Label
	card.pop_new()
	_check("NEW does not pop on a card the gold cannot pay", locked_new.visible and locked_new.scale == Vector2.ONE)
	card.set_price(250, true)
	card.disabled = false
	_check("paying it brings the colours back", not card.is_locked() and not grey.visible)
	_check("an affordable price reads in gold", price.get_theme_color(&"font_color") == card.price_ok_color)
	_check("the pill flashes when the gold reaches the price", pill.modulate != Color.WHITE)
	await _wait_real(card.price_flash_time + 0.1)
	_check("the flash fades back", pill.modulate.is_equal_approx(Color.WHITE))
	card.set_price(250, true)
	_check("a price that stays affordable does not flash again", pill.modulate == Color.WHITE)
	await get_tree().process_frame
	var desc := card.get_node("%Desc") as Label
	_check("the description ends above the pill",
		desc.get_global_rect().end.y <= pill.get_global_rect().position.y + 0.5)
	card.queue_free()


## True when every corner of the leaning letter box, shine included, is inside the rhombus edge.
func _letter_fits(badge: TierBadge) -> bool:
	var lay := badge.layout()
	var half := badge.size.x * 0.5
	var limit := half - badge.size.x * badge.edge_ratio * sqrt(2.0)
	var spread: float = lay["cap"] * badge.shine_spread
	var box := Vector2(lay["width"] * 0.5 + spread, lay["cap"] * 0.5 + spread)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var point: Vector2 = corner * box
		point.x -= badge.lean * point.y
		if absf(point.x) + absf(point.y) > limit:
			return false
	return true


## Distance from the icon's centre to the nearest point of a tag's letters (capitals and outline).
func _tag_gap(tag: Label, card: RewardCard) -> float:
	var half_ink := card.tag_ink(tag) * 0.5
	var icon := tag.get_parent() as Control
	var at := tag.position + tag.size * 0.5 - icon.size * 0.5
	var local := (-at).rotated(-tag.rotation)
	return (local - local.clamp(-half_ink, half_ink)).length()


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[test] OK   %s" % label)
	else:
		_fail += 1
		print("[test] FAIL %s" % label)
