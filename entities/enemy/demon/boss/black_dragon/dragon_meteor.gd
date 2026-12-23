extends DemonMeteor
## A meteor of the Black Dragon: it trails fire and black smoke, and cracks the ground in the dragon's colours.

const FLOW_SPEED := 5.0

## Set before it falls.
var look: DemonFxLook
var strength := 0.6

@onready var _trail := %Trail as MeshInstance3D
## From the rock to the middle of its trail.
@onready var _trail_offset := _trail.position


func fall(at: Vector3, radius: float, delay: float, strike: DemonStrike) -> void:
	_trail.visible = false
	if look != null:
		look.paint(_trail)
	super(at, radius, delay, strike)


func _physics_process(delta: float) -> void:
	super(delta)
	_trail.visible = _rock.visible
	_trail.position = _rock.position + _trail_offset
	ShaderParams.set_param(_trail, &"flow", _age * FLOW_SPEED)


func _show_landing() -> void:
	super()
	if look != null:
		DemonImpact.play(get_parent(), DemonArea.circle(global_position, _radius), look, strength)
