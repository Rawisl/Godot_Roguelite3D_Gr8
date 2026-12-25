class_name SpiritChargePassive
extends PassiveEffect
## Spirit Charge: each plain swing that hits fills one step of spirit; at `charge_hits` steps the charge is
## full and the next active skill cast deals `skill_bonus` more damage, which empties the charge.
## Looks: each step sends a light from the hit back into the hilt and lights one of the step marks over the head
## (charge_hits of them; on the HUD's plate while the camera looks from above); the blade glows brighter step by step and wavers on the last one. Full: a burst up the
## blade and round the commander, a ring glowing under the feet, a strong blue blade and a soft light on the body
## now and then. The cast that spends it gathers the light at the hand and bursts it the way the skill goes.

const MATERIAL := preload("res://art/materials/passive_charge.tres")
const RING_RADIUS := 1.1
const RING_LIFT := 0.06
const PULSE_SPEED := 5.0
## The blade glow: strength with no step and at the last step before full, when full, and the places among the
## cards' glows while filling and when full.
const AURA_LOW := 0.12
const AURA_HIGH := 0.5
const AURA_FULL := 0.9
const PRIORITY_FILLING := 30
const PRIORITY_FULL := 50
## Seconds between two soft body lights while full.
const BODY_GLOW_GAP := 0.3

var charge := 0
var full := false
var _ring: MeshInstance3D
var _time := 0.0
var _glow_wait := 0.0


func on_sword_hit(_combo_step: int, _direction: Vector3, targets: Array) -> void:
	if full:
		return
	charge += 1
	var look := fx()
	if look != null and not targets.is_empty() and is_instance_valid(targets[0]):
		look.spirit_step((targets[0] as Node3D).global_position + Vector3.UP * 1.0)
	if charge >= int(value(&"charge_hits")):
		_fill()
	else:
		_show()


func on_skill_cast(_skill_id: StringName, origin: Vector3) -> void:
	if not full:
		return
	# SkillRunner reads the skill damage bonus before it sends skill_cast, so that cast had it.
	full = false
	charge = 0
	var look := fx()
	if look != null:
		look.spirit_release(origin)
	_clear()


func on_level_changed() -> void:
	if full:
		_apply()
	_show()


func on_removed() -> void:
	full = false
	charge = 0
	_clear()
	if fx() != null:
		fx().tell_no_steps(data.id, 0, fx().charge_color)


func _fill() -> void:
	full = true
	_apply()
	var look := fx()
	if look != null:
		look.spirit_full()
	_show()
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


## The blade glow and the step marks for the steps filled.
func _show() -> void:
	var look := fx()
	if look == null:
		return
	var need := maxi(int(value(&"charge_hits")), 1)
	if not full and charge <= 0:
		look.clear_aura_source(data.id)
		look.clear_row(data.id)
		look.tell_no_steps(data.id, need, look.charge_color)
		return
	look.set_row(data.id, &"head", need, need if full else charge, look.charge_color)
	if full:
		look.set_aura_source(data.id, look.charge_color, AURA_FULL, PRIORITY_FULL, 0.0, true, look.charge_color)
		look.flash_row(data.id, 0.3)
		return
	var last := charge >= need - 1
	var strength := lerpf(AURA_LOW, AURA_HIGH, float(charge) / float(maxi(need - 1, 1)))
	look.set_aura_source(data.id, look.charge_color, strength, PRIORITY_FILLING, 0.35 if last else 0.0, last,
			look.charge_color)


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
	var look := fx()
	if look != null:
		look.clear_aura_source(data.id)
		look.clear_row(data.id, true)


func _physics_process(delta: float) -> void:
	if not full:
		return
	_time += delta
	if is_instance_valid(_ring):
		_ring.transparency = 0.25 + 0.25 * sin(_time * PULSE_SPEED)
	_glow_wait -= delta
	if _glow_wait <= 0.0:
		_glow_wait = BODY_GLOW_GAP
		var look := fx()
		if look != null:
			look.spirit_body_glow()


func _exit_tree() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
