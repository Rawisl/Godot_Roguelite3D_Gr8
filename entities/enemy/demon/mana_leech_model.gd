class_name ManaLeechModel
extends DemonRigModel
## The Mana Leech: its sac swells and lights up with every drink it takes and slowly runs empty again. Its leap
## goes on where the wind-up ends.

const FULL := &"blend_shapes/Full"

## Seconds the sac takes to fill, and to empty.
@export var fill_time: float = 0.2
@export var empty_time: float = 5.0
## Surface of the body that is the sac, and how bright it glows when full.
@export var sac_surface: int = 1
@export var full_glow: float = 3.0

var _skin: MeshInstance3D
var _full := 0.0
var _filling := false
var _sac: StandardMaterial3D
var _empty_glow := 0.0


func _ready() -> void:
	super()
	_skin = find_child("Skin") as MeshInstance3D
	if _skin == null or _skin.mesh == null or sac_surface >= _skin.mesh.get_surface_count():
		return
	var shared := _skin.get_active_material(sac_surface) as StandardMaterial3D
	if shared == null:
		return
	# Its own copy: the one in the model is shared by every leech.
	_sac = shared.duplicate() as StandardMaterial3D
	_empty_glow = _sac.emission_energy_multiplier
	_skin.set_surface_override_material(sac_surface, _sac)


func set_full(on: bool) -> void:
	_filling = on


func _process(delta: float) -> void:
	super(delta)
	if _unit != null and (_unit.is_dead or _unit.frozen_timer > 0.0):
		return
	_full = move_toward(_full, 1.0 if _filling else 0.0, delta / maxf(fill_time if _filling else empty_time, 0.01))
	if _full >= 1.0:
		_filling = false
	if _skin != null:
		_skin.set(FULL, _full)
	if _sac != null:
		_sac.emission_energy_multiplier = lerpf(_empty_glow, full_glow, _full)


func _is_past_wind_up() -> bool:
	var leech := _unit as ManaLeech
	return leech != null and leech.is_leaping()
