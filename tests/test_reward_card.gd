extends Control
## Test for the REWARD_PICK card look: theme variations per kind, readable colours, hover / press /
## picked effects on UI time while the game is paused, the greyed state and Reduced motion.
## Not shipped. Run with F6, prints OK/FAIL per case then quits.

const CARD_SCENE: PackedScene = preload("res://ui/screens/reward_card.tscn")
const THEME: Theme = preload("res://ui/theme/main_theme.tres")
const SKILLS := {
	&"ACTIVE": "res://data/skills/firebomb.tres",
	&"PASSIVE": "res://data/skills/sharpness.tres",
	&"STAT": "res://data/skills/vitality.tres",
}

const MERGE_RECIPE: MergeRecipe = preload("res://data/config/merge_blade_tempest.tres")
const ICON_PATHS: Array[String] = [
	"res://data/skills/firebomb.tres",
	"res://data/skills/whirlwind.tres",
	"res://data/skills/sword_wave.tres",
]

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
			&"RewardKindActive", &"RewardKindPassive", &"RewardKindStat", &"RewardFrameMerge", &"RewardKindMerge"]:
		_check("the theme has the %s variation" % type, THEME.get_type_variation_base(type) != &"")
	for state in [&"normal", &"hover", &"pressed", &"disabled", &"picked"]:
		_check("RewardCard has a '%s' style" % state, THEME.has_stylebox(state, &"RewardCard"))

	_check("the round icon material is a shader material", load("res://art/materials/round_icon.tres") is ShaderMaterial)
	for key in [&"reward.kind.merge", &"reward.level.merge", &"reward.merge.plus", &"reward.merge.equals", &"reward.merge.arrow"]:
		_check("the locale has %s" % key, tr(key) != String(key))
	_check("Blade Tempest has the new description",
		tr(&"skill.blade_tempest.desc") == "Xoay kiếm nhanh quanh bản thân, phóng kiếm khí ra và gây sát thương lên kẻ địch xung quanh")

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
	var active_slot := Color(1, 0.78431374, 0.23921569, 1)
	var passive_slot := Color(0.47843137, 0.30980393, 0.627451, 1)
	_check("active and passive frames match their slot groups on the screen",
		(frames[&"ACTIVE"] as Color).is_equal_approx(active_slot) and (frames[&"PASSIVE"] as Color).is_equal_approx(passive_slot))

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
	await _run_hint_checks()
	await _run_merge_card_checks()
	await _run_merge_anim_checks()
	await _run_merge_interrupt_checks()
	await _run_merge_hover_and_invalid_checks()


## A made-up ACTIVE skill with the icon of one of the real ones.
func _fake_skill(id: StringName, icon_index: int) -> SkillData:
	var data := SkillData.new()
	data.id = id
	data.kind = SkillData.Kind.ACTIVE
	data.name_key = &"skill.firebomb.name"
	data.icon = (load(ICON_PATHS[icon_index]) as SkillData).icon
	return data


func _fake_recipe(a_id: StringName, b_id: StringName, result_id: StringName, icon_shift := 0) -> MergeRecipe:
	var recipe := MergeRecipe.new()
	recipe.ingredient_a = _fake_skill(a_id, 0)
	recipe.ingredient_b = _fake_skill(b_id, 1)
	recipe.result = _fake_skill(result_id, (2 + icon_shift) % 3)
	return recipe


func _hint_card(hints: Array) -> RewardCard:
	var card := CARD_SCENE.instantiate() as RewardCard
	add_child(card)
	card.size = card.custom_minimum_size
	var data := load(SKILLS[&"ACTIVE"]) as SkillData
	card.show_card({"id": data.id, "kind": &"ACTIVE", "data": data, "is_new": true, "level": 0,
			"next_level": 1, "hints": hints})
	return card


func _merge_card(recipe: MergeRecipe) -> RewardCard:
	var card := CARD_SCENE.instantiate() as RewardCard
	add_child(card)
	card.size = card.custom_minimum_size
	card.show_card({"id": recipe.result.id, "kind": &"MERGE", "slot_kind": &"ACTIVE", "level": 0,
			"next_level": 1, "is_new": true, "data": recipe.result, "recipe": recipe, "hints": []})
	return card


func _center(node: Control) -> Vector2:
	return node.get_global_transform() * (node.size * 0.5)


