class_name Slot
extends Node3D
## A fixed build position on the Fortress wall. A tower is placed once; when it is destroyed the
## slot is RUINED: the rubble stays and nothing else is built on it. Only the souls of the dark point bring that tower
## back (revive).

signal state_changed(slot: Slot, new_state: Enums.SlotState)

const RUBBLE_MODEL := preload("res://contents/assets/towers/rubble_model.tscn")
## Breaths per second of the light column; Reduced motion holds it still.
const BEAM_PULSE := 0.45
var _rubble_model: Node3D

@export var slot_id: StringName
@export var zone: Enums.SlotZone = Enums.SlotZone.WALL
@export var allowed_types: Array[StringName] = []

var state: Enums.SlotState = Enums.SlotState.EMPTY
var tower: Tower = null

## Tower that was destroyed here; only set while RUINED.
var last_data: TowerData = null
## Level of that tower.
var last_level: int = 0
var _last_scene := ""

## Last value from set_buildable_visible; the ring follows it when the state changes.
var _ring_on := false

var facing: Vector3:
	get: return global_basis.x

@onready var marker: MeshInstance3D = %Marker
## Column of light over the free slot while the ring shows, so the places to build stand out from
## afar. Its material is shared by every slot.
@onready var beam: MeshInstance3D = %Beam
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

	_hold_beam(GameState.get_setting(&"reduced_motion", false) == true)
	EventBus.settings_changed.connect(func(_section: StringName, key: StringName, value: Variant) -> void:
		if key == &"reduced_motion":
			_hold_beam(value == true))
	_apply_state_visuals()
	set_buildable_visible(false)

# Each slot holds at most one structure; states EMPTY / OCCUPIED / RUINED
func set_state(new_state: Enums.SlotState) -> void:
	if new_state == state:
		return
	state = new_state
	if state != Enums.SlotState.OCCUPIED:
		_free_tower()
	_apply_state_visuals()
	state_changed.emit(self, state)
	EventBus.slot_state_changed.emit(slot_id, StringName(Enums.SlotState.keys()[state]))

func place_tower(t: Tower) -> void:
	if not is_free():
		push_warning("Slot %s: place_tower called on a slot that is not free" % slot_id)
		return
	_stand(t)

func _stand(t: Tower) -> void:
	t.scan_phase = _scan_phase()
	t.slot_id = slot_id
	# Melee units skip WALL towers and the tower refuses melee slots.
	t.add_to_group(&"tower_wall")
	anchor.add_child(t)
	t.transform = Transform3D.IDENTITY
	tower = t
	t.destroyed.connect(_on_tower_destroyed)
	set_state(Enums.SlotState.OCCUPIED)

# A tower at 0 HP leaves rubble, the slot becomes RUINED
func _on_tower_destroyed(_t: Tower) -> void:
	ruin()

## Single entry point for destroying the tower here: HP = 0 and Overload both call this.
func ruin() -> void:
	if state != Enums.SlotState.OCCUPIED or tower == null:
		return
	var data := tower.data
	var level := tower.level
	_last_scene = tower.scene_file_path
	set_state(Enums.SlotState.RUINED)
	last_data = data
	last_level = level
	EventBus.tower_destroyed.emit(slot_id)

## The tower that fell here stands again at the level it had, with all its HP. False without one.
func revive() -> bool:
	if state != Enums.SlotState.RUINED or last_data == null or _last_scene == "":
		return false
	var t := (load(_last_scene) as PackedScene).instantiate() as Tower
	t.level = last_level
	_stand(t)
	EventBus.tower_built.emit(slot_id, last_data.id)
	return true

## Spread tower scans over scan_interval by slot_id (fraction 0..1).
func _scan_phase() -> float:
	return float(absi(rand_from_seed(hash(slot_id))[0]) % 1000) / 1000.0

func _free_tower() -> void:
	if tower != null and is_instance_valid(tower):
		if tower.destroyed.is_connected(_on_tower_destroyed):
			tower.destroyed.disconnect(_on_tower_destroyed)
		tower.queue_free()
	tower = null

## Only an EMPTY slot takes a tower; a RUINED one only gets its own back.
func is_free() -> bool:
	return state == Enums.SlotState.EMPTY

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
	beam.visible = marker.visible

## Mouse over the slot: the ring glows white.
func set_hovered(v: bool) -> void:
	ShaderParams.set_param(marker, &"hovered", 1.0 if v else 0.0)

## The slot picked for building: the ring glows golden brown.
func set_selected(v: bool) -> void:
	ShaderParams.set_param(marker, &"selected", 1.0 if v else 0.0)

func _hold_beam(still: bool) -> void:
	var material := beam.get_surface_override_material(0) as ShaderMaterial
	if material != null:
		material.set_shader_parameter(&"pulse_speed", 0.0 if still else BEAM_PULSE)


func _ring_visible() -> bool:
	return _ring_on and is_free()

# RUINED shows rubble. Rubble blocks movement and is avoided by agents.
func _apply_state_visuals() -> void:
	var ruined := state == Enums.SlotState.RUINED
	marker.visible = _ring_visible()
	beam.visible = marker.visible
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
