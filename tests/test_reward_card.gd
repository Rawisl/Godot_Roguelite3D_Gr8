extends Control
## Test for the REWARD_PICK card look: the frame and the named band per kind, only the kind, picture, tier, name and price on it, hover /
## press / picked effects on UI time while the game is paused, the greyed state, Reduced motion, the tier ring, the
## tier rhombus, the bright border of an upgrade, the kind of damage, the tags and the price pill.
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
	for type in [&"RewardCard", &"RewardCardTitle", &"RewardCardLevel", &"RewardFrameActive", &"RewardFramePassive",
			&"RewardFrameStat", &"RewardKindActive", &"RewardKindPassive", &"RewardKindStat"]:
		_check("the theme has the %s variation" % type, THEME.get_type_variation_base(type) != &"")
	for state in [&"normal", &"hover", &"pressed", &"disabled", &"picked"]:
		_check("RewardCard has a '%s' style" % state, THEME.has_stylebox(state, &"RewardCard"))

	_check("the round icon material is a shader material", load("res://art/materials/round_icon.tres") is ShaderMaterial)
	for key in [&"reward.price", &"reward.price.free"]:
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
		frames[kind] = (frame.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color
		var band_color := (band.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color
		_check("%s: the kind band takes the frame colour" % kind, band_color.is_equal_approx(frames[kind]))
		var label := card.get_node("%Kind") as Label
		_check("%s: the band names the kind as the lesson does" % kind,
			label.text == tr("beginner.kinds." + String(kind).to_lower()) and _contrast(label.get_theme_color(&"font_color"), band_color) >= 4.5)
		var tags := card.find_child("Tags", true, false) as SkillTagRow
		var texts := card.find_children("*", "Label", true, false).filter(func(l: Label) -> bool:
			return l.is_visible_in_tree() and not tags.is_ancestor_of(l))
		_check("%s: the only texts are the kind, the name and the tags" % kind,
			texts.size() == 2 and texts.has(label) and texts.has(card.get_node("%Name")))
		_check("%s: everything fits on the card" % kind,
			(card.get_node("Margin") as Control).get_combined_minimum_size().y <= card.custom_minimum_size.y)
		var data := load(SKILLS[kind]) as SkillData
		_check("%s: the tooltip still tells what it does" % kind, UiFormat.plain(SkillText.description(data, 2)) in card.tooltip_text)
	_run_tag_table_checks()
	await _run_layout_checks("plain", false)
	await _run_layout_checks("described", true)
	PhoneInput.enabled = true
	await _run_layout_checks("plain on a phone", false)
	await _run_layout_checks("described on a phone", true)
	await _run_phone_tag_checks()
	PhoneInput.enabled = false
	_run_tag_contrast_checks()
	_check("the three kinds have different frame colours",
		frames[&"ACTIVE"] != frames[&"PASSIVE"] and frames[&"PASSIVE"] != frames[&"STAT"] and frames[&"ACTIVE"] != frames[&"STAT"])
	var active_frame: Color = frames[&"ACTIVE"]
	var passive_frame: Color = frames[&"PASSIVE"]
	var stat_frame: Color = frames[&"STAT"]
	_check("the active frame is red", active_frame.r > active_frame.g * 2.0 and active_frame.r > active_frame.b * 2.0)
	_check("the passive frame is green", passive_frame.g > passive_frame.r and passive_frame.g > passive_frame.b)
	_check("the stat frame is black", stat_frame.get_luminance() < 0.1)

	var card: RewardCard = cards[&"PASSIVE"]
	var bg := (card.get_theme_stylebox(&"normal") as StyleBoxFlat).bg_color
	var name_ratio := _contrast((card.get_node("%Name") as Label).get_theme_color(&"font_color"), bg)
	_check("the name reads on the card (contrast %.1f)" % name_ratio, name_ratio >= 4.5)

	# Effects run on UI time: the game is paused on this screen.
	get_tree().paused = true
	card.process_mode = Node.PROCESS_MODE_ALWAYS
	card.mouse_entered.emit()
	await _wait_real(0.3)
	_check("hover clearly grows the card while the game is paused",
		is_equal_approx(card.scale.x, card.hover_scale) and card.hover_scale >= 1.15)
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
	_check("a greyed card dims its frame", (other.get_node("%Frame") as Panel).modulate.a < 1.0)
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


## Every card that needs tags has one to three, all of them known and named.
func _run_tag_table_checks() -> void:
	var config := SkillTagRow.CONFIG
	var pool := load("res://data/config/reward_pool.tres") as RewardPool
	var ids := pool.skills.map(func(data: SkillData) -> StringName: return data.id)
	var wrong: Array[StringName] = []
	for data in pool.skills:
		var untagged := data.tower_upgrade or (data.kind == SkillData.Kind.STAT and data.tower_type == &"")
		for high: bool in [false, true]:
			var count := config.tags_of(data.id, high).size()
			if (count != 0) if untagged else (count < 1 or count > 3):
				wrong.append(data.id)
	_check("every skill and tower card has one to three tags, stat cards and tower upgrades none %s" % [wrong], wrong.is_empty())
	var stray: Array = []
	for table: Dictionary in [config.cards, config.cards_high]:
		for id: StringName in table:
			if not ids.has(id):
				stray.append(id)
			for tag in table[id]:
				if config.group_of(tag) == &"":
					stray.append(tag)
	for id: StringName in config.cards_high:
		var data := pool.skills[ids.find(id)]
		if data.single_tier or data.kind != SkillData.Kind.ACTIVE:
			stray.append(id)
	_check("the table names only cards of the pool, known tags and skills with a tier pair %s" % [stray], stray.is_empty())
	var unnamed: Array[StringName] = []
	for group in SkillTagConfig.GROUPS:
		for tag: StringName in config.get(group):
			if tr(SkillTagConfig.name_key(tag)) == String(SkillTagConfig.name_key(tag)):
				unnamed.append(tag)
	_check("every tag has a name %s" % [unnamed], unnamed.is_empty())
	var ordered: Array[StringName] = [&"burst", &"stun", &"immune"]
	_check("the tags come in the order of the groups", config.tags_of(&"sky_blade", false) == ordered)


func _tag_names(card: RewardCard) -> Array[String]:
	var out: Array[String] = []
	for chip in card.find_child("Tags", true, false).find_children("*", "PanelContainer", true, false):
		out.append((chip.get_child(0) as Label).text)
	return out


## Every card of the pool, at each of its tiers: the right damage kind and tags, and every part at the same place and
## of the same size as on the other cards. A described card shows its whole text in the lines kept for it.
func _run_layout_checks(look: String, described: bool) -> void:
	var pool := load("res://data/config/reward_pool.tres") as RewardPool
	var tested := CARD_SCENE.instantiate() as RewardCard
	tested.described = described
	add_child(tested)
	tested.size = tested.custom_minimum_size
	var row := tested.find_child("Tags", true, false) as SkillTagRow
	var damage := row.get_node("Damage") as Control
	var chips := row.get_node("Chips") as Control
	var name_label := tested.get_node("%Name") as Label
	var parts: Array[Control] = [tested.get_node("%KindBand"), tested.get_node("%Icon"), name_label, damage, chips]
	var desc := tested.get_node("%Desc") as Label
	if described:
		parts.append(desc)
	var lines := tested.phone_desc_lines if PhoneInput.enabled else tested.desc_lines
	var long: Array[StringName] = []
	var places: Array[Vector2] = []
	var moved: Array[StringName] = []
	var wide: Array[StringName] = []
	var wrong: Array[StringName] = []
	for data in pool.skills:
		var low := SkillRunner.REWARD_CONFIG.tier_of(data.id)
		var active := data.kind == SkillData.Kind.ACTIVE
		for tier: int in ([low] if data.single_tier or not active else [low, low + 1]):
			tested.show_card({"id": data.id, "kind": StringName(SkillData.Kind.keys()[data.kind]), "data": data,
				"tier": tier, "is_new": true, "level": 0, "next_level": 1})
			await get_tree().process_frame
			await get_tree().process_frame
			var now: Array[Vector2] = []
			for part in parts:
				var rect := part.get_global_rect()
				now.append(Vector2(rect.position.y, rect.size.y))
			if places.is_empty():
				places = now
			if now != places:
				moved.append(data.id)
			var least := (tested.get_node("Margin") as Control).get_combined_minimum_size()
			if least.x > tested.size.x or least.y > tested.size.y or name_label.get_line_count() > 1:
				wide.append(data.id)
			if desc.get_line_count() > lines or desc.get_visible_line_count() < desc.get_line_count():
				long.append(data.id)
			var want: Array[String] = []
			for tag in SkillTagRow.CONFIG.tags_of(data.id, tier > low):
				want.append(tr(SkillTagConfig.name_key(tag)))
			var kind := tr("damage." + Enums.damage_type_key(data.damage_type).to_lower()) if active else ""
			var shown := (damage.get_child(1) as Label).text if damage.get_child_count() > 0 else ""
			if _tag_names(tested) != want or shown != kind:
				wrong.append(data.id)
	_check("%s: each card shows its damage kind and its tags %s" % [look, wrong], wrong.is_empty())
	_check("%s: every part keeps its place and size from card to card %s" % [look, moved], moved.is_empty())
	_check("%s: the names take one line and nothing runs off the card %s" % [look, wide], wide.is_empty())
	_check("%s: the text shows only on a described card" % look, desc.is_visible_in_tree() == described)
	if described:
		_check("%s: every description fits in %d lines %s" % [look, lines, long], long.is_empty())
	tested.queue_free()


## On a phone the tags are larger, and three long ones wrap inside the card instead of running off it.
func _run_phone_tag_checks() -> void:
	var card := _new_card(&"ACTIVE")
	var data := load("res://data/skills/perfect_rhythm.tres") as SkillData
	card.show_card({"id": data.id, "kind": &"PASSIVE", "data": data, "is_new": true, "level": 0, "next_level": 1})
	await get_tree().process_frame
	await get_tree().process_frame
	var row := card.find_child("Tags", true, false) as SkillTagRow
	var chips := row.get_node("Chips") as Control
	var inside := chips.get_children().all(func(chip: Control) -> bool:
		return chips.get_global_rect().grow(0.5).encloses(chip.get_global_rect()))
	_check("a phone shows larger tags", (chips.get_child(0).get_child(0) as Label).get_theme_font_size(&"font_size")
		== row.phone_tag_size and row.phone_tag_size > row.tag_size)
	_check("three long tags stay inside their rows on a phone", chips.get_child_count() == 3 and inside)
	card.queue_free()


func _run_tag_contrast_checks() -> void:
	var card := _new_card(&"ACTIVE")
	var bg := (card.get_theme_stylebox(&"normal") as StyleBoxFlat).bg_color
	for type: StringName in [&"RewardDamagePhysical", &"RewardDamageMagic"]:
		_check("%s reads on the card" % type, _contrast(THEME.get_color(&"font_color", type), bg) >= 4.5)
	for type: StringName in SkillTagRow.CHIP_STYLES.values():
		var fill := (THEME.get_stylebox(&"panel", type) as StyleBoxFlat).bg_color
		_check("%s: the tag reads on its chip" % type, _contrast(THEME.get_color(&"font_color", &"RewardTagLabel"), fill) >= 4.5)
	card.queue_free()


## The tier shows on the ring and the rhombus; the price pill reads free for 0 and
## turns light red when unaffordable.
func _run_tier_and_price_checks() -> void:
	var data := _card_data(&"ACTIVE")
	data["tier"] = 1
	var card := _new_card(&"ACTIVE")
	await get_tree().process_frame
	card.show_card(data)
	await get_tree().process_frame

	# The icon: plain art over a ring of the card's tier; the tier rhombus on its lower right.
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
	_check("the rhombus names the tier", badge.visible and badge.letter() == "B")
	var badge_mid := badge.position + badge.size * 0.5
	_check("the rhombus sits on the icon's lower right, inside the card", badge_mid.x > icon.size.x * 0.5
		and badge_mid.y > icon.size.y * 0.5 and card.get_global_rect().encloses(badge.get_global_rect()))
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
	_check("the tooltip of a skill card tells no level", not tr(&"reward.level.up").get_slice("{", 0) in card.tooltip_text
		and not tr(&"reward.card.tip").get_slice("\n", 1).get_slice("{", 0) in card.tooltip_text)
	var stat_data := load("res://data/skills/mastery.tres") as SkillData
	card.show_card({"id": &"mastery", "data": stat_data, "kind": &"STAT", "tier": 0, "level": 1, "next_level": 2, "is_new": false})
	_check("that of a stat card taken again tells its level", card.tooltip_text.begins_with(
		UiFormat.tr_fmt(&"reward.level.up", {"from": 1, "to": 2})))
	card.show_card(data)
	var no_tier := data.duplicate()
	no_tier.erase("tier")
	card.show_card(no_tier)
	_check("a card without a tier shows no rhombus", not badge.visible)

	# The price pill.
	card.set_price(0, true)
	var pill := card.get_node("Price") as Control
	var price := card.get_node("Price/Row/Amount") as Label
	var coin := card.get_node("Price/Row/Coin") as TextureRect
	_check("a free card reads free", pill.visible and price.text == tr(&"reward.price.free") and not coin.visible)
	card.set_price(250, false)
	_check("the pill shows the price and a coin", price.text == "250" and coin.visible)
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
	_check("the name ends above the pill",
		(card.get_node("%Name") as Label).get_global_rect().end.y <= pill.get_global_rect().position.y + 0.5)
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


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[test] OK   %s" % label)
	else:
		_fail += 1
		print("[test] FAIL %s" % label)
