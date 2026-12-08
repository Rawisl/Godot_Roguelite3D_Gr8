class_name HazardPillar
extends StaticBody3D
## One laser pillar of the Hazard room. Built in code: a stone column whose height tells its order
## (pillar 1 is the lowest), a crystal on top that glows while it charges, and the beam it fires.
## One cut from the commander (sword or skill) reports `cut`; PillarSequence decides whether the
## cut was in order and breaks the pillar. It never targets anything by itself.

signal cut(pillar: HazardPillar)

const RADIUS := 0.7
const CRYSTAL_SIZE := 0.9
## How far the beam runs past the point it was aimed at (it ends in the floor behind it).
const BEAM_OVERSHOOT := 3.0
const BEAM_FLASH_TIME := 0.25
const WRONG_FLASH_TIME := 0.3
const STONE_COLOR := Color("#4b4266")
const CRYSTAL_IDLE := Color("#8f7bd6")
const CRYSTAL_CHARGE := Color("#ff4d6d")
const AIM_COLOR := Color(1.0, 0.35, 0.45, 0.35)
const LOCK_COLOR := Color(1.0, 0.15, 0.25, 0.75)
const BEAM_COLOR := Color(1.0, 0.85, 0.9, 1.0)
const WRONG_COLOR := Color("#ff2a2a")

## 1-based place in the firing and breaking order.
var order: int = 1
var height: float = 2.0
var broken: bool = false

var _column: MeshInstance3D
var _crystal: MeshInstance3D
var _crystal_material := StandardMaterial3D.new()
var _beam: MeshInstance3D
var _beam_material := StandardMaterial3D.new()
var _hurt_box: Area3D
var _beam_flash_left := 0.0
var _wrong_flash_left := 0.0
var _charge := 0.0


func setup(p_order: int, p_height: float) -> void:
	order = p_order
	height = p_height


func _ready() -> void:
	add_to_group(&"hazard_pillar")
	collision_layer = 1
	collision_mask = 0
	var body_shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = RADIUS
	cylinder.height = height
	body_shape.shape = cylinder
	body_shape.position.y = height * 0.5
	add_child(body_shape)

	# Owner of the HurtBox is this pillar: HitboxQuery returns it and the sword calls take_damage.
	_hurt_box = Area3D.new()
	_hurt_box.name = "HurtBox"
	_hurt_box.collision_layer = HitboxQuery.ENEMY_HURT_LAYER
	_hurt_box.collision_mask = 0
	_hurt_box.monitoring = false
	var hurt_shape := CollisionShape3D.new()
	var hurt_cylinder := CylinderShape3D.new()
	hurt_cylinder.radius = RADIUS + 0.2
	hurt_cylinder.height = height + CRYSTAL_SIZE
	hurt_shape.shape = hurt_cylinder
	hurt_shape.position.y = (height + CRYSTAL_SIZE) * 0.5
	_hurt_box.add_child(hurt_shape)
	add_child(_hurt_box)

	_column = MeshInstance3D.new()
	var column_mesh := CylinderMesh.new()
	column_mesh.top_radius = RADIUS * 0.85
	column_mesh.bottom_radius = RADIUS
	column_mesh.height = height
	var stone := StandardMaterial3D.new()
	stone.albedo_color = STONE_COLOR
	column_mesh.material = stone
	_column.mesh = column_mesh
	_column.position.y = height * 0.5
	add_child(_column)

	_crystal = MeshInstance3D.new()
	var crystal_mesh := PrismMesh.new()
	crystal_mesh.size = Vector3.ONE * CRYSTAL_SIZE
	_crystal_material.emission_enabled = true
	_crystal_material.albedo_color = CRYSTAL_IDLE
	_crystal_material.emission = CRYSTAL_IDLE
	crystal_mesh.material = _crystal_material
	_crystal.mesh = crystal_mesh
	_crystal.position.y = height + CRYSTAL_SIZE * 0.5
	add_child(_crystal)

	_beam = MeshInstance3D.new()
	var beam_mesh := BoxMesh.new()
	beam_mesh.size = Vector3(1.0, 1.0, 1.0)
	_beam_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mesh.material = _beam_material
	_beam.mesh = beam_mesh
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.top_level = true
	_beam.visible = false
	add_child(_beam)


func _process(delta: float) -> void:
	if _beam_flash_left > 0.0:
		_beam_flash_left -= delta
		if _beam_flash_left <= 0.0:
			_beam.visible = false
	if _wrong_flash_left > 0.0:
		_wrong_flash_left -= delta
		_paint_crystal()


## Point the beam leaves from: the crystal on top.
func get_muzzle() -> Vector3:
	return global_position + Vector3.UP * (height + CRYSTAL_SIZE * 0.5)


## Sword and skills land here. Only the commander counts; the pillar takes no HP.
func take_damage(damage_input: Variant, _damage_type: Enums.DamageType = Enums.DamageType.SLASH) -> int:
	if broken:
		return 0
	var info := damage_input as DamageInfo
	if info != null and not info.is_from_commander():
		return 0
	cut.emit(self)
	return 0


## Charge glow, 0 (idle) to 1 (about to fire).
func set_charge(progress: float) -> void:
	_charge = clampf(progress, 0.0, 1.0)
	_paint_crystal()


## The aim line toward a ground point at the commander's chest height. Locked shows it solid.
func show_aim(target: Vector3, locked: bool) -> void:
	_place_beam(target, 0.12 if not locked else GameConfig.hazard_laser_width * 0.5, LOCK_COLOR if locked else AIM_COLOR)
	_beam.visible = true


func fire(target: Vector3) -> void:
	_place_beam(target, GameConfig.hazard_laser_width, BEAM_COLOR)
	_beam.visible = true
	_beam_flash_left = BEAM_FLASH_TIME
	set_charge(0.0)


func hide_aim() -> void:
	if _beam_flash_left <= 0.0:
		_beam.visible = false


func flash_wrong() -> void:
	_wrong_flash_left = WRONG_FLASH_TIME
	_paint_crystal()


## Shatters: the column drops to a stump and nothing can cut or fire it again.
func break_apart() -> void:
	if broken:
		return
	broken = true
	_beam.visible = false
	_beam_flash_left = 0.0
	_crystal.visible = false
	_column.scale = Vector3(1.0, 0.2, 1.0)
	_column.position.y = height * 0.1
	_hurt_box.collision_layer = 0
	for child in _hurt_box.get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", true)


## A flat beam from the muzzle through target and BEAM_OVERSHOOT past it.
func _place_beam(target: Vector3, width: float, color: Color) -> void:
	var from := get_muzzle()
	var to_target := target - from
	if to_target.length_squared() < 0.0001:
		return
	var dir := to_target.normalized()
	var length := to_target.length() + BEAM_OVERSHOOT
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.FORWARD
	var beam_basis := Basis.looking_at(dir, up) * Basis.from_scale(Vector3(width, 0.25 if width < 0.5 else 0.5, length))
	_beam.global_transform = Transform3D(beam_basis, from + dir * length * 0.5)
	_beam_material.albedo_color = color


func _paint_crystal() -> void:
	var color := CRYSTAL_IDLE.lerp(CRYSTAL_CHARGE, _charge)
	if _wrong_flash_left > 0.0:
		color = WRONG_COLOR
	_crystal_material.albedo_color = color
	_crystal_material.emission = color
	_crystal_material.emission_energy_multiplier = 1.0 + _charge * 3.0
