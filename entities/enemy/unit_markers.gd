class_name UnitMarkers
extends Node3D

## In-world markers of one enemy:
## - straggler outline: when a newer wave starts spawning, a unit of an
##   older wave gets an outline by age = newest wave - its wave: 1 yellow, 2 orange, 3+ red.
##   Bosses never get one. Drawn as material_overlay with one shared material per tier. Other
##   effects borrow the same slot for a while (the Knight's invulnerability glow, the bomb fuse,
##   the hit flash), so the outline is also kept in the mesh's BASE_OVERLAY_META: a borrower
##   puts back base_overlay(mesh) when it ends, and the outline never overwrites a borrower.
## - curse aura: a ring under the feet in the curse card's colour, never an
##   outline, so it still reads when the unit is outlined too.
## - elite aura: a purple column of light rising around an elite unit (Enemy.is_elite). A column
##   and not a ring, so it never reads as the purple ring of the Armored curse card.
## - poise break: a small mark over the head for the second the unit is broken.
## Colours live in art/materials/ and art/palette.md.

const OUTLINE_MATERIALS: Array[Material] = [
	preload("res://art/materials/straggler_outline_1.tres"),
	preload("res://art/materials/straggler_outline_2.tres"),
	preload("res://art/materials/straggler_outline_3.tres"),
]
const CURSE_AURA_MATERIAL := preload("res://art/materials/curse_aura.tres")
const ELITE_AURA_MATERIAL := preload("res://art/materials/elite_aura.tres")
## Elite column in the unit's own space (the unit's elite scale grows it with the body). A boss gives
## its own (Enemy.elite_aura_size).
const ELITE_AURA_RADIUS := 0.6
const ELITE_AURA_HEIGHT := 1.8
const POISE_BREAK_MATERIAL := preload("res://art/materials/poise_break_icon.tres")
const POISE_MARK_HEIGHT := 2.3
const POISE_MARK_RADIUS := 0.14
const AURA_SIZE := 1.5
const AURA_HEIGHT := 0.05
## Meta on each GeometryInstance3D of the model: the overlay it shows when no effect borrows it.
const BASE_OVERLAY_META := &"base_overlay"
## Meta on a mesh of a frozen unit: the ice it shows until the unit thaws, over its outline.
const ICE_META := &"ice_overlay"
## Meta on an overlay material that the ice takes the slot from (the Frost tint).
const UNDER_ICE_META := &"under_ice"
## Meta on a mesh of a model that never wears the straggler outline: a flat decal or a shaft of
## light, which an outline would only fill in with its colour.
const NO_OUTLINE_META := &"no_outline"

## One aura material per curse colour, shared by every unit carrying that card.
static var _aura_materials: Dictionary = {}
## Newest wave that started spawning in this run; units spawned before it are stragglers.
static var newest_wave: int = 0

var _enemy: Enemy
var _age_tier: int = 0
var _aura: MeshInstance3D = null
var _elite_aura: MeshInstance3D = null
var _poise_mark: MeshInstance3D = null


func setup(enemy: Enemy) -> void:
	_enemy = enemy


func _ready() -> void:
	if _enemy == null:
		_enemy = get_parent() as Enemy
	# The curse ring and the poise mark are effects: no hit flash or Frost tint on them.
	add_to_group(HitReactionManager.NO_FLASH_GROUP)
	if not EventBus.wave_started.is_connected(_on_wave_started):
		EventBus.wave_started.connect(_on_wave_started)
	refresh.call_deferred()


## Called by WaveManager's wave_started: the static newest_wave moves for every unit at once.
func _on_wave_started(wave_index: int, _is_boss: bool) -> void:
	# Wave 1 opens a new run, so the count starts over.
	newest_wave = wave_index if wave_index <= 1 else maxi(newest_wave, wave_index)
	refresh()


func refresh() -> void:
	if _enemy == null or not is_instance_valid(_enemy):
		return
	_refresh_outline()
	_refresh_aura()
	_refresh_elite_aura()


## 0 for the newest wave and for bosses, else 1, 2 or 3 (3 = three waves old or more).
func get_age_tier() -> int:
	if _enemy == null or _enemy.is_boss() or _enemy.is_dead:
		return 0
	return clampi(newest_wave - _enemy.spawn_wave, 0, OUTLINE_MATERIALS.size())


func _refresh_outline() -> void:
	# An ally wears the green of its side there (HeroAlly) and is no straggler.
	if _enemy.is_ally:
		return
	var tier := get_age_tier()
	if tier == _age_tier:
		return
	_age_tier = tier
	var mat: Material = OUTLINE_MATERIALS[tier - 1] if tier > 0 else null
	var model := _enemy.get_node_or_null(^"Model")
	if model != null:
		_set_overlay(model, mat)


