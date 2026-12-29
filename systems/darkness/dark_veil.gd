class_name DarkVeil
extends Area3D
## What the dark does to one enemy. It keeps the lights the unit stands in: with none left the model
## is hidden and a pair of red eyes, the same for every kind of unit, shows instead. A boss shows as a
## purple silhouette, which is lost too after DarknessData.boss_lost_after seconds, except while the
## boss is in the middle of a move. Child of the unit; only a boss's veil runs each frame.
##
## A demon that has one also wears its dark shell here until the shell is worn through or the light of a soul lamp
## burns it off; no other light does.
##
## The model is hidden through the render layers of its meshes, not through `visible`, which the units
## and their effects use for themselves.

enum Look { LIT, EYES, SILHOUETTE, LOST }

const EYE_HEIGHT := 1.5
## Things hung on a unit that show in the dark as well: a channel bar, a ring of fire.
const SHOWN_GROUP := &"shown_in_dark"

var unit: Node3D
var look := Look.LIT

var _rule: DarknessRule
var _lights: Dictionary[LightZone, bool] = {}
var _eyes: MeshInstance3D
## Instance id of a mesh -> [layers, material_override] as they were in the light. By id: a mesh may be freed while
## its unit is in the dark.
var _hidden: Dictionary[int, Array] = {}
var _dark_for := 0.0
## What belongs to the unit but hangs elsewhere in the level, a chain to its anchor: the dark takes it with the unit.
var _outside: Array[Node] = []
var _shell: DarkShell


func setup(owner_unit: Node3D, rule: DarknessRule) -> void:
	name = "DarkVeil"
	unit = owner_unit
	_rule = rule
	collision_layer = LightZone.PROBE_LAYER
	collision_mask = 0
	monitoring = false
	var sphere := SphereShape3D.new()
	sphere.radius = 0.05
	var shape := CollisionShape3D.new()
	shape.shape = sphere
	add_child(shape)
	_eyes = MeshInstance3D.new()
	_eyes.name = "Eyes"
	_eyes.mesh = rule.eyes_mesh
	_eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eyes.position.y = EYE_HEIGHT
	_eyes.visible = false
	add_child(_eyes)


func _ready() -> void:
	set_process(_is_boss())
	unit.child_entered_tree.connect(_on_unit_child_added)
	var health := unit.get(&"health") as HealthComponent
	if health != null:
		health.died.connect(_on_unit_died)
	_refresh()
	# The wave scales the HP of a unit after it enters the tree.
	_put_on_shell.call_deferred()


func _process(delta: float) -> void:
	if not _lights.is_empty() or _rule.is_lit():
		return
	_dark_for += delta
	_refresh()


func take_along(node: Node) -> void:
	_outside = _outside.filter(func(other: Variant) -> bool: return is_instance_valid(other))
	_outside.append(node)
	if look != Look.LIT:
		_cover(node)


func add_light(light: LightZone) -> void:
	_lights[light] = true
	# Shown first, so that the shell is seen to tear on a unit that walks in out of the dark.
	_refresh()
	if light.burns_shells:
		burn_shell()


func remove_light(light: LightZone) -> void:
	_lights.erase(light)
	_refresh()


## Damage the shell still takes; 0 without one.
func shell_left() -> int:
	return (unit.get(&"health") as HealthComponent).shell if _shell != null else 0


func burn_shell() -> void:
	if _shell != null:
		(unit.get(&"health") as HealthComponent).break_shell()


## The unit stops short as its shell goes, whatever broke it. It neither heeds nor leaves stun immunity, so a real stun
## can come before and after.
func _flinch() -> void:
	var enemy := unit as Enemy
	# On a co-op client the server's unit does.
	if enemy.net_link != null:
		return
	var immunity := enemy.stun_immunity_timer
	enemy.stun_immunity_timer = 0.0
	enemy.apply_stun(_rule.data.shell_flinch)
	enemy.stun_immunity_timer = immunity


