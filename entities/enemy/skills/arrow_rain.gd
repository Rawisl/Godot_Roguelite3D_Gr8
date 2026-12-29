extends Node3D
## A rain of arrows on a circle of ground, left in the world: it comes after delay seconds, lasts
## duration and hurts the commander inside in even ticks. It does not need its archer any more.

const Fx := preload("res://art/vfx/enemy_move_fx.gd")
const ARROW_MATERIAL := preload("res://art/materials/enemy_arrow_rain.tres")
const ZONE_MATERIAL := preload("res://art/materials/enemy_arrow_rain_zone.tres")
const SHADOW_MATERIAL := preload("res://art/materials/enemy_scar.tres")
const DUST_MATERIAL := preload("res://art/materials/enemy_arrow_dust.tres")
## Arrows of one wave: each tick is a wave of its own, with a gap before the next.
const ARROW_COUNT := 26
const ARROW_LENGTH := 0.95
const FALL_FROM := 9.0
const FALL_SECONDS := 0.24
## Seconds the arrows of a wave stay stuck in the ground.
const STUCK_SECONDS := 0.2
## Seconds before the first wave at which the shadows of its arrows start to show.
const SHADOW_SECONDS := 0.6
## All arrows lean the same way, as one volley.
const LEAN := Vector3(0.3, 0.0, -0.18)

static var _arrow: ArrayMesh

var radius := 1.0
var delay := 0.0
var duration := 1.0
var ticks := 1
var damage := 1
var damage_type := Enums.DamageType.PHYSICAL
var source: Node
## Loosed by a unit that fights for the commander: it hurts the wild units.
var for_ally := false
## Id of the unit behind it, which may be gone by the time it hits.
var unit_id: StringName = &""

var _time := 0.0
var _ticks_done := 0
var _arrows: MultiMeshInstance3D
var _zone: MeshInstance3D
var _spots: Array[Vector3] = []
var _shadows: MultiMeshInstance3D
var _wave := -1
## The last wave heard coming down.
var _heard := -1


func _ready() -> void:
	add_to_group(&"enemy_skill_object")
	for_ally = BattleSide.is_ally(source)
	unit_id = DamageInfo.enemy_id_of(source)
	_build_zone()
	_build_arrows()
	_show()


func _physics_process(delta: float) -> void:
	tick(delta * TimeManager.arena_scale_for(self))


func tick(delta: float) -> void:
	_time += delta
	while _ticks_done < ticks and _time >= delay + duration * _ticks_done / ticks:
		_ticks_done += 1
		_strike()
		Fx.ring(get_parent(), global_position, radius, DUST_MATERIAL, 0.14)
	if _time >= delay + duration:
		queue_free()
		return
	_show()


func _strike() -> void:
	var from: Node = source if is_instance_valid(source) else null
	for foe in BattleSide.foes(get_tree(), for_ally):
		var away := foe.global_position - global_position
		away.y = 0.0
		if away.length() <= radius:
			SkillEnemy.hurt_commander(foe, damage, damage_type, from, 0.0, away, false, false, unit_id)


func _build_zone() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.rings = 0
	_zone = MeshInstance3D.new()
	_zone.mesh = disc
	_zone.material_override = ZONE_MATERIAL
	_zone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zone.position.y = 0.03
	add_child(_zone)


func _build_arrows() -> void:
	_arrows = _volley(_arrow_mesh(), ARROW_MATERIAL)
	_shadows = _volley(_shadow_mesh(), SHADOW_MATERIAL)
	_scatter()


func _volley(mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = ARROW_COUNT
	var node := MultiMeshInstance3D.new()
	node.multimesh = multi
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## New places for the arrows of the next wave.
func _scatter() -> void:
	_spots.clear()
	for i in ARROW_COUNT:
		var turn := randf() * TAU
		_spots.append(Vector3(cos(turn), 0.0, sin(turn)) * radius * 0.94 * sqrt(randf()))


## Each wave falls as one, lands on its tick, stands in the ground a moment and is gone before the next.
func _show() -> void:
	_zone.visible = _time >= delay
	var gap := duration / ticks
	var wave := clampi(floori((_time - delay + FALL_SECONDS) / gap), 0, ticks - 1)
	if wave != _wave:
		_wave = wave
		if wave > 0:
			_scatter()
	var since := _time - (delay + gap * wave)
	if since >= -FALL_SECONDS and _heard != wave:
		_heard = wave
		EventBus.sfx_requested.emit(&"archer_volley", global_position, -1)
	_arrows.visible = since >= -FALL_SECONDS and since <= STUCK_SECONDS + 0.1
	var shade := clampf((since + SHADOW_SECONDS) / SHADOW_SECONDS, 0.0, 1.0) if wave == 0 \
			else clampf((since + FALL_SECONDS) / FALL_SECONDS, 0.0, 1.0)
	_shadows.visible = shade > 0.0 and since < 0.0
	var fallen := clampf(since / FALL_SECONDS + 1.0, 0.0, 1.0)
	var left := 1.0 - clampf((since - STUCK_SECONDS) / 0.1, 0.0, 1.0)
	var aim := Basis(Quaternion(Vector3.UP, (Vector3.UP + LEAN).normalized()))
	var flat := Basis(Vector3.UP, atan2(LEAN.x, LEAN.z))
	for i in ARROW_COUNT:
		var at := _spots[i] + (Vector3.UP + LEAN) * FALL_FROM * (1.0 - fallen)
		_arrows.multimesh.set_instance_transform(i, Transform3D(aim.scaled(Vector3.ONE * maxf(left, 0.001)), at))
		_shadows.multimesh.set_instance_transform(i, Transform3D(flat.scaled(Vector3.ONE * maxf(shade, 0.001)), _spots[i] + Vector3.UP * 0.06))


## An arrow standing on its point: a head, a shaft and two crossed feathers.
static func _arrow_mesh() -> ArrayMesh:
	if _arrow != null:
		return _arrow
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for across: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var parts: Array[Array] = [
			[Vector3.ZERO, across * 0.09 + Vector3.UP * 0.2, across * -0.09 + Vector3.UP * 0.2],
		]
		for band: Array in [[0.2, ARROW_LENGTH, 0.022], [ARROW_LENGTH * 0.72, ARROW_LENGTH, 0.085]]:
			var low := Vector3.UP * float(band[0])
			var high := Vector3.UP * float(band[1])
			var side := across * float(band[2])
			parts.append([low - side, low + side, high + side])
			parts.append([low - side, high + side, high - side])
		for part in parts:
			for point: Vector3 in part:
				tool.add_vertex(point)
	_arrow = tool.commit()
	return _arrow


## The dark sliver an arrow throws on the ground before it lands.
static func _shadow_mesh() -> PlaneMesh:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(0.14, 0.7)
	return mesh
