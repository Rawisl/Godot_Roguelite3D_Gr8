class_name ThunderBar
extends SwordBar
## The lightning sword's charge, on a bar of violet steel under the run clock: the light climbs by a part with each last blow. Full, the
## sword is a greatsword and the light runs back with the time left, red over the last quarter. Shown only while the commander holds a
## sword that is charged so (EventBus.sword_charge_changed).

## The dragon with nothing gathered; it brightens with the light.
@export var cold_tint := Color("#6b6088")
## Share of the track from which on the light is red while it runs out.
@export_range(0.0, 1.0) var low_share := 0.25
## Seconds the light takes to climb the whole track.
@export var climb_time := 1.2

## Pixels on the sheet from the violet light and its spark to the red ones.
const RED_FILL_DOWN := 172.0
const RED_ORB_RIGHT := 60.0

## Share of the track the light is on its way to.
var _share := 0.0
var _seconds := 0.0
var _total := 0.0

@onready var _light := _fill.texture as AtlasTexture
@onready var _light_wide := _light.region.size.x
@onready var _light_top := _light.region.position.y
@onready var _spark := _orb.texture as AtlasTexture
@onready var _spark_left := _spark.region.position.x


func _ready() -> void:
	super()
	EventBus.sword_charge_changed.connect(show_charge)
	_ask_commander(&"tell_sword_charge")


## True while the sword is a greatsword.
func is_on() -> bool:
	return _seconds > 0.0


## True while it is about to turn back.
func is_low() -> bool:
	return is_on() and _share <= low_share


## needed 0 means the sword in hand is not charged; seconds are what is left of total while it is a greatsword.
func show_charge(charges: int, needed: int, seconds: float, total: float) -> void:
	var fresh := not visible
	_seconds = seconds
	_total = total
	visible = needed > 0
	if not visible:
		return
	_share = _time_share() if is_on() else float(charges) / needed
	if fresh:
		_set_lit(_share)


func _process(delta: float) -> void:
	if not visible:
		return
	if is_on():
		if not (TimeManager.is_paused or get_tree().paused):
			# The commander says when it is over.
			_seconds = maxf(0.01, _seconds - delta)
		_share = _time_share()
	_set_lit(minf(_lit + delta / maxf(Engine.time_scale, 0.001) / climb_time, _share))


func _time_share() -> float:
	return clampf(_seconds / maxf(_total, 0.01), 0.0, 1.0)


func _set_lit(share: float) -> void:
	super(share)
	# The light is cut off where it ends, not squeezed.
	_light.region.size.x = maxf(_light_wide * share, 0.1)
	_face.modulate = cold_tint.lerp(Color.WHITE, 1.0 if is_on() else share)
	_light.region.position.y = _light_top + (RED_FILL_DOWN if is_low() else 0.0)
	_spark.region.position.x = _spark_left + (RED_ORB_RIGHT if is_low() else 0.0)
