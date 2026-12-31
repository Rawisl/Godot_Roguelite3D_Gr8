class_name HazardPillar
extends StaticBody3D
## One laser pillar of the Hazard room. Built in code: the bone pillar model (LaserPillar) whose
## height tells its order (pillar 1 is the lowest), with the green orb low on it that charges and
## fires, and the beam. The beam leaves the core level with the
## floor; the warning before it is a flat strip on the floor, so neither cuts through the models.
## Each pillar rises out of the floor when the room is shown (set_rise). One cut from the
## commander (sword or skill) reports `cut`; PillarSequence decides whether the cut was in order
## and breaks the pillar. It never targets anything by itself.

signal cut(pillar: HazardPillar)

const RADIUS := 1.0
## Height of the core ring and of the beam above the floor: below the chest of the commander and
## the boss, above the room's low wall stones, so the beam runs over them off the island.
const CORE_HEIGHT := 1.0
## Vertical thickness of the fired beam.
const BEAM_THICKNESS := 0.45
## Height of the warning strip above the floor, enough to stay clear of it.
const WARNING_LIFT := 0.05
const BEAM_FLASH_TIME := 0.25
const WRONG_FLASH_TIME := 0.3
const WARNING_COLOR := Color(1.0, 0.15, 0.25, 0.35)
const WARNING_FILL_COLOR := Color(1.0, 0.25, 0.3, 0.7)
const BEAM_COLOR := Color(1.0, 0.85, 0.9, 1.0)
const DUST_COLOR := Color(0.75, 0.68, 0.85, 0.8)
const SOFT_DOT := preload("res://art/materials/soft_dot.tres")

## 1-based place in the firing and breaking order.
var order: int = 1
var height: float = 2.0
var broken: bool = false
## True while its turn to break has not come (PillarSequence).
var shielded: bool = false

## The map's hazard colours, null for the violet ones.
var _theme: HazardTheme
var _body: Node3D
var _shield: PillarShield
var _model: LaserPillar
var _beam: MeshInstance3D
var _beam_material := StandardMaterial3D.new()
var _warning: MeshInstance3D
var _warning_fill: MeshInstance3D
var _warning_fill_material := StandardMaterial3D.new()
var _dust: CPUParticles3D
var _body_shape: CollisionShape3D
var _hurt_box: Area3D
var _beam_flash_left := 0.0
var _wrong_flash_left := 0.0
var _charge := 0.0
var _rise := 1.0
var _warning_from := Vector3.ZERO
var _warning_to := Vector3.ZERO


func setup(p_order: int, p_height: float) -> void:
	order = p_order
	height = p_height


func _ready() -> void:
	add_to_group(&"hazard_pillar")
	# The model grows one bone segment per place in the order, so its height wins over the one
	# given to setup().
	height = _visual_height()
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
	hurt_cylinder.height = height
	hurt_shape.shape = hurt_cylinder
	hurt_shape.position.y = height * 0.5
	_hurt_box.add_child(hurt_shape)
	add_child(_hurt_box)

	# Everything seen of the pillar hangs off _body, which set_rise moves up out of the floor.
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)

	# The bone pillar, scaled so its orb sits at CORE_HEIGHT where the beam leaves, one body
	# segment taller for each place in the order.
	_model = LaserPillar.new()
	_model.name = "Model"
	var model_scale := LaserPillar.scale_for_orb(CORE_HEIGHT)
	_model.model_scale = model_scale
	_model.body_count = order - 1
	_theme = HazardTheme.current(get_tree()) if is_inside_tree() else null
	if _theme != null:
		_theme.dress(_model)
	_body.add_child(_model)
	# Under _body, so it comes up out of the floor with the pillar.
	_shield = PillarShield.make(height, _theme.shield_color if _theme != null else PillarShield.COLOR)
	_shield.visible = shielded
	_body.add_child(_shield)
	# Once, when placed: the orb faces the middle of the room. The pillar never turns after that.
	_face_room.call_deferred()

	_beam = _flat_mesh(BoxMesh.new(), _beam_material, _theme.beam_color if _theme != null else BEAM_COLOR)
	_warning = _flat_mesh(PlaneMesh.new(), StandardMaterial3D.new(),
			_theme.warning_color if _theme != null else WARNING_COLOR)
	_warning_fill = _flat_mesh(PlaneMesh.new(), _warning_fill_material,
			_theme.warning_fill if _theme != null else WARNING_FILL_COLOR)
	_warning_fill.sorting_offset = 0.1

	_dust = make_dust(_theme.dust_color if _theme != null else DUST_COLOR)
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


