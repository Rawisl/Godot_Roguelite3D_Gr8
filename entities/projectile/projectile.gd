class_name Projectile
extends Area3D
 
## Ranged projectile supporting linear and parabolic trajectories.
## Emits DamageInfo on impact; respects Dodge i-frames on the Commander.
 
const FALLBACK_MATERIAL := preload("res://art/materials/projectile_fallback.tres")

## Pooled projectiles: ProjectilePool owns them, call release() instead of queue_free().
## Emitted by release(); the pool listens and takes the projectile back.
signal released(projectile: Projectile)
 
## Set by ProjectilePool.
var in_use: bool = false
var pool_key: String = ""
 
@export var speed: float = 20.0
@export var damage: int = 8
@export var damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL
@export var is_parabolic: bool = true
@export var arc_height: float = 2.5
 
var source: Node = null
## Id of the enemy that shot it, which may be gone by the time it hits.
var unit_id: StringName = &""
var target: Node3D = null
## Damage multiplier of the tower that fired this shot.
var dealt_mult: float = 1.0
## Fire slow this shot puts on a tower it hits. Copied at launch, so it still
## lands when the shooter dies while the shot flies.
var tower_fire_slow_pct: float = 0.0
## Co-op server: the player's own machine flies this shot too and judges it there.
var spares_commander := false
var tower_fire_slow_duration: float = 0.0
 
var start_pos: Vector3 = Vector3.ZERO
var target_pos: Vector3 = Vector3.ZERO
var duration: float = 0.5
var elapsed_time: float = 0.0
var has_launched: bool = false
var _has_hit: bool = false
## The mask of the scene: a pooled shot that flew for an ally gets it back.
var _own_mask := 0
 
@onready var life_timer: Timer = get_node_or_null("LifeTimer")
 
func _ready() -> void:
	_own_mask = collision_mask
	add_to_group(&"projectile")
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	if life_timer != null and pool_key.is_empty():
		life_timer.timeout.connect(queue_free)
		if life_timer.is_stopped():
			life_timer.start(5.0)
 
	_ensure_visual_fallback()
 
func _ensure_visual_fallback() -> void:
	var model := get_node_or_null("Model") as Node3D
	if model != null and model.get_child_count() == 0:
		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.08, 0.08, 0.4)
		mesh_inst.mesh = box
		mesh_inst.material_override = FALLBACK_MATERIAL
		model.add_child(mesh_inst)
 
var intended_target: Node3D = null

func launch(
	p_start: Vector3,
	p_target_pos: Vector3,
	p_damage: int,
	p_source: Node = null,
	p_damage_type: Enums.DamageType = Enums.DamageType.PHYSICAL,
	p_parabolic: bool = true,
	p_arc_height: float = 2.5,
	p_intended_target: Node3D = null,
	p_speed: float = 20.0
) -> void:
	start_pos = p_start
	target_pos = p_target_pos
	damage = p_damage
	source = p_source
	source_is_enemy = (p_source != null and is_instance_valid(p_source) and p_source.is_in_group(&"enemy"))
	source_is_ally = BattleSide.is_ally(p_source)
	unit_id = DamageInfo.enemy_id_of(p_source)
	collision_mask = HitboxQuery.ENEMY_HURT_LAYER if source_is_ally else _own_mask
	damage_type = p_damage_type
	is_parabolic = p_parabolic
	arc_height = p_arc_height
	intended_target = p_intended_target
	speed = p_speed if p_speed > 0.0 else 20.0
 
	global_position = start_pos
	var flat_dist := Vector2(target_pos.x - start_pos.x, target_pos.z - start_pos.z).length()
	duration = maxf(0.15, flat_dist / maxf(1.0, speed))
	elapsed_time = 0.0
	has_launched = true
	_has_hit = false
 
	_update_transform_at(0.0)
 
func _physics_process(delta: float) -> void:
	if not has_launched:
		return
	# Arena time: slow while the boss fight runs in the Hazard room.
	delta *= TimeManager.arena_scale_for(self)
 
	elapsed_time += delta
	var t := clampf(elapsed_time / duration, 0.0, 1.0)
	_update_transform_at(t)
 
	if t >= 1.0:
		_on_impact_at_target()
 
