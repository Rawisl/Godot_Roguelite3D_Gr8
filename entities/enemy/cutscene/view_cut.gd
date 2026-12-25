extends RefCounted
## How a boss's staged shots (boss_entrance.gd, boss_break_cutscene.gd) take over from the third-person
## view. That view may look anywhere, from any distance: gliding from it would sweep the lens through the
## ground and the walls, so the picture dips to black and cuts, both ways.

## Seconds down to black, and back up from it.
const DOWN := 0.1
const UP := 0.18


static func is_needed(view: Camera3D) -> bool:
	return view.projection == Camera3D.PROJECTION_PERSPECTIVE


## The yaw the shots are turned from: always the top-down view's, whatever way the player looks.
static func base_yaw(view: Camera3D) -> float:
	var rig := view.get_tree().get_first_node_in_group(&"camera_rig") as CameraRig
	var back := view.global_basis.z
	if rig != null and rig.get_top_down_camera() != null:
		back = rig.get_top_down_camera().global_basis.z
	return atan2(back.x, back.z)


## 1 while the staged shot is on screen, 0 while the player's own view is, for one that ends at end.
static func closeness(time: float, end: float) -> float:
	return 1.0 if time >= DOWN and time < end - UP else 0.0


## How black the screen is.
static func darkness(time: float, end: float) -> float:
	return maxf(_dip(time - DOWN), _dip(time - (end - UP)))


static func _dip(since: float) -> float:
	return clampf(1.0 + since / DOWN if since < 0.0 else 1.0 - since / UP, 0.0, 1.0)
