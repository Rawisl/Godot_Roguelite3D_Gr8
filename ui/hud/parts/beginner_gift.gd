class_name BeginnerGift
extends Control
## What the beginner run hands over (BeginnerRun.gift): its icon grows in the middle of the screen
## with its name, then flies to its place on the HUD, where a ring goes out from it. The fight stands
## still meanwhile, for as long as the run says (BeginnerData.gift_hold and gift_flight). A weapon that
## broke comes the same way, grey and cracked, and flies to the weapon cell.

const ICONS := {
	BeginnerSteps.GIFT_DASH: preload("res://art/icons/dash_icon.png"),
	BeginnerSteps.GIFT_BATTLE_CRY: preload("res://art/icons/battle_cry_icon.png"),
	BeginnerSteps.GIFT_ITEM_MITHRIL: preload("res://art/icons/mithril_icon.png"),
	BeginnerSteps.GIFT_ITEM_POTION: preload("res://art/icons/ui/potion_icon.svg"),
	BeginnerSteps.GIFT_ITEM_SCROLL: preload("res://art/icons/ui/scroll_icon.svg"),
	BeginnerSteps.GIFT_ITEM_MITHRIL_PACK: preload("res://art/icons/mithril_icon.png"),
}

## Colour of the rings round the place the thing lands on. Palette `beginner_light`.
@export var ring_color := Color("#ffc83d")
## Real seconds the rings go out for once the thing has landed.
@export var ring_time := 1.1
## Seconds the icon takes to grow in the middle of the screen.
@export var grow_time := 0.3
@export var dash_cell: Control
@export var battle_cry_cell: Control
@export var mithril_label: Control
@export var supplies_bar: SuppliesBar
@export var weapon_cell: Control
## The icon of a weapon that broke. Palette `beginner_broken`.
@export var broken_tint := Color(0.4, 0.4, 0.4)

var _run: BeginnerRun
var _motion: Tween
## Where the thing lands, in this control's pixels.
var _target := Rect2()
## Real time the rings started, -INF while none show.
var _ring_from := -INF
var _reduced_motion := false

@onready var _dim := %Dim as ColorRect
@onready var _disc := %Disc as Control
@onready var _icon := %Icon as TextureRect
@onready var _caption := %Caption as Label
@onready var _name := %Name as Label
@onready var _ring := %Ring as Control
@onready var _crack := %Crack as CanvasItem


func _ready() -> void:
	hide()
	set_process(false)
	_run = BeginnerRun.find(get_tree())
	if _run == null:
		return
	_reduced_motion = GameState.get_setting(&"reduced_motion", false) == true
	_ring.draw.connect(_draw_ring)
	_run.gift_changed.connect(_on_gift_changed)


func _on_gift_changed(gift: StringName) -> void:
	if gift != &"":
		_play(gift)
		return
	# Landed, or the run let go of it on the way.
	if _motion != null:
		_motion.kill()
	for part: CanvasItem in [_dim, _disc, _caption, _name]:
		part.modulate.a = 0.0
	if _target.has_area() and _run.is_active() and not _reduced_motion:
		_ring_from = TimeManager.real_time
		set_process(true)
	else:
		hide()


func _play(gift: StringName) -> void:
	if _motion != null:
		_motion.kill()
	show()
	set_process(false)
	_ring_from = -INF
	_ring.queue_redraw()
	_target = Rect2()
	var broken := gift == BeginnerSteps.GIFT_BROKEN
	_crack.visible = broken
	_icon.modulate = broken_tint if broken else Color.WHITE
	_caption.text = tr(&"beginner.gift.broken_caption" if broken else &"beginner.gift.caption")
	if broken:
		var weapon := load(RunState.WEAPON_DATA_PATH % _run.broken_weapon()) as WeaponData
		_icon.texture = weapon.icon if weapon != null else null
		_name.text = tr(weapon.name_key) if weapon != null else ""
	else:
		_icon.texture = ICONS.get(gift)
		_name.text = tr("beginner.gift.%s" % gift).format({"count": _run.smithy_mithril})
	_disc.pivot_offset = _disc.size * 0.5
	_disc.position = size * 0.5 - _disc.size * 0.5
	_disc.scale = Vector2.ONE * (1.0 if _reduced_motion else 0.2)
	for part: CanvasItem in [_dim, _disc, _caption, _name]:
		part.modulate.a = 0.0
	var grow := minf(grow_time, _run.data.gift_hold)
	_motion = create_tween().set_ignore_time_scale().set_parallel()
	for part: CanvasItem in [_dim, _disc, _caption, _name]:
		_motion.tween_property(part, "modulate:a", 1.0, grow * 0.6)
	_motion.tween_property(_disc, "scale", Vector2.ONE, grow).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_motion.chain().tween_interval(_run.data.gift_hold - grow)
	_motion.chain().tween_callback(_fly.bind(gift))


