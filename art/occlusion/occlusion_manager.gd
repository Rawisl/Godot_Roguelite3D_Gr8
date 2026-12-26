class_name OcclusionManager
extends Node
## Làm mờ dither các vật trong nhóm "occluder" khi chúng che
## chỉ huy, quân địch quanh chỉ huy hoặc vật đang hover.
## Cả vật mờ xuống occluded_alpha (phương án A), không khoét lỗ tròn.
## Khi vật mờ, một bản sao chỉ đổ bóng (SHADOWS_ONLY, không dither) thay nó
## đổ bóng, để bóng không bị lỗ theo lưới dither.

const OCCLUDER_GROUP := &"occluder"
const SHADOW_PROXY_META := &"occlusion_shadow_proxy"
## Meta on a mesh that fades down to its own alpha instead of occluded_alpha (a big wall that hides
## the ground behind it fades further than a tower does).
const ALPHA_META := &"occluded_alpha"
## Meta on a mesh that fades whenever the commander or any enemy stands in the ground its shadow
## would cover (the fortress wall and tower), not only when a sight line to the commander crosses it.
## Its value names the group the mesh fades with, across occluders: one mesh of the group in the shadow fades them all.
const SHADOW_ZONE_META := &"shadow_zone"
## Meta on a node: the occluders under it fade along with the shadow-zone group it names, down to follower_alpha, even
## the hovered one. They do not make the group fade themselves (a tower on the wall, whose trunk stands inside it).
const FOLLOWS_META := &"fades_with"
## Ground added around a mesh's shadow when testing a unit against it, in metres.
const SHADOW_ZONE_MARGIN := 1.0

@export var occluded_alpha := 0.3
## Opacity of what only follows a group (FOLLOWS_META): higher, so a tower on a faded wall is still easy to find.
@export var follower_alpha := 0.5
## Vật cách đường camera tới mục tiêu không quá bán kính này (đo trên mặt đất) thì bị làm mờ.
@export var occlusion_radius := 2.5
## Như occlusion_radius nhưng cho vật đang hover. Nhỏ hơn nhiều vì chỉ cần thấy vật đó,
## không cần thấy khoảng xung quanh: để 2.5 m thì tower cạnh một ô trống đang hover cũng bị mờ.
@export var hover_occlusion_radius := 0.5
@export var fade_time := 0.15
## Quân địch trong bán kính này quanh chỉ huy cũng được xét.
@export var enemy_radius := 3.0
@export var scan_interval := 0.2
## Off when the player picks no see-through in Settings: whatever is faded comes back.
@export var enabled := true

## Vật đang hover. Hệ thống chọn mục tiêu gán qua set_hover_target().
var _hover_target: Node3D
var _scan_left := 0.0
## GeometryInstance3D -> alpha hiện tại.
var _alpha := {}
## GeometryInstance3D -> alpha cần mờ tới, nếu đang che.
var _occluding := {}
## GeometryInstance3D -> [bản sao đổ bóng, cast_shadow gốc].
var _shadow_proxies := {}
## Occluder -> [lúc lưu, các GeometryInstance3D của nó]. find_children mỗi lần quét là phần tốn nhất,
## còn model của một vật chỉ đổi khi nâng cấp hay phá, nên danh sách được giữ GEOMETRY_TTL giây.
var _geometry_cache := {}
var _clock := 0.0

const GEOMETRY_TTL := 1.0

func _ready() -> void:
	# Hiệu ứng hình ảnh chạy theo thời gian thực, cả khi Pause.
	process_mode = Node.PROCESS_MODE_ALWAYS

func set_hover_target(target: Node3D) -> void:
	_hover_target = target

func _process(delta: float) -> void:
	# Bỏ ảnh hưởng của x2/x3 để mờ dần luôn đúng fade_time.
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	_clock += real_delta
	_scan_left -= real_delta
	if _scan_left <= 0.0:
		_scan_left = scan_interval
		_scan()
	_update_fades(real_delta)

