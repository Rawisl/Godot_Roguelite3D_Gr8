class_name MeteorCaller
extends DemonEnemy
## A mage that stays far off. It marks a red circle where its target stands and a meteor lands there
## after DemonData.meteor_delay, on everything in the circle. The commander can walk out of it; a tower
## cannot. A meteor already called falls whether its caster lives or not. Every few casts it calls a barrage: more
## circles round the first, one after the other.

const METEOR := preload("res://entities/enemy/demon/called_rock.tscn")

const HAND_L := Vector3(-0.3, -0.6, 0.45)
const HAND_R := Vector3(0.3, -0.6, 0.45)
## How high the light it pulls down starts, and how wide it is.
const SKY := Vector3(0.0, 14.0, 0.0)
const SKY_WIDTH := 0.24

var _casts := 0
var _sky_thread: DemonBeam


## Its wind-up begins: light gathers in its hands, and a thread runs down to them from the sky.
func _send_swing_telegraph(windup: float) -> void:
	super(windup)
	_let_go()
	# The stars of a stun hang over the highest mesh under the unit: take its height before the thread is there.
	if _head_height < 0.0:
		_head_height = _head_top()
	charge_on("ArmL", windup, 0.8, HAND_L)
	charge_on("ArmR", windup, 0.8, HAND_R)
	var hold := place_on("ArmR", HAND_R)
	var hand: Node3D = hold[0] if not hold.is_empty() else null
	if hand == null:
		return
	_sky_thread = DemonBeam.link(self, self, hand, look_of_fx(), windup, SKY_WIDTH)
	_sky_thread.set_lifts(SKY, Vector3.UP * 0.6)


func change_state(new_state: Enums.EnemyState) -> void:
	super(new_state)
	if new_state != Enums.EnemyState.ATTACK:
		_let_go()


func _let_go() -> void:
	_drop_charges()
	if is_instance_valid(_sky_thread):
		_sky_thread.snap_off()
	_sky_thread = null


func _execute_attack_action() -> void:
	if current_target == null or not is_instance_valid(current_target) or not _is_target_valid(current_target):
		return
	_casts += 1
	var at := _get_attack_point(current_target)
	var barrage := _casts % maxi(1, demon().barrage_every) == 0
	var turn := hero_rng.randf() * TAU
	for i in demon().barrage_count if barrage else 1:
		var aside := Vector3.ZERO
		if i > 0:
			aside = Vector3.RIGHT.rotated(Vector3.UP, turn + TAU * i / (demon().barrage_count - 1)) * demon().barrage_spread
		_call_meteor(at + aside, demon().meteor_delay + demon().barrage_gap * i)
	_sound_attack(&"enemy_bow")


func _call_meteor(at: Vector3, delay: float) -> void:
	var meteor := METEOR.instantiate() as DemonMeteor
	get_parent().add_child(meteor)
	meteor.fall(at, demon().meteor_radius, delay, DemonStrike.new(self, hit_damage()))

## Pulling a meteor down counts as casting.
func is_channeling() -> bool:
	return super() or (current_state == Enums.EnemyState.ATTACK and attack_windup_timer > 0.0 and not is_attacking_active)


func interrupt_channel() -> void:
	super()
	_let_go()
	_cancel_swing_mark()
	attack_windup_timer = 0.0
	is_attacking_active = true
	attack_recovery_timer = _get_attack_interval()
