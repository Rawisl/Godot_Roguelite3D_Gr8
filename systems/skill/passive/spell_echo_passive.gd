class_name SpellEchoPassive
extends PassiveEffect
## Spell Echo: after an active skill is cast, the next `bolts` plain swings each fire a magic blade, `width` metres
## across, at the nearest enemy within `range` (straight ahead when there is none) when the blade lands. It deals
## `bolt_damage` percent of the skill base damage, raised like a skill's hit, to the first enemy it touches. A new
## cast fills the bolts again.
## Looks: the cast gathers violet light into the hilt and three charge marks appear round it, one going out with
## each blade; while charges are left the blade keeps a faint violet glow. Each magic blade is a violet crescent
## (light core, deep rim) with a short trail, turned to where it flies; a hit breaks it into a flash and sparks.

const BLADE_MATERIAL := preload("res://art/materials/passive_spell_blade.tres")
const TAIL_MATERIAL := preload("res://art/materials/passive_spell.tres")
const SPEED := 22.0
## The crescent: half its arc in degrees, its thickness at the middle, and the trail's length and width.
const ARC_HALF_DEG := 55.0
const THICKNESS := 0.24
const TAIL_LENGTH := 1.1
const TAIL_WIDTH := 0.14
## The faint violet glow kept on the blade while charges are left, and its place among the cards' glows.
const AURA_STRENGTH := 0.4
const AURA_PRIORITY := 40

## The crescent meshes made so far, by width.
static var _crescents: Dictionary[float, ArrayMesh] = {}

## Bolts the next swings still fire.
var charges := 0
var _pending: Array[Dictionary] = []


func on_skill_cast(_skill_id: StringName, _origin: Vector3) -> void:
	charges = int(value(&"bolts"))
	var look := fx()
	if look != null:
		look.spell_charged(charges)
		look.set_aura_source(data.id, look.spell_color, AURA_STRENGTH, AURA_PRIORITY)


func on_swing_started(swing: Dictionary) -> void:
	if charges <= 0:
		return
	charges -= 1
	_pending.append({"left": float(swing.get("strike_in", 0.0)), "dir": swing.get("direction", Vector3.FORWARD)})
	_show_charges()


func on_removed() -> void:
	charges = 0
	_pending.clear()
	_show_charges()


func _physics_process(delta: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i].left -= delta
		if _pending[i].left <= 0.0:
			var dir: Vector3 = _pending[i].dir
			_pending.remove_at(i)
			fire(dir)


## Fires one blade from the commander. Null when the commander is gone.
func fire(dir: Vector3) -> PassiveBolt:
	var who := caster()
	if who == null:
		return null
	var target := nearest_enemy()
	if target != null:
		var to := target.global_position - who.global_position
		to.y = 0.0
		if not to.is_zero_approx():
			dir = to.normalized()
	var look := fx()
	var width := value(&"width")
	var bolt := PassiveBolt.send(who, skill_hit_info(value(&"bolt_damage"), Enums.DamageType.MAGIC, dir),
			who.global_position, dir, crescent(width, look), BLADE_MATERIAL)
	if bolt == null:
		return null
	_add_tail(bolt)
	bolt.target = target
	bolt.speed = SPEED
	bolt.distance = value(&"range") + 2.0
	bolt.radius = width * 0.5
	bolt.hits = 1
	if look != null:
		bolt.struck.connect(func(_enemy: Node3D, point: Vector3) -> void: look.spell_hit(point, bolt.dir))
	return bolt


## The live enemy nearest to the commander within range, null when there is none.
func nearest_enemy() -> Node3D:
	var who := caster()
	if who == null:
		return null
	var best: Node3D = null
	var best_gap := INF
	for enemy in PassiveFx.enemies_round(who, who.global_position, value(&"range")):
		var gap := who.global_position.distance_squared_to(enemy.global_position)
		if gap < best_gap:
			best_gap = gap
			best = enemy
	return best


## The charge marks round the hilt for the charges left, or none and no glow once they are spent.
func _show_charges() -> void:
	var look := fx()
	if look == null:
		return
	if charges <= 0:
		look.clear_row(data.id, true)
		look.clear_aura_source(data.id)
		return
	look.set_row(data.id, &"hilt", int(value(&"bolts")), charges, look.spell_color, PassiveCardFx.SHAPE_ROUND)


## A short flat trail behind the blade (the blade flies along its -Z).
func _add_tail(bolt: PassiveBolt) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(TAIL_WIDTH, TAIL_LENGTH)
	var tail := MeshInstance3D.new()
	tail.mesh = quad
	tail.material_override = TAIL_MATERIAL
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	tail.position = Vector3(0.0, 0.0, TAIL_LENGTH * 0.5)
	bolt.add_child(tail)


## A flat crescent width metres across, bulging towards -Z, lying in the XZ plane: three rows of points across
## its band (deep rim, light core, deep rim) so the middle of the band shines. One mesh per width, shared.
static func crescent(width: float, look: PassiveCardFx) -> ArrayMesh:
	if _crescents.has(width):
		return _crescents[width]
	var core := look.spell_color.lerp(Color.WHITE, 0.35) if look != null else Color(0.85, 0.75, 1.0)
	var rim := look.spell_deep_color if look != null else Color(0.42, 0.18, 0.85)
	var half := deg_to_rad(ARC_HALF_DEG)
	var radius := width * 0.5 / sin(half)
	var steps := 16
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	for i in steps + 1:
		var a := lerpf(-half, half, float(i) / float(steps))
		var thick := THICKNESS * cos(a / half * PI * 0.5)
		for k in 3:
			var r := radius - thick * float(k) * 0.5
			verts.append(Vector3(sin(a) * r, 0.0, -cos(a) * r + radius * 0.85))
			colors.append(core if k == 1 else rim)
	var indices := PackedInt32Array()
	for i in steps:
		for k in 2:
			var a0 := i * 3 + k
			var b0 := (i + 1) * 3 + k
			indices.append_array([a0, b0, a0 + 1, a0 + 1, b0, b0 + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_crescents[width] = mesh
	return mesh
