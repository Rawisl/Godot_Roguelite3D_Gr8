class_name PassiveBursts
extends Node3D
## Plays the short meshes of the passive cards: shock rings, cuts, flowers of fire and slabs of rock. Each runs from 0 to 1 over its life:
## its shader gets that as `progress`, its size goes from one to another. What many of are seen at once (rings, flowers, slabs)
## goes through throw(), all of a kind in one draw call; a single thing through play(), whose nodes go back to a pool. after() puts the beats of one effect
## one behind the other. Everything runs in game time, so it holds on Pause and in a hit stop, and speeds up at x2 and x3.
## At most MOST at once; past that, and on the low particle setting, the extra ones (`extra`) are left out first.

const MOST := 40
const LOW_LIMIT := 500

var _live: Array[Dictionary] = []
## Thrown pieces by kind: {batch, pieces: [{place, age, life, from, to, seed, tint, step}]}.
var _thrown: Dictionary[StringName, Dictionary] = {}
var _thrown_count := 0
var _pool: Dictionary[StringName, Array] = {}
var _waiting: Array[Dictionary] = []
var _time := 0.0


func _ready() -> void:
	top_level = true


## Calls what seconds from now.
func after(seconds: float, what: Callable) -> void:
	if seconds <= 0.0:
		what.call()
	else:
		_waiting.append({"left": seconds, "what": what})


## True when an extra layer may still be drawn.
func has_room() -> bool:
	return _live.size() + _thrown_count < MOST / 2 and ParticleBudget.limit > LOW_LIMIT


## Plays mesh in material at place for life seconds, growing from size from to size to (it eases out). key names the kind for the pool.
## params are set once. step, when given, is called with the node and how far through its life it is, each frame.
func play(key: StringName, mesh: Mesh, material: Material, place: Transform3D, life: float, from: float, to: float,
		params := {}, step := Callable(), extra := false) -> MeshInstance3D:
	if _live.size() + _thrown_count >= MOST or (extra and not has_room()):
		return null
	var held: Array = _pool.get_or_add(key, [])
	var node: MeshInstance3D = held.pop_back() if not held.is_empty() else _new_node(mesh, material)
	node.mesh = mesh
	node.visible = true
	for param: StringName in params:
		ShaderParams.set_param(node, param, params[param])
	var entry := {"key": key, "node": node, "place": place, "age": 0.0, "life": maxf(life, 0.01), "from": from, "to": to, "step": step}
	_live.append(entry)
	_show(entry)
	return node


## Throws a piece of mesh in material at place, as play() does, but drawn together with all the others of that key. step, when
## given, is called with the piece's place and how far through its life it is, and returns [its place now, its heat], with a third
## number when its shader is to run otherwise than its life does.
func throw(key: StringName, mesh: Mesh, material: ShaderMaterial, place: Transform3D, life: float, from: float, to: float,
		tint := Color.WHITE, step := Callable(), extra := false) -> void:
	if _thrown_count >= MOST or (extra and not has_room()):
		return
	if not _thrown.has(key):
		_thrown[key] = {"batch": PassiveBatch.make(self, mesh, material), "pieces": []}
	_thrown[key].pieces.append({"place": place, "age": 0.0, "life": maxf(life, 0.01), "from": from, "to": to, "seed": randf(),
			"tint": tint, "step": step})
	_thrown_count += 1


## Stops everything at once, the beats still to come too.
func clear() -> void:
	_waiting.clear()
	for entry in _live:
		(entry.node as Node3D).visible = false
		_pool[entry.key].append(entry.node)
	_live.clear()
	for kind: Dictionary in _thrown.values():
		(kind.pieces as Array).clear()
	_thrown_count = 0


## Reduce flashing: 0 takes the white fronts down on everything thrown.
func set_flicker(flicker: float) -> void:
	for kind: Dictionary in _thrown.values():
		((kind.batch as PassiveBatch).material_override as ShaderMaterial).set_shader_parameter(&"flicker", flicker)


func _draw_thrown(delta: float) -> void:
	for kind: Dictionary in _thrown.values():
		var pieces: Array = kind.pieces
		var batch: PassiveBatch = kind.batch
		if pieces.is_empty() and not batch.visible:
			continue
		batch.start(_time)
		for i in range(pieces.size() - 1, -1, -1):
			var piece: Dictionary = pieces[i]
			piece.age = float(piece.age) + delta
			if float(piece.age) >= float(piece.life):
				pieces.remove_at(i)
				_thrown_count -= 1
				continue
			var share := float(piece.age) / float(piece.life)
			var place: Transform3D = piece.place
			var heat := 0.0
			var shown := share
			if (piece.step as Callable).is_valid():
				var now: Array = (piece.step as Callable).call(place, share)
				place = now[0]
				heat = now[1]
				if now.size() > 2:
					shown = now[2]
			var size := lerpf(piece.from, piece.to, 1.0 - pow(1.0 - share, 3.0))
			batch.add(Transform3D(place.basis.scaled_local(Vector3.ONE * size), place.origin), Color(maxf(shown, 0.002), piece.seed, heat, 0.0),
					piece.tint)
		batch.finish()


func _new_node(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _show(entry: Dictionary) -> void:
	var share := clampf(float(entry.age) / float(entry.life), 0.0, 1.0)
	var grown := 1.0 - pow(1.0 - share, 3.0)
	var node: MeshInstance3D = entry.node
	var place: Transform3D = entry.place
	node.global_transform = Transform3D(place.basis.scaled_local(Vector3.ONE * lerpf(entry.from, entry.to, grown)), place.origin)
	ShaderParams.set_param(node, &"progress", share)
	ShaderParams.set_param(node, &"game_time", _time)
	if (entry.step as Callable).is_valid():
		(entry.step as Callable).call(node, share)


func _process(delta: float) -> void:
	_time += delta
	for i in range(_waiting.size() - 1, -1, -1):
		_waiting[i].left = float(_waiting[i].left) - delta
		if float(_waiting[i].left) <= 0.0:
			var what: Callable = _waiting[i].what
			_waiting.remove_at(i)
			if what.is_valid():
				what.call()
	_draw_thrown(delta)
	for i in range(_live.size() - 1, -1, -1):
		var entry := _live[i]
		entry.age = float(entry.age) + delta
		if float(entry.age) < float(entry.life):
			_show(entry)
			continue
		(entry.node as Node3D).visible = false
		_pool[entry.key].append(entry.node)
		_live.remove_at(i)
