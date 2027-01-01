class_name MapPin
extends Node3D
## The red pin that stands in the chosen site of the play map. Its origin is the point, where it goes into the paper.

## How it leans, towards the top right of the map: the camera looks almost straight down on it.
const LEAN := Vector3(-34.0, 0.0, -30.0)
const LIFT := 0.16
const SEGMENTS := 20
const RED := Color("b3271f")
const BRASS := Color("d9a441")
const STEEL := Color("b9b4ab")

@export var travel_time := 0.34
var _body := Node3D.new()
var _shade := MeshInstance3D.new()
var _move: Tween


func _ready() -> void:
	_body.rotation_degrees = LEAN
	add_child(_body)
	# Point, waist and head, from the paper up: height of the foot, height, radius below and above.
	_part(0.0, 0.034, 0.0006, 0.0021, STEEL, 0.5)
	_part(0.032, 0.006, 0.0165, 0.0165, RED, 0.0)
	_part(0.038, 0.004, 0.0165, 0.0115, RED, 0.0)
	_part(0.042, 0.026, 0.0085, 0.0115, RED, 0.0)
	_part(0.066, 0.004, 0.0135, 0.0135, BRASS, 0.6)
	_part(0.070, 0.005, 0.0150, 0.0205, RED, 0.0)
	_part(0.075, 0.007, 0.0205, 0.0205, RED, 0.0)
	_part(0.082, 0.004, 0.0205, 0.0150, RED, 0.0)
	# The room's lamps are too soft to draw its shadow on the paper.
	var disc := CylinderMesh.new()
	disc.top_radius = 0.021
	disc.bottom_radius = 0.021
	disc.height = 0.0002
	disc.radial_segments = SEGMENTS
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0.13, 0.06, 0.03, 0.42)
	_shade.mesh = disc
	_shade.material_override = dark
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shade)
	_set_height(0.0)


func _part(foot: float, height: float, below: float, above: float, tone: Color, metal: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = below
	mesh.top_radius = above
	mesh.height = height
	mesh.radial_segments = SEGMENTS
	mesh.rings = 1
	var skin := StandardMaterial3D.new()
	skin.albedo_color = tone
	skin.metallic = metal
	skin.roughness = 0.32
	skin.emission_enabled = true
	skin.emission = tone * 0.22
	# The kind of lit material the room already has, see tests/test_map_warmup_runner.gd.
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = skin
	part.position.y = foot + height * 0.5
	_body.add_child(part)


## Goes to a place of the map: pulled out, carried over and pushed in again.
func go_to(place: Vector3, instant := false) -> void:
	if _move != null:
		_move.kill()
	if instant or not visible:
		position = place
		_set_height(0.0)
		return
	_move = create_tween()
	_move.tween_method(_carry.bind(position, place, _body.position.y), 0.0, 1.0, travel_time)
	_wobble()


## Comes down from above on the place where it is.
func drop() -> void:
	if _move != null:
		_move.kill()
	show()
	scale = Vector3.ONE
	_set_height(LIFT)
	_move = create_tween()
	_move.tween_method(_set_height, LIFT, 0.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_wobble()


## Plucked out and gone, before the map rolls up under it.
func pull_out() -> void:
	if not visible:
		return
	if _move != null:
		_move.kill()
	_move = create_tween().set_parallel()
	_move.tween_method(_set_height, _body.position.y, LIFT, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move.tween_property(self, ^"scale", Vector3.ONE * 0.01, 0.12).set_delay(0.06)
	_move.chain().tween_callback(_put_away)


func _put_away() -> void:
	hide()
	scale = Vector3.ONE


func _carry(weight: float, from: Vector3, to: Vector3, height: float) -> void:
	position = from.lerp(to, smoothstep(0.1, 0.85, weight))
	_set_height(lerpf(height, 0.0, weight) + LIFT * sin(PI * pow(weight, 0.8)))


func _wobble() -> void:
	_move.tween_property(_body, ^"rotation_degrees", LEAN + Vector3(7, 0, 8), 0.05)
	_move.tween_property(_body, ^"rotation_degrees", LEAN, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _set_height(height: float) -> void:
	_body.position.y = height
	# The head's shadow falls away from the lamp, further the higher the pin is.
	_shade.position = Vector3(0.036 + height * 0.35, 0.0012, -0.012 + height * 0.2)
	_shade.scale = Vector3.ONE * (1.0 + height * 2.0)