func _put_on_shell() -> void:
	var demon := unit as DemonEnemy
	if demon == null or demon.is_dead or not demon.demon().dark_shell or _rule.is_lit():
		return
	if _lights.keys().any(func(light: LightZone) -> bool: return light.burns_shells):
		return
	demon.health.shell = roundi(demon.health.max_hp * _rule.data.shell_share)
	if demon.health.shell <= 0:
		return
	_shell = DarkShell.round_unit(demon, _rule.shell_material)
	_shell.visible = look == Look.LIT
	add_child(_shell)
	demon.health.shell_broken.connect(_on_shell_broken, CONNECT_ONE_SHOT)


func _on_shell_broken() -> void:
	_shell.tear()
	_shell = null
	if not _rule.is_lit():
		_flinch()


## Called by the rule when the whole map lights up.
func refresh() -> void:
	_refresh()


func _is_boss() -> bool:
	return unit.is_in_group(&"boss") or (unit.has_method(&"is_boss") and unit.call(&"is_boss"))


func _refresh() -> void:
	var dark := _lights.is_empty() and not _rule.is_lit()
	unit.set(&"in_dark", dark)
	if not dark:
		_dark_for = 0.0
	_show(_wanted_look(dark))


func _wanted_look(dark: bool) -> Look:
	if not dark:
		return Look.LIT
	if not _is_boss():
		return Look.EYES
	var in_a_move: bool = unit.has_method(&"is_in_attack_state") and unit.call(&"is_in_attack_state")
	if in_a_move or _dark_for < _rule.data.boss_lost_after:
		return Look.SILHOUETTE
	return Look.LOST


func _show(wanted: Look) -> void:
	unit.set(&"lost_in_dark", wanted == Look.LOST)
	if wanted == look:
		return
	look = wanted
	_eyes.visible = look == Look.EYES and unit.get(&"is_dead") != true
	var markers := unit.get_node_or_null(^"UnitMarkers") as Node3D
	if markers != null:
		markers.visible = look == Look.LIT
	if _shell != null:
		_shell.visible = look == Look.LIT
	_restore()
	if look != Look.LIT:
		_cover(unit)
		for node: Variant in _outside:
			if is_instance_valid(node):
				_cover(node as Node)


## Hides every mesh from node down, or paints the solid ones as a silhouette (a ring painted over would be a
## flat square).
func _cover(node: Node) -> void:
	if node == self or node.is_in_group(SHOWN_GROUP):
		return
	var geometry := node as GeometryInstance3D
	if geometry != null and not _hidden.has(geometry.get_instance_id()):
		_hidden[geometry.get_instance_id()] = [geometry.layers, geometry.material_override]
		if look == Look.SILHOUETTE and (geometry is MeshInstance3D or geometry is MultiMeshInstance3D) and HitReactionManager.is_body(geometry):
			geometry.set_meta(HitReactionManager.OWN_OVERRIDE_META, geometry.material_override)
			geometry.material_override = _rule.silhouette
		else:
			geometry.layers = 0
	for child in node.get_children():
		_cover(child)


func _restore() -> void:
	for id in _hidden:
		var geometry := instance_from_id(id) as GeometryInstance3D
		if geometry == null:
			continue
		geometry.layers = _hidden[id][0]
		geometry.material_override = _hidden[id][1]
		if geometry.has_meta(HitReactionManager.OWN_OVERRIDE_META):
			# ShaderParams may have made it a copy of its own meanwhile.
			geometry.material_override = geometry.get_meta(HitReactionManager.OWN_OVERRIDE_META) as Material
			geometry.remove_meta(HitReactionManager.OWN_OVERRIDE_META)
	_hidden.clear()


## An effect hung on the unit while it is in the dark is covered with the rest.
func _on_unit_child_added(node: Node) -> void:
	if look != Look.LIT:
		_cover.call_deferred(node)


func _on_unit_died() -> void:
	_eyes.visible = false
	if _shell != null:
		_shell.hide()