func _update_transform_at(t: float) -> void:
	var current_pos := start_pos.lerp(target_pos, t)
	if is_parabolic:
		var height_offset := 4.0 * arc_height * t * (1.0 - t)
		current_pos.y += height_offset
 
		var dt_height := 4.0 * arc_height * (1.0 - 2.0 * t)
		var tangent := (target_pos - start_pos) + Vector3(0.0, dt_height, 0.0)
		if tangent.length_squared() > 0.001:
			var look_target := global_position + tangent.normalized()
			if not look_target.is_equal_approx(global_position):
				look_at(look_target, Vector3.UP)
	else:
		var dir := (target_pos - start_pos)
		if dir.length_squared() > 0.001:
			var look_target := global_position + dir.normalized()
			if not look_target.is_equal_approx(global_position):
				look_at(look_target, Vector3.UP)
 
	global_position = current_pos
 
var source_is_enemy: bool = false
## Shot by a unit that fights for the commander: it hits the wild units and nothing else.
var source_is_ally: bool = false


## True for what this shot flies past: the shooter's own side.
func _is_friendly(node: Node) -> bool:
	var is_wild := node.is_in_group(&"enemy")
	return (source_is_enemy and is_wild) or (source_is_ally and not is_wild)


func _clean_source() -> void:
	if not is_instance_valid(source):
		source = null

func _on_body_entered(body: Node) -> void:
	_clean_source()
	if source != null and body == source:
		return
	if _is_friendly(body):
		return
	if not has_launched:
		return
	_apply_hit(body)
 
func _on_area_entered(area: Area3D) -> void:
	_clean_source()
	if area.name != &"HurtBox":
		return
	if source != null and (area == source or area.get_parent() == source):
		return
	if not has_launched:
		return
	var parent_body := area.get_parent()
	if parent_body != null:
		if source != null and parent_body == source:
			return
		if _is_friendly(parent_body):
			return
		if parent_body.has_method("take_damage"):
			_apply_hit(parent_body)
 
func _apply_hit(target_node: Node) -> void:
	if _has_hit or target_node == null or not is_instance_valid(target_node):
		return
	if spares_commander and target_node.is_in_group(&"commander"):
		if target_node == intended_target:
			queue_free()
		return
	_clean_source()
	if source != null and target_node == source:
		return
	# No friendly fire between enemies
	if _is_friendly(target_node):
		return

	_has_hit = true
	if target_node.has_method("take_damage"):
		var hit_dir := (target_pos - start_pos).normalized() if (target_pos - start_pos).length_squared() > 0.001 else Vector3.FORWARD
		var valid_src: Node = source if is_instance_valid(source) else null
		var info := DamageInfo.new(damage, damage_type, valid_src, 0.0, hit_dir)
		info.is_ranged = true
		info.unit_id = unit_id
		target_node.take_damage(info)
		if tower_fire_slow_pct > 0.0 and target_node.has_method(&"apply_fire_slow"):
			target_node.apply_fire_slow(tower_fire_slow_pct, tower_fire_slow_duration)
		EventBus.projectile_hit.emit(target_node, damage, Enums.damage_type_key(damage_type), 0.0)
	queue_free()
 
const IMPACT_RADIUS: float = 1.0
const COMMANDER_FALLBACK_RADIUS: float = 0.4

func _on_impact_at_target() -> void:
	_clean_source()
	if not _has_hit and intended_target != null and is_instance_valid(intended_target):
		if source != null and intended_target == source:
			queue_free()
			return
		if _is_friendly(intended_target):
			queue_free()
			return
		if intended_target.is_in_group(&"commander"):
			if _touches_hurt_box(intended_target) and intended_target.has_method("take_damage"):
				_apply_hit(intended_target)
				return
			queue_free()
			return
		var hit_point := intended_target.global_position
		if intended_target.has_method(&"get_flat_hit_point"):
			hit_point = intended_target.get_flat_hit_point(global_position)
		var diff := global_position - hit_point
		diff.y = 0.0
		if diff.length() <= IMPACT_RADIUS and intended_target.has_method("take_damage"):
			_apply_hit(intended_target)
			return
	queue_free()