func _collect(node: Node, out: Array[Node]) -> void:
	out.append(node)
	for child in node.get_children():
		_collect(child, out)


func _run_hint_checks() -> void:
	var plain := _hint_card([])
	await get_tree().process_frame
	await get_tree().process_frame
	var icon := plain.get_node("%Icon") as TextureRect
	_check("no hints: the hint column and its spacer are hidden",
		not (plain.get_node("%Hints") as Control).visible and not (plain.get_node("%HintSpacer") as Control).visible)
	_check("no hints: the big icon is centred on the card", absf(_center(icon).x - _center(plain).x) <= 1.0)
	var legacy := _new_card(&"ACTIVE")
	_check("a card dictionary without hints still shows", legacy.visible and not (legacy.get_node("%Hints") as Control).visible)

	var recipe := _fake_recipe(&"hint_a", &"hint_b", &"hint_r")
	var one := _hint_card([recipe])
	await get_tree().process_frame
	await get_tree().process_frame
	var one_icon := one.get_node("%Icon") as TextureRect
	var hints := one.get_node("%Hints") as Control
	_check("one hint: one RewardMergeHint in the column", hints.visible and hints.get_child_count() == 1
		and hints.get_child(0) is RewardMergeHint)
	var hint := hints.get_child(0) as RewardMergeHint
	_check("the hint shows the result icon in a round material",
		hint.texture == recipe.result.icon and hint.material is ShaderMaterial)
	_check("the hint sits right of the big icon", hint.get_global_rect().position.x >= one_icon.get_global_rect().end.x)
	_check("the hint is level with the big icon", absf(_center(hint).y - _center(one_icon).y) <= 1.0)
	_check("a hint does not move the big icon off the card centre", absf(_center(one_icon).x - _center(one).x) <= 1.0)
	_check("the hint is 48 px and the spacer matches it",
		hint.size.is_equal_approx(Vector2(48, 48)) and (one.get_node("%HintSpacer") as Control).size.x == 48.0)
	_check("the hint stays inside the card margin", hint.get_global_rect().end.x <= one.get_global_rect().end.x - 20.0)
	_check("a hint lets clicks reach the card", hint.mouse_filter == Control.MOUSE_FILTER_PASS)
	_check("the hint asks Godot for its tooltip", hint.tooltip_text != "")

	var tip_node := hint._make_custom_tooltip("") as Control
	var nodes: Array[Node] = []
	_collect(tip_node, nodes)
	var textures: Array[Texture2D] = []
	var dots: Array[RewardMergeHint.Dots] = []
	var labels_ok := true
	var label_count := 0
	for node in nodes:
		if node is TextureRect:
			textures.append((node as TextureRect).texture)
		elif node is RewardMergeHint.Dots:
			dots.append(node)
		elif node is Label:
			label_count += 1
			labels_ok = labels_ok and ((node as Label).text in [tr(&"reward.merge.plus"), tr(&"reward.merge.equals")])
	_check("tooltip: ingredient, ingredient, result icons in order",
		textures == [recipe.ingredient_a.icon, recipe.ingredient_b.icon, recipe.result.icon])
	_check("tooltip: two dot rows of the ingredients' max level in the tip colour",
		dots.size() == 2 and dots[0].count == recipe.ingredient_a.get_max_level()
		and dots[1].count == recipe.ingredient_b.get_max_level()
		and dots[0].color == one.tip_dot_color and dots[1].color == one.tip_dot_color)
	_check("tooltip: no text but + and =", label_count == 2 and labels_ok)
	tip_node.free()

	var r1 := _fake_recipe(&"x", &"y", &"p", 0)
	var r2 := _fake_recipe(&"x", &"z", &"q", 1)
	var two := _hint_card([r1, r2])
	await get_tree().process_frame
	await get_tree().process_frame
	var col := two.get_node("%Hints") as Control
	var two_icon := two.get_node("%Icon") as TextureRect
	var h1 := col.get_child(0) as RewardMergeHint
	var h2 := col.get_child(1) as RewardMergeHint
	_check("two hints: recipe order is kept", col.get_child_count() == 2 and h1.texture == r1.result.icon
		and h2.texture == r2.result.icon)
	_check("two hints: stacked top to bottom", h1.position.y < h2.position.y)
	var mid_y := (h1.get_global_rect().position.y + h2.get_global_rect().end.y) * 0.5
	_check("two hints: the column is centred on the big icon", absf(mid_y - _center(two_icon).y) <= 1.0)
	_check("two hints: the column is no taller than the big icon and stays in the card",
		col.size.y <= two_icon.custom_minimum_size.y and h2.get_global_rect().end.y <= two_icon.get_global_rect().end.y + 1.0)
	_check("two hints: the big icon stays centred", absf(_center(two_icon).x - _center(two).x) <= 1.0)

	# Reusing the card for a plain offer drops the old hints.
	var data := load(SKILLS[&"ACTIVE"]) as SkillData
	two.show_card({"id": data.id, "kind": &"ACTIVE", "data": data, "is_new": true, "level": 0, "next_level": 1, "hints": []})
	await get_tree().process_frame
	_check("reusing the card clears the hints", col.get_child_count() == 0 and not col.visible)
	for c: Node in [plain, legacy, one, two]:
		c.queue_free()


