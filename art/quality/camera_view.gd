class_name CameraView
extends RefCounted
## What the current camera of a viewport shows, taken once a frame and then asked about many points.

var _sides: Array[Plane] = []
## Where the camera stands; only means something when has_camera.
var eye := Vector3.ZERO
var has_camera := false


static func of(viewport: Viewport) -> CameraView:
	var view := CameraView.new()
	var camera := viewport.get_camera_3d() if viewport != null else null
	if camera != null:
		view.has_camera = true
		view.eye = camera.global_position
		view._sides = camera.get_frustum()
	return view


## True when something within reach metres of at may be on screen. Without a camera everything counts as seen.
func sees(at: Vector3, reach: float) -> bool:
	# The planes of a frustum face outwards.
	for side in _sides:
		if side.distance_to(at) > reach:
			return false
	return true
