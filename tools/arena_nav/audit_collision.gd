extends Node
## Lists every collision shape in the arena level by kind, size and where it comes from, to see which
## decor carries a detailed shape (trimesh, convex hull, many boxes) that a plain box would serve.
##
##   godot --headless --path . res://tools/arena_nav/audit_collision.tscn

const SMALL_SIZE := 3.0


func _ready() -> void:
	var level := (load("res://levels/arena/arena_level.tscn") as PackedScene).instantiate()
	add_child(level)
	for i in 8:
		await get_tree().physics_frame
	var rows: Array = []
	_collect(level, rows)
	var groups := {}
	for row in rows:
		var key: String = "%s | %s" % [row.group, row.kind]
		if not groups.has(key):
			groups[key] = {"n": 0, "tris": 0, "max": 0.0, "min": INF, "layer": row.layer, "mask": row.mask, "sample": row.path}
		var g: Dictionary = groups[key]
		g.n += 1
		g.tris += row.tris
		g.max = maxf(g.max, row.size)
		g.min = minf(g.min, row.size)
	if "--list" in OS.get_cmdline_user_args():
		for row in rows:
			print("[shape] %-24s %-22s size %5.1f  %s  at %s ext %s" % [row.group, row.kind, row.size, str(row.path).replace("/root/AuditCollision/Level/", ""), row.get("pos", ""), row.get("ext", "")])
	var keys := groups.keys()
	keys.sort_custom(func(a, b): return groups[a].tris > groups[b].tris)
	print("[audit] %d shapes in %d groups" % [rows.size(), keys.size()])
	for key in keys:
		var g: Dictionary = groups[key]
		print("[audit] %-62s n=%-4d tris/pts=%-6d size %.1f..%.1f layer=%d mask=%d  e.g. %s" % [key, g.n, g.tris, g.min, g.max, g.layer, g.mask, g.sample])
	get_tree().quit(0)


func _collect(node: Node, rows: Array) -> void:
	if node is CollisionShape3D and node.shape != null and not node.disabled:
		rows.append(_row(node, node.shape))
	elif node is CollisionPolygon3D:
		rows.append({"group": _group(node), "kind": "CollisionPolygon3D", "tris": node.polygon.size(), "size": 0.0, "layer": _layer(node), "mask": _mask(node), "path": str(node.get_path())})
	for child in node.get_children():
		_collect(child, rows)


func _row(node: CollisionShape3D, shape: Shape3D) -> Dictionary:
	var tris := 0
	var kind := shape.get_class()
	if shape is ConcavePolygonShape3D:
		tris = shape.get_faces().size() / 3
	elif shape is ConvexPolygonShape3D:
		tris = shape.points.size()
	elif shape is HeightMapShape3D:
		tris = shape.map_width * shape.map_depth * 2
	var aabb := shape.get_debug_mesh().get_aabb()
	var scale := node.global_transform.basis.get_scale()
	var size := maxf(aabb.size.x * scale.x, maxf(aabb.size.y * scale.y, aabb.size.z * scale.z))
	return {"group": _group(node), "kind": kind, "tris": maxi(tris, 1), "size": size, "layer": _layer(node), "mask": _mask(node), "path": str(node.get_path()), "pos": node.global_position, "ext": aabb.size * scale}


func _body(node: Node) -> CollisionObject3D:
	var p := node.get_parent()
	while p != null and not p is CollisionObject3D:
		p = p.get_parent()
	return p


func _layer(node: Node) -> int:
	var b := _body(node)
	return b.collision_layer if b != null else -1


func _mask(node: Node) -> int:
	var b := _body(node)
	return b.collision_mask if b != null else -1


## The scene file or branch the shape belongs to: the nearest owner with a scene file, else its top branch.
func _group(node: Node) -> String:
	var p: Node = node
	while p != null:
		if p.scene_file_path != "" and p.get_parent() != null and p.get_parent().get_parent() != null:
			return p.scene_file_path.get_file()
		p = p.get_parent()
	var path := str(node.get_path()).split("/")
	return "/".join(path.slice(1, mini(path.size() - 1, 4)))