func _flight_radius() -> float:
	var col := get_node_or_null(^"CollisionShape3D") as CollisionShape3D
	if col != null and col.shape is SphereShape3D:
		return (col.shape as SphereShape3D).radius
	return 0.15


func _touches_hurt_box(target_node: Node3D) -> bool:
	var radius := _flight_radius()
	var hurt_box := target_node.get_node_or_null(^"HurtBox") as Area3D
	var checked := false
	if hurt_box != null:
		for child in hurt_box.get_children():
			var shape_node := child as CollisionShape3D
			if shape_node == null or shape_node.disabled or shape_node.shape == null:
				continue
			checked = true
			if _distance_to_shape(shape_node, global_position) <= radius:
				return true
	if checked:
		return false
	var flat := global_position - target_node.global_position
	flat.y = 0.0
	return flat.length() <= COMMANDER_FALLBACK_RADIUS + radius


func _distance_to_shape(shape_node: CollisionShape3D, point: Vector3) -> float:
	var xform := shape_node.global_transform
	var local := xform.affine_inverse() * point
	var shape := shape_node.shape
	var clamped := Vector3.ZERO
	if shape is BoxShape3D:
		var half := (shape as BoxShape3D).size * 0.5
		clamped = Vector3(clampf(local.x, -half.x, half.x), clampf(local.y, -half.y, half.y), clampf(local.z, -half.z, half.z))
	elif shape is SphereShape3D:
		clamped = local.limit_length((shape as SphereShape3D).radius)
	elif shape is CapsuleShape3D:
		var capsule := shape as CapsuleShape3D
		var core_y := maxf(0.0, capsule.height * 0.5 - capsule.radius)
		var axis_point := Vector3(0.0, clampf(local.y, -core_y, core_y), 0.0)
		clamped = axis_point + (local - axis_point).limit_length(capsule.radius)
	elif shape is CylinderShape3D:
		var cylinder := shape as CylinderShape3D
		var flat := Vector2(local.x, local.z).limit_length(cylinder.radius)
		clamped = Vector3(flat.x, clampf(local.y, -cylinder.height * 0.5, cylinder.height * 0.5), flat.y)
	else:
		return xform.origin.distance_to(point)
	return (xform * clamped).distance_to(point)
 
## Pooled flight toward a node (tower shots). Subclasses set up their movement here.
## Named fire() because launch() is the Archer's position-based flight above. A tower shot has no
## damage type: its hits are typeless (DamageInfo.typeless).
func fire(from: Vector3, to: Node3D, dmg: int, spd: float, src: Node = null) -> void:
	global_position = from
	target = to
	damage = dmg
	damage_type = Enums.DamageType.PHYSICAL
	speed = spd
	source = src
	source_is_enemy = (src != null and is_instance_valid(src) and src.is_in_group(&"enemy"))
	# Kept for a shot whose tower is destroyed while it flies.
	dealt_mult = src.get_dealt_mult() if src != null and src.has_method(&"get_dealt_mult") else 1.0

## The source's damage multiplier at the moment of impact; the value saved at fire()
## when the source tower is gone.
func hit_dealt_mult() -> float:
	if is_instance_valid(source) and source.has_method(&"get_dealt_mult"):
		dealt_mult = source.get_dealt_mult()
	return dealt_mult

## raw x dealt_mult rounded to nearest once, at least 1 when raw > 0.
static func scaled_damage(raw: float, mult: float) -> int:
	if raw <= 0.0:
		return 0
	return DamageCalc.hit(raw, mult, 1.0, 1.0, false)
 
func release() -> void:
	if pool_key.is_empty():
		queue_free()
		return
	if not in_use:
		return
	source = null
	source_is_enemy = false
	source_is_ally = false
	unit_id = &""
	_has_hit = false
	tower_fire_slow_pct = 0.0
	tower_fire_slow_duration = 0.0
	released.emit(self)
 