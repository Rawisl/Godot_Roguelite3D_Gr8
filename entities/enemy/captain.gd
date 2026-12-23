extends SkillEnemy
## The Captain. Beside its blade and the blast as it dies it throws fire bombs at a commander out of
## reach; an elite throws a cluster bomb every other time.

const ThrownBomb := preload("res://entities/enemy/skills/thrown_bomb.gd")
const Fx := preload("res://art/vfx/enemy_move_fx.gd")
const BLAST_LOOK := preload("res://art/materials/enemy_blast.tres")
const THROW_CLIP := &"general/Throw"
## Seconds into the throw when the bomb leaves the hand, and the height of the hand.
const RELEASE_TIME := 0.6
const HAND_HEIGHT := 1.4

var _target := Vector3.ZERO
var _thrown := false
var _throws := 0


## The blast as it dies runs out over all it hits.
func detonate() -> Array[Node3D]:
	if data != null and data.skill != null and is_inside_tree():
		Fx.ring(get_parent(), global_position, get_explode_radius(), BLAST_LOOK, 0.12, has_elite_skill())
	return super()


func _try_skill() -> void:
	if not has_skill():
		return
	var numbers := data.skill as CaptainSkillData
	var hero := hero_within(numbers.cast_range)
	if hero == null or flat_distance(hero.global_position) < numbers.min_range:
		return
	start_skill(&"throw")
	_thrown = false
	face(hero.global_position)
	act(THROW_CLIP, RELEASE_TIME, RELEASE_TIME)


func _tick_skill(_delta: float) -> void:
	var numbers := data.skill as CaptainSkillData
	if not _thrown:
		if skill_time < RELEASE_TIME:
			return
		_release()
	if skill_time >= RELEASE_TIME + numbers.recover and is_clip_done():
		end_skill(numbers.cooldown)


## Looses the bomb at where the commander stands now; from here on it is on its own.
func _release() -> void:
	_thrown = true
	follow_through()
	_sound_attack(&"bomb_throw")
	var hero := _get_valid_commander()
	if hero == null:
		return
	var numbers := data.skill as CaptainSkillData
	_target = hero.global_position
	face(_target)
	var cluster := has_elite_skill() and _throws % 2 == 1
	_throws += 1
	var bomb := ThrownBomb.new()
	bomb.setup(self, global_position + Vector3.UP * HAND_HEIGHT, _target, numbers.throw_time,
			numbers.cluster_bomb_radius if cluster else sized(numbers.bomb_radius),
			roundi(hit_damage() * numbers.bomb_damage))
	bomb.damage_type = data.damage_type
	if cluster:
		bomb.cluster_points = _cluster_points(_target)
		bomb.cluster_radius = numbers.cluster_radius
		bomb.cluster_delay = numbers.cluster_delay
		bomb.cluster_ripple = numbers.cluster_ripple
		bomb.cluster_damage = roundi(hit_damage() * numbers.cluster_damage)
		bomb.cluster_max_hits = numbers.cluster_max_hits
	else:
		bomb.fire_seconds = numbers.fire_seconds
		bomb.fire_tick = numbers.fire_tick
		bomb.fire_damage = maxi(1, roundi(hit_damage() * numbers.fire_damage))
	get_parent().add_child(bomb)


## Spots spread evenly round centre, kept on the floor.
func _cluster_points(centre: Vector3) -> Array[Vector3]:
	var numbers := data.skill as CaptainSkillData
	var points: Array[Vector3] = []
	for i in numbers.cluster_count:
		var point := centre + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / numbers.cluster_count) \
				* numbers.cluster_spread
		if _has_navmesh():
			var floor_at := NavigationServer3D.map_get_closest_point(nav.get_navigation_map(), point)
			point = Vector3(floor_at.x, centre.y, floor_at.z)
		points.append(point)
	return points
