class_name HeroPoster
extends Node3D
## A sheet on the quest board with the dark shape of somebody nobody knows yet. Every sheet is as good as any other; the
## one that is taken down burns away from the top. A sheet is 1 wide and 1.5 high before its scale.

const PICTURES: Array[Texture2D] = [
	preload("res://art/textures/hero_posters/hero_poster_1.png"),
	preload("res://art/textures/hero_posters/hero_poster_2.png"),
	preload("res://art/textures/hero_posters/hero_poster_3.png"),
	preload("res://art/textures/hero_posters/hero_poster_4.png"),
]
const SHEET := AABB(Vector3(-0.5, -0.75, -0.1), Vector3(1.0, 1.5, 0.2))

## How much the sheet under the mouse grows and lights up, and seconds it takes to.
@export var point_scale := 1.1
@export var point_shine := 0.3
@export var point_time := 0.12
@export var fire_light := 2.2

var _paint: ShaderMaterial
var _motion: Tween

@onready var _paper: MeshInstance3D = %Paper
@onready var _pin: MeshInstance3D = %Pin
@onready var _fire: Node3D = %Fire
@onready var _flames: CPUParticles3D = %Flames
@onready var _sparks: CPUParticles3D = %Sparks
@onready var _light: OmniLight3D = %Light


func _ready() -> void:
	_paint = _paper.get_surface_override_material(0).duplicate() as ShaderMaterial
	_paper.set_surface_override_material(0, _paint)


func show_picture(index: int) -> void:
	_paint.set_shader_parameter(&"picture", PICTURES[index])


## The sheet grows a little and lights up while it is pointed at.
func point(on: bool) -> void:
	if _motion != null:
		_motion.kill()
	_motion = create_tween().set_parallel()
	_motion.tween_property(_paper, ^"scale", Vector3.ONE * (point_scale if on else 1.0), point_time)
	_motion.tween_property(_paper, ^"position:z", 0.06 if on else 0.0, point_time)
	_motion.tween_property(_paint, ^"shader_parameter/shine", point_shine if on else 0.0, point_time)


## Comes off its pin.
func take_down() -> void:
	point(false)
	_pin.hide()


func set_burnt(share: float) -> void:
	_paint.set_shader_parameter(&"burn", share)
	_fire.position.y = lerpf(0.8, -0.75, share)
	var alight := share > 0.0 and share < 0.92
	_flames.emitting = alight
	_sparks.emitting = alight
	_light.light_energy = fire_light * minf(share * 8.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, share)) * randf_range(0.8, 1.0)


## Metres along a ray to it, INF when the ray misses.
func hit_by(from: Vector3, to: Vector3) -> float:
	var hit: Variant = SHEET.intersects_segment(to_local(from), to_local(to))
	return from.distance_to(to_global(hit)) if hit != null else INF