func _scan() -> void:
	_occluding.clear()
	if not enabled:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var points := _unit_points()
	var hovered := is_instance_valid(_hover_target) and _hover_target.is_inside_tree()
	if points.is_empty() and not hovered:
		return
	var hover_points: Array[Vector3] = []
	if hovered:
		hover_points.append(_hover_target.global_position)
	var forward := -camera.global_transform.basis.z
	# Tia nhìn của mỗi điểm chỉ phụ thuộc camera, không phụ thuộc vật che: tính một lần mỗi lần quét.
	var origins := _ray_origins(camera, points)
	var hover_origins := _ray_origins(camera, hover_points)
	_prune_geometry_cache()
	# Every unit that could stand in a shadow, gathered only if a mesh with a shadow zone is met.
	var zone_points: Array[Vector3] = []
	var zone_ready := false
	var zone_groups := {}
	# Group -> the meshes that follow it.
	var followers := {}
	for occluder in get_tree().get_nodes_in_group(OCCLUDER_GROUP):
		# Vật đang ẩn (đống đổ nát của slot chưa bị phá) không che gì, bỏ qua cho đỡ tốn.
		if occluder is Node3D and not (occluder as Node3D).is_visible_in_tree():
			continue
		# Vật đang hover không tự che chính nó: model của nó chỉ xét theo chỉ huy và quân.
		var is_hovered := hovered and (occluder == _hover_target or _hover_target.is_ancestor_of(occluder))
		var followed := _followed_group(occluder)
		if followed != &"":
			followers.get_or_add(followed, []).append_array(_geometries(occluder))
		for geo in _geometries(occluder):
			var by_sight := _is_occluding(geo, forward, points, origins, occlusion_radius) \
					or (not is_hovered and _is_occluding(geo, forward, hover_points, hover_origins, hover_occlusion_radius))
			if by_sight:
				_occluding[geo] = occluded_alpha
			if geo.has_meta(SHADOW_ZONE_META):
				var group: Variant = geo.get_meta(SHADOW_ZONE_META)
				if not zone_groups.has(group):
					zone_groups[group] = [false, []]
				zone_groups[group][1].append(geo)
				if by_sight:
					zone_groups[group][0] = true
				elif not zone_groups[group][0]:
					if not zone_ready:
						zone_points = _shadow_zone_points()
						zone_ready = true
					zone_groups[group][0] = _in_shadow_zone(geo, forward, zone_points)
	# One mesh of the group in the way (a sight line crosses it) or in the shadow fades the whole group, so a wall never fades in patches.
	for group in zone_groups:
		if zone_groups[group][0]:
			for geo in zone_groups[group][1]:
				_occluding[geo] = occluded_alpha
			# Also one that hides somebody by itself, so the towers on a wall all look the same.
			for geo in followers.get(group, []):
				_occluding[geo] = follower_alpha


## The shadow-zone group an occluder fades along with, by the meta on it or on a node above it; empty for none.
func _followed_group(occluder: Node) -> StringName:
	var node := occluder
	while node != null:
		if node.has_meta(FOLLOWS_META):
			return node.get_meta(FOLLOWS_META)
		node = node.get_parent()
	return &""


## Chỉ huy và quân địch quanh chỉ huy.
func _unit_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander and commander.is_visible_in_tree():
		points.append(commander.global_position)
		for enemy in get_tree().get_nodes_in_group(&"enemy"):
			var e := enemy as Node3D
			if e and e.global_position.distance_to(commander.global_position) <= enemy_radius:
				points.append(e.global_position)
	return points

## The commander and every enemy, wherever they are: the shadow zone does not care how far they stand
## from the commander.
func _shadow_zone_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	var commander := get_tree().get_first_node_in_group(&"commander") as Node3D
	if commander and commander.is_visible_in_tree():
		points.append(commander.global_position)
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		var e := enemy as Node3D
		if e and e.is_visible_in_tree():
			points.append(e.global_position)
	return points

## True when a unit stands on the ground this mesh hides from the camera: the mesh's footprint carried
## along the sight line down to the floor from its top. A camera looking up or flat hides no ground.
func _in_shadow_zone(geo: GeometryInstance3D, forward: Vector3, points: Array[Vector3]) -> bool:
	if points.is_empty() or forward.y > -0.05:
		return false
	var box := geo.global_transform * geo.get_aabb()
	var drop := box.end.y / -forward.y
	var shift := Vector2(forward.x, forward.z) * drop
	var low := Vector2(box.position.x, box.position.z)
	var high := Vector2(box.end.x, box.end.z)
	var zone := Rect2(Vector2(minf(low.x, low.x + shift.x), minf(low.y, low.y + shift.y)), Vector2.ZERO)
	zone = zone.expand(Vector2(maxf(high.x, high.x + shift.x), maxf(high.y, high.y + shift.y)))
	zone = zone.grow(SHADOW_ZONE_MARGIN)
	for p in points:
		if zone.has_point(Vector2(p.x, p.z)):
			return true
	return false

