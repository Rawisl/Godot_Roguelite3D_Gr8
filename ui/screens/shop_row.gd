class_name ShopRow
extends PanelContainer
signal buy_pressed

## Items without art of their own borrow a crate until ui/icons/shop/<id lower case>.png exists: a
## file dropped there is used at once.
const ART_OVERRIDES := {
	&"CMD_LEVEL_CAP": "cmd_hp",
	&"EXTRA_TOWERS": "fort_hp",
	&"START_GOLD": "gold_pct",
	&"START_LEVEL": "run_xp",
	&"FREE_CARDS": "fox_head_start",
	&"START_POTIONS": "cmd_hp",
	&"FREE_REROLLS": "fox_head_start",
	&"SWAP_COOLDOWN": "run_xp",
	&"FALL_COST": "fort_hp",
	&"REVIVE_BUFF": "emg_repair",
}

## Pixels from the cursor to the corner of the detail panel.
const TIP_OFFSET := Vector2(20, 24)
## Width the detail text wraps at.
const TIP_WIDTH := 340.0

@onready var _buy: Button = %BuyButton

var _arrival: Tween
## The detail panel (level, effect, next level, price gap, note), shown the moment the cursor or
## focus lands on the row instead of after the engine's tooltip delay.
var _tip: PanelContainer
var _tip_label: Label
var _details := ""

func reset_arrival() -> void:
	if _arrival:
		_arrival.kill()
	modulate.a = 1.0
	%Art.position = Vector2.ZERO
	%Art.rotation = 0.0

