class_name FogSlices
extends Node3D
## Layered fog that stands in for volumetric fog, which the Compatibility renderer does not have.
## Sheets are held in front of the camera at growing distances, each a little more opaque than the
## one before; whatever stands behind a sheet takes its fog, so the fog thickens layer by layer from
## the player out to the mountains. The sheets thin out with height and inside a clear circle around
## the commander. Used in every view while a fog weather with a clear circle is on.

## Distance of each sheet from the camera, in metres, nearest first.
@export var distances: PackedFloat32Array = [10.0, 16.0, 24.0, 34.0, 46.0, 62.0, 82.0, 110.0]
## Opacity of the nearest and the farthest sheet; the ones between are spread evenly.
@export_range(0.0, 1.0) var near_alpha := 0.12
@export_range(0.0, 1.0) var far_alpha := 0.4
@export var color := Color(0.76, 0.79, 0.83)
## Sheets used at each particle limit of the Graphics tab: up to 500, up to 1500, above.
@export var sheets_per_limit: Array[int] = [2, 4, 6]
## Direction and metres per second the fog drifts at.
@export var drift_velocity := Vector2(0.6, 0.25)

const SLICE_SHADER := preload("res://art/weather/fog_slice.gdshader")

var _sheets: Array[MeshInstance3D] = []
var _materials: Array[ShaderMaterial] = []
var _strength := 0.0
## How many sheets are drawn; the rest are hidden.
var _count := 0
var _drift := Vector2.ZERO


func _ready() -> void:
	# Keeps following the camera while the game is paused: the defeat and victory views move the
	# camera over a paused arena, and a fog held still there shows as a flat sheet.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in distances.size():
		var material := ShaderMaterial.new()
		material.shader = SLICE_SHADER
		# Draw the farthest sheet first so the nearer ones blend over it.
		material.render_priority = i - distances.size()
		_materials.append(material)
		var sheet := MeshInstance3D.new()
		sheet.name = "Slice%d" % i
		sheet.mesh = QuadMesh.new()
		sheet.material_override = material
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet.extra_cull_margin = 16384.0
		add_child(sheet)
		_sheets.append(sheet)
	_count = distances.size()
	set_strength(0.0)


## 0 hides the fog, 1 is full fog.
func set_strength(value: float) -> void:
	_strength = clampf(value, 0.0, 1.0)
	visible = _strength > 0.01
	_update_sheets()


## Sets how many sheets are drawn from the Graphics tab's particle limit.
func set_budget(limit: int) -> void:
	var index := 0 if limit <= 500 else (1 if limit <= 1500 else 2)
	set_sheet_count(sheets_per_limit[mini(index, sheets_per_limit.size() - 1)])


## Draws this many sheets, spread over the whole depth. Each one is made thicker so the fog behind
## all of them stays about as thick as with every sheet drawn.
func set_sheet_count(count: int) -> void:
	_count = clampi(count, 1, _sheets.size())
	_update_sheets()


func get_sheet_count() -> int:
	return _count


func _update_sheets() -> void:
	var total := _sheets.size()
	var used := {}
	for k in _count:
		used[roundi(float(k) * (total - 1) / maxf(_count - 1, 1)) if _count > 1 else total - 1] = true
	var thicken := float(total) / _count
	for i in total:
		_sheets[i].visible = used.has(i)
		var t := float(i) / maxf(total - 1, 1)
		var alpha := lerpf(near_alpha, far_alpha, t)
		alpha = 1.0 - pow(1.0 - alpha, thicken)
		_materials[i].set_shader_parameter(&"color", Color(color, alpha * _strength))


## The fog thins out within radius of centre; a radius of 0 turns the clear circle off.
func set_clear_circle(centre: Vector3, radius: float) -> void:
	for material in _materials:
		material.set_shader_parameter(&"clear_centre", centre)
		material.set_shader_parameter(&"clear_radius", radius)


func _process(delta: float) -> void:
	if not visible:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	if not get_tree().paused:
		_drift = (_drift + drift_velocity * 0.045 * delta).posmod(1000.0)
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var half_tan := tan(deg_to_rad(camera.fov) * 0.5)
	for i in _sheets.size():
		var d := distances[i]
		var sheet := _sheets[i]
		# Big enough to fill the view at its distance, with a margin for camera shake. The top-down
		# camera is orthographic, where the view is the same size at every distance.
		var height := camera.size * 1.15 if camera.projection == Camera3D.PROJECTION_ORTHOGONAL \
				else 2.0 * d * half_tan * 1.15
		var size := Vector2(height * aspect, height)
		var quad := sheet.mesh as QuadMesh
		if not quad.size.is_equal_approx(size):
			quad.size = size
		sheet.global_transform = Transform3D(camera.global_basis,
				camera.global_position - camera.global_basis.z * d)
		_materials[i].set_shader_parameter(&"drift", _drift)
