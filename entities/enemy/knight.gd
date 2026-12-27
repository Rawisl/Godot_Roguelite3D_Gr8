extends SkillEnemy
## Knight. The ground around it is holy: allies standing on it heal, other Knights aside. An elite also
## raises its sword to ward them once it turns invulnerable.

const Fx := preload("res://levels/cave/enemies/cave_fx.gd")
const HolyGround := preload("res://entities/enemy/skills/holy_ground.gd")
const WardBubble := preload("res://entities/enemy/skills/ward_bubble.gd")

const WARD := &"ward"
## The sword goes up to the sky, and at this second of the clip the allies are warded.
const WARD_CLIP := &"general/Use_Item"
const WARD_AT := 0.64
const WARD_WINDUP := 0.45
## Seconds taken off the tick window, so a Knight's own ticks a frame apart are not turned away.
const WINDOW_SLACK := 0.02
## Heal cues shown a tick, so a crowd does not fill the screen with them.
const MAX_CUES := 4
const RECORD_LIMIT := 128

## Game time at which each unit, by instance id, was last healed by any Knight.
static var _healed_at: Dictionary = {}

var _aura: Node3D
var _heal_left := 0.0
## An elite has turned invulnerable and has yet to ward its allies.
var _ward_due := false
var _warded := false


func _physics_process(delta: float) -> void:
	super(delta)
	if data != null and data.skill != null:
		tick_aura(delta * TimeManager.arena_scale_for(self))


func tick_aura(delta: float) -> void:
	if not has_skill():
		return
	var active := not is_dead and not spawn_grace and not is_reviving
	_show_aura(active)
	if not active:
		return
	_heal_left -= delta
	if _heal_left > 0.0:
		return
	var numbers := data.skill as KnightSkillData
	_heal_left += numbers.heal_tick
	_heal_allies(numbers)


func _show_aura(shown: bool) -> void:
	if _aura == null:
		var numbers := data.skill as KnightSkillData
		_aura = HolyGround.new()
		add_child(_aura)
		_aura.build(sized(numbers.aura_radius))
		# A crowd of Knights does not all heal in the same frame.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([hero_rng.seed, "aura"])
		_heal_left = rng.randf() * numbers.heal_tick
	# An ally helps its side all the same, but its circle would read as an enemy's.
	_aura.visible = shown and not is_ally
	# The radius is in metres of the world, whatever the size of the unit.
	_aura.scale = Vector3.ONE / global_basis.get_scale()


func _allies_within(distance: float) -> Array[Enemy]:
	var allies: Array[Enemy] = []
	var reach := distance * distance
	for node in get_tree().get_nodes_in_group(side_group()):
		var ally := node as Enemy
		# Knights neither heal nor ward each other, or a few of them together would never fall.
		if ally == null or ally.get_script() == get_script() or ally.is_dead or ally.is_reviving or ally.is_boss():
			continue
		var to := ally.global_position - global_position
		if to.x * to.x + to.z * to.z <= reach:
			allies.append(ally)
	return allies


func _heal_allies(numbers: KnightSkillData) -> void:
	var now := TimeManager.game_time
	var window := numbers.heal_tick - WINDOW_SLACK
	if _healed_at.size() > RECORD_LIMIT:
		_forget_old(now, window)
	var cues := 0
	for ally in _allies_within(sized(numbers.aura_radius)):
		var id := ally.get_instance_id()
		# A record from the future is left over from before the clock was reset.
		var since: float = now - _healed_at.get(id, -INF)
		if since >= 0.0 and since < window:
			continue
		_healed_at[id] = now
		var healed := ally.health.heal_fractional(numbers.heal_rate * ally.health.max_hp * numbers.heal_tick)
		if healed > 0.0 and cues < MAX_CUES:
			cues += 1
			Fx.flash(get_parent(), ally.global_position + Vector3.UP * 1.6, _aura.cue_color(), 0.5, 0.3)


static func _forget_old(now: float, window: float) -> void:
	for id: int in _healed_at.keys():
		var since: float = now - _healed_at[id]
		if since < 0.0 or since >= window:
			_healed_at.erase(id)


func _check_invuln_trigger() -> void:
	var used := invuln_used
	super()
	if used or not invuln_used or data.skill == null:
		return
	_sound_attack(&"knight_invuln")
	_ward_due = has_elite_skill()


## Its one skill: the ward, once it is due and whatever it is after.
func _may_use_skill() -> bool:
	return _ward_due


func _is_free_to_act() -> bool:
	return super() or (_ward_due and current_state == Enums.EnemyState.WAIT)


func _counts_as_caster() -> bool:
	return false


## The ward is no attack: it always comes.
func _rolls_for_skill() -> bool:
	return false


func is_steady() -> bool:
	return skill == WARD


func _try_skill() -> void:
	_ward_due = false
	_warded = false
	start_skill(WARD)
	act(WARD_CLIP, WARD_AT, WARD_WINDUP)


func _tick_skill(_delta: float) -> void:
	if not _warded and skill_time >= WARD_WINDUP:
		_warded = true
		_ward_allies()
		follow_through()
	if _warded and is_clip_done():
		end_skill(0.0)


func _ward_allies() -> void:
	_sound_attack(&"knight_ward")
	for ally in _allies_within(sized((data.skill as KnightSkillData).aura_radius)):
		ally.grant_ward()
		if ally.has_ward:
			WardBubble.put_on(ally)


## A culled unit skips change_state, so its ground is put out here too.
func cull(reason: StringName) -> bool:
	var culled := super(reason)
	if culled and _aura != null:
		_aura.visible = false
	return culled


func change_state(new_state: Enums.EnemyState) -> void:
	super(new_state)
	if new_state == Enums.EnemyState.DEAD and _aura != null:
		_aura.visible = false
