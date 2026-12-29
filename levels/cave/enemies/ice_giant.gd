extends "res://levels/cave/enemies/cave_enemy.gd"
## Two-headed ice giant. It slams the ground and the ice erupts round it when the commander is
## close, and one head breathes frost down a line, which slows, when it keeps away. Blows do not
## stop either; a stun does. At half health that head shatters: no more breath, and it comes
## on faster. While a cocoon or a rift is on the field it stands by it, and the source takes far
## less damage. An elite with both its heads slams and sweeps the breath over a fan at once, and the head it loses
## freezes over where it falls and blows up.

const BroodScript := preload("res://levels/cave/brood.gd")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const HeadBomb := preload("res://levels/cave/enemies/head_bomb.gd")

const SWEEP := &"both_heads"
## Parts the fan is swept in.
const SWEEP_STEPS := 7
## Seconds after the slam lands at which it straightens up.
const SWEEP_RISE := 0.2

const SLAM_CLIP := &"melee/Melee_2H_Slam"
## Seconds into the slam clip at which the axe meets the ground.
const SLAM_CLIP_HIT := 0.95
## Game seconds between two looks round for a cocoon or a rift to stand by.
const POST_LOOK := 0.5

var broken := false

var _slam_left := 0.0
var _breath_left := 0.0
var _sweep_left := 0.0
var _swept := {}
var _bites := 0
var _aim := Vector3.FORWARD
var _struck := false
var _stood_by: Node3D
var _post_read := -INF


static var _giant_data_defaults: IceGiantData

## This unit's numbers, from its data (IceGiantData). The defaults when the data is of another kind,
## as in a preview or a test.
func _giant_data() -> IceGiantData:
	if data is IceGiantData:
		return data as IceGiantData
	if _giant_data_defaults == null:
		_giant_data_defaults = IceGiantData.new()
	return _giant_data_defaults


func _ready() -> void:
	super()
	add_to_group(&"cave_warder")
	skill_cooldown = _giant_data().first_skill


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	_slam_left = maxf(0.0, _slam_left - scaled)
	_breath_left = maxf(0.0, _breath_left - scaled)
	_sweep_left = maxf(0.0, _sweep_left - scaled)
	super(delta)
	# After the skill in hand, not in the middle of it.
	if not broken and not is_dead and skill == &"" and current_state != Enums.EnemyState.STAGGER \
			and health.hp <= health.max_hp * _giant_data().shatter_at_hp:
		_shatter()


func _shatter() -> void:
	broken = true
	if has_elite_skill():
		_drop_head()
	var at: Vector3 = get_node(^"Model/Look").call(&"shatter_head", 0)
	var holder := get_parent()
	Fx.flash(holder, at, Fx.PALE, 4.0, 0.35)
	Fx.shards(holder, at, 22, 3.0, 0.55, 0.8)
	Fx.cloud(holder, at, 1.6, 18, 1.2, Fx.FROST)
	EventBus.screen_shake_requested.emit(0.3, &"cave_enemy")
	start_skill(&"shatter")
	play_anim(&"general/Hit_A", 0.8)


## The head falls to the side the commander is on, so it has to be dealt with or run from.
func _drop_head() -> void:
	var look := get_node(^"Model/Look")
	var side := _facing().cross(Vector3.UP).normalized()
	var hero := _get_valid_commander()
	if hero != null and side.dot(hero.global_position - global_position) < 0.0:
		side = -side
	var spot := global_position + side * _giant_data().head_throw
	if _has_navmesh():
		spot = NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), spot)
	spot.y = global_position.y
	var bomb := HeadBomb.new()
	bomb.setup(self, _giant_data(), look.call(&"head_position", 0), spot, look.call(&"copy_head", 0),
			maxi(1, roundi(hit_damage() * _giant_data().head_damage)), skill_size_mult())
	get_parent().add_child(bomb)


## The nearest cocoon or rift on the field, or null.
func _post() -> Node3D:
	if is_ally:
		return null
	var since := TimeManager.game_time - _post_read
	# A freed post compares equal to null, so its type is asked.
	var lost := typeof(_stood_by) == TYPE_OBJECT and not _is_standing(_stood_by)
	if since < 0.0 or since >= POST_LOOK or lost:
		_post_read = TimeManager.game_time
		_stood_by = _find_post()
	return _stood_by


func _is_standing(post: Variant) -> bool:
	return is_instance_valid(post) and not post.is_dead


func _find_post() -> Node3D:
	var nearest: Node3D = null
	var best := INF
	for node in get_tree().get_nodes_in_group(&"enemy"):
		if node.get_script() != BroodScript or node.is_dead:
			continue
		var distance := flat_distance(node.global_position)
		if distance < best:
			best = distance
			nearest = node
	return nearest


func _hold_ground(_delta: float) -> bool:
	var post := _post()
	if post == null or hero_within(_giant_data().leave_post) != null:
		return false
	change_state(Enums.EnemyState.ADVANCE)
	if flat_distance(post.global_position) > _giant_data().post_distance:
		walk_to(post.global_position)
		keep_clip(data.anim_walk)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		keep_clip(&"general/Idle_A")
	return true


