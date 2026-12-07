class_name Slot
extends Node3D
## A fixed build position on the map. It also keeps RunState's per-slot records (is_starter,
## ruined_type, ruined_level) in step with its own state.

signal state_changed(slot: Slot, new_state: Enums.SlotState)

const RUBBLE_MODEL := preload("res://contents/assets/towers/rubble_model.tscn")
const DRAINED_HEAL_STATION_GROUP := &"drained_heal_station"
var _rubble_model: Node3D

@export var slot_id: StringName
@export var zone: Enums.SlotZone = Enums.SlotZone.GROUND
@export var allowed_types: Array[StringName] = []

var state: Enums.SlotState = Enums.SlotState.EMPTY
var tower: Tower = null

## Tower that was destroyed here; only set while RUINED (Rebuild, alerts, SUMMARY).
var last_data: TowerData = null
## Level of that tower; Rebuild restores the same type at this level.
var last_level: int = 0

## Last value from set_buildable_visible; the ring follows it when the state changes.
var _ring_on := false
var _phone_grid_hidden := false
## True while the tutorial hides this slot's ring (only the starter slots stay lit).
var _ring_suppressed := false
## Lit because the Frontline commander stands within slot_wheel_range.
var _ring_near := false
## Lit as the one slot the wheel would open (or has open) right now.
var _ring_focus := false

var facing: Vector3:
	get: return global_basis.x

@onready var marker: MeshInstance3D = %Marker
@onready var click_area: Area3D = %ClickArea
@onready var anchor: Marker3D = %TowerAnchor
@onready var rubble: StaticBody3D = %Rubble
@onready var rubble_shape: CollisionShape3D = %RubbleShape
@onready var rubble_obstacle: NavigationObstacle3D = %RubbleObstacle

func _ready() -> void:
	add_to_group("slot")
	# SelectionController is the only picker; it ray-casts layer 7 itself.
	click_area.input_ray_pickable = false
	if PhoneInput.enabled:
		var collider := click_area.get_node("CollisionShape3D") as CollisionShape3D
		var shape := collider.shape.duplicate() as BoxShape3D
		var ring_size := marker.get_aabb().size
		shape.size = Vector3(ring_size.x, shape.size.y, ring_size.z)
		collider.shape = shape

	if slot_id == &"":
		slot_id = StringName(name)

	_apply_state_visuals()
	set_buildable_visible(false)

# Each slot holds at most one structure; states EMPTY / OCCUPIED / RUINED
func set_state(new_state: Enums.SlotState) -> void:
	if new_state == state:
		return
	state = new_state
	if state != Enums.SlotState.OCCUPIED:
		_free_tower()
	if state != Enums.SlotState.RUINED:
		last_data = null
		last_level = 0
		if is_in_group(DRAINED_HEAL_STATION_GROUP):
			remove_from_group(DRAINED_HEAL_STATION_GROUP)
	_forget_in_run_state()
	_apply_state_visuals()
	state_changed.emit(self, state)
	EventBus.slot_state_changed.emit(slot_id, StringName(Enums.SlotState.keys()[state]))

func place_tower(t: Tower) -> void:
	if not is_free():
		push_warning("Slot %s: place_tower called while OCCUPIED" % slot_id)
		return
	t.scan_phase = _scan_phase()
	t.slot_id = slot_id
	# Melee units skip WALL towers and the tower refuses melee slots.
	if zone == Enums.SlotZone.WALL:
		t.add_to_group(&"tower_wall")
	else:
		# The body of a ground tower is a navigation bake source so units walk around it.
		t.add_to_group(NavRebaker.SOURCE_GROUP)
	anchor.add_child(t)
	t.transform = Transform3D.IDENTITY
	tower = t
	t.destroyed.connect(_on_tower_destroyed)
	set_state(Enums.SlotState.OCCUPIED)
	var rs := _run_state()
	if t.is_starter and rs != null:
		rs.is_starter[slot_id] = true

# Selling returns the slot to EMPTY
func clear_tower() -> void:
	set_state(Enums.SlotState.EMPTY)

## Removes the rubble and forgets the lost tower; only from RUINED. Free of charge.
func clear_rubble() -> bool:
	if state != Enums.SlotState.RUINED:
		return false
	set_state(Enums.SlotState.EMPTY)
	return true

func is_ground() -> bool:
	return zone == Enums.SlotZone.GROUND

## True while a GROUND slot holds a tower or its rubble, so it counts against the ground cap.
func uses_ground_space() -> bool:
	return is_ground() and (state == Enums.SlotState.OCCUPIED or state == Enums.SlotState.RUINED)

# A tower at 0 HP leaves rubble, the slot becomes RUINED
func _on_tower_destroyed(_t: Tower) -> void:
	ruin()

## Single entry point for destroying the tower here: HP = 0 and Overload both call this.
## Remembers type and level before the tower is freed so Rebuild can restore them.
func ruin() -> void:
	if state != Enums.SlotState.OCCUPIED or tower == null:
		return
	var data := tower.data
	var level := tower.level
	if tower is HealStation and (tower as HealStation).store_drained:
		add_to_group(DRAINED_HEAL_STATION_GROUP)
	set_state(Enums.SlotState.RUINED)
	last_data = data
	last_level = level
	var rs := _run_state()
	if rs != null:
		rs.ruined_type[slot_id] = data.id
		rs.ruined_level[slot_id] = level
	EventBus.tower_destroyed.emit(slot_id)

