class_name HitReactionManager
extends Node
## Hit feedback of every hit, without a global hit stop (a skill asks for that itself, SkillFeelFx.play_hit_stop): when an enemy or the commander takes a hit,
## - its meshes flash white for flash_time (a white overlay material on each mesh),
## - only its own AnimationPlayer freezes for freeze_time, the rest of the game keeps running,
## - the hit sound plays through EventBus.sfx_requested: commander_hit on the commander; on an
##   enemy the commander's sword rings as bone or as armour, and everything else (towers, skills,
##   weapon effects) is enemy_hit.
## "Reduce flashing" (setting reduce_flash) turns the flash off; the freeze and sound stay.
## Whatever the setting, one entity flashes at most max_flashes_per_second times a second.
## Damage over time ticks get none of this, so a burning enemy does not blink.
## Entities are found the way DamageNumberLayer finds them: every HealthComponent whose parent
## is in the enemy or commander group. Nothing is added to the entity scenes.
## Timers run on TimeManager's pausable real time: the same length at x2 and x3, held on Pause.
## Only the solid body flashes (is_body): text, sprites, particles and see-through or glowing meshes never do,
## since the overlay would fill their whole flat shape with white. A solid mesh that is an effect goes under a
## node in NO_FLASH_GROUP (below the entity, not counting the entity itself or its ancestors).

## Group for effect nodes attached to an entity whose meshes must not flash.
const NO_FLASH_GROUP: StringName = &"no_hit_flash"
## On a mesh whose material_override something borrows for a while (DarkVeil): the override it had before.
const OWN_OVERRIDE_META: StringName = &"own_override"
## On a shader: whether it draws a solid surface, so its code is read once.
const SOLID_META: StringName = &"draws_solid"
## The managers' own group, for end_flashes.
const GROUP: StringName = &"hit_reaction"

@export var flash_material: Material = preload("res://art/materials/hit_flash.tres")
## Seconds the white flash stays on.
@export var flash_time := 0.1
## Seconds the entity's animation stops.
@export var freeze_time := 0.05
@export var max_flashes_per_second := 3.0
@export var enemy_sound: StringName = &"enemy_hit"
@export var commander_sound: StringName = &"commander_hit"
## The commander's hits, heavier than the rest so they stand out from the towers'.
@export var bone_sound: StringName = &"sword_hit_bone"
@export var armour_sound: StringName = &"sword_hit_armor"
## Enemy types the commander's hits ring on; a boss rings while its armour lasts.
@export var armoured_types: Array[StringName] = [&"knight", &"brute"]

var _reduce_flash := false
## target -> {flash_until, freeze_until, last_flash, meshes, player, speed}
var _hits: Dictionary = {}
## Meshes whose overlay slot was taken by something else during a flash -> overlay before the flash.
var _handed_back: Dictionary = {}


func _ready() -> void:
	add_to_group(GROUP)
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(_on_settings_changed)
	get_tree().node_added.connect(_on_node_added)
	for health in get_tree().root.find_children("*", "HealthComponent", true, false):
		_on_node_added(health)


## True while target shows the white flash.
func is_flashing(target: Node3D) -> bool:
	return _hits.has(target) and _hits[target].flash_until > TimeManager.pausable_real_time


## Takes every flash off now. Their time stands still while the tree is paused, so whatever pauses it
## to show the field has to call this, or a unit hit that instant stays white until the battle goes on.
func end_flashes() -> void:
	for hit: Dictionary in _hits.values():
		hit.flash_until = 0.0
		_set_flash(hit, false)


## True while target's own animation is stopped by a hit.
func is_frozen(target: Node3D) -> bool:
	return _hits.has(target) and _hits[target].freeze_until > TimeManager.pausable_real_time


## target's body was swapped for another: the flash and the stop of a hit, which keep the one they first saw, take
## the new one.
func rebind(target: Node3D, player: AnimationPlayer) -> void:
	var hit: Dictionary = _hits.get(target, {})
	if not hit.is_empty():
		hit.merge({"meshes": _flash_meshes(target), "player": player, "speed": 1.0, "before": {}, "flash_on": false,
				"flash_until": 0.0, "freeze_until": 0.0}, true)


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true
		if _reduce_flash:
			for target in _hits.keys():
				_set_flash(_hits[target], false)


