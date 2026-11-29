class_name BossFxManager
extends Node
## Boss phase and Enrage effects, one rig per boss alive (the Bulwark, the centipede; two at once
## each keep their own core).
## - Armor break (boss_phase_changed TRANSITION): a burst of steam and armor plates flying off,
##   the core on the chest lights up orange, and the "Lộ lõi" banner. It stays lit while EXPOSED.
## - Enrage (boss_enraged): the core turns red and brighter, steam vents from the shoulders for
##   the rest of the fight, and the screen shakes once (scaled by the Accessibility setting).
## The core pulses slowly (well under 3 times a second) and holds steady with Reduced flashing.
## Steam is dithered (alpha hash), not alpha blended, so it never washes over the boss or
## fights the see-through shader. Particles run on game time: they follow x2 / x3 and stop
## while paused. The boss's music dips are in AudioManager.

const CORE_BONE := &"chest"
## Core position in front of the chest, in skeleton space (before the model's 0.75 scale).
const CORE_OFFSET := Vector3(0.0, 0.05, 0.85)
## Core position on the boss itself when the model has no such bone.
const CORE_FALLBACK := Vector3(0.0, 2.1, 0.55)
const SHOULDER_BONES: Array[StringName] = [&"upperarm.l", &"upperarm.r"]
const VENT_OFFSET := Vector3(0.0, 0.25, -0.2)
const VENT_FALLBACK := Vector3(0.0, 2.6, -0.2)

@export_group("Core")
@export var core_radius: float = 0.3
@export var exposed_color: Color = Color("#FF9A2E")
@export var enraged_color: Color = Color("#FF2D2D")
## Glow of the core sphere itself.
@export var exposed_energy: float = 2.5
@export var enraged_energy: float = 5.0
## Light the core throws on the boss and the ground around it, kept low so it stays local.
@export var exposed_light: float = 0.8
@export var enraged_light: float = 1.4
## Pulses per second of the core glow. Caps any blinking at 3 per second.
@export_range(0.0, 3.0) var pulse_rate: float = 1.0
@export_range(0.0, 3.0) var enraged_pulse_rate: float = 1.6
## Share of the glow the pulse takes away at its low point.
@export_range(0.0, 1.0) var pulse_depth: float = 0.35
@export var light_range: float = 3.0

@export_group("Armor break")
@export var plate_count: int = 14
@export var plate_speed := Vector2(4.0, 7.0)
@export var break_steam_count: int = 28
@export var break_shake: float = 0.0

@export_group("Enrage")
@export var vent_steam_count: int = 10
@export var enrage_shake: float = 0.6

## One rig per boss, keyed by the boss's instance id. A rig is {boss, core, core_material,
## custom_core, light, show_core, plates, break_steam, vents, roots, phase, enraged, defeated}.
## A defeated rig stays until its body is freed, but nothing lights it again.
var _rigs: Dictionary = {}
var _reduce_flash := false


func _ready() -> void:
	add_to_group(ParticleBudget.GROUP)
	_reduce_flash = GameState.get_setting(&"reduce_flash", false) == true
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	EventBus.boss_enraged.connect(_on_boss_enraged)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.settings_changed.connect(_on_settings_changed)


## The rig of the first boss (the only one in most fights): core, light, burst emitters and
## vents. Empty until a boss exists.
func get_rig() -> Dictionary:
	_sync_rigs()
	return _first_rig()


## The rig built on this boss, empty when it has none.
func get_rig_for(boss: Node) -> Dictionary:
	_sync_rigs()
	return _rigs.get(boss.get_instance_id(), {})


func is_core_lit() -> bool:
	return _is_lit(_first_rig())


func is_core_lit_for(boss: Node) -> bool:
	return _is_lit(_rigs.get(boss.get_instance_id(), {}))


func is_enraged() -> bool:
	return _first_rig().get("enraged", false)


## Current glow of the first boss's core, 0 when it is dark.
func get_core_energy() -> float:
	return _glow_of(_first_rig())


