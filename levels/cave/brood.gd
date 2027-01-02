extends Enemy
## One source of the wave on the underground map. A cocoon drops from the roof and hangs soft for a
## few seconds: burst it and its share of the wave never comes. Left alone it splits into a rift on
## the rock, far tougher, that lets the share out one unit at a time (brood_director.gd) until it is
## closed or has nothing left. It is an Enemy, so weapons, skills, damage numbers, health bars and
## rewards reach it like any unit; it never moves or strikes, only the cocoon blocks the way, and the towers leave it to the player.

signal hatched

enum Stage { FALLING, COCOON, RIFT }

const Kit := preload("res://levels/cave/cave_kit.gd")
const PORTAL := preload("res://levels/cave/cave_portal.gdshader")
const SHAFT := preload("res://levels/cave/cave_shaft.gdshader")
const FALL_FROM := 19.0
const SHELL := Color(0.286, 0.322, 0.38)
const ICE := Color(0.56, 0.74, 0.86)
const ICE_TIP := Color(0.55, 0.92, 1.0)
## Heard, not told: the cocoon thuds down (and shakes the screen when the commander is near), then
## cracks every CRACK_EVERY seconds while it hangs, from where it is, so the player turns to it.
const LAND_SOUND := preload("res://audio/sfx/skills/ice_crumble.ogg")
const CRACK_SOUND := preload("res://audio/sfx/skills/mirror_crack.ogg")
const CRACK_EVERY := 5.0
const SHAKE_WITHIN := 16.0
## Where it will land, marked on the rock while it falls.
const CIRCLE := preload("res://levels/arena/spawn_circle/spawn_circle.tscn")
const MARK_RADIUS := 2.6
## For one made without data: the copy on a player's machine (co-op).
const DEFAULT_DATA := preload("res://levels/cave/brood_data.tres")

var stage := Stage.FALLING
## The units this source still holds.
var share: Array[PackedScene] = []
## Enemy scene -> its gold, for what closing the source early pays.
var gold_of: Dictionary = {}
## Game seconds toward the next unit; the director's.
var spawn_clock := 0.0
## Seconds it hangs before it splits; the director staggers a wave's cocoons.
var cocoon_seconds := 0.0

var _clock := 0.0
var _cocoon: Node3D
var _count: Label3D
var _ward: MeshInstance3D
var _mark: SpawnCircle
## Cracks it has sounded since it landed.
var _cracks := 0
## A player's copy has heard from the server at least once.
var _told := false


static var _brood_data_defaults: CaveBroodData

## This unit's numbers, from its data (CaveBroodData). The defaults when the data is of another kind,
## as in a preview or a test.
func _brood_data() -> CaveBroodData:
	if data is CaveBroodData:
		return data as CaveBroodData
	if _brood_data_defaults == null:
		_brood_data_defaults = CaveBroodData.new()
	return _brood_data_defaults


func _ready() -> void:
	# The director hands it a copy of its own; without one it would pay nothing and half of Enemy's setup would not run.
	if data == null:
		data = DEFAULT_DATA.duplicate()
	super()
	spawn_grace = true
	if cocoon_seconds <= 0.0:
		cocoon_seconds = _brood_data().cocoon_seconds
	_cocoon = _make_cocoon()
	_cocoon.position.y = FALL_FROM
	$Model.add_child(_cocoon)
	_count = Label3D.new()
	_count.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_count.no_depth_test = true
	_count.font_size = 96
	_count.outline_size = 24
	_count.pixel_size = 0.012
	_count.modulate = Color(1.0, 0.85, 0.4)
	_count.position.y = 4.0
	_count.visible = false
	add_child(_count)
	# A copy marks the spot only once the server says it is still falling.
	if not CoopMode.is_client():
		_mark_spot()


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	delta *= TimeManager.arena_scale_for(self)
	_tick_status(delta)
	_clock += delta
	_show_ward()
	if stage == Stage.FALLING and _clock >= _brood_data().fall_seconds:
		stage = Stage.COCOON
		spawn_grace = false
		_clock = 0.0
		_hang()
		_land_cue()
	_animate()
	if stage == Stage.COCOON and _clock >= cocoon_seconds:
		_hatch()