func _run_merge_card_checks() -> void:
	var card := _merge_card(MERGE_RECIPE)
	await get_tree().process_frame
	await get_tree().process_frame
	var frame := card.get_node("%Frame") as Panel
	var band := card.get_node("%KindBand") as PanelContainer
	var label := card.get_node("%Kind") as Label
	_check("merge card: frame and band take the merge variations",
		frame.theme_type_variation == &"RewardFrameMerge" and band.theme_type_variation == &"RewardKindMerge")
	_check("merge card: the band names the kind", label.text == tr(&"reward.kind.merge"))
	var ratio := _contrast(label.get_theme_color(&"font_color"), (band.get_theme_stylebox(&"panel") as StyleBoxFlat).bg_color)
	_check("merge card: the band label reads (contrast %.1f)" % ratio, ratio >= 4.5)
	var merge_frame := (frame.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color
	var others := true
	for kind in SKILLS:
		var other := _new_card(kind)
		var other_frame := (other.get_node("%Frame") as Panel).get_theme_stylebox(&"panel") as StyleBoxFlat
		others = others and other_frame.border_color != merge_frame
		other.queue_free()
	_check("merge card: the frame differs from the three old kinds", others)
	_check("merge card: the single icon and the hints are hidden",
		not (card.get_node("%Icon") as Control).visible and not (card.get_node("%Hints") as Control).visible
		and not (card.get_node("%HintSpacer") as Control).visible)
	_check("merge card: the merge area shows", (card.get_node("%MergeIcons") as Control).visible)
	_check("merge card: ingredient and result icons",
		(card.get_node("%IngredientA") as TextureRect).texture == MERGE_RECIPE.ingredient_a.icon
		and (card.get_node("%IngredientB") as TextureRect).texture == MERGE_RECIPE.ingredient_b.icon
		and (card.get_node("%MergeResult") as TextureRect).texture == MERGE_RECIPE.result.icon)
	var plus := card.get_node("%Plus") as Control
	var arrow := card.get_node("%Arrow") as Control
	var result := card.get_node("%MergeResult") as Control
	_check("merge card: the result is level with the plus sign", absf(_center(result).y - _center(plus).y) <= 1.0)
	_check("merge card: the arrow sits between the column and the result",
		_center(arrow).x > _center(plus).x and _center(arrow).x < _center(result).x)
	_check("merge card: level line reads new Lv1",
		(card.get_node("%Level") as Label).text == UiFormat.tr_fmt(&"reward.level.merge", {"level": 1}))
	_check("merge card: name of the result", (card.get_node("%Name") as Label).text == tr(MERGE_RECIPE.result.name_key))
	var icon_height := (card.get_node("%Icon") as Control).custom_minimum_size.y
	_check("merge card: the icon area is no taller than the single icon",
		(card.get_node("%MergeIcons") as Control).size.y <= icon_height
		and (card.get_node("%MergeIcons").get_node("MergeRow") as Control).size.y <= icon_height)
	var desc := card.get_node("%Desc") as Control
	_check("merge card: the description stays inside the card",
		desc.get_global_rect().end.y <= card.get_global_rect().end.y - 20.0)
	var ring := card.get_node("%MergeRing") as CanvasItem
	_check("merge card: the ring shows at zero progress",
		ring.visible and ring.material is ShaderMaterial
		and is_equal_approx((ring.material as ShaderMaterial).get_shader_parameter(&"progress"), 0.0))

	# A normal card in the same node brings the single icon back.
	var data := load(SKILLS[&"ACTIVE"]) as SkillData
	card.show_card({"id": data.id, "kind": &"ACTIVE", "data": data, "is_new": true, "level": 0, "next_level": 1, "hints": []})
	_check("a normal card after a merge card: the single icon is back",
		(card.get_node("%Icon") as Control).visible and not (card.get_node("%MergeIcons") as Control).visible)
	card.queue_free()


func _merge_total_time(card: RewardCard) -> float:
	return card.merge_shrink_time + card.merge_gather_time + card.merge_pop_time + card.merge_fly_time \
		+ 3.0 * card.merge_arc_time + card.merge_hold_time + card.merge_blink_time + card.merge_settle_time


func _run_merge_anim_checks() -> void:
	# Normal cards: choosing, then chosen, in the same frame.
	var normal := _new_card(&"PASSIVE")
	var order: Array[String] = []
	normal.choosing.connect(func(_c: Dictionary) -> void: order.append("choosing"))
	normal.chosen.connect(func(_c: Dictionary) -> void: order.append("chosen"))
	normal.pressed.emit()
	_check("a normal card sends choosing then chosen at once", order == ["choosing", "chosen"])
	normal.queue_free()

	# The effect runs on real time: a paused tree and x3 speed must not change it.
	var card := _merge_card(MERGE_RECIPE)
	await get_tree().process_frame
	await get_tree().process_frame
	card.process_mode = Node.PROCESS_MODE_ALWAYS
	var mat := (card.get_node("%MergeRing") as CanvasItem).material as ShaderMaterial
	var choosing: Array[Dictionary] = []
	var chosen: Array[Dictionary] = []
	card.choosing.connect(func(c: Dictionary) -> void: choosing.append(c))
	card.chosen.connect(func(c: Dictionary) -> void: chosen.append(c))
	get_tree().paused = true
	Engine.time_scale = 3.0
	card.pressed.emit()
	_check("merge card: choosing comes at once, chosen waits", choosing.size() == 1 and chosen.is_empty())
	await _wait_real(card.merge_shrink_time + 0.1)
	var fx := card.get_node("%FxLayer") as Control
	var dot_ok := fx.get_child_count() > 0
	for dot in fx.get_children():
		dot_ok = dot_ok and dot.get("color") == mat.get_shader_parameter(&"fill_color") 			and dot.get("core_color") == card.merge_dot_core_color and dot.get("glow_alpha") > 0.0
	_check("merge card: the dots take the ring fill colour", dot_ok)
	card.pressed.emit()
	await _wait_real(_merge_total_time(card) - card.merge_shrink_time + 0.15)
	Engine.time_scale = 1.0
	get_tree().paused = false
	_check("merge card: chosen comes once, after the effect, with the merge kind; a second press is ignored",
		chosen.size() == 1 and choosing.size() == 1 and chosen[0].get("kind") == &"MERGE")
	_check_merge_end_state(card, mat)
	card.queue_free()

	# Reduced motion jumps to the last frame and sends both signals in the same frame.
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", true)
	var quick := _merge_card(MERGE_RECIPE)
	await get_tree().process_frame
	await get_tree().process_frame
	var quick_order: Array[String] = []
	quick.choosing.connect(func(_c: Dictionary) -> void: quick_order.append("choosing"))
	quick.chosen.connect(func(_c: Dictionary) -> void: quick_order.append("chosen"))
	quick.pressed.emit()
	_check("reduced motion: choosing and chosen in the same frame", quick_order == ["choosing", "chosen"])
	_check_merge_end_state(quick, (quick.get_node("%MergeRing") as CanvasItem).material as ShaderMaterial)
	EventBus.settings_changed.emit(&"settings", &"reduced_motion", false)
	quick.queue_free()


## The offer is rebuilt while the effect runs (shrink, gather, flash, ring, blink, settle).
func _run_merge_interrupt_checks() -> void:
	var probe := _merge_card(MERGE_RECIPE)
	var shrink := probe.merge_shrink_time
	var flash_at := shrink + probe.merge_gather_time + probe.merge_pop_time + probe.merge_fly_time + 0.05
	var ring_at := flash_at + probe.merge_flash_time
	var settle_at := ring_at + 3.0 * probe.merge_arc_time + probe.merge_hold_time + probe.merge_blink_time + 0.1
	var total := _merge_total_time(probe)
	probe.queue_free()
	for at: float in [shrink * 0.5, shrink + 0.1, flash_at, ring_at + 0.2, settle_at, total - 0.1]:
		for fresh_merge in [false, true]:
			var card := _merge_card(MERGE_RECIPE)
			await get_tree().process_frame
			await get_tree().process_frame
			var chosen: Array[Dictionary] = []
			card.chosen.connect(func(c: Dictionary) -> void: chosen.append(c))
			card.pressed.emit()
			await _wait_real(at)
			var label := "rebuilt at %.2fs%s" % [at, " (merge card)" if fresh_merge else ""]
			if fresh_merge:
				card.show_card(card._card)
			else:
				card.show_card(_card_data(&"ACTIVE"))
			await _wait_real(total + 0.2)
			var result := card.get_node("%MergeResult") as CanvasItem
			var mat := (card.get_node("%MergeRing") as CanvasItem).material as ShaderMaterial
			_check("%s: no chosen for the old card" % label, chosen.is_empty())
			_check("%s: result and icon are plain white" % label,
				result.modulate == Color.WHITE and (card.get_node("%Icon") as CanvasItem).modulate == Color.WHITE)
			_check("%s: no dots left" % label, (card.get_node("%FxLayer") as Control).get_child_count() == 0)
			_check("%s: scale and position are back" % label,
				result.scale == Vector2.ONE and (result as Control).position.x == 0.0)
			if fresh_merge:
				_check("%s: the ring is empty" % label, is_zero_approx(mat.get_shader_parameter(&"progress")))
				_check("%s: the ingredients are back" % label,
					(card.get_node("%MergeColumn") as CanvasItem).modulate == Color.WHITE)
			card.queue_free()


## Hover and press must not fight the effect's own transform; an invalid recipe must not break the card.
func _run_merge_hover_and_invalid_checks() -> void:
	var card := _merge_card(MERGE_RECIPE)
	await get_tree().process_frame
	await get_tree().process_frame
	card.pressed.emit()
	await _wait_real(card.anim_time + 0.1)
	var before := card.scale.x
	card.mouse_entered.emit()
	card.button_down.emit()
	await _wait_real(card.anim_time + 0.1)
	var held := card.scale.x
	card.mouse_exited.emit()
	card.button_up.emit()
	await _wait_real(card.anim_time + 0.1)
	_check("merge effect: hover and press leave the card scale alone",
		is_equal_approx(held, before) and is_equal_approx(card.scale.x, before))
	card.reset_merge()
	_check("reset_merge: ends the effect, no dots left",
		(card.get_node("%FxLayer") as Control).get_child_count() == 0)
	card.queue_free()

	var broken := MergeRecipe.new()
	broken.ingredient_a = _fake_skill(&"bad_a", 0)
	broken.result = _fake_skill(&"bad_r", 2)
	var bad_card := CARD_SCENE.instantiate() as RewardCard
	add_child(bad_card)
	bad_card.size = bad_card.custom_minimum_size
	bad_card.show_card({"id": &"bad_r", "kind": &"MERGE", "slot_kind": &"ACTIVE", "level": 0,
			"next_level": 1, "is_new": true, "data": broken.result, "recipe": broken, "hints": []})
	_check("invalid recipe: the merge card shows no ingredient icons and does not crash",
		(bad_card.get_node("%IngredientA") as TextureRect).texture == null)
	bad_card.queue_free()


func _check_merge_end_state(card: RewardCard, mat: ShaderMaterial) -> void:
	var result := card.get_node("%MergeResult") as Control
	_check("merge end: all three arcs are full", is_equal_approx(mat.get_shader_parameter(&"progress"), 1.0))
	_check("merge end: the ingredient column is gone", is_zero_approx((card.get_node("%MergeColumn") as CanvasItem).modulate.a))
	_check("merge end: the result sits in the middle of the card", absf(_center(result).x - _center(card).x) <= 1.0)
	_check("merge end: the result is a little larger", is_equal_approx(result.scale.x, card.merge_settle_scale))


func _check(label: String, ok: bool) -> void:
	if ok:
		_pass += 1
		print("[test] OK   %s" % label)
	else:
		_fail += 1
		print("[test] FAIL %s" % label)