func drop_after(delay: float) -> void:
	reset_arrival()
	modulate.a = 0.0
	%Art.position.y = -95.0
	_arrival = create_tween().set_ignore_time_scale(true)
	_arrival.tween_interval(delay)
	_arrival.tween_property(self, "modulate:a", 1.0, 0.12)
	_arrival.parallel().tween_property(%Art, "position:y", 0, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_arrival.tween_callback(_land)
	_arrival.tween_property(%Art, "position:y", -5, 0.065).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_arrival.parallel().tween_property(%Art, "rotation_degrees", 1.0, 0.065)
	_arrival.tween_property(%Art, "position:y", 0, 0.10)
	_arrival.parallel().tween_property(%Art, "rotation_degrees", 0, 0.13)

func topple(delay: float, direction: float) -> void:
	if _arrival:
		_arrival.kill()
	if is_zero_approx(modulate.a):
		return
	var art: Control = %Art
	art.pivot_offset = art.size * Vector2(0.5 + 0.25 * direction, 0.95)
	_arrival = create_tween().set_ignore_time_scale(true)
	_arrival.tween_interval(delay)
	_arrival.tween_property(art, "rotation_degrees", direction * 8.0, 0.12)
	_arrival.tween_property(art, "position:y", art.size.y * 0.55, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_arrival.parallel().tween_property(art, "rotation_degrees", direction * 17.0, 0.22)
	_arrival.parallel().tween_property(self, "modulate:a", 0.0, 0.14).set_delay(0.08)
	_arrival.tween_callback(AudioManager.play.bind(&"plank_impact"))

func _land() -> void:
	%Art.pivot_offset = %Art.size * Vector2(0.5, 0.95)
	AudioManager.play(&"plank_impact")

func _ready() -> void:
	_buy.pressed.connect(buy_pressed.emit)
	for changed in [_buy.mouse_entered, _buy.mouse_exited, _buy.focus_entered, _buy.focus_exited]:
		changed.connect(_highlight)
	for entered in [mouse_entered, _buy.mouse_entered, %NameLabel.mouse_entered, _buy.focus_entered]:
		entered.connect(_show_tip)
	_buy.focus_exited.connect(_hide_tip)
	set_process(false)

## The engine tooltip waits for its delay; the detail panel replaces it, so it is never shown.
func _get_tooltip(_at_position: Vector2) -> String:
	return ""

func _process(_delta: float) -> void:
	var hovered := get_viewport().gui_get_hovered_control()
	var inside := hovered != null and (hovered == self or is_ancestor_of(hovered))
	if not is_visible_in_tree() or (not inside and not _buy.has_focus(true)):
		_hide_tip()
		return
	_place_tip()

func _exit_tree() -> void:
	_hide_tip()

func _show_tip() -> void:
	if _details.is_empty() or not is_visible_in_tree():
		return
	if _tip == null:
		_make_tip()
	_tip_label.text = _details
	_tip.visible = true
	_place_tip()
	set_process(true)

func _hide_tip() -> void:
	if _tip != null:
		_tip.visible = false
	set_process(false)

func _make_tip() -> void:
	_tip = PanelContainer.new()
	_tip.top_level = true
	_tip.z_index = 200
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	_tip.add_theme_stylebox_override(&"panel", get_theme_stylebox(&"panel", &"TooltipPanel"))
	_tip_label = Label.new()
	_tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size.x = TIP_WIDTH
	_tip_label.add_theme_color_override(&"font_color", get_theme_color(&"font_color", &"TooltipLabel"))
	_tip_label.add_theme_font_size_override(&"font_size", get_theme_font_size(&"font_size", &"TooltipLabel"))
	_tip.add_child(_tip_label)
	add_child(_tip)

## Next to the cursor, kept inside the screen.
func _place_tip() -> void:
	var size := _tip.get_combined_minimum_size()
	var screen := get_viewport().get_visible_rect()
	var pos := get_global_mouse_position() + TIP_OFFSET
	pos.x = clampf(pos.x, screen.position.x, maxf(screen.end.x - size.x, screen.position.x))
	pos.y = clampf(pos.y, screen.position.y, maxf(screen.end.y - size.y, screen.position.y))
	_tip.global_position = pos

func _highlight() -> void:
	var active := not _buy.disabled and (_buy.is_hovered() or _buy.has_focus(true))
	%Art.self_modulate = Color(1.22, 1.17, 1.06) if active else Color.WHITE

func show_item(item: ShopItem, level: int, balance: int, busy: bool) -> void:
	var cost := item.get_next_cost(level)
	var art_id := String(item.id).to_lower()
	if not ResourceLoader.exists("res://ui/icons/shop/%s.png" % art_id):
		art_id = ART_OVERRIDES.get(item.id, art_id)
	%Art.texture = load("res://ui/icons/shop/%s.png" % art_id)
	%NameLabel.text = tr(item.name_key)
	%Price.text = tr(&"shop.max") if cost < 0 else UiFormat.tr_fmt(&"shop.price", {"cost": cost})
	_buy.disabled = busy or cost < 0
	_highlight()
	_buy.accessibility_name = "%s · %s" % [%NameLabel.text, %Price.text]
	var level_text := UiFormat.tr_fmt(&"shop.upgrade_count", {"level": level}) if item.repeatable else UiFormat.tr_fmt(&"shop.level", {"level": level, "max": item.get_max_level()})
	var details := PackedStringArray([level_text,
		_effect_text(item,level)])
	if cost >= 0:
		details.append(UiFormat.tr_fmt(&"shop.next", {"effect":_effect_text(item,level+1)}))
	if cost > balance:
		details.append(UiFormat.tr_fmt(&"shop.need", {"value":cost-balance}))
	if item.note_key != &"":
		details.append(tr(item.note_key))
	_details = "\n".join(details)
	# Kept for readers of the row (tests, screen readers); _get_tooltip keeps the engine from showing it.
	tooltip_text = _details
	_buy.accessibility_description = _details
	if _tip != null and _tip.visible:
		_tip_label.text = _details

func _effect_text(item: ShopItem, level: int) -> String:
	var effect := item.get_effect(level)
	var value := String.num(effect, 0) if absf(effect) >= float(ShopItem.MAX_INT) else UiFormat.num(effect)
	return UiFormat.tr_fmt(item.effect_key, {"value": value})