func _on_node_added(node: Node) -> void:
	var health := node as HealthComponent
	if health == null:
		return
	var target := health.get_parent() as Node3D
	if target == null or not (target.is_in_group(&"enemy") or target.is_in_group(&"commander") or target is Enemy):
		return
	if not health.damaged.is_connected(_on_damaged):
		health.damaged.connect(_on_damaged.bind(target))


func _on_damaged(amount: int, info: DamageInfo, target: Node3D) -> void:
	if not is_instance_valid(target) or (info != null and info.is_dot):
		return
	var health := target.get(&"health") as HealthComponent
	if amount <= 0 and (health == null or not health.is_at_floor()):
		return
	var now := TimeManager.pausable_real_time
	var hit: Dictionary = _hits.get(target, {})
	if hit.is_empty():
		hit = {"flash_until": 0.0, "freeze_until": 0.0, "last_flash": -INF, "flash_on": false, "before": {},
			"meshes": _flash_meshes(target),
			"player": _player_of(target), "speed": 1.0}
		_hits[target] = hit
		target.tree_exiting.connect(_forget.bind(target), CONNECT_ONE_SHOT)
	var sound := _hit_sound(target, info)
	if sound != &"":
		EventBus.sfx_requested.emit(sound, target.global_position, -1)
	_freeze(hit, now)
	if not _reduce_flash and now - hit.last_flash >= 1.0 / maxf(max_flashes_per_second, 0.001):
		hit.last_flash = now
		hit.flash_until = now + flash_time
		_set_flash(hit, true)
	set_process(true)


func _hit_sound(target: Node3D, info: DamageInfo) -> StringName:
	if target.is_in_group(&"commander"):
		return commander_sound
	if info == null or not info.is_from_commander() or info.is_skill or info.is_weapon_effect:
		return enemy_sound
	# Some swords are heard hitting by themselves (SwordFx).
	var sword := SwordFx.held_by(info.source)
	if sword != null and sword.hits_without_steel:
		return &""
	var plating: Variant = target.get(&"current_armor_hp")
	if plating != null:
		return armour_sound if plating > 0 else bone_sound
	var data: Variant = target.get(&"data")
	return armour_sound if data != null and "id" in data and armoured_types.has(data.id) else bone_sound


## The body meshes of target.
func _flash_meshes(target: Node3D) -> Array:
	return body_meshes(target)


## Every mesh of the entity's own body under target, leaving out the meshes of effects attached to
## it (see is_body, or below a node in NO_FLASH_GROUP). Other overlays on the body (the Frost tint) use it too, so
## an effect's see-through mesh never gets a solid overlay that shows its shape.
static func body_meshes(target: Node) -> Array:
	var meshes: Array = []
	for mesh in target.find_children("*", "GeometryInstance3D", true, false):
		if is_body(mesh) and not _under_no_flash(mesh, target):
			meshes.append(mesh)
	return meshes


## True for a solid piece of a model. Text, sprites, particles and a mesh with a see-through, glowing or
## camera-facing material are effects: an overlay ignores their texture and alpha and shows a flat white shape.
static func is_body(geometry: GeometryInstance3D) -> bool:
	if geometry is SpriteBase3D or geometry is Label3D:
		return false
	if geometry is GPUParticles3D or geometry is CPUParticles3D:
		return false
	var override := geometry.material_override
	if geometry.has_meta(OWN_OVERRIDE_META):
		override = geometry.get_meta(OWN_OVERRIDE_META) as Material
	if override != null:
		return _is_solid(override)
	var instance := geometry as MeshInstance3D
	if instance == null or instance.mesh == null:
		return true
	if instance.mesh is TextMesh:
		return false
	for surface in instance.mesh.get_surface_count():
		var own := instance.get_surface_override_material(surface)
		if not _is_solid(own if own != null else instance.mesh.surface_get_material(surface)):
			return false
	return true


static func _is_solid(material: Material) -> bool:
	var base := material as BaseMaterial3D
	if base != null:
		if base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or base.no_depth_test:
			return false
		return base.blend_mode == BaseMaterial3D.BLEND_MODE_MIX and base.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED
	var shaded := material as ShaderMaterial
	if shaded == null or shaded.shader == null:
		return true
	if not shaded.shader.has_meta(SOLID_META):
		shaded.shader.set_meta(SOLID_META, _draws_solid(shaded.shader.code))
	return shaded.shader.get_meta(SOLID_META)