## What the cocoon shows and sounds at this moment of its clock; decides nothing.
func _animate() -> void:
	if stage == Stage.FALLING:
		var fallen := clampf(_clock / _brood_data().fall_seconds, 0.0, 1.0)
		_cocoon.position.y = FALL_FROM * (1.0 - fallen * fallen)
	elif stage == Stage.COCOON:
		_count.text = str(maxi(ceili(cocoon_seconds - _clock), 0))
		var cracks := floori(_clock / CRACK_EVERY)
		if cracks > _cracks:
			_cracks = cracks
			_play(CRACK_SOUND, -4.0, randf_range(0.85, 1.1))
		# The heart beats faster as the shell gives.
		var urgency := clampf(_clock / cocoon_seconds, 0.0, 1.0)
		_cocoon.scale = Vector3.ONE * (1.0 + 0.07 * urgency * absf(sin(_clock * (2.0 + urgency * 7.0))))


## The cocoon hangs on the floor with its number over it.
func _hang() -> void:
	_cocoon.position.y = 0.0
	_count.visible = true
	_lift_mark()
	_cracks = floori(_clock / CRACK_EVERY)


func _mark_spot() -> void:
	_mark = CIRCLE.instantiate() as SpawnCircle
	_mark.radius = MARK_RADIUS
	# It is not the cocoon's body: a blow does not flash it.
	_mark.add_to_group(HitReactionManager.NO_FLASH_GROUP)
	add_child(_mark)
	_mark.warn(true)


func _lift_mark() -> void:
	if _mark == null:
		return
	var mark := _mark
	_mark = null
	mark.warn(false)
	var gone := mark.create_tween()
	gone.tween_interval(mark.fade_time)
	gone.tween_callback(mark.queue_free)


## The cocoon meets the floor: a thud from where it fell, and the screen shakes when it is close.
func _land_cue() -> void:
	_play(LAND_SOUND, 0.0, randf_range(0.8, 0.95))
	# A shake asked for on the co-op server reaches the whole room, near or not: each machine judges its own.
	if CoopMode.is_server():
		return
	var hero := get_tree().get_first_node_in_group(&"commander") as Node3D
	if hero != null and hero.global_position.distance_to(global_position) <= SHAKE_WITHIN:
		EventBus.screen_shake_requested.emit(0.25, &"cave_enemy")


## One sound from the cocoon itself, so it is heard from its side of the screen.
func _play(stream: AudioStream, db: float, pitch: float) -> void:
	var voice := AudioStreamPlayer3D.new()
	voice.stream = stream
	voice.bus = &"SFX"
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.unit_size = 14.0
	voice.max_distance = 60.0
	add_child(voice)
	voice.position = Vector3.UP * 1.5
	voice.finished.connect(voice.queue_free)
	voice.play()


func is_warded() -> bool:
	for node in get_tree().get_nodes_in_group(&"cave_warder"):
		var warder := node as Enemy
		if warder != null and not warder.is_dead \
				and warder.global_position.distance_to(global_position) <= _brood_data().ward_radius:
			return true
	return false


func get_taken_mult(info: DamageInfo = null) -> float:
	return super(info) * (_brood_data().ward_taken_mult if is_warded() else 1.0)


## A pale dome over the source while a warder shields it.
func _show_ward() -> void:
	var warded := stage != Stage.FALLING and is_warded()
	if _ward == null:
		if not warded:
			return
		var dome := SphereMesh.new()
		dome.radius = 2.4
		dome.height = 4.8
		dome.radial_segments = 16
		dome.rings = 8
		var glass := StandardMaterial3D.new()
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(0.5, 0.85, 1.0, 0.18)
		_ward = MeshInstance3D.new()
		_ward.mesh = dome
		_ward.material_override = glass
		_ward.position.y = 1.4
		add_child(_ward)
	_ward.visible = warded


func _hatch() -> void:
	stage = Stage.RIFT
	var hurt := float(health.hp) / float(health.max_hp)
	health.max_hp = roundi(health.max_hp * _brood_data().rift_hp_factor)
	health.hp = maxi(roundi(health.max_hp * hurt), 1)
	health.hp_changed.emit(health.hp, health.max_hp)
	_open_rift()
	hatched.emit()


