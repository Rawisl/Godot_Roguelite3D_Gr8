extends RefCounted
## Keeps the rocks of the dark point out of a staged shot. A boss comes there by any of four lanes, each with the wall on
## another side, and may stand anywhere as its fight turns: the shot is taken from the side with the most open ground
## before it, and rock and towers that still stand in the way are taken off the picture until the shot is over. So are the
## lights over the places for towers, which would hang in the air without their rock.

## Degrees between two sides that are tried.
const STEP := 15.0
## Metres before the boss that the lens shows: what is nearer to the lens is cut away (CLEARANCE in the two stages).
const DEPTH := 9.0
## Metres over the ground at which rock is looked for (its bodies are no higher than 2.6), and how far to the sides of the
## boss, as shares of what is kept clear.
const HEIGHT := 1.2
const SIDES: Array[float] = [-1.0, -0.5, 0.0, 0.5, 1.0]
## How far through a shot the ways to its lens are taken, and how much each of them counts: it is long on the boss at the end.
const MOMENTS: Array[float] = [0.0, 0.5, 1.0, 2.0]
const WEIGHTS: Array[float] = [1.0, 1.5, 3.0, 3.0]
## What a side costs for being the farthest from the shot's own.
const TURN_COST := 4.0
const CLEAR := 3.0
## Rock lower than this stays, and rock whose middle is no farther before the boss than BESIDE, unless all of it is.
const LOW := 0.55
const BESIDE := 2.0
const LENS_HALF := 0.4142
const WIDE := 1.78

## Metres to either side and up of a tower, with the rock it stands on.
const TOWER_HALF := 1.9
const TOWER_TALL := 4.0

## [KitPieces, number of the piece] of what has been taken away.
var _taken: Array[Array] = []
var _towers: Array[Node3D] = []
## [mesh, the layers it was drawn on].
var _lights: Array[Array] = []


## Degrees to turn a shot by, from the yaw it is reckoned from.
static func find_turn(boss: Node3D, shot: Dictionary, base_yaw: float) -> float:
	var best := 0.0
	var least := INF
	for i in roundi(360.0 / STEP):
		var turned := wrapf(i * STEP, -180.0, 180.0)
		var cost := _blocked(boss, shot, base_yaw, turned) + absf(turned) / 180.0 * TURN_COST
		if cost < least:
			least = cost
			best = turned
	return best


## How much rock stands between the boss and the lens over the shot, 0 for open ground.
static func _blocked(boss: Node3D, shot: Dictionary, base_yaw: float, turned: float) -> float:
	var space := boss.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = 1 | Tower.SHOT_BLOCKER_LAYER
	ray.hit_from_inside = true
	var clear: float = shot.get("clear", CLEAR)
	var ways := _ways(shot, base_yaw + deg_to_rad(turned))
	var cost := 0.0
	for i in ways.size():
		var aside := ways[i].cross(Vector3.UP) * clear
		for side in SIDES:
			ray.from = boss.global_position + aside * side + Vector3.UP * HEIGHT
			ray.to = ray.from + ways[i] * DEPTH
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				cost += WEIGHTS[i] * (1.0 - 0.5 * ray.from.distance_to(hit.position) / DEPTH)
	return cost


## The ways from the boss to the lens at MOMENTS.
static func _ways(shot: Dictionary, yaw: float) -> Array[Vector3]:
	var ways: Array[Vector3] = []
	for moment in MOMENTS:
		var turn := yaw + deg_to_rad(lerpf(shot.from, shot.to, minf(moment, 1.0)) + float(shot.drift) * maxf(moment - 1.0, 0.0))
		ways.append(Vector3(sin(turn), 0.0, cos(turn)))
	return ways