## Rebuild only applies to the same tower type that was destroyed here.
## This feature may be apply after MVP
## A different type is a normal level 1 build.
func can_rebuild(data: TowerData) -> bool:
	return (state == Enums.SlotState.RUINED and last_data != null
		and data != null and data.id == last_data.id)

## Rebuild price: build + all upgrades up to last_level, from TowerData (not invested_gold).
func get_rebuild_cost() -> int:
	if last_data == null:
		return 0
	return last_data.get_total_cost(last_level)

## Spread tower scans over scan_interval by slot_id (fraction 0..1).
func _scan_phase() -> float:
	return float(absi(rand_from_seed(hash(slot_id))[0]) % 1000) / 1000.0

func _free_tower() -> void:
	if tower != null and is_instance_valid(tower):
		if tower.destroyed.is_connected(_on_tower_destroyed):
			tower.destroyed.disconnect(_on_tower_destroyed)
		tower.queue_free()
	tower = null

# RUINED behaves like an empty slot
func is_free() -> bool:
	return (state == Enums.SlotState.EMPTY 
		or state == Enums.SlotState.RUINED)

# A tower type must fit the zone, and the slot's allowed_types when set
func allows(data: TowerData) -> bool:
	if data == null or not (zone in data.allowed_zones):
		return false
	return allowed_types.is_empty() or data.id in allowed_types

func can_build(data: TowerData) -> bool:
	return is_free() and allows(data)

# The ring only shows on slots that can still be built on
func set_buildable_visible(v: bool) -> void:
	_ring_on = v
	marker.visible = _ring_visible()

## An empty ground cell while the ground building limit is reached: dim, dashed ring.
func set_locked(v: bool) -> void:
	ShaderParams.set_param(marker, &"locked", 1.0 if v else 0.0)

func is_locked() -> bool:
	var value: Variant = ShaderParams.get_param(marker, &"locked")
	return value != null and float(value) > 0.5

## Mouse over the slot: the ring glows white.
func set_hovered(v: bool) -> void:
	ShaderParams.set_param(marker, &"hovered", 1.0 if v else 0.0)

## The slot picked for building: the ring glows golden brown.
func set_selected(v: bool) -> void:
	ShaderParams.set_param(marker, &"selected", 1.0 if v else 0.0)

## Frontline: the commander is close enough to open the slot wheel here. Shows on slots with a
## tower too.
func set_ring_near(v: bool) -> void:
	_ring_near = v
	ShaderParams.set_param(marker, &"near", 1.0 if v else 0.0)
	marker.visible = _ring_visible()

## Frontline: this is the slot the wheel opens, the brightest of the near ones.
func set_ring_focus(v: bool) -> void:
	_ring_focus = v
	ShaderParams.set_param(marker, &"focused", 1.0 if v else 0.0)
	marker.visible = _ring_visible()

## While the tutorial waits for the starter towers every other slot hides its ring.
func set_ring_suppressed(v: bool) -> void:
	_ring_suppressed = v
	marker.visible = _ring_visible()

func set_phone_grid_hidden(hidden: bool) -> void:
	_phone_grid_hidden = hidden
	marker.visible = _ring_visible()

func accepts_phone_selection() -> bool:
	return is_visible_in_tree() and (state == Enums.SlotState.OCCUPIED or marker.is_visible_in_tree())

func _ring_visible() -> bool:
	if _phone_grid_hidden:
		return state == Enums.SlotState.OCCUPIED
	# Phones show the whole grid while it is on, not only the cells around the commander.
	if PhoneInput.enabled and not _ring_suppressed and is_free():
		return true
	return not _ring_suppressed and ((_ring_on and is_free()) or _ring_near or _ring_focus)

func _run_state() -> RunState:
	if not is_inside_tree():
		return null
	return get_tree().get_first_node_in_group(&"run_state") as RunState

## Drops the records RunState keeps for this slot once the state they describe has ended.
func _forget_in_run_state() -> void:
	var rs := _run_state()
	if rs == null:
		return
	if state != Enums.SlotState.OCCUPIED:
		rs.is_starter.erase(slot_id)
	if state != Enums.SlotState.RUINED:
		rs.ruined_type.erase(slot_id)
		rs.ruined_level.erase(slot_id)

# RUINED shows rubble. Rubble blocks movement and is avoided by agents.
func _apply_state_visuals() -> void:
	var ruined := state == Enums.SlotState.RUINED
	# A new tower keeps no ring unless the commander stands by it
	marker.visible = _ring_visible()
	ShaderParams.set_param(marker, &"ruined", 1.0 if ruined else 0.0)
	if not is_free():
		set_hovered(false)
		set_selected(false)
	if ruined and _rubble_model == null:
		_rubble_model = RUBBLE_MODEL.instantiate() as Node3D
		rubble.add_child(_rubble_model)
	rubble.visible = ruined
	# Deferred: the state can change inside a physics callback (tower killed by a hit)
	rubble_shape.set_deferred(&"disabled", not ruined)
	rubble_obstacle.avoidance_enabled = ruined
	_update_rubble_nav_source(ruined)


## Rubble on a ground slot is a navigation bake source like the tower it replaced; the slot
## ring and the click collider never are.
func _update_rubble_nav_source(ruined: bool) -> void:
	if ruined and is_ground():
		rubble.add_to_group(NavRebaker.SOURCE_GROUP)
		return
	if rubble.is_in_group(NavRebaker.SOURCE_GROUP):
		rubble.remove_from_group(NavRebaker.SOURCE_GROUP)