## Light the first boss's core throws around it, 0 when it is dark.
func get_core_light() -> float:
	var rig := _first_rig()
	if not _is_lit(rig):
		return 0.0
	return (rig.light as OmniLight3D).light_energy


## Rigs of gone bosses are dropped when the boss leaves the tree or dies, not here.
func _process(_delta: float) -> void:
	for rig: Dictionary in _rigs.values():
		if rig.defeated or not _is_lit(rig):
			continue
		var base := enraged_energy if rig.enraged else exposed_energy
		var rate := enraged_pulse_rate if rig.enraged else pulse_rate
		var energy := base
		if not _reduce_flash and rate > 0.0:
			# Game time, so the pulse holds while paused.
			var wave := 0.5 + 0.5 * cos(TimeManager.game_time * TAU * rate)
			energy = base * (1.0 - pulse_depth * wave)
		_set_core_energy(rig, energy)


func _on_boss_spawned() -> void:
	# A boss's own _ready may already have announced a phase; sync builds one rig per boss only.
	_sync_rigs()
	for rig: Dictionary in _live_rigs():
		if rig.phase == &"":
			rig.phase = _own_phase(rig.boss)
		_apply_core(rig)


## Each boss follows its own phase. A stand-in without boss state cannot tell which phase it is
## in, so the signal goes to the most recent rig.
func _on_boss_phase_changed(phase: StringName) -> void:
	_sync_rigs()
	var rigs := _live_rigs()
	if rigs.is_empty():
		return
	var matched := false
	for rig: Dictionary in rigs:
		if _own_phase(rig.boss) == phase:
			matched = true
			_set_phase(rig, phase)
	if not matched:
		_set_phase(rigs.back(), phase)


func _set_phase(rig: Dictionary, phase: StringName) -> void:
	var before: StringName = rig.phase
	rig.phase = phase
	if phase == &"TRANSITION" and before != &"TRANSITION":
		_restart(rig.plates)
		_restart(rig.break_steam)
		EventBus.alert_requested.emit(int(Enums.AlertTier.T2), &"alert.boss_core_exposed", {})
		if break_shake > 0.0:
			EventBus.screen_shake_requested.emit(break_shake, &"boss_phase")
	_apply_core(rig)


## Every boss enters enrage on this signal, so every rig does.
func _on_boss_enraged() -> void:
	_sync_rigs()
	var changed := false
	for rig: Dictionary in _live_rigs():
		if rig.enraged:
			continue
		changed = true
		rig.enraged = true
		for vent: CPUParticles3D in rig.vents:
			vent.emitting = true
		_apply_core(rig)
	if changed:
		EventBus.screen_shake_requested.emit(enrage_shake, &"enrage")


## Puts out the cores of the bosses that died. Stand-ins that cannot tell are all put out.
func _on_boss_defeated() -> void:
	_prune()
	var rigs: Array = _rigs.values()
	var tells := rigs.any(func(rig: Dictionary) -> bool: return &"is_dead" in rig.boss)
	for rig: Dictionary in rigs:
		if not tells or _is_defeated(rig.boss):
			_put_out(rig)


## Dead, or on its last hit: boss_defeated is announced just before is_dead is set.
func _is_defeated(boss: Node) -> bool:
	if boss.get(&"is_dead") == true:
		return true
	var health = boss.get(&"health")
	return health is HealthComponent and not (health as HealthComponent).is_alive()


func _put_out(rig: Dictionary) -> void:
	rig.defeated = true
	for vent: CPUParticles3D in rig.vents:
		if is_instance_valid(vent):
			vent.emitting = false
	if not is_instance_valid(rig.core):
		return
	var custom := rig.get("custom_core") as CentipedeCore
	if custom != null:
		custom.set_lit(false)
		(rig.light as OmniLight3D).light_energy = 0.0
	else:
		(rig.core as Node3D).visible = false


func _on_settings_changed(key: StringName, value: Variant) -> void:
	if key == &"reduce_flash":
		_reduce_flash = value == true


func _is_lit(rig: Dictionary) -> bool:
	if rig.is_empty() or not is_instance_valid(rig.core):
		return false
	# A custom core stays visible while dark; only its glow follows the armor break.
	var custom := rig.get("custom_core") as CentipedeCore
	if custom != null:
		return custom.is_lit()
	return (rig.core as Node3D).visible


