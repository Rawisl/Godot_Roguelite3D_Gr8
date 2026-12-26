class_name SwordBlade
extends SwordFxPart
## What always lies on the blade of an element's sword (the fire on Xích Tiêu Kiếm, the frost on Hàn Sương Trọng Kiếm,
## the arcs on Lôi Kiếm): one quad along the blade that faces the camera (Sheath, drawn by the element's own
## shader), which trails a little behind the blade, and loose bits that stay where they left it.
## Part of the weapon's model, so it shows wherever the sword is shown, and it names the effects the sword has in
## a fight. "Reduce flashing" dims it and never flares it up.

## The sword's effects in a fight; the commander brings them up as the sword is taken in hand.
@export var effects: PackedScene
## How the fox carries it.
@export var carry: FoxCarry
@export var guard_y := 0.36
@export var tip_y := 1.4
## Seconds the sheath takes to catch up with the blade, and the furthest it may fall behind it, in metres.
@export var lag_time := 0.07
@export var max_lag := 0.34
## Strongest it shines when it flares up, and the seconds it takes to settle.
@export var flare_power := 1.3
@export var flare_time := 0.45
@export var calm_power := 0.7
## Metres the quad holds round the blade while it is still (see reach in sword_fx_blade.gdshaderinc).
@export var still_reach := 0.56

## World height of the ground under whoever holds the sword; far below while nobody says.
var floor_y := -1000.0
var _late_guard := Vector3.INF
var _late_tip := Vector3.INF
var _flare := 0.0
var _reduce_flash := false

@onready var _sheath := $Sheath as MeshInstance3D
@onready var _bits := $Bits as GPUParticles3D


func _ready() -> void:
	super()
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(_on_settings_changed)
	ShaderParams.set_param(_sheath, &"guard_y", guard_y)
	ShaderParams.set_param(_sheath, &"tip_y", tip_y)
	_set_motion(_bits, &"from_point", Vector3(0.0, guard_y, 0.0))
	_set_motion(_bits, &"to_point", Vector3(0.0, tip_y, 0.0))


func _process(delta: float) -> void:
	super(delta)
	var guard := global_transform * Vector3(0.0, guard_y, 0.0)
	var tip := global_transform * Vector3(0.0, tip_y, 0.0)
	if _late_guard == Vector3.INF:
		_late_guard = guard
		_late_tip = tip
	var catch_up := 1.0 - exp(-delta / maxf(lag_time, 0.001))
	_late_guard = guard + (_late_guard.lerp(guard, catch_up) - guard).limit_length(max_lag)
	_late_tip = tip + (_late_tip.lerp(tip, catch_up) - tip).limit_length(max_lag)
	ShaderParams.set_param(_sheath, &"lag_guard", _late_guard - guard)
	ShaderParams.set_param(_sheath, &"lag_tip", _late_tip - tip)
	ShaderParams.set_param(_sheath, &"reach", still_reach + _late_tip.distance_to(tip))
	_flare = move_toward(_flare, 0.0, delta / maxf(flare_time, 0.001))
	var power := calm_power if _reduce_flash else lerpf(1.0, flare_power, _flare * _flare)
	ShaderParams.set_param(_sheath, &"power", power)
	ShaderParams.set_param(_sheath, &"floor_y", floor_y)


## It flares up for a moment, share of its full strength.
func flare(share := 1.0) -> void:
	_flare = maxf(_flare, share)


## The middle of the blade, in the world.
func middle() -> Vector3:
	return global_transform * Vector3(0.0, (guard_y + tip_y) * 0.5, 0.0)


func tip() -> Vector3:
	return global_transform * Vector3(0.0, tip_y, 0.0)


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true
	elif key == &"particle_limit" or key == &"graphics_preset":
		_thin_out()