func _try_skill() -> void:
	var hero := hero_within(_giant_data().breath_reach)
	if hero == null:
		return
	var distance := flat_distance(hero.global_position)
	if not broken and _sweep_left <= 0.0 and distance <= _giant_data().sweep_range and may_use_elite_skill(SWEEP, 0.0):
		_start_sweep(hero)
	elif distance <= _giant_data().slam_range and _slam_left <= 0.0:
		start_skill(&"slam")
		face(hero.global_position)
		_struck = false
		warn_circle(&"giant_slam", global_position, sized(_giant_data().slam_radius), _giant_data().slam_warning)
		play_anim(SLAM_CLIP, SLAM_CLIP_HIT / _giant_data().slam_warning)
		# Frost gathering overhead while the axe goes up.
		Fx.stream(get_parent(), global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 4.2, 28.0,
				_giant_data().slam_warning * 0.6, 24, 0.55, Fx.FROST)
	elif not broken and distance >= _giant_data().breath_min and _breath_left <= 0.0:
		start_skill(&"breath")
		face(hero.global_position)
		_aim = _facing()
		_bites = 0
		warn_line(&"frost_breath", _aim, _giant_data().breath_reach, sized(_giant_data().breath_width),
				_giant_data().breath_warning)
		play_anim(&"general/Idle_B", 1.4)
		Fx.flash(get_parent(), _mouth(), Fx.FROST, 2.4, _giant_data().breath_warning)


func _start_sweep(hero: Node3D) -> void:
	start_elite_skill(SWEEP)
	face(hero.global_position)
	_aim = _facing()
	_struck = false
	_bites = 0
	_swept.clear()
	var warning := _giant_data().sweep_warning
	warn_circle(&"giant_slam", global_position, sized(_giant_data().slam_radius), warning)
	warn_cone(&"frost_breath", _aim, sized(_giant_data().sweep_reach), _giant_data().sweep_arc_deg, warning)
	play_anim(SLAM_CLIP, SLAM_CLIP_HIT / warning)
	Fx.flash(get_parent(), _mouth(), Fx.FROST, 2.8, warning)
	Fx.stream(get_parent(), global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 4.2, 28.0,
			warning * 0.6, 24, 0.55, Fx.FROST)


func _tick_sweep(model: Node3D) -> void:
	var warning := _giant_data().sweep_warning
	if not _struck:
		model.rotation.x = -0.18 * (skill_time / warning)
		if skill_time >= warning:
			_struck = true
			_warnings.clear()
			_land_slam()
	elif skill_time >= warning + SWEEP_RISE:
		# Up from the slam, it turns with the breath.
		var part := clampf((skill_time - warning) / _giant_data().sweep_seconds, 0.0, 1.0)
		keep_clip(&"general/Idle_A")
		model.rotation.x = 0.2
		model.rotation.y = deg_to_rad(_giant_data().sweep_arc_deg) * 0.35 * (0.5 - part)
	if _struck and _bites < SWEEP_STEPS and skill_time >= warning + _giant_data().sweep_seconds * _bites / SWEEP_STEPS:
		_sweep_part(_bites)
		_bites += 1
	if skill_time >= warning + _giant_data().sweep_seconds + 0.6:
		model.rotation = Vector3.ZERO
		_rest_after_sweep()
		end_skill(_giant_data().skill_gap)


## One slice of the fan, from its left to its right.
func _sweep_part(part: int) -> void:
	var holder := get_parent()
	var arc := deg_to_rad(_giant_data().sweep_arc_deg)
	var slice := arc / SWEEP_STEPS
	var way := _aim.rotated(Vector3.UP, arc * 0.5 - slice * (part + 0.5))
	var reach := sized(_giant_data().sweep_reach)
	Fx.stream(holder, _mouth(), _blow_from + way * reach + Vector3.UP * 0.4, 7.0, 0.16, 18, 1.2, Fx.FROST)
	for step in 3:
		Fx.spikes(holder, _blow_from + way * reach * (0.5 + 0.22 * step), 0.7, 4, 1.0, 0.03 * step, 0.6)
	for foe in foes():
		var offset := foe.global_position - _blow_from
		if _swept.has(foe) or not in_cone(offset, way, reach, rad_to_deg(slice) + 4.0):
			continue
		_swept[foe] = true
		if hurt_commander(foe, roundi(hit_damage() * _giant_data().sweep_damage), data.damage_type, self, 0.0, offset):
			slow_commander(foe, _giant_data().breath_slow, _giant_data().breath_slow_seconds, self)


## It stands for a slam and a breath: neither follows at once.
func _rest_after_sweep() -> void:
	_sweep_left = _giant_data().sweep_cooldown
	_slam_left = _giant_data().slam_cooldown
	_breath_left = _giant_data().breath_cooldown


