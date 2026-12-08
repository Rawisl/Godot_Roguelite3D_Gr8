class_name HazardPillar
extends StaticBody3D
## One laser pillar of the Hazard room. Built in code: a stone column whose height tells its order
## (pillar 1 is the lowest), a glowing core ring low on the column that charges and fires, a small
## crystal on top that marks the height, and the beam. The beam leaves the core level with the
## floor; the warning before it is a flat strip on the floor, so neither cuts through the models.
## Each pillar rises out of the floor when the room is shown (set_rise). One cut from the
## commander (sword or skill) reports `cut`; PillarSequence decides whether the cut was in order
## and breaks the pillar. It never targets anything by itself.

signal cut(pillar: HazardPillar)

const RADIUS := 0.7
const CRYSTAL_SIZE := 0.6
## Height of the core ring and of the beam above the floor: below the chest of the commander and
## the boss, above the room's low wall stones, so the beam runs over them off the island.
const CORE_HEIGHT := 1.0
const CORE_RING_INNER := 0.62
const CORE_RING_OUTER := 0.98
## Vertical thickness of the fired beam.
const BEAM_THICKNESS := 0.45
## Height of the warning strip above the floor, enough to stay clear of it.
const WARNING_LIFT := 0.05
const BEAM_FLASH_TIME := 0.25
const WRONG_FLASH_TIME := 0.3
const BREAK_TIME := 0.35
const STONE_COLOR := Color("#4b4266")
const CRYSTAL_IDLE := Color("#8f7bd6")
const CRYSTAL_CHARGE := Color("#ff4d6d")
const WARNING_COLOR := Color(1.0, 0.15, 0.25, 0.35)
const WARNING_FILL_COLOR := Color(1.0, 0.25, 0.3, 0.7)
const BEAM_COLOR := Color(1.0, 0.85, 0.9, 1.0)
const WRONG_COLOR := Color("#ff2a2a")
const DUST_COLOR := Color(0.75, 0.68, 0.85, 0.8)

## 1-based place in the firing and breaking order.
var order: int = 1
var height: float = 2.0
var broken: bool = false

var _body: Node3D
var _column: MeshInstance3D
var _crystal: MeshInstance3D
var _core: MeshInstance3D
var _crystal_material := StandardMaterial3D.new()
var _light: OmniLight3D
var _beam: MeshInstance3D
var _beam_material := StandardMaterial3D.new()
var _warning: MeshInstance3D
var _warning_fill: MeshInstance3D
var _warning_fill_material := StandardMaterial3D.new()
var _dust: GPUParticles3D
var _body_shape: CollisionShape3D
var _hurt_box: Area3D
var _beam_flash_left := 0.0
var _wrong_flash_left := 0.0
var _break_left := 0.0
var _charge := 0.0
var _rise := 1.0
var _warning_from := Vector3.ZERO
var _warning_to := Vector3.ZERO


func setup(p_order: int, p_height: float) -> void:
	order = p_order
	height = p_height


func _ready() -> void:
	add_to_group(&"hazard_pillar")
	collision_layer = 1
	collision_mask = 0
	_body_shape = CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = RADIUS
	cylinder.height = height
	_body_shape.shape = cylinder
	_body_shape.position.y = height * 0.5
	add_child(_body_shape)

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

	# Everything seen of the pillar hangs off _body, which set_rise moves up out of the floor.
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)

	_column = MeshInstance3D.new()
	var column_mesh := CylinderMesh.new()
	column_mesh.top_radius = RADIUS * 0.8
	column_mesh.bottom_radius = RADIUS
	column_mesh.height = height
	var stone := StandardMaterial3D.new()
	stone.albedo_color = STONE_COLOR
	stone.roughness = 0.9
	column_mesh.material = stone
	_column.mesh = column_mesh
	_column.position.y = height * 0.5
	_body.add_child(_column)

	_crystal_material.emission_enabled = true
	_crystal_material.albedo_color = CRYSTAL_IDLE
	_crystal_material.emission = CRYSTAL_IDLE

	# The core: a glowing ring round the column, at the height the beam leaves from.
	_core = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = CORE_RING_INNER
	ring.outer_radius = CORE_RING_OUTER
	ring.material = _crystal_material
	_core.mesh = ring
	_core.position.y = CORE_HEIGHT
	_body.add_child(_core)

	# Top crystal: only marks how tall the pillar is, glowing with the core.
	_crystal = MeshInstance3D.new()
	var crystal_mesh := PrismMesh.new()
	crystal_mesh.size = Vector3.ONE * CRYSTAL_SIZE
	crystal_mesh.material = _crystal_material
	_crystal.mesh = crystal_mesh
	_crystal.position.y = height + CRYSTAL_SIZE * 0.5
	_body.add_child(_crystal)

	_light = OmniLight3D.new()
	_light.light_color = CRYSTAL_IDLE
	_light.light_energy = 0.4
	_light.omni_range = 3.0
	_light.shadow_enabled = false
	_light.position.y = CORE_HEIGHT
	_body.add_child(_light)

	_beam = _flat_mesh(BoxMesh.new(), _beam_material, BEAM_COLOR)
	_warning = _flat_mesh(PlaneMesh.new(), StandardMaterial3D.new(), WARNING_COLOR)
	_warning_fill = _flat_mesh(PlaneMesh.new(), _warning_fill_material, WARNING_FILL_COLOR)
	_warning_fill.sorting_offset = 0.1

	_dust = _make_dust()
	add_child(_dust)
	set_rise(_rise)


