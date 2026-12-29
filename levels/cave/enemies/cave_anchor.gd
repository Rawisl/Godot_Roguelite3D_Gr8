extends Enemy
## Something rooted that a cave boss leans on and the commander breaks: the high priest's cocoons,
## which split into spiders if left, and the golem's crystals, each of which chokes a tower and feeds the golem's shell
## through a line of mana (mana_link.gd) until it is smashed or its time is up. It is an
## Enemy so blows, health bars and numbers reach it; it never moves or strikes, the towers leave it
## to the player, and it is not part of the wave.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const Kit := preload("res://levels/cave/cave_kit.gd")
const ManaLink := preload("res://levels/cave/enemies/mana_link.gd")
const SPIDER := "res://levels/cave/enemies/units/spider.tscn"
const LOCK_REFRESH := 0.4
## Height of a crystal's tip, and the last seconds of it over which its line fades.
const TIP := 2.2
const LINK_FADE := 5.0
const SHELL := Color(0.286, 0.322, 0.38)
const STONE := Color("354d75")
const GLOW := Color("7ff0ff")
## The beam on the tower a crystal chokes: fainter than the mana line, which is the one to follow.
const LOCK_BEAM := Color(0.4, 0.9, 1.0, 0.2)

## cocoon or crystal.
var kind: StringName = &"cocoon"
## The boss it belongs to.
var owner_boss: Node3D
## The tower a crystal holds.
var tower: Node3D

var _left := 0.0
var _lock_clock := 0.0
var _beam: MeshInstance3D
var _beam_to := Vector3.INF
var _link: ManaLink
var _look: Node3D


static var _anchor_data_defaults: CaveAnchorData

## This unit's numbers, from its data (CaveAnchorData). The defaults when the data is of another kind,
## as in a preview or a test.
func _anchor_data() -> CaveAnchorData:
	if data is CaveAnchorData:
		return data as CaveAnchorData
	if _anchor_data_defaults == null:
		_anchor_data_defaults = CaveAnchorData.new()
	return _anchor_data_defaults


func _ready() -> void:
	super()
	add_to_group(&"cave_anchor")
	_left = _anchor_data().cocoon_seconds if kind == &"cocoon" else _anchor_data().crystal_seconds
	spawn_grace = false
	# Its name on hover and on its bar, by what it is (each anchor has its own copy of the data).
	if data != null:
		data.display_name_key = "enemy.cave_anchor_" + kind
	_look = _make_cocoon() if kind == &"cocoon" else _make_crystal()
	$Model.add_child(_look)
	_look.scale = Vector3.ONE * 0.05
	_look.create_tween().tween_property(_look, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


#region Co-op
## What it is, whose, the tower it holds and about how long it has left.
func pack() -> Array:
	return [kind, CoopMode.word_of(owner_boss), _beam_to, snappedf(_left, 5.0)]


func follow(state: Array) -> void:
	if kind != state[0]:
		kind = state[0]
		_look.queue_free()
		_look = _make_cocoon() if kind == &"cocoon" else _make_crystal()
		$Model.add_child(_look)
	if data != null and data.display_name_key != "enemy.cave_anchor_" + kind:
		data = data.duplicate()
		data.display_name_key = "enemy.cave_anchor_" + kind
	if absf(_left - state[3]) > 5.0:
		_left = state[3]
	if _beam == null and (state[2] as Vector3).is_finite():
		_draw_beam(state[2])
	if kind == &"crystal":
		owner_boss = CoopMode.node_of(state[1]) as Node3D
		feed_boss()


func roll_along(delta: float) -> void:
	if is_dead:
		return
	_left -= delta
	if kind == &"cocoon":
		_beat()
	elif _link != null:
		_link.strength = clampf(_left / LINK_FADE, 0.25, 1.0)


func fall_here() -> void:
	_shut()
#endregion


## The heart beats faster as the shell gives.
func _beat() -> void:
	var urgency := clampf(1.0 - _left / _anchor_data().cocoon_seconds, 0.0, 1.0)
	_look.scale = Vector3.ONE * (1.0 + 0.06 * urgency * sin(_left * (6.0 + 14.0 * urgency)))


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	_tick_status(delta)
	if kind == &"cocoon":
		_left -= delta
		_beat()
		if _left <= 0.0:
			_hatch()
		return
	_left -= delta
	if _left <= 0.0:
		_run_out()
		return
	if _link != null:
		_link.strength = clampf(_left / LINK_FADE, 0.25, 1.0)
	_lock_clock -= delta
	if _lock_clock <= 0.0 and is_instance_valid(tower) and tower is Tower:
		_lock_clock = LOCK_REFRESH
		(tower as Tower).hold_fire_slow(StatusComponent.CRYSTAL_LOCK, _anchor_data().lock_pct, LOCK_REFRESH * 2.0)


## Feeds the shell of owner_boss, from where the crystal stands now.
func feed_boss() -> void:
	if owner_boss == null or _link != null:
		return
	_link = ManaLink.new()
	_link.name = "ManaLink"
	_link.boss = owner_boss
	_link.from = global_position + Vector3.UP * TIP
	add_child(_link)


## Its time is up: it falls apart and pays nothing.
func _run_out() -> void:
	Fx.shards(get_parent(), global_position + Vector3.UP, 12, 2.2, 0.25, 0.6)
	crumble()


## Chokes held: a beam from the crystal's tip to the tower's top.
func hold(target: Node3D) -> void:
	tower = target
	if target != null:
		_draw_beam(target.global_position + Vector3.UP * 1.6)


func _draw_beam(to: Vector3) -> void:
	_beam_to = to
	var from := global_position + Vector3.UP * TIP
	var shape := CylinderMesh.new()
	shape.top_radius = 0.07
	shape.bottom_radius = 0.07
	shape.height = from.distance_to(to)
	shape.radial_segments = 5
	shape.rings = 1
	_beam = MeshInstance3D.new()
	_beam.mesh = shape
	_beam.material_override = Fx.glow_material(LOCK_BEAM)
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.top_level = true
	add_child(_beam)
	var way := (to - from).normalized()
	_beam.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, way)), (from + to) * 0.5)