func _glow_of(rig: Dictionary) -> float:
	if not _is_lit(rig):
		return 0.0
	var custom := rig.get("custom_core") as CentipedeCore
	if custom != null:
		return custom.get_glow_energy()
	return (rig.core_material as StandardMaterial3D).emission_energy_multiplier


## The phase a boss reports itself, or empty for a stand-in without boss state.
func _own_phase(boss: Node) -> StringName:
	if boss.has_method(&"_get_phase_name"):
		return boss.call(&"_get_phase_name")
	return &""


## The core shows from the armor break on; red once enraged, even if the armor still holds.
func _apply_core(rig: Dictionary) -> void:
	if rig.is_empty() or not is_instance_valid(rig.core):
		return
	var lit: bool = rig.enraged or _is_armor_broken(rig)
	var custom := rig.get("custom_core") as CentipedeCore
	if custom != null:
		_apply_custom_core(rig, custom, lit)
		return
	(rig.core as Node3D).visible = lit and rig.show_core
	var color := enraged_color if rig.enraged else exposed_color
	var mat := rig.core_material as StandardMaterial3D
	mat.albedo_color = color
	mat.emission = color
	(rig.light as OmniLight3D).light_color = color
	_set_core_energy(rig, enraged_energy if rig.enraged else exposed_energy)


## The armor break has happened: the crystal of a custom core is pushed out.
func _is_armor_broken(rig: Dictionary) -> bool:
	return rig.phase == &"TRANSITION" or rig.phase == &"EXPOSED"


## A custom core shows from the start (when the boss has one); the armor break pushes it out and
## lights it, and enrage lights it red even while it is still sunk.
func _apply_custom_core(rig: Dictionary, custom: CentipedeCore, lit: bool) -> void:
	custom.visible = rig.show_core
	custom.set_enraged(rig.enraged)
	custom.set_lit(lit and rig.show_core)
	if _is_armor_broken(rig):
		custom.show_exposed()
	else:
		custom.show_sunk()
	(rig.light as OmniLight3D).light_color = custom.get_glow_color()
	_set_core_energy(rig, enraged_energy if rig.enraged else exposed_energy)


## The core's glow; the light follows the same pulse, scaled down to its own level.
func _set_core_energy(rig: Dictionary, energy: float) -> void:
	var base := enraged_energy if rig.enraged else exposed_energy
	var light := enraged_light if rig.enraged else exposed_light
	var custom := rig.get("custom_core") as CentipedeCore
	if custom != null:
		custom.set_glow_energy(energy)
		(rig.light as OmniLight3D).light_energy = light * energy / maxf(base, 0.001) if custom.is_lit() else 0.0
		return
	(rig.core_material as StandardMaterial3D).emission_energy_multiplier = energy
	(rig.light as OmniLight3D).light_energy = light * energy / maxf(base, 0.001)


func _restart(p: CPUParticles3D) -> void:
	p.emitting = false
	p.restart()
	p.emitting = true


## Takes the nodes a rig created off the skeleton or the boss and frees them at the end of the
## frame, so nothing still using them this frame sees them vanish.
func _clear_rig(rig: Dictionary) -> void:
	for entry in rig.get("roots", []):
		if not is_instance_valid(entry):
			continue
		var node := entry as Node
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()


## The rigs that may still light: a boss that died is put out first and then skipped.
func _live_rigs() -> Array:
	var out: Array = []
	for rig: Dictionary in _rigs.values():
		if not rig.defeated and _is_defeated(rig.boss):
			_put_out(rig)
		if not rig.defeated:
			out.append(rig)
	return out


## A boss that still counts: in the tree and not about to be freed.
func _is_live(boss: Variant) -> bool:
	return is_instance_valid(boss) and (boss as Node).is_inside_tree() and not (boss as Node).is_queued_for_deletion()