## A dither (discard) still counts as solid: the toon body fades that way.
static func _draws_solid(code: String) -> bool:
	var see_through := RegEx.create_from_string("(?m)^(?!\\s*//).*(\\bALPHA\\s*[*+-]?=|\\bblend_(add|sub|mul|premul_alpha)\\b|\\bdepth_test_disabled\\b)")
	if see_through.search(code) != null:
		return false
	for include in RegEx.create_from_string("(?m)^\\s*#include\\s+\"([^\"]+)\"").search_all(code):
		var shared := load(include.get_string(1)) as ShaderInclude
		if shared != null and not _draws_solid(shared.code):
			return false
	return true


## True when a node in NO_FLASH_GROUP sits between node and target (target itself is not checked).
static func _under_no_flash(node: Node, target: Node) -> bool:
	var current := node
	while current != null and current != target:
		if current.is_in_group(NO_FLASH_GROUP):
			return true
		current = current.get_parent()
	return false


func _freeze(hit: Dictionary, now: float) -> void:
	var player: AnimationPlayer = hit.player
	if not is_instance_valid(player):
		return
	if hit.freeze_until <= now:
		hit.speed = player.speed_scale
	hit.freeze_until = now + freeze_time
	player.speed_scale = 0.0


func _process(_delta: float) -> void:
	var now := TimeManager.pausable_real_time
	var busy := false
	for target in _hits:
		var hit: Dictionary = _hits[target]
		if hit.flash_on and hit.flash_until <= now:
			_set_flash(hit, false)
		if hit.freeze_until > 0.0 and hit.freeze_until <= now:
			hit.freeze_until = 0.0
			var player: AnimationPlayer = hit.player
			# Something else (a slow, the boss) may have set its own speed meanwhile: keep that.
			if is_instance_valid(player) and player.speed_scale == 0.0 and not _is_iced(target):
				player.speed_scale = hit.speed
		busy = busy or hit.flash_on or hit.freeze_until > 0.0
	_settle_handed_back()
	if not busy and _handed_back.is_empty():
		set_process(false)


## The overlay a mesh had (the hover outline) is put back when the flash ends.
## If something else took the overlay slot during the flash (an outline that keeps the flash as
## "the overlay before", to put back later), the mesh is watched until that happens and the flash
## is then swapped for what was there before it, so it never stays on.
func _set_flash(hit: Dictionary, on: bool) -> void:
	if hit.flash_on == on:
		return
	hit.flash_on = on
	if on:
		hit.before = {}
	for mesh in hit.meshes:
		if not is_instance_valid(mesh):
			continue
		var geometry := mesh as GeometryInstance3D
		if on:
			_handed_back.erase(geometry)
			hit.before[geometry] = geometry.material_overlay
			geometry.material_overlay = flash_material
		elif geometry.material_overlay == flash_material:
			geometry.material_overlay = _restored(geometry, hit.before.get(geometry))
		else:
			_handed_back[geometry] = hit.before.get(geometry)


## What the flash hands back: the overlay from before it, except that a straggler outline, the ice,
## an overlay the ice takes over (the Frost tint) or none is read again, since the unit's outline tier
## may have changed or it may have been frozen during the flash. The Frost tint puts itself back the
## next frame when the slot is free.
func _restored(geometry: GeometryInstance3D, before: Variant) -> Material:
	var mat := before as Material
	if mat == null or UnitMarkers.is_outline(mat) or mat == Enemy.FREEZE_MATERIAL or mat.has_meta(UnitMarkers.UNDER_ICE_META):
		return UnitMarkers.base_overlay(geometry)
	return before as Material


## A frozen unit keeps its pose: the end of the hit's own stop does not start its clip again.
func _is_iced(target: Node3D) -> bool:
	return target is Enemy and (target as Enemy).frozen_timer > 0.0


func _settle_handed_back() -> void:
	for geometry in _handed_back.keys():
		if not is_instance_valid(geometry):
			_handed_back.erase(geometry)
		elif geometry.material_overlay == flash_material:
			geometry.material_overlay = _restored(geometry, _handed_back[geometry])
			_handed_back.erase(geometry)


func _forget(target: Node3D) -> void:
	_hits.erase(target)


## The player with the entity's clips: the enemy's own reference, then the commander's, then any.
func _player_of(target: Node3D) -> AnimationPlayer:
	for key in [&"anim_player", &"_anim_player"]:
		var player = target.get(key)
		if player is AnimationPlayer:
			return player
	var players := target.find_children("*", "AnimationPlayer", true, false)
	return players[0] as AnimationPlayer if not players.is_empty() else null