## Records `mat` as the base overlay of every mesh under `node` and shows it where the slot is
## free or holds an outline; a mesh whose slot an effect is borrowing gets it back from that effect.
## Effects attached to the model get no outline, which would draw their whole flat shape.
static func _set_overlay(node: Node, mat: Material) -> void:
	if node.is_in_group(HitReactionManager.NO_FLASH_GROUP):
		return
	if node is GeometryInstance3D and not node.has_meta(NO_OUTLINE_META) and HitReactionManager.is_body(node as GeometryInstance3D):
		var geometry := node as GeometryInstance3D
		if mat != null:
			geometry.set_meta(BASE_OVERLAY_META, mat)
		elif geometry.has_meta(BASE_OVERLAY_META):
			geometry.remove_meta(BASE_OVERLAY_META)
		if geometry.material_overlay == null or is_outline(geometry.material_overlay):
			geometry.material_overlay = mat
	for child in node.get_children():
		_set_overlay(child, mat)


## Gives a mesh a look of its own for good, in the place of the outline, or none at all with null; an effect that
## borrows the slot hands it back.
static func dye(geometry: GeometryInstance3D, look: Material) -> void:
	geometry.set_meta(BASE_OVERLAY_META, look)
	if geometry.material_overlay == null or is_outline(geometry.material_overlay):
		geometry.material_overlay = look


## The overlay a mesh goes back to when an effect that borrowed the slot ends: the ice while the
## unit is frozen, else its straggler outline, or null.
static func base_overlay(geometry: GeometryInstance3D) -> Material:
	if geometry.has_meta(ICE_META):
		return geometry.get_meta(ICE_META) as Material
	if not geometry.has_meta(BASE_OVERLAY_META):
		return null
	return geometry.get_meta(BASE_OVERLAY_META) as Material


## Puts ice on a mesh until lift_ice. A slot another effect holds (the hit flash, a glow) is left to it:
## that effect hands back base_overlay, which is the ice.
static func lay_ice(geometry: GeometryInstance3D, ice: Material) -> void:
	geometry.set_meta(ICE_META, ice)
	var held := geometry.material_overlay
	if held == null or is_outline(held) or held.has_meta(UNDER_ICE_META):
		geometry.material_overlay = ice


static func lift_ice(geometry: GeometryInstance3D) -> void:
	if not geometry.has_meta(ICE_META):
		return
	var ice := geometry.get_meta(ICE_META) as Material
	geometry.remove_meta(ICE_META)
	if geometry.material_overlay == ice:
		geometry.material_overlay = base_overlay(geometry)


static func is_outline(mat: Material) -> bool:
	return mat != null and OUTLINE_MATERIALS.has(mat)


## Shows or hides the poise break mark over the head.
func set_poise_broken(broken: bool) -> void:
	if not broken:
		if _poise_mark != null:
			_poise_mark.visible = false
		return
	if _poise_mark == null:
		_poise_mark = MeshInstance3D.new()
		_poise_mark.name = "PoiseBreakMark"
		var sphere := SphereMesh.new()
		sphere.radius = POISE_MARK_RADIUS
		sphere.height = POISE_MARK_RADIUS * 2.0
		_poise_mark.mesh = sphere
		_poise_mark.material_override = POISE_BREAK_MATERIAL
		_poise_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_poise_mark.position = Vector3(0.0, POISE_MARK_HEIGHT, 0.0)
		add_child(_poise_mark)
	_poise_mark.visible = true


func is_poise_mark_visible() -> bool:
	return _poise_mark != null and _poise_mark.visible


func _refresh_aura() -> void:
	var curse: WaveModifierData = _enemy.curse
	if curse == null or _enemy.is_dead:
		if _aura != null:
			_aura.visible = false
		return
	if _aura == null:
		_aura = MeshInstance3D.new()
		_aura.name = "CurseAura"
		var plane := PlaneMesh.new()
		plane.size = Vector2(AURA_SIZE, AURA_SIZE)
		_aura.mesh = plane
		_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_aura.position = Vector3(0.0, AURA_HEIGHT, 0.0)
		add_child(_aura)
	_aura.material_override = _aura_material(curse.marker_color)
	_aura.visible = true


static func _aura_material(color: Color) -> Material:
	var key := color.to_html()
	if not _aura_materials.has(key):
		var mat := CURSE_AURA_MATERIAL.duplicate() as ShaderMaterial
		mat.set_shader_parameter(&"ring_color", color)
		_aura_materials[key] = mat
	return _aura_materials[key]


func _refresh_elite_aura() -> void:
	# An ally wears its side's green instead: this light means a strong enemy.
	if not _enemy.is_elite or _enemy.is_dead or _enemy.is_ally:
		if _elite_aura != null:
			_elite_aura.visible = false
		return
	if _elite_aura == null:
		_elite_aura = MeshInstance3D.new()
		_elite_aura.name = "EliteAura"
		var column := CylinderMesh.new()
		var size := _enemy.elite_aura_size()
		column.top_radius = size.x * 0.85
		column.bottom_radius = size.x
		column.height = size.y
		column.cap_top = false
		column.cap_bottom = false
		column.radial_segments = 24
		column.rings = 1
		_elite_aura.mesh = column
		_elite_aura.material_override = ELITE_AURA_MATERIAL
		_elite_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_elite_aura.position = Vector3(0.0, size.y * 0.5, 0.0)
		add_child(_elite_aura)
	_elite_aura.visible = true


func is_elite_aura_visible() -> bool:
	return _elite_aura != null and _elite_aura.visible