func _ray_origins(camera: Camera3D, points: Array[Vector3]) -> Array[Vector3]:
	var origins: Array[Vector3] = []
	for p in points:
		origins.append(camera.project_ray_origin(camera.unproject_position(p)))
	return origins

func _prune_geometry_cache() -> void:
	for occluder in _geometry_cache.keys():
		if not is_instance_valid(occluder):
			_geometry_cache.erase(occluder)

func _is_occluding(geo: GeometryInstance3D, forward: Vector3, points: Array[Vector3], origins: Array[Vector3], radius: float) -> bool:
	if points.is_empty():
		return false
	var box := geo.global_transform * geo.get_aabb()
	# Chỉ nới theo mặt đất (X, Z), không nới chiều cao: tia nhìn đi chéo lên
	# trên nóc vật không bị tính là che.
	var grown := box
	grown.position -= Vector3(radius, 0.0, radius)
	grown.size += Vector3(radius, 0.0, radius) * 2.0
	# So trước sau trên mặt đất: tâm hộp cao hơn chân mục tiêu nên nếu đo theo trục camera
	# (chúc 45°) thì tower đứng sau một slot vẫn bị tính là gần camera hơn.
	var ground_forward := Vector3(forward.x, 0.0, forward.z).normalized()
	var center := box.get_center()
	for i in points.size():
		var p := points[i]
		# Vật nằm sau mục tiêu (xa camera hơn) thì không che.
		if (Vector3(center.x, p.y, center.z) - p).dot(ground_forward) >= 0.0:
			continue
		if grown.intersects_segment(origins[i], p):
			return true
	return false

func _geometries(root: Node) -> Array[GeometryInstance3D]:
	var cached: Array = _geometry_cache.get(root, [])
	if not cached.is_empty() and _clock - float(cached[0]) < GEOMETRY_TTL:
		var kept: Array[GeometryInstance3D] = []
		for geo in cached[1]:
			if is_instance_valid(geo):
				kept.append(geo)
		return kept
	var found := _find_geometries(root)
	_geometry_cache[root] = [_clock, found]
	return found

func _find_geometries(root: Node) -> Array[GeometryInstance3D]:
	var result: Array[GeometryInstance3D] = []
	if root is GeometryInstance3D:
		result.append(root)
	for child in root.find_children("*", "GeometryInstance3D", true, false):
		if not child.has_meta(SHADOW_PROXY_META):
			result.append(child)
	return result

func _update_fades(real_delta: float) -> void:
	var step := (1.0 - occluded_alpha) / maxf(fade_time, 0.001) * real_delta
	for geo in _occluding:
		# Vật có thể bị xóa (bán, phá hủy) giữa hai lần quét.
		if not is_instance_valid(geo):
			continue
		if not _alpha.has(geo):
			_alpha[geo] = 1.0
			_add_shadow_proxy(geo)
	for geo in _alpha.keys():
		if not is_instance_valid(geo):
			_alpha.erase(geo)
			_shadow_proxies.erase(geo)
			continue
		var goal := float(geo.get_meta(ALPHA_META, _occluding[geo])) if _occluding.has(geo) else 1.0
		var value: float = move_toward(_alpha[geo], goal, step)
		DitherFade.set_alpha(geo, value)
		if value >= 1.0 and goal >= 1.0:
			_alpha.erase(geo)
			_remove_shadow_proxy(geo)
		else:
			_alpha[geo] = value

func _add_shadow_proxy(geo: GeometryInstance3D) -> void:
	var source := geo as MeshInstance3D
	if source == null or source.mesh == null:
		return
	if source.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		return
	var proxy := MeshInstance3D.new()
	proxy.set_meta(SHADOW_PROXY_META, true)
	proxy.mesh = source.mesh
	proxy.skin = source.skin
	proxy.layers = source.layers
	proxy.material_override = source.material_override
	for i in source.get_surface_override_material_count():
		proxy.set_surface_override_material(i, source.get_surface_override_material(i))
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_shadow_proxies[geo] = [proxy, source.cast_shadow]
	source.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.add_child(proxy)
	if not source.skeleton.is_empty():
		# Bản sao nằm dưới source một cấp nên đường dẫn tới Skeleton3D phải lùi thêm một cấp.
		proxy.skeleton = proxy.get_path_to(source.get_node(source.skeleton))

func _remove_shadow_proxy(geo: GeometryInstance3D) -> void:
	if not _shadow_proxies.has(geo):
		return
	var entry: Array = _shadow_proxies[geo]
	_shadow_proxies.erase(geo)
	geo.cast_shadow = entry[1]
	if is_instance_valid(entry[0]):
		entry[0].queue_free()