func _flat_mesh(mesh: PrimitiveMesh, material: StandardMaterial3D, color: Color) -> MeshInstance3D:
	if mesh is BoxMesh:
		(mesh as BoxMesh).size = Vector3.ONE
	elif mesh is PlaneMesh:
		(mesh as PlaneMesh).size = Vector2.ONE
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.top_level = true
	instance.visible = false
	add_child(instance)
	return instance


## Stone dust thrown out round the foot while the pillar rises or breaks.
func _make_dust() -> GPUParticles3D:
	var dust := GPUParticles3D.new()
	dust.name = "Dust"
	dust.emitting = false
	dust.one_shot = true
	dust.amount = 24
	dust.lifetime = 0.7
	dust.explosiveness = 0.6
	dust.local_coords = false
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3.UP
	process.emission_ring_radius = RADIUS + 0.2
	process.emission_ring_inner_radius = RADIUS
	process.emission_ring_height = 0.1
	process.direction = Vector3.UP
	process.spread = 60.0
	process.initial_velocity_min = 1.0
	process.initial_velocity_max = 2.5
	process.gravity = Vector3(0.0, -4.0, 0.0)
	process.scale_min = 0.6
	process.scale_max = 1.2
	process.color = DUST_COLOR
	dust.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	quad.material = material
	dust.draw_pass_1 = quad
	dust.position.y = 0.1
	return dust


func _process(delta: float) -> void:
	if _beam_flash_left > 0.0:
		_beam_flash_left -= delta
		var fade := clampf(_beam_flash_left / BEAM_FLASH_TIME, 0.0, 1.0)
		_beam_material.albedo_color = Color(BEAM_COLOR, BEAM_COLOR.a * fade)
		if _beam_flash_left <= 0.0:
			_beam.visible = false
	if _wrong_flash_left > 0.0:
		_wrong_flash_left -= delta
		_paint_crystal()
	if _break_left > 0.0:
		_break_left = maxf(_break_left - delta, 0.0)
		var t := 1.0 - _break_left / BREAK_TIME
		_column.scale = Vector3(1.0, lerpf(1.0, 0.2, ease(t, 0.4)), 1.0)
		_column.position.y = height * 0.5 * _column.scale.y
	if _charge > 0.0 and not broken:
		# The core ring swells and throbs faster as the shot comes.
		var throb := 1.0 + _charge * 0.12 * (0.5 + 0.5 * sin(TimeManager.real_time * (6.0 + _charge * 18.0)))
		_core.scale = Vector3(throb, 1.0, throb)


## Point the beam leaves from: the core ring, low on the column.
func get_muzzle() -> Vector3:
	return global_position + Vector3.UP * CORE_HEIGHT


## 0 = still under the floor, 1 = fully up. Only a pillar fully up can be cut or blocks the way.
func set_rise(progress: float) -> void:
	var was := _rise
	_rise = clampf(progress, 0.0, 1.0)
	if _body == null:
		return
	var sunk := height + CRYSTAL_SIZE
	var shake := 0.0
	if _rise > 0.0 and _rise < 1.0:
		shake = sin(_rise * 60.0) * 0.04
	_body.position = Vector3(shake, -sunk * (1.0 - ease(_rise, 0.35)), 0.0)
	_body.visible = _rise > 0.0
	if was <= 0.0 and _rise > 0.0 and is_inside_tree():
		_dust.restart()
	var up := is_risen()
	_body_shape.set_deferred("disabled", not up)
	_hurt_box.collision_layer = HitboxQuery.ENEMY_HURT_LAYER if up and not broken else 0


func is_risen() -> bool:
	return _rise >= 1.0


