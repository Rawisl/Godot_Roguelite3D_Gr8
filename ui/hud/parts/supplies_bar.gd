class_name SuppliesBar
extends HBoxContainer
## The carried shop items: the healing potion and the teleport scroll, each a
## round button with its count and its key (use_potion, use_scroll). Always shown in the run so
## the keys are known before anything is bought; a slot with none left stays grey, and both are grey
## in the Hazard room, where TownSupplies refuses them. Draws from EventBus
## signals only; a press asks the commander's TownSupplies, like the key does.

@onready var _potion: SupplySlot = %PotionSlot
@onready var _scroll: SupplySlot = %ScrollSlot

var _potions := 0
var _scrolls := 0
var _cast_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.supplies_changed.connect(_on_supplies_changed)
	EventBus.scroll_cast_changed.connect(_on_cast_changed)
	EventBus.hazard_trial_entered.connect(_set_locked.bind(true).unbind(2))
	EventBus.hazard_trial_exited.connect(_set_locked.bind(false).unbind(5))
	_potion.pressed.connect(_use.bind(TownSupplies.POTION))
	_scroll.pressed.connect(_use.bind(TownSupplies.SCROLL))
	_scroll.visible = GameConfig.recall_scroll_enabled
	if not _scroll.visible and not PhoneInput.enabled:
		# The potion alone keeps to the corner of the screen.
		alignment = BoxContainer.ALIGNMENT_END
	# Phones have no H and X keys: the slots are touched instead.
	if PhoneInput.enabled:
		for slot: SupplySlot in [_potion, _scroll]:
			slot.get_node(^"KeyCap").hide()
	_refresh()


## The slot of TownSupplies.POTION or TownSupplies.SCROLL.
func get_slot(item: StringName) -> SupplySlot:
	return _potion if item == TownSupplies.POTION else _scroll


func _set_locked(locked: bool) -> void:
	_potion.locked = locked
	_scroll.locked = locked


func _on_supplies_changed(potions: int, scrolls: int) -> void:
	_potions = potions
	_scrolls = scrolls
	_refresh()


func _on_cast_changed(seconds_left: float) -> void:
	_cast_left = seconds_left
	_refresh()


func _refresh() -> void:
	_potion.show_count(_potions)
	_scroll.show_count(_scrolls)
	var total := maxf(GameConfig.scroll_cast_time, 0.001)
	_scroll.show_cast(clampf(_cast_left / total, 0.0, 1.0), _cast_left)


func _use(item: StringName) -> void:
	var commander := get_tree().get_first_node_in_group(&"commander")
	var supplies := commander.get(&"town_supplies") as TownSupplies if commander != null else null
	if supplies == null:
		return
	if item == TownSupplies.POTION:
		supplies.use_potion()
	else:
		supplies.start_cast()
