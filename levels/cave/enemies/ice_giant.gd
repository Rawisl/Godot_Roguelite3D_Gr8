extends "res://levels/cave/enemies/cave_enemy.gd"
## Two-headed ice giant. It slams the ground and the ice erupts round it when the commander is
## close, and one head breathes frost down a line, which slows, when it keeps away. Blows do not
## stop either; a stun does. At half health that head shatters: no more breath, and it comes
## on faster. While a cocoon or a rift is on the field it stands by it, and the source takes far
## less damage.

const BroodScript := preload("res://levels/cave/brood.gd")
const Fx := preload("res://levels/cave/enemies/cave_fx.gd")

## The commander this close draws it off its post.
const LEAVE_POST := 10.0
## How far from the source it stands.
const POST_DISTANCE := 3.2
const SLAM_RANGE := 3.6
const SLAM_RADIUS := 4.2
const SLAM_WARNING := 1.1
const SLAM_DAMAGE := 1.8
const SLAM_KNOCKBACK := 6.0
const SLAM_COOLDOWN := 6.0
## Quiet time after either skill, with only its swings, so one is over before the next is called.
const SKILL_GAP := 3.0
const SLAM_CLIP := &"melee/Melee_2H_Slam"
## Seconds into the slam clip at which the axe meets the ground.
const SLAM_CLIP_HIT := 0.95
const BREATH_REACH := 9.0
## Nearer than this it does not breathe: that is the slam's ground.
const BREATH_MIN := 4.0
## A short first wait, so it breathes while the commander is still far off.
const FIRST_SKILL := 0.4
const BREATH_WIDTH := 2.8
const BREATH_WARNING := 1.0
## Times the breath bites, BREATH_STEP apart.
const BREATH_BITES := 3
const BREATH_STEP := 0.35
const BREATH_DAMAGE := 0.4
const BREATH_SLOW := 0.45
const BREATH_SLOW_SECONDS := 1.5
const BREATH_COOLDOWN := 7.0
const SHATTER_SECONDS := 1.0
const ENRAGE_SPEED := 1.4
const ENRAGE_INTERVAL := 0.7

var broken := false

var _slam_left := 0.0
var _breath_left := 0.0
var _bites := 0
var _aim := Vector3.FORWARD
var _struck := false


func _ready() -> void:
	super()
	add_to_group(&"cave_warder")
	skill_cooldown = FIRST_SKILL


func _physics_process(delta: float) -> void:
	var scaled := delta * TimeManager.arena_scale_for(self)
	_slam_left = maxf(0.0, _slam_left - scaled)
	_breath_left = maxf(0.0, _breath_left - scaled)
	super(delta)
	# After the skill in hand, not in the middle of it.
	if not broken and not is_dead and skill == &"" and current_state != Enums.EnemyState.STAGGER \
			and health.hp <= health.max_hp * 0.5:
		_shatter()


func _shatter() -> void:
	broken = true
	var at: Vector3 = get_node(^"Model/Look").call(&"shatter_head", 0)
	var holder := get_parent()
	Fx.flash(holder, at, Fx.PALE, 4.0, 0.35)
	Fx.shards(holder, at, 22, 3.0, 0.55, 0.8)
	Fx.cloud(holder, at, 1.6, 18, 1.2, Fx.FROST)
	EventBus.screen_shake_requested.emit(0.3, &"cave_enemy")
	start_skill(&"shatter")
	play_anim(&"general/Hit_A", 0.8)


## The nearest cocoon or rift on the field, or null.
func _post() -> Node3D:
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
	if post == null or hero_within(LEAVE_POST) != null:
		return false
	change_state(Enums.EnemyState.ADVANCE)
	if flat_distance(post.global_position) > POST_DISTANCE:
		walk_to(post.global_position)
		keep_clip(data.anim_walk)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		keep_clip(&"general/Idle_A")
	return true


func _try_skill() -> void:
	var hero := hero_within(BREATH_REACH)
	if hero == null:
		return
	var distance := flat_distance(hero.global_position)
	if distance <= SLAM_RANGE and _slam_left <= 0.0:
		start_skill(&"slam")
		face(hero.global_position)
		_struck = false
		warn_circle(&"giant_slam", global_position, SLAM_RADIUS, SLAM_WARNING)
		play_anim(SLAM_CLIP, SLAM_CLIP_HIT / SLAM_WARNING)
		# Frost gathering overhead while the axe goes up.
		Fx.stream(get_parent(), global_position + Vector3.UP * 0.3, global_position + Vector3.UP * 4.2, 28.0,
				SLAM_WARNING * 0.6, 24, 0.55, Fx.FROST)
	elif not broken and distance >= BREATH_MIN and _breath_left <= 0.0:
		start_skill(&"breath")
		face(hero.global_position)
		_aim = _facing()
		_bites = 0
		warn_line(&"frost_breath", _aim, BREATH_REACH, BREATH_WIDTH, BREATH_WARNING)
		play_anim(&"general/Idle_B", 1.4)
		Fx.flash(get_parent(), _mouth(), Fx.FROST, 2.4, BREATH_WARNING)