## Sword and skills land here. Only the commander counts; the pillar takes no HP.
func take_damage(damage_input: Variant, _damage_type: Enums.DamageType = Enums.DamageType.SLASH) -> int:
	if broken or not is_risen():
		return 0
	var info := damage_input as DamageInfo
	if info != null and not info.is_from_commander():
		return 0
	cut.emit(self)
	return 0


## Charge glow, 0 (idle) to 1 (about to fire).
func set_charge(progress: float) -> void:
	_charge = clampf(progress, 0.0, 1.0)
	if _charge <= 0.0 and _core != null:
		_core.scale = Vector3.ONE
	_paint_crystal()


## The warning strip, laid flat on the floor under the path the beam will take, as wide as the
## beam, from the foot of the pillar to where the beam ends.
func show_aim(end: Vector3) -> void:
	var floor_y := global_position.y + WARNING_LIFT
	_warning_from = Vector3(global_position.x, floor_y, global_position.z)
	_warning_to = Vector3(end.x, floor_y, end.z)
	_place_strip(_warning, _warning_from, _warning_to, GameConfig.hazard_laser_width)
	_warning.visible = true
	set_aim_progress(0.0)


## How far the lock has gone, 0 to 1: a brighter strip runs out along the warning to the shot.
func set_aim_progress(progress: float) -> void:
	if not _warning.visible:
		_warning_fill.visible = false
		return
	var t := clampf(progress, 0.0, 1.0)
	if t <= 0.0:
		_warning_fill.visible = false
		return
	var to := _warning_from.lerp(_warning_to, t)
	_place_strip(_warning_fill, _warning_from + Vector3.UP * 0.01, to + Vector3.UP * 0.01,
			GameConfig.hazard_laser_width * 0.6)
	_warning_fill.visible = true


func fire(end: Vector3) -> void:
	var from := get_muzzle()
	var flat_end := Vector3(end.x, from.y, end.z)
	_place_box(_beam, from, flat_end, GameConfig.hazard_laser_width, BEAM_THICKNESS)
	_beam_material.albedo_color = BEAM_COLOR
	_beam.visible = true
	_beam_flash_left = BEAM_FLASH_TIME
	_warning.visible = false
	_warning_fill.visible = false
	set_charge(0.0)


func hide_aim() -> void:
	if _warning == null:
		return
	_warning.visible = false
	_warning_fill.visible = false


func flash_wrong() -> void:
	_wrong_flash_left = WRONG_FLASH_TIME
	_paint_crystal()


## Shatters: the column sinks to a stump with a puff of dust, and nothing can cut or fire it again.
func break_apart() -> void:
	if broken:
		return
	broken = true
	_beam.visible = false
	_beam_flash_left = 0.0
	hide_aim()
	_crystal.visible = false
	_core.visible = false
	_light.visible = false
	_break_left = BREAK_TIME
	if is_inside_tree():
		_dust.restart()
	_hurt_box.collision_layer = 0
	for child in _hurt_box.get_children():
		if child is CollisionShape3D:
			child.set_deferred("disabled", true)


## A flat strip lying on the floor from `from` to `to`.
func _place_strip(strip: MeshInstance3D, from: Vector3, to: Vector3, width: float) -> void:
	var along := Vector3(to.x - from.x, 0.0, to.z - from.z)
	var length := along.length()
	if length < 0.0001:
		strip.visible = false
		return
	var dir := along / length
	var side := Vector3.UP.cross(dir)
	var strip_basis := Basis(side * width, Vector3.UP, dir * length)
	strip.global_transform = Transform3D(strip_basis, (from + to) * 0.5)


## A box from `from` to `to` (level with each other), width wide and thickness tall.
func _place_box(box: MeshInstance3D, from: Vector3, to: Vector3, width: float, thickness: float) -> void:
	var along := to - from
	var length := along.length()
	if length < 0.0001:
		return
	var dir := along / length
	var side := Vector3.UP.cross(dir).normalized()
	box.global_transform = Transform3D(Basis(side * width, Vector3.UP * thickness, dir * length), (from + to) * 0.5)


func _paint_crystal() -> void:
	var color := CRYSTAL_IDLE.lerp(CRYSTAL_CHARGE, _charge)
	if _wrong_flash_left > 0.0:
		color = WRONG_COLOR
	_crystal_material.albedo_color = color
	_crystal_material.emission = color
	_crystal_material.emission_energy_multiplier = 1.0 + _charge * 3.0
	if _light != null:
		_light.light_color = color
		_light.light_energy = 0.4 + _charge * 2.6