func _hatch() -> void:
	var holder := get_parent()
	Fx.shards(holder, global_position + Vector3.UP, 14, 2.6, 0.3, 0.6)
	Fx.cloud(holder, global_position + Vector3.UP * 0.5, 1.2, 12, 1.0, Color(0.8, 0.3, 0.9))
	var waves := get_tree().get_first_node_in_group(&"wave_manager") as WaveManager
	var boss := owner_boss as Enemy
	for i in _anchor_data().hatchlings:
		var spider := (load(SPIDER) as PackedScene).instantiate() as Enemy
		spider.position = position + Vector3(i * 1.2 - 0.6, 0.0, 0.0)
		spider.in_hazard_room = in_hazard_room
		if boss != null:
			spider.lane_path = boss.lane_path
			if waves != null:
				waves.apply_wave_scale_to(spider, boss.spawn_wave)
		spider.spawn_grace = false
		spider.is_in_spawn_zone = false
		spider.change_state(Enums.EnemyState.ADVANCE)
		holder.add_child(spider)
		if waves != null and not in_hazard_room:
			waves.register_wave_unit(spider)
		EventBus.enemy_spawned.emit(spider)
	crumble()


## Gone with nothing paid: hatched, or its boss is dead.
func crumble() -> void:
	if is_dead:
		return
	is_dead = true
	remove_from_group(&"enemy")
	_shut()
	_emit_died_without_reward()


func _on_died() -> void:
	if is_dead:
		return
	var holder := get_parent()
	Fx.flash(holder, global_position + Vector3.UP * 1.2, Fx.PALE, 3.0, 0.2)
	Fx.shards(holder, global_position + Vector3.UP, 20, 3.4, 0.35, 0.7)
	super()
	_shut()


func _shut() -> void:
	remove_from_group(&"cave_anchor")
	collision_layer = 0
	$CollisionShape3D.set_deferred("disabled", true)
	$HurtBox.collision_layer = 0
	if _beam != null:
		_beam.visible = false
	if _link != null:
		_link.queue_free()
		_link = null
	var fade := create_tween()
	fade.tween_property($Model, "scale", Vector3(1.0, 0.02, 1.0), 0.35)
	fade.tween_callback(queue_free)


func is_hidden_from_towers() -> bool:
	return true


func apply_knockback(_force_vector: Vector3) -> void:
	pass


func apply_displacement(_direction: Vector3, _distance: float) -> void:
	pass


func apply_stun(_duration: float) -> bool:
	return false


func can_be_culled() -> bool:
	return false


func can_be_recycled() -> bool:
	return false


func mark_straggler() -> void:
	pass


func enter_frenzy() -> void:
	pass


func _make_cocoon() -> Node3D:
	var kit := Kit.new()
	kit.extra("egg", Vector3.ZERO, 4.6, randf() * TAU, kit, kit.toon(SHELL, 0.55))
	var vein: Material = kit.shine(Kit.MAGENTA, 2.0)
	for i in 4:
		var turn := TAU * i / 4.0 + randf()
		var last := Vector3.UP * 2.14
		for step in range(1, 6):
			var up := 1.0 - step / 6.0
			var wide := 0.86 * pow(sin(PI * up), 0.7) * (1.08 - 0.16 * up)
			var bent := turn + randf_range(-0.22, 0.22)
			var next := Vector3(cos(bent) * wide, 2.16 * up, sin(bent) * wide)
			kit.rod(last, next, 0.045, 0.035, vein)
			last = next
	kit.rod(Vector3.UP * 2.05, Vector3.UP * 4.2, 0.07, 0.012, kit.toon(Color(0.62, 0.719, 0.85), 0.4))
	return kit


func _make_crystal() -> Node3D:
	var root := Node3D.new()
	var stone := Fx.ice_material()
	for piece: Array in [[Vector3.ZERO, 2.4, 0.9, 0.0, 0.0], [Vector3(0.45, 0.0, 0.2), 1.3, 0.55, -0.45, 0.0],
			[Vector3(-0.4, 0.0, 0.25), 1.5, 0.6, 0.4, 0.2], [Vector3(0.05, 0.0, -0.45), 1.1, 0.5, 0.0, -0.45]]:
		var spike := MeshInstance3D.new()
		spike.mesh = Fx.spike_mesh()
		spike.material_override = stone
		spike.position = piece[0]
		spike.basis = (Basis(Vector3.BACK, piece[3]) * Basis(Vector3.RIGHT, piece[4])) \
				.scaled_local(Vector3(piece[2], piece[1], piece[2]))
		root.add_child(spike)
	var heart := MeshInstance3D.new()
	heart.mesh = Fx.spike_mesh()
	heart.material_override = Fx.glow_material(Color(GLOW, 0.55))
	heart.position.y = 0.4
	heart.scale = Vector3(0.4, 1.4, 0.4)
	root.add_child(heart)
	return root


## It does not walk or fight, so no blade turns it.
func can_change_sides() -> bool:
	return false


## Built, not alive: it falls where it stands.
func _flies_off() -> bool:
	return false