## From the middle of the screen to the place it belongs to, shrinking to the size of that place.
func _fly(gift: StringName) -> void:
	_target = _target_of(gift)
	var time: float = _run.data.gift_flight
	var end := _target.get_center() - _disc.size * 0.5
	var shrink := clampf(maxf(_target.size.x, _target.size.y) / _disc.size.x, 0.3, 1.0)
	_motion = create_tween().set_ignore_time_scale().set_parallel()
	_motion.tween_property(_disc, "position", end, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_property(_disc, "scale", Vector2.ONE * shrink, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_motion.tween_property(_dim, "modulate:a", 0.0, time)
	_motion.tween_property(_caption, "modulate:a", 0.0, time * 0.4)
	_motion.tween_property(_name, "modulate:a", 0.0, time * 0.4)


## The place on the HUD the thing goes to; the dash button of a phone is drawn by its controls.
func _target_of(gift: StringName) -> Rect2:
	var place: Control = null
	match gift:
		BeginnerSteps.GIFT_DASH:
			var phone := get_parent().get_node_or_null(^"PhoneControls")
			if phone != null:
				return get_global_transform().affine_inverse() * (phone.call(&"dash_rect") as Rect2)
			place = dash_cell
		BeginnerSteps.GIFT_BATTLE_CRY:
			place = battle_cry_cell
		BeginnerSteps.GIFT_ITEM_MITHRIL, BeginnerSteps.GIFT_ITEM_MITHRIL_PACK:
			place = mithril_label.get_node_or_null(^"Row/Icon") as Control if mithril_label != null else null
		BeginnerSteps.GIFT_ITEM_POTION, BeginnerSteps.GIFT_ITEM_SCROLL:
			var item := TownSupplies.POTION if gift == BeginnerSteps.GIFT_ITEM_POTION else TownSupplies.SCROLL
			place = supplies_bar.get_slot(item) if supplies_bar != null else null
		BeginnerSteps.GIFT_BROKEN:
			place = weapon_cell
	if place == null:
		return Rect2(size * 0.5 - Vector2.ONE * 40.0, Vector2.ONE * 80.0)
	return get_global_transform().affine_inverse() * place.get_global_rect()


func _process(_delta: float) -> void:
	_ring.queue_redraw()
	if TimeManager.real_time - _ring_from >= ring_time:
		_ring_from = -INF
		set_process(false)
		hide()


## A ring that stays on the place and fades, and two that go out from it.
func _draw_ring() -> void:
	if _ring_from == -INF:
		return
	var t := clampf((TimeManager.real_time - _ring_from) / ring_time, 0.0, 1.0)
	var center := _target.get_center()
	var radius := maxf(_target.size.x, _target.size.y) * 0.5 + 4.0
	for i in 2:
		var k := clampf(t * 1.5 - i * 0.4, 0.0, 1.0)
		if k > 0.0 and k < 1.0:
			_ring.draw_arc(center, radius + 48.0 * k, 0.0, TAU, 64, Color(ring_color, 1.0 - k), 2.0 + 5.0 * (1.0 - k), true)
	_ring.draw_arc(center, radius, 0.0, TAU, 64, Color(ring_color, 1.0 - t * t), 5.0, true)