## Takes away what stands before the boss in a shot turned to that yaw.
func clear(boss: Node3D, shot: Dictionary, yaw: float) -> void:
	give_back()
	var run := boss.get_tree().current_scene if boss.get_tree().current_scene != null else boss.get_tree().root
	var ways := _ways(shot, yaw)
	for node in run.find_children("*", "MultiMeshInstance3D", true, false):
		var pieces := node as KitPieces
		if pieces == null or pieces.multimesh == null or not pieces.is_visible_in_tree():
			continue
		var box := pieces.multimesh.mesh.get_aabb()
		var reach := box.position.abs().max(box.end.abs()).length()
		for i in pieces.multimesh.instance_count:
			var place := pieces.global_transform * pieces.place(i)
			if place.origin.distance_to(boss.global_position) > DEPTH + reach * place.basis.get_scale().abs()[place.basis.get_scale().abs().max_axis_index()]:
				continue
			if _is_in_the_way(boss, shot, ways, place, box):
				pieces.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), pieces.place(i).origin))
				_taken.append([pieces, i])
	_clear_towers(boss, shot, ways)


func _clear_towers(boss: Node3D, shot: Dictionary, ways: Array[Vector3]) -> void:
	for node in boss.get_tree().get_nodes_in_group(&"tower"):
		var tower := node as Node3D
		if tower == null or not tower.visible:
			continue
		var foot := tower.global_position * Vector3(1.0, 0.0, 1.0)
		var box := AABB(Vector3(-TOWER_HALF, 0.0, -TOWER_HALF), Vector3(TOWER_HALF * 2.0, tower.global_position.y + TOWER_TALL, TOWER_HALF * 2.0))
		if _is_in_the_way(boss, shot, ways, Transform3D(Basis.IDENTITY, foot), box):
			tower.hide()
			_towers.append(tower)
	for slot in boss.get_tree().get_nodes_in_group(&"slot"):
		for light: MeshInstance3D in [slot.get(&"marker"), slot.get(&"beam")]:
			# Through its layers: whether it is visible is the slot's to say, and that may change with the wave.
			if light != null and light.layers != 0:
				_lights.append([light, light.layers])
				light.layers = 0


func give_back() -> void:
	for entry in _taken:
		if is_instance_valid(entry[0]):
			var pieces := entry[0] as KitPieces
			pieces.multimesh.set_instance_transform(entry[1], pieces.place(entry[1]))
	_taken.clear()
	for tower in _towers:
		if is_instance_valid(tower):
			tower.show()
	_towers.clear()
	for entry in _lights:
		if is_instance_valid(entry[0]):
			entry[0].layers = entry[1]
	_lights.clear()


## Whether a box stands between the boss and the lens in one of the moments of the shot, or is cut through on the picture.
static func _is_in_the_way(boss: Node3D, shot: Dictionary, ways: Array[Vector3], place: Transform3D, box: AABB) -> bool:
	var corners := PackedVector3Array()
	var top := -INF
	for i in 8:
		var corner := place * box.get_endpoint(i) - boss.global_position
		top = maxf(top, corner.y)
		corners.append(corner)
	if top < LOW:
		return false
	var middle := place * box.get_center() - boss.global_position
	var clear: float = shot.get("clear", CLEAR)
	for i in ways.size():
		var shown: float = shot.shown[mini(floori(MOMENTS[i] + 0.5), 2)] * boss.scale.y
		var far := shown * 0.5 / LENS_HALF
		var side := ways[i].cross(Vector3.UP)
		var near_end := INF
		var far_end := -INF
		var left := INF
		var right := -INF
		for corner in corners:
			near_end = minf(near_end, corner.dot(ways[i]))
			far_end = maxf(far_end, corner.dot(ways[i]))
			left = minf(left, corner.dot(side))
			right = maxf(right, corner.dot(side))
		if far_end <= 0.0 or near_end >= DEPTH or (near_end < 0.0 and middle.dot(ways[i]) < BESIDE):
			continue
		# What the lens sees gets narrower toward it.
		var narrowed := 1.0 - clampf(maxf(near_end, 0.0) / far, 0.0, 0.9)
		var half := (shown * 0.5 * WIDE if far_end > DEPTH else clear) * narrowed
		if left < half and right > -half:
			return true
	return false
