class_name MeteorCaller
extends DemonEnemy
## A mage that stays far off. It marks a red circle where its target stands and a meteor lands there
## after DemonData.meteor_delay, on everything in the circle. The commander can walk out of it; a tower
## cannot. A meteor already called falls whether its caster lives or not. Every few casts it calls a barrage: more
## circles round the first, one after the other.

const METEOR := preload("res://entities/enemy/demon/called_rock.tscn")

var _casts := 0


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
