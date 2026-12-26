class_name WeaponFxManager
extends Node
## Effects the weapon effects leave on the units they hit:
## - Frost: icy grey mist rising off every unit slowed by ice and a layer of clear ice over its body, while the
##   slow lasts. Ice is the Frost weapon and the tower card (ICY_SLOWS); the slow of a skill shows none of it.
##   The slow of a laser's burning hole (LaserHole) tints the body red instead, without mist, also when the
##   unit is slowed by ice at the same time.
## - Burn: small flames on every burning unit, while the burn lasts, and one sound of fire for all of them, a little
##   louder the more of them burn.
## - Chain Lightning: a star of lightning bursts at the first unit hit, then a white line in a violet
##   rim with small branches jumps from each target to the next, each jump chain_step_delay after the
##   one before it, and bursts there in a smaller star. In the look of the lightning sword (thunder_sword_*).
## Reads the Enemy state each frame and the HealthComponent damaged signal; nothing is added to the
## enemy scenes. Mist and flames are extras of the particle budget: a unit that starts burning or
## freezing while the budget is full gets no particles (the Frost tint still shows).
## The tint uses material_overlay only while it is free or already the tint, so the hit flash and
## the glows some enemy models draw there keep priority. "Reduce flashing" draws the bolt as one steady
## dim line without branches, and no stars.

## Sources of a slow (Enemy.apply_slow) that ice the unit over.
const ICY_SLOWS: Array[StringName] = [&"frost_sword", TowerCards.SLOW_SOURCE_FROST_CARD]
const STAR_MATERIAL := preload("res://art/materials/thunder_sword_bit.tres")
const BOLT_MATERIAL := preload("res://art/materials/thunder_sword_chain.tres")
const TINT_MATERIAL := preload("res://art/materials/weapon_frost_tint.tres")
## On the body of a unit slowed by a burning hole.
const HEAT_MATERIAL := preload("res://art/materials/weapon_heat_tint.tres")
const BURN_SOUND := preload("res://audio/sfx/combat/fire_burn.wav")
const PARTICLE_ALPHA_MATERIAL := preload("res://art/materials/weapon_particle_alpha.tres")
const PARTICLE_ADD_MATERIAL := preload("res://art/materials/weapon_particle_add.tres")

@export_group("Frost")
@export var frost_amount := 12
@export var frost_height := 0.6
@export var frost_color_start := Color(0.85, 0.92, 1.0, 0.9)
@export var frost_color_end := Color(0.55, 0.62, 0.7, 0.0)

@export_group("Burn")
@export var fire_amount := 14
@export var fire_height := 0.7
@export var fire_color_start := Color(1.0, 0.75, 0.2)
@export var fire_color_end := Color(0.9, 0.15, 0.05, 0.0)
## How loud one burning unit is, what each more adds, and the most they add together.
@export var burn_volume_db := -9.0
@export var burn_db_per_unit := 0.7
@export var burn_db_at_most := 4.0
## Seconds the sound takes to come up and to die down.
@export var burn_sound_in := 0.15
@export var burn_sound_out := 0.6

@export_group("Chain Lightning")
@export var bolt_time := 0.3
@export var bolt_height := 1.0
## Metres across the star at a unit the chain hits, and at the first one.
@export var star_size := 1.3
@export var first_star_size := 1.9
@export var star_time := 0.22
## The first target bursts first; each next jump of the chain shows this many seconds after the
## previous one, so the lightning reads as spreading out from the first unit. Damage is not delayed.
@export var chain_step_delay := 0.06

var _frost: Dictionary = {}  # Enemy -> CPUParticles3D
var _fire: Dictionary = {}  # Enemy -> CPUParticles3D
var _tinted: Dictionary = {}  # Enemy -> Array[GeometryInstance3D]
var _bolts: Array[MeshInstance3D] = []
var _stars: Array[MeshInstance3D] = []
var _chain_frame := -1
var _chain_last := Vector3.ZERO
var _chain_hop := 0
var _pending_jumps: Array[Dictionary] = []  # {wait, from, to}, shown in order
var _chain_clock := 0.0
var _bolt_quad: ArrayMesh
var _star_quad: QuadMesh
var _reduce_flash := false
## Not in the tree; each slowed or burning unit gets a copy. CPU particles: GPU ones compiled a
## process shader of about two seconds per kind while the web build loaded.
var _frost_template: CPUParticles3D
var _fire_template: CPUParticles3D
var _tint_material: ShaderMaterial
var _heat_material: StandardMaterial3D
var _burn_audio: AudioStreamPlayer
## How far the sound of the fire is up, from 0 to 1.
var _burn_up := 0.0
var _burn_crowd_db := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group(ParticleBudget.GROUP)
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.settings_changed.connect(_on_settings_changed)
	_build_resources()
	get_tree().node_added.connect(_on_node_added)
	for node in get_tree().root.find_children("*", "HealthComponent", true, false):
		_on_node_added(node)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for template in [_frost_template, _fire_template]:
			if is_instance_valid(template):
				template.free()