func _open_rift() -> void:
	_count.visible = false
	_lift_mark()
	_cocoon.queue_free()
	# Split open, it no longer stands in the way: a unit inside it could not be reached. Its shapes
	# stay, so blows and shots still land on it.
	for node in get_tree().get_nodes_in_group(&"commander"):
		if node is PhysicsBody3D:
			(node as PhysicsBody3D).add_collision_exception_with(self)
	$Model.add_child(_make_rift())


## A crooked spike of ice out of the rim at angle turn: up and out, then hooked back over the mouth.
func _ice_fang(kit: Kit, turn: float, height: float, ice: Material, tip: Material) -> void:
	var out := Vector3(cos(turn), 0.0, sin(turn))
	var foot := out * 2.1
	var knee := out * 2.55 + Vector3.UP * height * 0.55
	var neck := out * 2.25 + Vector3.UP * height * 0.92
	var point := out * 1.5 + Vector3.UP * height
	kit.rod(foot, knee, 0.36, 0.22, ice)
	kit.rod(knee, neck, 0.22, 0.12, ice)
	kit.rod(neck, point, 0.12, 0.01, tip)


## A rift that has let everything out falls in on itself: gone, with nothing paid.
func collapse() -> void:
	if is_dead:
		return
	is_dead = true
	remove_from_group(&"enemy")
	_shut()
	_emit_died_without_reward()


func _on_died() -> void:
	if is_dead:
		return
	data.gold_reward = _gold_held()
	share.clear()
	super()
	_shut()


## What closing it now pays: the gold of the units it still holds.
func _gold_held() -> int:
	var gold := 0
	for scene in share:
		gold += int(gold_of.get(scene, 0))
	return gold


func _shut() -> void:
	collision_layer = 0
	_lift_mark()
	if _ward != null:
		_ward.visible = false
	$CollisionShape3D.set_deferred("disabled", true)
	$HurtBox.collision_layer = 0
	_count.visible = false
	var fade := create_tween()
	fade.tween_property($Model, "scale", Vector3(1.0, 0.02, 1.0), 0.4)
	fade.tween_callback(queue_free)


#region Co-op
## Its stage and clock, how long it hangs, its full HP and what closing it now pays.
func pack() -> Array:
	return [stage, floori(_clock), cocoon_seconds, health.max_hp, _gold_held()]


func follow(state: Array) -> void:
	var is_first := not _told
	_told = true
	cocoon_seconds = state[2]
	var most: int = state[3]
	if most > 0 and most != health.max_hp:
		health.restore_state(roundf(float(health.hp) / health.max_hp * most), most, 0.0)
	data.gold_reward = state[4]
	var said: int = state[0]
	# A stage it has left never comes back.
	if said < stage:
		return
	if said == stage:
		# The server speaks as a second turns over: a machine in step is left alone, one off is pulled back.
		_clock = clampf(_clock, state[1], state[1] + 1.0)
		if is_first and stage == Stage.FALLING:
			_mark_spot()
	else:
		stage = said as Stage
		_clock = state[1]
		if stage == Stage.COCOON:
			_hang()
			# Whoever came in after it landed does not hear it land.
			if not is_first:
				_land_cue()
		else:
			_open_rift()
	_animate()


## The copy's own clock between two words of the server; only the server moves it on to the next stage.
func roll_along(delta: float) -> void:
	if is_dead or not _told:
		return
	_clock += delta
	_show_ward()
	_animate()


func fall_here() -> void:
	_shut()


## One that falls in on itself flattens first (_shut); the base would free it at once, having no clip to fall by.
func _play_death_anim() -> void:
	if killer_source != &"OTHER":
		super()
#endregion


func is_hidden_from_towers() -> bool:
	return true


func can_be_targeted() -> bool:
	return not is_dead and stage != Stage.FALLING


# It is rooted: nothing moves it, and the wave's own tidying leaves it where it is.

func apply_knockback(_force_vector: Vector3) -> void:
	pass


func apply_displacement(_direction: Vector3, _distance: float) -> void:
	pass


func apply_stun(_duration: float) -> bool:
	return false


func can_be_culled() -> bool:
	return false


func units_held() -> int:
	return share.size()


## With the boss of the wave gone the rift falls in, and what it held goes with it.
func go_with_boss() -> bool:
	if is_dead:
		return false
	collapse()
	return true


func can_be_recycled() -> bool:
	return false


func mark_straggler() -> void:
	pass


