class_name ThunderCharge
extends ThunderGather
## The lightning greatsword gathering its strength for its last blow: bolts out of the sky run into its point, as with
## ThunderGather, while rings of lightning are drawn in over the ground to the feet of whoever holds it, one after another.

## Metres out the rings begin, how many there are, and the share of the whole time one takes.
@export var draw_from := 6.5
@export var rings := 2
@export var ring_share := 0.62

var _drawn := 0

@onready var _pull := $Pull as ThunderShockLook


func play(at: Vector3, rate := 1.0, blade: SwordBlade = null) -> void:
	super(at, rate, blade)
	_drawn = 0
	_draw_rings()


func stop() -> void:
	super()
	_pull.give_up()


func _process(delta: float) -> void:
	super(delta)
	if is_playing():
		_draw_rings()
		if is_instance_valid(_blade):
			_blade.flare(0.35 + 0.65 * _age / star_time)


func _draw_rings() -> void:
	if _drawn >= rings or _age < star_time * (1.0 - ring_share) * _drawn / maxf(rings - 1.0, 1.0):
		return
	_drawn += 1
	var at := global_position
	if is_instance_valid(_blade):
		at = Vector3(_blade.global_position.x, _blade.floor_y, _blade.global_position.z)
	_pull.draw_in(at, draw_from, star_time * ring_share / _rate)