## Stone dust thrown out round the foot while the pillar rises or breaks. CPU particles: GPU ones
## compiled a process shader of about two seconds while the web build loaded.
static func make_dust(colour: Color = DUST_COLOR) -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	dust.emitting = false
	dust.one_shot = true
	dust.amount = 24
	dust.lifetime = 0.7
	dust.explosiveness = 0.6
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.UP
	dust.emission_ring_radius = RADIUS + 0.2
	dust.emission_ring_inner_radius = RADIUS
	dust.emission_ring_height = 0.1
	dust.direction = Vector3.UP
	dust.spread = 60.0
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 2.5
	dust.gravity = Vector3(0.0, -4.0, 0.0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.2
	dust.color = colour
	var quad := QuadMesh.new()
	quad.size = Vector2(0.4, 0.4)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = SOFT_DOT
	quad.material = material
	dust.mesh = quad
	dust.position.y = 0.1
	return dust


func _process(delta: float) -> void:
	if _beam_flash_left > 0.0:
		_beam_flash_left -= delta
		var fade := clampf(_beam_flash_left / BEAM_FLASH_TIME, 0.0, 1.0)
		var beam := _theme.beam_color if _theme != null else BEAM_COLOR
		_beam_material.albedo_color = Color(beam, beam.a * fade)
		if _beam_flash_left <= 0.0:
			_beam.visible = false
	if _wrong_flash_left > 0.0:
		_wrong_flash_left -= delta
		_paint_crystal()


## Point the beam leaves from: the core ring, low on the column.
func get_muzzle() -> Vector3:
	return global_position + Vector3.UP * CORE_HEIGHT


## 0 = still under the floor, 1 = fully up. Only a pillar fully up can be cut or blocks the way.
func set_rise(progress: float) -> void:
	var was := _rise
	_rise = clampf(progress, 0.0, 1.0)
	if _body == null:
		return
	var sunk := height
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


## True while a cut can still land on it: up and not broken.
func can_be_targeted() -> bool:
	return is_risen() and not broken


## The point of its side nearest from, on the ground: where a swing aimed at it lands.
func get_flat_hit_point(from: Vector3) -> Vector3:
	var to := Vector3(from.x - global_position.x, 0.0, from.z - global_position.z)
	if to.length() <= RADIUS:
		return Vector3(global_position.x, from.y, global_position.z)
	return Vector3(global_position.x, from.y, global_position.z) + to.normalized() * RADIUS


## The pillars of the Hazard room a cut can land on, within reach of from (flat distance to the side).
static func standing(tree: SceneTree, from: Vector3, reach: float) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for node in tree.get_nodes_in_group(&"hazard_pillar"):
		var pillar := node as HazardPillar
		if pillar == null or not pillar.can_be_targeted():
			continue
		var to := pillar.get_flat_hit_point(from) - from
		to.y = 0.0
		if to.length() <= reach:
			found.append(pillar)
	return found


## Sword and skills land here. Only the commander counts; the pillar takes no HP.
func take_damage(damage_input: Variant, _damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL) -> int:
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
	_model.burst()
	_warning.visible = false
	_warning_fill.visible = false
	set_charge(0.0)


func hide_aim() -> void:
	if _warning == null:
		return
	_warning.visible = false
	_warning_fill.visible = false


## The purple ward that says this pillar is not the one to cut now.
func set_shielded(on: bool) -> void:
	shielded = on and not broken
	if _shield != null:
		_shield.visible = shielded


## Cut out of order: the pillar flashes white like a hit enemy.
func flash_wrong() -> void:
	_wrong_flash_left = WRONG_FLASH_TIME
	_model.flash_hit(WRONG_FLASH_TIME)
	_paint_crystal()


## Shatters: the pillar bursts into smoke and is left as its base with the skull on it, and nothing
## can cut or fire it again.
func break_apart() -> void:
	if broken:
		return
	broken = true
	set_shielded(false)
	_beam.visible = false
	_beam_flash_left = 0.0
	hide_aim()
	_model.shatter()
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


## Height of the model on top of the floor: pillar 1 has no body segment, each next one has one more.
func _visual_height() -> float:
	return LaserPillar.height_for(order - 1, LaserPillar.scale_for_orb(CORE_HEIGHT))


## Turns the model so its orb faces the middle of the room.
func _face_room() -> void:
	var room := get_tree().get_first_node_in_group(&"hazard_room")
	if room == null or not room.has_method(&"get_camera_focus"):
		return
	var centre: Vector3 = room.get_camera_focus()
	var flat := Vector3(centre.x - global_position.x, 0.0, centre.z - global_position.z)
	if flat.length_squared() > 0.0001:
		_model.global_rotation.y = atan2(flat.x, flat.z)


## The model's own glow follows the charge. No light of its own: on the web a new light makes
## every lit material in reach compile again the first time the pillars rise.
func _paint_crystal() -> void:
	if _model != null:
		_model.set_charge(0.0 if broken else _charge)
