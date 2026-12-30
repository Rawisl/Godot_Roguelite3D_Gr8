class_name AllyPlate
extends Control
## What stands over an ally hero's head while the camera looks from above: its HP with its level in a small diamond at
## the left end, as on the commander's plate (CommanderPlate) but smaller and without a name. The HUD makes one for each
## ally (AllyPlates). Hidden while the ally is down.

## Metres over the ally's feet its lower edge stands, and pixels above that.
@export var head := 1.95
@export var gap := 6.0
## Pixels a metre takes on screen at which it has its full size, and the least and most it scales to.
@export var whole_at := 74.0
@export var least_scale := 0.72
@export var most_scale := 1.15
@export_range(0.0, 1.0) var low_share := 0.25
@export_group("Level")
@export var half := 14.0
@export var rim_width := 3.0
@export var rim_color := Color("#e2b56a")
@export var ink_color := Color("#12111a")
@export var edge_color := Color("#140b0d", 0.95)

var slot := 0
var ally: AllyHero
## False in the third-person view and while a boss enters.
var allowed := true

@onready var _hp: PlateHpBar = %Hp
@onready var _number: Label = %Number


func _ready() -> void:
	# After the camera has moved, so it does not trail the ally by a frame.
	process_priority = 100
	_hp.painted.connect(queue_redraw)
	_hp.item_rect_changed.connect(queue_redraw)
	EventBus.ally_hp_changed.connect(_on_hp_changed)
	EventBus.ally_upgraded.connect(_on_upgraded)
	EventBus.ally_returned.connect(_on_returned)
	hide()


func level() -> int:
	return int(_number.text)


func _process(_delta: float) -> void:
	_place()


## The bar and the diamond over its end in one mesh.
func _draw() -> void:
	var mesh := WoodMesh.new(get_canvas_item())
	mesh.stamp(_hp.shapes, get_global_transform().affine_inverse() * _hp.get_global_transform() * _hp.place, Color.WHITE)
	var at := _number.position + _number.size * 0.5
	mesh.fill(PlateLevel._gem(at, half + 2.0), edge_color)
	mesh.fill(PlateLevel._gem(at, half), rim_color)
	mesh.fill(PlateLevel._gem(at, half - rim_width), ink_color)
	mesh.flush()


func _on_hp_changed(p_slot: int, hp: int, max_hp: int) -> void:
	if p_slot == slot:
		_hp.set_hp(hp, max_hp, hp < max_hp * low_share)


func _on_upgraded(p_slot: int, new_level: int, _next_cost: int) -> void:
	if p_slot == slot:
		_number.text = str(new_level)


## Back at full HP: the bar shows it at once.
func _on_returned(p_slot: int) -> void:
	if p_slot == slot:
		_hp.reset()
		_hp.set_hp(ally.health.hp, ally.health.max_hp, false)


func _place() -> void:
	var camera := get_viewport().get_camera_3d()
	if not allowed or camera == null or not is_instance_valid(ally) or not ally.is_inside_tree() or ally.is_dead:
		visible = false
		return
	var over := ally.global_position + Vector3.UP * head
	visible = not camera.is_position_behind(over)
	if not visible:
		return
	var at := camera.unproject_position(over)
	var metre := camera.unproject_position(over + camera.global_basis.x).distance_to(at)
	var by := clampf(metre / whole_at, least_scale, most_scale)
	scale = Vector2.ONE * by
	position = (at - Vector2(size.x * 0.5, size.y + gap) * by).round()