func enter_frenzy() -> void:
	pass


## Quaternius's egg, swollen and veined, caught in webbing, the thread it came down on still on it.
func _make_cocoon() -> Node3D:
	var kit := Kit.new()
	# The egg is 0.36 wide and 0.47 tall.
	kit.extra("egg", Vector3.ZERO, 6.3, randf() * TAU, kit, kit.toon(SHELL, 0.55))
	var vein: Material = kit.shine(Kit.MAGENTA, 2.0)
	for i in 5:
		var turn := TAU * i / 5.0 + randf()
		var last := Vector3.UP * 2.94
		for step in range(1, 7):
			var up := 1.0 - step / 7.0
			var wide := 1.16 * pow(sin(PI * up), 0.7) * (1.08 - 0.16 * up)
			var bent := turn + randf_range(-0.22, 0.22)
			var next := Vector3(cos(bent) * wide, 2.96 * up, sin(bent) * wide)
			kit.rod(last, next, 0.055, 0.045, vein)
			last = next
	var silk: Material = kit.toon(Color(0.62, 0.719, 0.85), 0.4)
	for i in 5:
		var turn := TAU * i / 5.0 + 0.6
		var out := Vector3(cos(turn), 0.0, sin(turn))
		kit.extra("cobweb", out * 1.25, randf_range(1.5, 2.0), PI / 2.0 - turn, kit, silk)
		kit.rod(out * 0.9 + Vector3.UP * 1.1, out * 2.1, 0.035, 0.02, silk)
	kit.rod(Vector3.UP * 2.85, Vector3.UP * 5.4, 0.09, 0.015, silk)
	return kit


## The split shell's mouth: the swirl on the rock, fangs of ice broken up around it, shards of the egg.
func _make_rift() -> Node3D:
	var kit := Kit.new()
	var mouth := QuadMesh.new()
	mouth.size = Vector2(4.6, 4.6)
	var swirl := ShaderMaterial.new()
	swirl.shader = PORTAL
	# The swirl and the shaft are light, not stone: an older wave's outline goes round the fangs only.
	kit.add(mouth, swirl, Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.0, 0.06, 0.0))) \
			.set_meta(UnitMarkers.NO_OUTLINE_META, true)
	var ice: Material = kit.toon(ICE, 0.45)
	var tip: Material = kit.shine(ICE_TIP, 1.3)
	for i in 5:
		var turn := TAU * i / 5.0 + 0.3
		_ice_fang(kit, turn + randf_range(-0.18, 0.18), randf_range(2.1, 3.0), ice, tip)
		# A short splinter between two fangs.
		var between := turn + PI / 5.0
		var foot := Vector3(cos(between), 0.0, sin(between)) * 2.0
		kit.rod(foot, foot * 1.18 + Vector3.UP * randf_range(0.6, 1.1), 0.2, 0.01, ice)
	var husk: Material = kit.toon(SHELL.darkened(0.25), 0.35)
	for i in 4:
		var turn := TAU * i / 4.0 + 1.1
		var shard := kit.extra("egg", Vector3(cos(turn), 0.0, sin(turn)) * 2.7, randf_range(1.6, 2.6), turn, kit, husk)
		shard.rotate_object_local(Vector3.RIGHT, randf_range(1.1, 1.9))
		shard.position.y = 0.15
	var column := CylinderMesh.new()
	column.top_radius = 1.6
	column.bottom_radius = 2.2
	column.height = 12.0
	column.radial_segments = 20
	column.rings = 5
	column.cap_top = false
	column.cap_bottom = false
	var surface := SurfaceTool.new()
	surface.append_from(column, 0, Transform3D(Basis(), Vector3(0.0, column.height * 0.5, 0.0)))
	var light := ShaderMaterial.new()
	light.shader = SHAFT
	light.set_shader_parameter(&"light", Kit.MAGENTA)
	light.set_shader_parameter(&"strength", 0.14)
	kit.add(surface.commit(), light, Transform3D(Basis(), Vector3.DOWN * 2.0)).set_meta(UnitMarkers.NO_OUTLINE_META, true)
	return kit


## It does not walk or fight, so no blade turns it.
func can_change_sides() -> bool:
	return false


## Built, not alive: it falls where it stands.
func _flies_off() -> bool:
	return false