## Where the breath comes from: the mouth of the head that breathes.
func _mouth() -> Vector3:
	var head: Vector3 = get_node(^"Model/Look").call(&"head_position", 0)
	return head + _facing() * 0.55 + Vector3.DOWN * 0.25


func _tick_skill(_delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	match skill:
		SWEEP:
			_tick_sweep(model)
		&"slam":
			if not _struck and skill_time >= _giant_data().slam_warning:
				_struck = true
				_land_slam()
			model.rotation.x = -0.18 * (skill_time / _giant_data().slam_warning) if not _struck else 0.22
			if skill_time >= _giant_data().slam_warning + 0.8:
				model.rotation.x = 0.0
				_slam_left = _giant_data().slam_cooldown
				end_skill(_giant_data().skill_gap)
		&"breath":
			var done := _giant_data().breath_warning + _giant_data().breath_bites * _giant_data().breath_step + 0.3
			# Draws the breath in, then throws its head forward with it.
			var warning := _giant_data().breath_warning
			model.rotation.x = -0.2 * (skill_time / warning) if skill_time < warning else 0.2
			if _bites < _giant_data().breath_bites and skill_time >= warning + _bites * _giant_data().breath_step:
				if _bites == 0:
					_start_breath()
				_bites += 1
				_breathe()
			if skill_time >= done:
				model.rotation.x = 0.0
				_breath_left = _giant_data().breath_cooldown
				end_skill(_giant_data().skill_gap)
		&"shatter":
			if skill_time >= _giant_data().shatter_seconds:
				end_skill(1.5)


func _land_slam() -> void:
	var holder := get_parent()
	var radius := sized(_giant_data().slam_radius)
	var front := global_position + _facing() * 1.6
	Fx.flash(holder, front + Vector3.UP * 0.6, Fx.PALE, 5.0, 0.25)
	Fx.cracks(holder, global_position, radius, 2.0)
	Fx.ring(holder, global_position, radius * 1.15, Fx.PALE, 0.45)
	Fx.ring(holder, global_position, radius * 0.75, Fx.FROST, 0.6, 0.6)
	# The ice runs outward: a low ring first, the tall one behind it.
	Fx.spikes(holder, global_position, radius * 0.45, 8, 1.1, 0.03)
	Fx.spikes(holder, global_position, radius * 0.85, 14, 1.9, 0.12)
	Fx.shards(holder, front + Vector3.UP * 0.4, 18, 3.6, 0.45, 0.75)
	Fx.cloud(holder, global_position + Vector3.UP * 0.3, radius * 0.7, 26, 1.5, Fx.FROST)
	EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")
	strike_hero(global_position, radius, _giant_data().slam_damage,
			_giant_data().slam_knockback)


func _start_breath() -> void:
	var holder := get_parent()
	var from := _mouth()
	var to := global_position + _aim * _giant_data().breath_reach + Vector3.UP * 0.5
	var seconds := _giant_data().breath_bites * _giant_data().breath_step
	Fx.stream(holder, from, to, 9.0, seconds, 60, 1.25, Fx.FROST)
	Fx.stream(holder, from, to, 4.0, seconds, 30, 0.6, Color(0.2, 0.6, 1.0))


## One bite of the breath: the ice it leaves creeps further out, and the commander in it is hurt.
func _breathe() -> void:
	var holder := get_parent()
	var width := sized(_giant_data().breath_width)
	var along := global_position + _aim * _giant_data().breath_reach * (_bites - 0.4) / _giant_data().breath_bites
	Fx.spikes(holder, along, width * 0.45, 6, 0.9, 0.08, 0.7)
	Fx.cracks(holder, along, width * 0.75)
	Fx.shards(holder, along + Vector3.UP * 0.5, 6, 1.4, 0.3, 0.45)
	var hero := _get_valid_commander()
	if hero == null:
		return
	var to := hero.global_position - global_position
	to.y = 0.0
	var ahead := to.dot(_aim)
	var aside := (to - _aim * ahead).length()
	if ahead < 0.0 or ahead > _giant_data().breath_reach or aside > width * 0.5 + 0.4:
		return
	if strike_hero(hero.global_position, 0.5, _giant_data().breath_damage, 0.0):
		slow_hero(_giant_data().breath_slow, _giant_data().breath_slow_seconds)


func is_steady() -> bool:
	return skill != &""


## Stunned out of a skill, it has spent it: the other does not follow at once.
func _on_skill_cancelled() -> void:
	if skill == &"slam":
		_slam_left = _giant_data().slam_cooldown
	elif skill == &"breath":
		_breath_left = _giant_data().breath_cooldown
	elif skill == SWEEP:
		_rest_after_sweep()
	(get_node(^"Model") as Node3D).rotation = Vector3.ZERO


func _move_speed() -> float:
	return super() * (_giant_data().enrage_speed if broken else 1.0)


func _get_attack_interval() -> float:
	return super() * (_giant_data().enrage_interval if broken else 1.0)
