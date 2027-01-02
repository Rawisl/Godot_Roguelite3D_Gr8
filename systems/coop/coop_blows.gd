class_name CoopBlows
extends Node
## The blows that land on the Fortress and the towers. A player's machine only follows their HP, so nothing there would
## show where they were struck: the server gathers the blows of a moment and tells them together (listen), and a player's
## machine draws each one as if it had landed there (draw_here). Their HP is not touched by it.
##
## The word is a count of hits, then HIT_BYTES for each (structure, enemy, HP, damage type and area flag, direction),
## then JAR_BYTES for each time the Fortress was jarred (share of its HP, direction, whether one is known).

## Game seconds of blows told in one word.
const BATCH := 0.1
## The most hits and jars of one word, the largest of the moment.
const MOST_HITS := 12
const MOST_JARS := 3
## The structure number of the Fortress; a tower has that of its slot.
const FORTRESS := 255
const HIT_BYTES := 7
const JAR_BYTES := 4
const AREA := 0x80
## A direction byte that says none.
const NO_WAY := 255

## Server: where the words go, and the numbers of its units. Player's machine: the copies of the units.
var scenery: CoopScenery
## [structure, enemy, type byte] -> [HP, direction byte].
var _hits: Dictionary[Array, Array] = {}
## [share, way] of each time the Fortress was jarred.
var _jars: Array[Array] = []
var _left := BATCH


func _ready() -> void:
	# Only the server gathers.
	set_physics_process(false)


#region Server
func listen() -> void:
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().get_nodes_in_group(&"fortress") + get_tree().get_nodes_in_group(&"tower"):
		_hear(node.get_node(^"%Health") as HealthComponent)
	set_physics_process(true)


func _on_node_added(node: Node) -> void:
	if node is HealthComponent:
		_hear(node as HealthComponent)


func _hear(health: HealthComponent) -> void:
	var structure := health.get_parent()
	if not (structure is Tower or structure is Fortress):
		return
	health.damaged.connect(_note_hit.bind(structure))
	if structure is Fortress:
		(structure as Fortress).jarred.connect(_note_jar)


func _note_hit(amount: int, info: DamageInfo, structure: Node) -> void:
	if amount <= 0 or info == null or not is_instance_valid(info.source) or not info.source is Enemy:
		return
	var enemy: int = scenery.id_of.call(info.source)
	var index := _index_of(structure)
	if enemy <= 0 or index < 0:
		return
	var key: Array = [index, enemy, int(info.damage_type) | (AREA if info.is_area else 0)]
	var so_far: Array = _hits.get(key, [0, NO_WAY])
	_hits[key] = [so_far[0] + amount, _way_byte(info.hit_direction)]


func _note_jar(share: float, way: Vector3) -> void:
	_jars.append([share, way])


func _index_of(structure: Node) -> int:
	if structure is Fortress:
		return FORTRESS
	var slots := get_tree().get_nodes_in_group(&"slot")
	for i in slots.size():
		if (slots[i] as Slot).tower == structure:
			return i
	return -1


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left > 0.0:
		return
	_left = BATCH
	if _hits.is_empty() and _jars.is_empty():
		return
	scenery.shown.emit(["blows", _pack()])
	_hits.clear()
	_jars.clear()


func _pack() -> PackedByteArray:
	var keys := _hits.keys()
	keys.sort_custom(func(a: Array, b: Array) -> bool: return _hits[a][0] > _hits[b][0])
	keys.resize(mini(keys.size(), MOST_HITS))
	_jars.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var w := StreamPeerBuffer.new()
	w.put_u8(keys.size())
	for key: Array in keys:
		w.put_u8(key[0])
		w.put_u16(mini(key[1], 0xFFFF))
		w.put_u16(mini(_hits[key][0], 0xFFFF))
		w.put_u8(key[2])
		w.put_u8(_hits[key][1])
	for jar: Array in _jars.slice(0, MOST_JARS):
		var way := _way_byte(jar[1])
		w.put_u16(roundi(clampf(jar[0], 0.0, 1.0) * 0xFFFF))
		w.put_u8(0 if way == NO_WAY else way)
		w.put_u8(int(way != NO_WAY))
	return w.data_array


static func _way_byte(way: Vector3) -> int:
	if Vector2(way.x, way.z).length_squared() < 0.0001:
		return NO_WAY
	return posmod(roundi(atan2(way.x, way.z) / TAU * NO_WAY), NO_WAY)
#endregion


#region Player's machine
## Only whole rows are read: what is cut short is left out.
func draw_here(bytes: PackedByteArray) -> void:
	if bytes.is_empty():
		return
	var r := StreamPeerBuffer.new()
	r.data_array = bytes
	var count := r.get_u8()
	for i in mini(count, (bytes.size() - 1) / HIT_BYTES):
		_draw_hit(r.get_u8(), r.get_u16(), r.get_u16(), r.get_u8(), r.get_u8())
	var at := 1 + count * HIT_BYTES
	var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
	while fortress != null and at + JAR_BYTES <= bytes.size():
		r.seek(at)
		var share := float(r.get_u16()) / 0xFFFF
		var way := r.get_u8()
		fortress.jarred.emit(share, _way_of(way if r.get_u8() == 1 else NO_WAY))
		at += JAR_BYTES


func _draw_hit(index: int, enemy: int, amount: int, kind: int, way: int) -> void:
	var health := _health_of(index)
	var source := scenery.unit_of.call(enemy) as Node
	if health == null or source == null:
		return
	var info := DamageInfo.new(amount, kind & ~AREA, source)
	info.is_area = kind & AREA != 0
	info.hit_direction = _way_of(way)
	health.damaged.emit(amount, info)


## Null for a structure that does not stand here.
func _health_of(index: int) -> HealthComponent:
	if index == FORTRESS:
		var fortress := get_tree().get_first_node_in_group(&"fortress") as Fortress
		return fortress.health if fortress != null else null
	var slots := get_tree().get_nodes_in_group(&"slot")
	if index >= slots.size():
		return null
	var slot := slots[index] as Slot
	return slot.tower.health if slot.state == Enums.SlotState.OCCUPIED and slot.tower != null else null


static func _way_of(way: int) -> Vector3:
	if way == NO_WAY:
		return Vector3.ZERO
	var angle := float(way) / NO_WAY * TAU
	return Vector3(sin(angle), 0.0, cos(angle))
#endregion