## Frost and burn emitters outside the tree, for ShaderWarmup: the real ones only appear on the
## first slowed or burning enemy.
func get_warmup_nodes() -> Array[Node]:
	var nodes: Array[Node] = []
	for template in [_frost_template, _fire_template]:
		if template != null:
			nodes.append(template.duplicate())
	return nodes


func _on_settings_changed(_section: StringName, key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true


func _on_node_added(node: Node) -> void:
	if node is HealthComponent:
		var health := node as HealthComponent
		var owner_node := health.get_parent() as Node3D
		if owner_node != null and not health.damaged.is_connected(_on_damaged):
			health.damaged.connect(_on_damaged.bind(owner_node))


func _process(delta: float) -> void:
	var burning := 0
	for node in get_tree().get_nodes_in_group(&"enemy"):
		var enemy := node as Enemy
		if enemy == null:
			continue
		var alive := not enemy.is_dead and enemy.is_inside_tree()
		var frozen := alive and enemy.is_slowed_by(ICY_SLOWS)
		var heated := alive and enemy.has_slow(TowerCards.SLOW_SOURCE_LASER_HOLE)
		_update_emitter(_frost, enemy, frozen and not heated, frost_amount, frost_height, _frost_template)
		_update_tint(enemy, frozen or heated, _heat_material if heated else _tint_material)
		var burns := alive and enemy.burn_timer > 0.0
		if burns:
			burning += 1
		_update_emitter(_fire, enemy, burns, fire_amount, fire_height, _fire_template)
	_drop_gone(_frost)
	_drop_gone(_fire)
	for enemy in _tinted.keys():
		if not is_instance_valid(enemy):
			_tinted.erase(enemy)
	_update_burn_sound(burning, delta)
	_update_bolts(delta)


func _update_burn_sound(burning: int, delta: float) -> void:
	if burning > 0:
		_burn_up = move_toward(_burn_up, 1.0, delta / burn_sound_in)
		_burn_crowd_db = minf((burning - 1) * burn_db_per_unit, burn_db_at_most)
		if not _burn_audio.playing:
			# Not from the same snap each time.
			_burn_audio.play(randf() * BURN_SOUND.get_length())
	else:
		_burn_up = move_toward(_burn_up, 0.0, delta / burn_sound_out)
		if _burn_up <= 0.0:
			_burn_audio.stop()
	_burn_audio.volume_db = burn_volume_db + _burn_crowd_db + linear_to_db(maxf(_burn_up, 0.001))


# --- Frost mist and Burn flames ---

func _update_emitter(map: Dictionary, enemy: Enemy, on: bool, amount: int, height: float,
		template: CPUParticles3D) -> void:
	var emitter: CPUParticles3D = map.get(enemy)
	var at := enemy.global_position + Vector3.UP * height
	if emitter == null:
		if not on or not ParticleBudget.has_room(get_tree(), amount, true):
			return
		emitter = template.duplicate() as CPUParticles3D
		emitter.amount = amount
		# In place first: it lets its first particle go the moment it enters the tree.
		emitter.position = at
		add_child(emitter)
		map[enemy] = emitter
	emitter.global_position = at
	emitter.emitting = on


# --- Frost and heat tint ---

func _is_tint(overlay: Material) -> bool:
	return overlay != null and (overlay == _tint_material or overlay == _heat_material)


func _update_tint(enemy: Enemy, on: bool, tint: Material) -> void:
	if on:
		var meshes: Array = _tinted.get(enemy, [])
		if meshes.is_empty():
			# Only the body: an effect mesh (the centipede's blade glow, a curse ring) would show
			# its whole shape under the tint.
			for node in HitReactionManager.body_meshes(enemy):
				# Not on the eyes: they are a mesh of their own, one more draw call for a few pixels of ice.
				if node is MeshInstance3D and not String(node.name).ends_with("Eyes"):
					meshes.append(node)
			_tinted[enemy] = meshes
		for mesh in meshes:
			if not is_instance_valid(mesh):
				continue
			var overlay := (mesh as GeometryInstance3D).material_overlay
			if overlay != tint and (overlay == null or _is_tint(overlay)):
				(mesh as GeometryInstance3D).material_overlay = tint
	elif _tinted.has(enemy):
		for mesh in _tinted[enemy]:
			if is_instance_valid(mesh) and _is_tint((mesh as GeometryInstance3D).material_overlay):
				(mesh as GeometryInstance3D).material_overlay = null
		# Kept in the map: the hit flash can hand the tint back after the slow ended, and the next
		# frame clears it again.
		var any_left := false
		for mesh in _tinted[enemy]:
			if is_instance_valid(mesh) and _is_tint((mesh as GeometryInstance3D).material_overlay):
				any_left = true
		if not any_left and not enemy.is_slowed_by(ICY_SLOWS) \
				and not enemy.has_slow(TowerCards.SLOW_SOURCE_LASER_HOLE) and not _flash_pending(enemy):
			_tinted.erase(enemy)


## True while any mesh of the unit holds an overlay that is not the tint (a hit flash), which may
## hand the tint back when it ends.
func _flash_pending(enemy: Enemy) -> bool:
	for mesh in _tinted.get(enemy, []):
		if is_instance_valid(mesh) and (mesh as GeometryInstance3D).material_overlay != null:
			return true
	return false


# --- Chain Lightning ---

func _on_damaged(_amount: int, info: DamageInfo, target: Node3D) -> void:
	# An area hit is the lightning sword's bolts from the sky, which have a look of their own.
	if info == null or not info.is_weapon_effect or info.is_dot or info.is_area or not is_instance_valid(target):
		return
	if info.source == null or not info.source.is_in_group(&"commander") or not target.is_in_group(&"enemy"):
		return
	# The bolts of one chain all land in the same frame, in chain order.
	var frame := Engine.get_physics_frames()
	var to := target.global_position + Vector3.UP * bolt_height
	var from := _chain_last
	_chain_hop = 0 if frame != _chain_frame else _chain_hop + 1
	_chain_frame = frame
	_chain_last = to
	if _chain_hop == 0:
		# The chain starts at the first unit hit; no bolt from the commander.
		_spawn_star(to, first_star_size)
	else:
		_pending_jumps.append({"wait": chain_step_delay * _chain_hop, "from": from, "to": to})


func _spawn_bolt(from: Vector3, to: Vector3) -> void:
	var bolt := _chain_part("ChainBolt", _bolt_quad, BOLT_MATERIAL, bolt_time)
	bolt.position = from
	# The shader lays the quad along its way, far from the mesh's own box.
	bolt.custom_aabb = AABB(Vector3.ZERO, Vector3.ZERO).expand(to - from).grow(1.0)
	ShaderParams.set_param(bolt, &"way", to - from)
	ShaderParams.set_param(bolt, &"seed", _rng.randf())
	ShaderParams.set_param(bolt, &"calm", _reduce_flash)
	_bolts.append(bolt)


## A star of lightning at a struck unit's body.
func _spawn_star(center: Vector3, size: float) -> void:
	if _reduce_flash:
		return
	var star := _chain_part("ChainStar", _star_quad, STAR_MATERIAL, star_time)
	star.position = center
	ShaderParams.set_param(star, &"kind_of_mesh", 5.0)
	ShaderParams.set_param(star, &"base_size", size * 0.5)
	ShaderParams.set_param(star, &"mesh_turn", _rng.randf())
	_stars.append(star)


func _chain_part(part_name: String, mesh: Mesh, material: Material, time: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.mesh = mesh
	part.material_override = material
	part.set_meta(&"life", time)
	add_child(part)
	return part


func _update_bolts(delta: float) -> void:
	_chain_clock += delta
	for jump in _pending_jumps.duplicate():
		jump.wait -= delta
		if jump.wait <= 0.0:
			_pending_jumps.erase(jump)
			_spawn_bolt(jump.from, jump.to)
			_spawn_star(jump.to, star_size)
	_grow_old(_bolts, bolt_time, &"age", delta)
	_grow_old(_stars, star_time, &"mesh_age", delta)


## param is the shader's own age, 0 to 1.
func _grow_old(list: Array[MeshInstance3D], time: float, param: StringName, delta: float) -> void:
	for node in list.duplicate():
		var life := float(node.get_meta(&"life")) - delta
		if life <= 0.0:
			list.erase(node)
			node.queue_free()
			continue
		node.set_meta(&"life", life)
		ShaderParams.set_param(node, param, 1.0 - life / time)
		ShaderParams.set_param(node, &"clock", _chain_clock)


# --- Shared ---

func active_particles() -> int:
	var total := 0
	for emitter in _frost.values():
		if is_instance_valid(emitter) and (emitter as CPUParticles3D).emitting:
			total += frost_amount
	for emitter in _fire.values():
		if is_instance_valid(emitter) and (emitter as CPUParticles3D).emitting:
			total += fire_amount
	return total


func _drop_gone(map: Dictionary) -> void:
	for enemy in map.keys():
		if not is_instance_valid(enemy) or not (enemy as Node).is_inside_tree() or (enemy as Enemy).is_dead:
			var node: Node = map[enemy]
			if is_instance_valid(node):
				node.queue_free()
			map.erase(enemy)


func _build_resources() -> void:
	_burn_audio = AudioStreamPlayer.new()
	_burn_audio.name = "BurnSound"
	_burn_audio.stream = BURN_SOUND
	_burn_audio.bus = &"SFX"
	add_child(_burn_audio)
	# Frost: slow grey-blue mist drifting up, wider and softer than the flames.
	_frost_template = _rising_emitter(0.3, 0.25, 0.6, 0.6, frost_color_start, frost_color_end,
			_particle_quad(Vector2(0.55, 0.55), false), 0.9)
	_fire_template = _rising_emitter(0.25, 0.6, 1.2, 1.5, fire_color_start, fire_color_end,
			_particle_quad(Vector2(0.22, 0.3), true), 0.6)
	var band := MeshRows.new()
	band.quad([Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, Vector3.ONE], [Vector2(0, -1), Vector2(1, -1), Vector2(0, 1), Vector2(1, 1)], Vector2.ZERO)
	_bolt_quad = band.done()
	_star_quad = QuadMesh.new()
	_tint_material = TINT_MATERIAL.duplicate() as ShaderMaterial
	_tint_material.set_meta(UnitMarkers.UNDER_ICE_META, true)
	_heat_material = HEAT_MATERIAL.duplicate() as StandardMaterial3D
	_heat_material.set_meta(UnitMarkers.UNDER_ICE_META, true)


func _rising_emitter(radius: float, speed_min: float, speed_max: float, lift: float,
		start: Color, end: Color, mesh: QuadMesh, lifetime: float) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.emitting = false
	emitter.lifetime = lifetime
	emitter.local_coords = false
	emitter.mesh = mesh
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emitter.visibility_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 3, 2))
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = radius
	emitter.direction = Vector3.UP
	emitter.spread = 15.0
	emitter.initial_velocity_min = speed_min
	emitter.initial_velocity_max = speed_max
	emitter.gravity = Vector3(0, lift, 0)
	emitter.scale_amount_min = 0.7
	emitter.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.2))
	emitter.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, start)
	ramp.set_color(1, end)
	emitter.color_ramp = ramp
	return emitter


func _particle_quad(size: Vector2, additive: bool) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = PARTICLE_ADD_MATERIAL if additive else PARTICLE_ALPHA_MATERIAL
	return quad


## For tests.
func has_frost(enemy: Enemy) -> bool:
	return _frost.has(enemy) and (_frost[enemy] as CPUParticles3D).emitting


## True while the unit wears the Frost tint. For tests.
func has_tint(enemy: Enemy) -> bool:
	for mesh in _tinted.get(enemy, []):
		if is_instance_valid(mesh) and _is_tint((mesh as GeometryInstance3D).material_overlay):
			return true
	return false


## For tests.
func has_fire(enemy: Enemy) -> bool:
	return _fire.has(enemy) and (_fire[enemy] as CPUParticles3D).emitting


## For tests.
func pending_jump_count() -> int:
	return _pending_jumps.size()


## For tests.
func star_count() -> int:
	return _stars.size()


## For tests.
func bolt_count() -> int:
	return _bolts.size()
