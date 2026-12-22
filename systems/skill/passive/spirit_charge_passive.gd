class_name SpiritChargePassive
extends PassiveEffect
## Spirit Charge: each plain swing that hits fills one step of spirit; at `charge_hits` steps the charge is
## full and a ring glows under the commander. The next active skill cast deals `skill_bonus` more damage,
## which empties the charge.

const MATERIAL := preload("res://art/materials/passive_charge.tres")
const RING_RADIUS := 1.1
const RING_LIFT := 0.06
const PULSE_SPEED := 5.0

var charge := 0
var full := false
var _ring: MeshInstance3D
var _time := 0.0


func on_sword_hit(_combo_step: int, _direction: Vector3, _targets: Array) -> void:
	if full:
		return
	charge += 1
	if charge >= int(value(&"charge_hits")):
		_fill()


func on_skill_cast(_skill_id: StringName, _origin: Vector3) -> void:
	if not full:
		return
	# SkillRunner reads the skill damage bonus before it sends skill_cast, so that cast had it.
	full = false
	charge = 0
	_clear()


func on_level_changed() -> void:
	if full:
		_apply()


func on_removed() -> void:
	full = false
	charge = 0
	_clear()


func _fill() -> void:
	full = true
	_apply()
	var who := caster()
	if who == null:
		return
	if _ring == null:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.85
		torus.outer_radius = 1.0
		_ring = MeshInstance3D.new()
		_ring.mesh = torus
		_ring.material_override = MATERIAL
		_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ring.scale = Vector3(RING_RADIUS, 0.15, RING_RADIUS)
		_ring.position = Vector3.UP * RING_LIFT
		who.add_child(_ring)
	_ring.visible = true


func _apply() -> void:
	var block := stat_block()
	if block != null:
		block.set_mul(&"skill_damage", data.id, value(&"skill_bonus"))


func _clear() -> void:
	var block := stat_block()
	if block != null:
		block.clear_source(data.id)
	if is_instance_valid(_ring):
		_ring.visible = false


func _physics_process(delta: float) -> void:
	if not full or not is_instance_valid(_ring):
		return
	_time += delta
	_ring.transparency = 0.25 + 0.25 * sin(_time * PULSE_SPEED)


func _exit_tree() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