## Drops the rigs of the bosses that are gone. The rigs of living bosses are never touched.
func _prune() -> void:
	for id: int in _rigs.keys():
		var rig: Dictionary = _rigs[id]
		if _is_live(rig.boss) and is_instance_valid(rig.core):
			continue
		_clear_rig(rig)
		_rigs.erase(id)


func _first_rig() -> Dictionary:
	_prune()
	return _rigs.values()[0] if not _rigs.is_empty() else {}


## Drops the rigs of gone bosses and builds one for every living boss in group "boss" that has none.
func _sync_rigs() -> void:
	_prune()
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group(&"boss"):
		if not (node is Node3D) or not _is_live(node) or _rigs.has(node.get_instance_id()):
			continue
		if node.get(&"is_dead") == true:
			continue
		_rigs[node.get_instance_id()] = _build_rig(node as Node3D)
		# Deferred: the boss is still mid-removal when the signal fires.
		if not node.tree_exiting.is_connected(_prune):
			node.tree_exiting.connect(_prune, CONNECT_DEFERRED)


## Builds the rig on a boss.
func _build_rig(boss: Node3D) -> Dictionary:
	var skeleton := boss.find_children("*", "Skeleton3D", true, false)
	var sk := skeleton[0] as Skeleton3D if not skeleton.is_empty() else null

	var anchors := _get_anchors(boss)
	var roots: Array[Node] = []
	# A custom core is placed from the bone's rest frame, so it matches the model whatever pose the
	# skeleton holds when the rig is built.
	var core_root := _attach(boss, sk, anchors.core_bone, anchors.core_offset, anchors.core_fallback, anchors.get("core_scene") is PackedScene)
	roots.append(_attachment_root(core_root))
	core_root.name = "BossCoreFx"
	core_root.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	var custom_core: CentipedeCore = null
	var core_mat: StandardMaterial3D = null
	var core: Node3D
	if anchors.get("core_scene") is PackedScene:
		custom_core = (anchors.core_scene as PackedScene).instantiate() as CentipedeCore
		custom_core.name = "Core"
		# Its axes are skeleton space (Y up, +Z forward), not the bone's own.
		if sk != null and sk.find_bone(anchors.core_bone) >= 0:
			custom_core.basis = sk.get_bone_global_rest(sk.find_bone(anchors.core_bone)).basis.inverse()
		core = custom_core
		core_root.add_child(core)
	else:
		var sphere_core := MeshInstance3D.new()
		sphere_core.name = "Core"
		var sphere := SphereMesh.new()
		sphere.radius = core_radius
		sphere.height = core_radius * 2.0
		sphere_core.mesh = sphere
		core_mat = StandardMaterial3D.new()
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_mat.emission_enabled = true
		sphere_core.material_override = core_mat
		sphere_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core = sphere_core
		core_root.add_child(core)
	var light := OmniLight3D.new()
	light.omni_range = light_range
	light.shadow_enabled = false
	core.add_child(light)
	core.visible = custom_core != null and bool(anchors.get("show_core", true))

	var plates := _make_plates()
	core_root.add_child(plates)
	var break_steam := _make_steam(break_steam_count, true)
	core_root.add_child(break_steam)

	var vents: Array[CPUParticles3D] = []
	for bone: StringName in anchors.vent_bones:
		var at := _attach(boss, sk, bone, anchors.vent_offset, anchors.vent_fallback)
		roots.append(_attachment_root(at))
		at.name = "BossVentFx_%s" % bone.replace(".", "_")
		at.add_to_group(HitReactionManager.NO_FLASH_GROUP)
		var vent := _make_steam(vent_steam_count, false)
		at.add_child(vent)
		vents.append(vent)

	return {
		"boss": boss, "phase": &"", "enraged": false, "defeated": false,
		"core": core, "core_material": core_mat, "custom_core": custom_core, "light": light, "show_core": bool(anchors.get("show_core", true)),
		"plates": plates, "break_steam": break_steam, "vents": vents, "roots": roots,
	}