## Where the breath comes from: the mouth of the head that breathes.
func _mouth() -> Vector3:
	var head: Vector3 = get_node(^"Model/Look").call(&"head_position", 0)
	return head + _facing() * 0.55 + Vector3.DOWN * 0.25


func _tick_skill(_delta: float) -> void:
	var model := get_node(^"Model") as Node3D
	match skill:
		&"slam":
			if not _struck and skill_time >= SLAM_WARNING:
				_struck = true
				_land_slam()
			model.rotation.x = -0.18 * (skill_time / SLAM_WARNING) if not _struck else 0.22
			if skill_time >= SLAM_WARNING + 0.8:
				model.rotation.x = 0.0
				_slam_left = SLAM_COOLDOWN
				end_skill(SKILL_GAP)
		&"breath":
			var done := BREATH_WARNING + BREATH_BITES * BREATH_STEP + 0.3
			# Draws the breath in, then throws its head forward with it.
			model.rotation.x = -0.2 * (skill_time / BREATH_WARNING) if skill_time < BREATH_WARNING else 0.2
			if _bites < BREATH_BITES and skill_time >= BREATH_WARNING + _bites * BREATH_STEP:
				if _bites == 0:
					_start_breath()
				_bites += 1
				_breathe()
			if skill_time >= done:
				model.rotation.x = 0.0
				_breath_left = BREATH_COOLDOWN
				end_skill(SKILL_GAP)
		&"shatter":
			if skill_time >= SHATTER_SECONDS:
				end_skill(1.5)


func _land_slam() -> void:
	var holder := get_parent()
	var front := global_position + _facing() * 1.6
	Fx.flash(holder, front + Vector3.UP * 0.6, Fx.PALE, 5.0, 0.25)
	Fx.cracks(holder, global_position, SLAM_RADIUS, 2.0)
	Fx.ring(holder, global_position, SLAM_RADIUS * 1.15, Fx.PALE, 0.45)
	Fx.ring(holder, global_position, SLAM_RADIUS * 0.75, Fx.FROST, 0.6, 0.6)
	# The ice runs outward: a low ring first, the tall one behind it.
	Fx.spikes(holder, global_position, SLAM_RADIUS * 0.45, 8, 1.1, 0.03)
	Fx.spikes(holder, global_position, SLAM_RADIUS * 0.85, 14, 1.9, 0.12)
	Fx.shards(holder, front + Vector3.UP * 0.4, 18, 3.6, 0.45, 0.75)
	Fx.cloud(holder, global_position + Vector3.UP * 0.3, SLAM_RADIUS * 0.7, 26, 1.5, Fx.FROST)
	EventBus.screen_shake_requested.emit(0.45, &"cave_enemy")
	strike_hero(global_position, SLAM_RADIUS, SLAM_DAMAGE, SLAM_KNOCKBACK)


func _start_breath() -> void:
	var holder := get_parent()
	var from := _mouth()
	var to := global_position + _aim * BREATH_REACH + Vector3.UP * 0.5
	var seconds := BREATH_BITES * BREATH_STEP
	Fx.stream(holder, from, to, 9.0, seconds, 60, 1.25, Fx.FROST)
	Fx.stream(holder, from, to, 4.0, seconds, 30, 0.6, Color(0.2, 0.6, 1.0))


## One bite of the breath: the ice it leaves creeps further out, and the commander in it is hurt.
func _breathe() -> void:
	var holder := get_parent()
	var along := global_position + _aim * BREATH_REACH * (_bites - 0.4) / BREATH_BITES
	Fx.spikes(holder, along, BREATH_WIDTH * 0.45, 6, 0.9, 0.08, 0.7)
	Fx.cracks(holder, along, BREATH_WIDTH * 0.75)
	Fx.shards(holder, along + Vector3.UP * 0.5, 6, 1.4, 0.3, 0.45)
	var hero := _get_valid_commander()
	if hero == null:
		return
	var to := hero.global_position - global_position
	to.y = 0.0
	var ahead := to.dot(_aim)
	if ahead < 0.0 or ahead > BREATH_REACH or (to - _aim * ahead).length() > BREATH_WIDTH * 0.5 + 0.4:
		return
	if strike_hero(hero.global_position, 0.5, BREATH_DAMAGE, 0.0):
		slow_hero(BREATH_SLOW, BREATH_SLOW_SECONDS)


func is_steady() -> bool:
	return skill != &""


## Stunned out of a skill, it has spent it: the other does not follow at once.
func _on_skill_cancelled() -> void:
	if skill == &"slam":
		_slam_left = SLAM_COOLDOWN
	elif skill == &"breath":
		_breath_left = BREATH_COOLDOWN
	(get_node(^"Model") as Node3D).rotation.x = 0.0


func _move_speed() -> float:
	return super() * (ENRAGE_SPEED if broken else 1.0)


func _get_attack_interval() -> float:
	return super() * (ENRAGE_INTERVAL if broken else 1.0)
