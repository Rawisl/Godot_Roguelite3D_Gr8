class_name SwordGlint
extends SwordFxPart
## What shows at the tip of an element's sword as it goes up for the last blow of the combo: a star of fire, wind
## drawn in for the ice, a flash of lightning. Its shape is the one the element's bit shader draws as kind 4.

@export var star_time := 0.16
## Metres the star is wide.
@export var star_size := 1.7
## Stays at the blade's tip instead of where it began.
@export var follows_blade := false

var _age := -1.0
var _rate := 1.0
var _blade: SwordBlade

@onready var _star := $Star as MeshInstance3D


func _ready() -> void:
	super()
	top_level = true
	ShaderParams.set_param(_star, &"kind_of_mesh", 4.0)
	ShaderParams.set_param(_star, &"base_size", star_size * 0.5)
	hide()


func is_playing() -> bool:
	return _age >= 0.0


## rate is the attack speed against the plain one.
func play(at: Vector3, rate := 1.0, blade: SwordBlade = null) -> void:
	_blade = blade if follows_blade else null
	global_position = at
	_age = 0.0
	_rate = maxf(rate, 0.1)
	ShaderParams.set_param(_star, &"mesh_age", 0.0)
	show()


## The blow is broken off.
func stop() -> void:
	_age = -1.0
	hide()


func _process(delta: float) -> void:
	super(delta)
	if _age < 0.0:
		return
	_age += delta * _rate
	if _age >= star_time:
		_age = -1.0
		hide()
		return
	if is_instance_valid(_blade) and _blade.is_inside_tree():
		global_position = _blade.tip()
	ShaderParams.set_param(_star, &"mesh_age", _age / star_time)