## Where the core and the vents sit. A boss that has get_fx_anchors() supplies its own
## {core_bone, core_offset, core_fallback, vent_bones, vent_offset, vent_fallback, show_core};
## show_core is optional (true when missing) and false keeps the core sphere and its light dark
## while plates, steam, alerts and vents still play. core_scene is optional too: a PackedScene
## whose root is a CentipedeCore replaces the sphere; it shows from the start and only its glow
## follows the armor break. Any other boss gets the Bulwark's.
func _get_anchors(boss: Node3D) -> Dictionary:
	if boss.has_method(&"get_fx_anchors"):
		return boss.call(&"get_fx_anchors")
	return {
		"core_bone": CORE_BONE, "core_offset": CORE_OFFSET, "core_fallback": CORE_FALLBACK,
		"vent_bones": SHOULDER_BONES, "vent_offset": VENT_OFFSET, "vent_fallback": VENT_FALLBACK,
	}


## A node that follows the bone, offset in skeleton space; without a skeleton, a fixed
## point on the boss.
## from_rest converts the offset with the bone's rest frame instead of its current pose.
func _attach(boss: Node3D, sk: Skeleton3D, bone: StringName, offset: Vector3, fallback: Vector3, from_rest: bool = false) -> Node3D:
	var idx := sk.find_bone(bone) if sk != null else -1
	if idx < 0:
		var fixed := Node3D.new()
		boss.add_child(fixed)
		fixed.position = fallback
		return fixed
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	sk.add_child(attachment)
	var holder := Node3D.new()
	attachment.add_child(holder)
	# Offset given in skeleton space, turned into the bone's own frame.
	var frame := sk.get_bone_global_rest(idx) if from_rest else sk.get_bone_global_pose(idx)
	holder.position = frame.basis.inverse() * offset
	return holder


## The node the rig added to the skeleton or the boss: the bone attachment above a holder.
func _attachment_root(holder: Node3D) -> Node:
	var parent := holder.get_parent()
	return parent if parent is BoneAttachment3D else holder


func _make_plates() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "ArmorPlates"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = plate_count
	p.lifetime = 1.6
	p.local_coords = false
	var box := BoxMesh.new()
	box.size = Vector3(0.38, 0.38, 0.1)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#6E6A64")
	mat.metallic = 0.6
	mat.roughness = 0.5
	box.material = mat
	p.mesh = box
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	p.direction = Vector3(0, 1, 0.6)
	p.spread = 70.0
	p.initial_velocity_min = plate_speed.x
	p.initial_velocity_max = plate_speed.y
	p.gravity = Vector3(0, -12, 0)
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.75, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	return p


## A burst of steam (one shot) or a vent that keeps puffing while emitting.
func _make_steam(count: int, burst: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "SteamBurst" if burst else "SteamVent"
	p.emitting = false
	p.one_shot = burst
	p.explosiveness = 0.8 if burst else 0.0
	p.amount = count
	p.lifetime = 1.4 if burst else 1.0
	p.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.7, 0.7)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	# Dithered cut-out instead of a blend: no sorting against the boss or the see-through shader.
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _puff_texture()
	quad.material = mat
	p.mesh = quad
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7 if burst else 0.15
	p.direction = Vector3(0, 1, 0)
	p.spread = 60.0 if burst else 20.0
	p.initial_velocity_min = 1.5 if burst else 1.8
	p.initial_velocity_max = 3.0 if burst else 2.6
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.gravity = Vector3(0, 0.6, 0)
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 1.8))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.92, 0.92, 0.9, 0.9))
	fade.set_color(1, Color(0.8, 0.8, 0.8, 0.0))
	p.color_ramp = fade
	return p


## Soft round puff: alpha falls off from the centre, so the dither reads as a cloud.
func _puff_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	return tex


## Plates and steam still emitting, over every boss. The boss effects are main effects: they always play and
## only count toward the shared particle budget.
func active_particles() -> int:
	var total := 0
	for rig: Dictionary in _rigs.values():
		var list: Array = [rig.get("plates"), rig.get("break_steam")]
		list.append_array(rig.get("vents", []))
		for p in list:
			if is_instance_valid(p) and (p as CPUParticles3D).emitting:
				total += (p as CPUParticles3D).amount
	return total
