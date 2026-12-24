class_name CoopPuppet
extends Node
## Runs a client's copy of a unit that lives on the server: a real Enemy scene whose own thinking is
## off. Its place, clip and HP come from the server's snapshots, shown a little late. A hit of the local
## commander is sent on, and shown at once with the damage it is expected to do. Only the server kills.

## Seconds after a hit during which snapshots, which are older, may not raise the HP again.
const HOLD_HP := 0.5
const CLIP_BLEND := 0.1
## A clip this far from where the server has it, as a share of its length, is moved there.
const PHASE_SLACK := 0.2

var id := 0
var enemy: Enemy
var link: Node
var _clips: PackedStringArray = []
var _hold_left := 0.0
var _taunt_left := 0.0


func setup(p_enemy: Enemy, p_id: int, p_link: Node) -> void:
	enemy = p_enemy
	id = p_id
	link = p_link
	name = "CoopPuppet"
	enemy.add_child(self)
	enemy.net_link = self
	enemy.set_physics_process(false)
	enemy.spawn_grace = false
	enemy.is_in_spawn_zone = false
	enemy.current_state = Enums.EnemyState.ADVANCE
	enemy.nav.avoidance_enabled = false
	# A hit shown early never empties the bar: the death comes from the server.
	enemy.health.min_hp = 1
	_clips = clip_names(enemy.anim_player)


## Both sides build the same list from the same scene, so a clip travels as its place in it.
static func clip_names(player: AnimationPlayer) -> PackedStringArray:
	var names := player.get_animation_list() if player != null else PackedStringArray()
	names.sort()
	return names


func _physics_process(delta: float) -> void:
	_hold_left = maxf(0.0, _hold_left - delta)
	if _taunt_left > 0.0:
		_taunt_left -= delta
		if _taunt_left <= 0.0:
			enemy.taunted_by_player = false


## Puts the unit where it was at the shown moment.
func show(pos: Vector3, yaw: float, state: Dictionary) -> void:
	enemy.global_position = pos
	enemy.rotation.y = yaw
	show_clip(enemy.anim_player, _clips, state["clip"], state["phase"], state["speed"])
	var wanted := maxi(1, roundi(float(state["hp"]) * enemy.health.max_hp))
	if wanted != enemy.health.hp and (_hold_left <= 0.0 or wanted < enemy.health.hp):
		enemy.health.restore_state(wanted, enemy.health.max_hp, 0.0)


static func show_clip(player: AnimationPlayer, names: PackedStringArray, index: int, phase: float, speed: float) -> void:
	if player == null or index >= names.size():
		return
	var clip := names[index]
	var length := player.get_animation(clip).length
	var fresh := String(player.assigned_animation) != clip
	if fresh or (phase < 0.99 and not player.is_playing()):
		player.play(clip, CLIP_BLEND)
		if fresh and phase > PHASE_SLACK:
			player.seek(phase * length)
	if not player.is_playing() or length <= 0.0:
		return
	var off := absf(player.current_animation_position / length - phase)
	# The end of a loop is next to its start.
	if player.get_animation(clip).loop_mode != Animation.LOOP_NONE:
		off = minf(off, 1.0 - off)
	if off > PHASE_SLACK:
		player.seek(phase * length)
	# A hit pause of HitReactionManager holds the clip at 0: leave it to end by itself.
	if player.speed_scale != 0.0 and not is_equal_approx(player.speed_scale, speed):
		player.speed_scale = speed


## Sends the hit on and shows it. Returns the damage expected.
func send_hit(info: DamageInfo) -> int:
	if enemy.is_dead or DamageCalc.resolve(info, enemy) <= 0:
		return 0
	link.call(&"send_hit", id, info)
	_hold_left = HOLD_HP
	var shown := enemy.health.take_damage(info)
	enemy._notify_weapon_hit(info, shown)
	return shown


func send_taunt(seconds: float) -> void:
	if _taunt_left > 0.0:
		return
	# Battle Cry asks every frame until this is set.
	enemy.taunted_by_player = true
	_taunt_left = seconds
	link.call(&"send_taunt", id, seconds)


## The server says it is dead: falls and goes, and pays nothing.
func die() -> void:
	if enemy.is_dead:
		return
	enemy.is_dead = true
	enemy.health.min_hp = 0
	enemy.health.hp = 0
	enemy.remove_from_group(&"enemy")
	enemy.collision_layer = 0
	enemy.collision_mask = 0
	for shape in enemy._hurt_shapes:
		shape.set_deferred(&"disabled", true)
	enemy._markers.refresh()
	enemy.change_state(Enums.EnemyState.DEAD)
