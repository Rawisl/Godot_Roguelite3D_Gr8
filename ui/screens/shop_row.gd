class_name ShopRow
extends PanelContainer
signal buy_pressed

## Items without art of their own borrow a crate (placeholder until each gets its icon in ui/icons/shop/).
const ART_OVERRIDES := {
	&"CMD_LEVEL_CAP": "cmd_hp",
	&"EXTRA_TOWERS": "fort_hp",
	&"START_GOLD": "gold_pct",
}

@onready var _buy: Button = %BuyButton

var _arrival: Tween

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

func _highlight() -> void:
	var active := not _buy.disabled and (_buy.is_hovered() or _buy.has_focus())
	%Art.self_modulate = Color(1.22, 1.17, 1.06) if active else Color.WHITE

func show_item(item: ShopItem, level: int, balance: int, busy: bool) -> void:
	var cost := item.get_next_cost(level)
	var art_id: String = ART_OVERRIDES.get(item.id, String(item.id).to_lower())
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
	tooltip_text = "\n".join(details)
	_buy.tooltip_text = tooltip_text
	%NameLabel.tooltip_text = tooltip_text

func _effect_text(item: ShopItem, level: int) -> String:
	var effect := item.get_effect(level)
	var value := String.num(effect, 0) if absf(effect) >= float(ShopItem.MAX_INT) else UiFormat.num(effect)
	return UiFormat.tr_fmt(item.effect_key, {"value": value})
