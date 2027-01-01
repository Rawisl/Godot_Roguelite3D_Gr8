class_name CoopProtocol
extends RefCounted
## Packets of the co-op prototype: what goes over the wire and how it is packed. Every packet is one
## byte of kind and then fixed fields. decode() trusts nothing: a packet that is too short, too long,
## of an unknown kind or with a number that is not finite comes back as an empty Dictionary.
## Times are game seconds on the server's clock.

## Both sides refuse to play with another version. Raise it whenever a packet changes.
const VERSION := 22
## A client never sends a packet longer than this.
const MAX_CLIENT_PACKET := 256
const NAME_MAX := 16
const ID_MAX := 24
const MAX_ENEMIES := 200
const HOST_MOST := 22
## Metres from the origin a position may lie, well past the edge of any map.
const WORLD_LIMIT := 320.0

enum Kind {
	# Client to server.
	HELLO = 1, HERO, HIT, TAUNT, PING, SWING_RESULT, RESYNC, EFFECT, ASK, LEAVE, CARDS, CARD_MOVE, HOST,
	# Server to client.
	WELCOME = 32, REJECT, SNAPSHOT, PONG, FULL, WORLD, ROOM,
	SPAWN, DEATH, SWING, SWING_LAND, SWING_CUT, SHOT, END, SIGNAL, HURT, CONTROL, SHOW, HITS, HOSTED,
}
## Sent once and in order: each carries the sequence number that shows a lost one.
const EVENTS: Array[Kind] = [Kind.SPAWN, Kind.DEATH, Kind.SWING, Kind.SWING_LAND, Kind.SWING_CUT, Kind.SHOT, Kind.END,
	Kind.SIGNAL, Kind.HURT, Kind.CONTROL, Kind.SHOW, Kind.HITS]

enum Reject { VERSION = 1, FULL, BAD_PACKET, CODE, OVER }

## Flags of a hero.
const HERO_DODGING := 1
const HERO_DEAD := 2
## Not on the field: in the fortress quarter, or its client has gone silent.
const HERO_AWAY := 4
const HERO_UNTOUCHABLE := 8
## In the middle of a swing, towards where it faces.
const HERO_SWINGING := 16
## A unit has hold of it.
const HERO_HELD := 32
## Its dodge is over and recharging.
const HERO_RECOVERING := 64

## Units on the wire: index into this list. Whatever is missing here fights on the server unseen.
const UNIT_SCENES: Array[String] = [
	"res://entities/enemy/grunt.tscn", "res://entities/enemy/archer.tscn", "res://entities/enemy/brute.tscn",
	"res://entities/enemy/sniper.tscn", "res://entities/enemy/rider.tscn", "res://entities/enemy/assassin.tscn",
	"res://entities/enemy/suicide_squad.tscn", "res://entities/enemy/captain.tscn", "res://entities/enemy/knight.tscn",
	"res://entities/enemy/undead.tscn", "res://entities/enemy/bulwark.tscn", "res://entities/enemy/skeletal_centipede.tscn",
	"res://entities/enemy/necromancer/necromancer.tscn", "res://entities/enemy/stakes/siege_stake.tscn",
	# The cave.
	"res://levels/cave/enemies/units/miner.tscn", "res://levels/cave/enemies/units/frost_archer.tscn",
	"res://levels/cave/enemies/units/bomber.tscn", "res://levels/cave/enemies/units/jade_guard.tscn",
	"res://levels/cave/enemies/units/spider.tscn", "res://levels/cave/enemies/units/slime.tscn",
	"res://levels/cave/enemies/units/slime_medium.tscn", "res://levels/cave/enemies/units/slime_small.tscn",
	"res://levels/cave/enemies/units/ice_bones.tscn", "res://levels/cave/enemies/units/fallen_barbarian.tscn",
	"res://levels/cave/enemies/units/bat.tscn", "res://levels/cave/enemies/units/spider_rider.tscn",
	"res://levels/cave/enemies/units/haunted_armour.tscn", "res://levels/cave/enemies/units/frost_mage.tscn",
	"res://levels/cave/enemies/units/snow_troll.tscn", "res://levels/cave/enemies/units/ice_giant.tscn",
	"res://levels/cave/enemies/units/ice_golem.tscn", "res://levels/cave/enemies/units/cave_jailer.tscn",
	"res://levels/cave/enemies/units/cave_shield.tscn", "res://levels/cave/enemies/units/cave_priest.tscn",
	"res://levels/cave/enemies/units/cave_crystal.tscn", "res://levels/cave/enemies/units/cave_abyss.tscn",
	"res://levels/cave/enemies/cave_anchor.tscn", "res://levels/cave/brood.tscn",
	# The dark point.
	"res://entities/enemy/demon/offerling.tscn", "res://entities/enemy/demon/life_trader.tscn",
	"res://entities/enemy/demon/meteor_caller.tscn", "res://entities/enemy/demon/living_furnace.tscn",
	"res://entities/enemy/demon/portal_warden.tscn", "res://entities/enemy/demon/corpse_pile.tscn",
	"res://entities/enemy/demon/ward_bearer.tscn", "res://entities/enemy/demon/mana_leech.tscn",
	"res://entities/enemy/demon/blade_breaker.tscn", "res://entities/enemy/demon/pillar_stalker.tscn",
	"res://entities/enemy/demon/pile_giant.tscn", "res://entities/enemy/demon/living_altar.tscn",
	"res://entities/enemy/demon/boss/black_dragon/black_dragon.tscn", "res://entities/enemy/demon/boss/brood_queen/brood_queen.tscn",
	"res://entities/enemy/demon/boss/brood_queen/dragon_egg.tscn", "res://entities/enemy/demon/boss/brood_queen/dragon_whelp.tscn",
	"res://entities/enemy/demon/boss/abyss_duelist/abyss_duelist.tscn", "res://entities/enemy/demon/boss/abyss_duelist/planted_sword.tscn",
	"res://entities/enemy/demon/boss/shadow_dragon/shadow_dragon.tscn", "res://entities/enemy/demon/boss/shadow_dragon/shadow_double.tscn",
	"res://entities/enemy/demon/boss/sacrifice_hierophant/sacrifice_hierophant.tscn", "res://entities/enemy/demon/boss/sacrifice_hierophant/blood_altar.tscn",
	"res://entities/enemy/demon/boss/sacrifice_hierophant/ring_offerling.tscn", "res://entities/enemy/demon/boss/chained_dragon/chained_dragon.tscn",
	"res://entities/enemy/demon/boss/chained_dragon/dragon_chain.tscn",
	"res://entities/enemy/demon/elite/corpse_piece.tscn", "res://entities/enemy/demon/elite/furnace_core.tscn",
	"res://entities/enemy/demon/elite/return_rock.tscn", "res://entities/enemy/demon/elite/ward_totem.tscn",
	# The Inferno.
	"res://levels/inferno/enemies/units/fire_slime.tscn", "res://levels/inferno/enemies/units/cinder_spider.tscn",
	"res://levels/inferno/enemies/units/ash_wolf.tscn", "res://levels/inferno/enemies/units/cinder_beetle.tscn",
	"res://levels/inferno/enemies/units/slag_ball.tscn", "res://levels/inferno/enemies/units/ember_wasp.tscn",
	"res://levels/inferno/enemies/units/spore_fiend.tscn", "res://levels/inferno/enemies/units/magma_crab.tscn",
	"res://levels/inferno/enemies/units/flame_elemental.tscn", "res://levels/inferno/enemies/units/ember_golem.tscn",
	"res://levels/inferno/enemies/units/crimson_elemental.tscn", "res://levels/inferno/enemies/units/fire_golem.tscn",
	"res://levels/inferno/enemies/units/lava_elemental.tscn", "res://levels/inferno/enemies/units/basalt_golem.tscn",
	"res://levels/inferno/bosses/units/vac_lua.tscn", "res://levels/inferno/bosses/units/hoa_son.tscn",
	"res://levels/inferno/bosses/units/thiet_quyen.tscn", "res://levels/inferno/bosses/units/xich_kiem.tscn",
	"res://levels/inferno/bosses/units/tan_ky.tscn", "res://levels/inferno/bosses/units/hon_khien.tscn",
	"res://levels/inferno/bosses/units/hon_kiem.tscn", "res://levels/inferno/bosses/dragon_boss.tscn",
	"res://levels/inferno/siege_wagon.tscn", "res://levels/inferno/siege_hull.tscn",
]

## Weapons in a player's hand, by their place in this list.
const WEAPONS: Array[StringName] = [&"sword_base", &"burn", &"chain_lightning", &"frost", &"rampage", &"swift", &"thunder_greatsword"]

## Enemy.killer_source on the wire.
const DEATHS: Array[StringName] = [&"HERO", &"TOWER", &"OTHER"]

## What a player's hit is, in the flags of HIT.
const HIT_DOT := 1
const HIT_WEAPON_EFFECT := 2
const HIT_SKILL := 4
const HIT_PASSIVE := 8
const HIT_AREA := 16
const HIT_TRUE := 32
## Its number stays longer and bigger; the unit resists its type.
const HIT_HEAVY := 64
const HIT_RESISTED := 128
## A blow from afar, which cannot be parried; a jump of the lightning sword's chain, and its first; the dead of this
## player's blows cannot be used again (PassiveRunner.cleanses_dead).
const HIT_RANGED := 256
const HIT_CHAIN := 512
const HIT_OPENS_CHAIN := 1024
const HIT_CLEANSES := 2048

## What a player asks of the server: number, text and other as each needs them.
enum Ask {
	READY,
	NEXT_WAVE,
	## text: slot id, other: tower type.
	BUILD,
	## number: the share of its max HP the Fortress gets back; 1 is the shop's full repair.
	REPAIR,
	RESTORE_TOWERS,
	## text: card id. The player has paid for it.
	TOWER_CARD,
	## number: 0 come here, 1 help me, 2 back to the wall.
	CALL,
	## text: skill id, number: its level, other: "1" when it shows its high tier. Only to show it to the other
	## player, like the next one.
	CAST,
	## text: skill id, number: 1 when a click cut it short, 0 when the cast was broken off.
	CUT,
	## The owner of the room: everybody in it goes into the run.
	BEGIN,
	## The owner of the room: the run ends for everybody.
	ABANDON,
	## number: the tower cards that lie on this player's table now, one bit each by their place in TowerCards.ALL.
	TABLE,
	## number: how much of the map this player has loaded, 0 to 1.
	LOADED,
	## number: which stone thrower of the Inferno, text: one of CoopField's verbs, other: a place or a speed.
	THROWER,
	## number: which soul lamp of the dark point this player bursts.
	LAMP,
	## number: which way a swing of the sword went, for what units leave on the field to be cut.
	SWING,
	## A press of the sword inside the grip of a unit.
	STRUGGLE,
}

## What a unit does to a commander besides damage. LOCK keeps the skills from being cast, DELAY draws their cooldowns out,
## HEAL gives back as many HP as its seconds say. GRAB lasts until RELEASE, and what holds the commander says where it is;
## PIN keeps it on the spot for its seconds, none ends it.
enum Grip { STUN, SLOW, PULL, STRONG_PULL, SILENCE, WEIGH, LOCK, BLIND, DELAY, HEAL, GRAB, RELEASE, PIN }

## What else a player can do to a unit. x and y are the numbers of the Enemy call of the same name. The way of a BURN
## points anywhere when it is the fire of a skill; the y of a PULL is the height the unit hangs at, 0 for the ground.
## FREEZE_ANEW is a freeze that waits for no rest.
enum Effect { SLOW, WOUND, BURN, STUN, FREEZE, PUSH, SLIDE, PULL, KNOCK, LAUNCH, HEAL_CUT, POISE, LUNGE, CHANNEL, DOWN, FREEZE_ANEW }

## What a demon does, in place of the clip it does not have; how far it is into it goes as the phase. A boss tells the
## name of its pose by itself (CoopServer._tell_acts), with the phase for its wind-up and the speed for its blow.
enum Act { NONE, BLOW, CAST, SWING }

## What shows on a unit, in the status byte of a snapshot.
const UNIT_SLOWED := 1
const UNIT_BURNING := 2
const UNIT_FROZEN := 4
const UNIT_STUNNED := 8
const UNIT_POISE_BROKEN := 16
const UNIT_WOUNDED := 32
## It takes no hit: it is still walking out of its spawn zone, getting up again or invulnerable.
const UNIT_GUARDED := 64
const UNIT_WARDED := 128
## In the middle of a charge or a leap; of a cast or an aim a blow can break off; thrown up into the air.
const UNIT_LUNGING := 256
const UNIT_CHANNELING := 512
const UNIT_ALOFT := 1024
## In its dark shell still.
const UNIT_SHELLED := 2048
## How a unit came out, in "look" of its row: an elite, and above it its curse card, 0 for none, by its
## place in WaveManager.curse_cards.
const LOOK_ELITE := 1
const LOOK_CURSE := 2


#region Client to server
## code: the room's, empty for a room without one. ticket: drawn once by a client; a player who lost the line
## gets the old place back with it.
static func hello(player_name: String, code := "", ticket := 0) -> PackedByteArray:
	var w := _start(Kind.HELLO)
	w.put_u16(VERSION)
	w.put_utf8_string(player_name.left(NAME_MAX))
	w.put_utf8_string(code.left(NAME_MAX))
	w.put_u32(ticket)
	return w.data_array


## ack: time of the newest snapshot received, so the server can stop sending to a blocked line.
static func hero(pose: Dictionary, ack: float) -> PackedByteArray:
	var w := _start(Kind.HERO)
	_put_hero(w, pose)
	w.put_float(ack)
	return w.data_array


## shown_at: the moment of the fight the player was looking at when the hit landed. struck_at: the server's
## time when it did; in a stall the picture stands still while the player's sword does not.
static func hit(id: int, shown_at: float, struck_at: float, from: Vector3, info: DamageInfo, cleanses := false) -> PackedByteArray:
	var w := _start(Kind.HIT)
	w.put_u16(id)
	w.put_float(shown_at)
	w.put_float(struck_at)
	_put_flat(w, from)
	w.put_float(info.raw)
	w.put_float(info.dealt_mult)
	w.put_u8(info.damage_type)
	w.put_u8(clampi(info.poise_damage, 0, 255))
	w.put_float(info.sword_knockback)
	w.put_u8(_pack_yaw(atan2(info.hit_direction.x, info.hit_direction.z)))
	# A unit that fights for the player strikes from where it stands, not from where the player does.
	w.put_u16(flags_of(info) | int(BattleSide.is_ally(info.source)) * HIT_WEAPON_EFFECT | int(cleanses) * HIT_CLEANSES)
	w.put_float(info.guard_break)
	return w.data_array


## What a hit is, as HIT_ flags.
static func flags_of(info: DamageInfo) -> int:
	return int(info.is_dot) * HIT_DOT | int(info.is_weapon_effect) * HIT_WEAPON_EFFECT | int(info.is_skill) * HIT_SKILL \
			| int(info.is_passive) * HIT_PASSIVE | int(info.is_area) * HIT_AREA | int(info.heavy_number) * HIT_HEAVY \
			| int(info.is_true) * HIT_TRUE | int(info.is_ranged) * HIT_RANGED | int(info.is_chain) * HIT_CHAIN \
			| int(info.opens_chain) * HIT_OPENS_CHAIN


## The other way round, all but resist.
static func set_flags(info: DamageInfo, flags: int) -> void:
	info.is_dot = flags & HIT_DOT != 0
	info.is_weapon_effect = flags & HIT_WEAPON_EFFECT != 0
	info.is_skill = flags & HIT_SKILL != 0
	info.is_passive = flags & HIT_PASSIVE != 0
	info.is_area = flags & HIT_AREA != 0
	info.heavy_number = flags & HIT_HEAVY != 0
	info.is_ranged = flags & HIT_RANGED != 0
	info.is_chain = flags & HIT_CHAIN != 0
	info.opens_chain = flags & HIT_OPENS_CHAIN != 0


## damage_type is -1 for an effect with no type. source keeps the slows of two cards apart.
static func effect(id: int, what: Effect, x: float, y: float, way := Vector3.ZERO, damage_type := -1, source := "") -> PackedByteArray:
	var w := _start(Kind.EFFECT)
	w.put_u16(id)
	w.put_u8(what)
	w.put_float(x)
	w.put_float(y)
	_put_flat(w, way)
	w.put_u8(damage_type + 1)
	w.put_utf8_string(source.left(NAME_MAX))
	return w.data_array


## lure: where the decoy stands that calls the unit, null when the player does.
static func taunt(id: int, seconds: float, lure: Variant = null) -> PackedByteArray:
	var w := _start(Kind.TAUNT)
	w.put_u16(id)
	w.put_float(seconds)
	w.put_u8(int(lure != null))
	_put_flat(w, lure if lure != null else Vector3.ZERO)
	return w.data_array


## trip_ms: how long the last trips there and back took, for the others to read.
static func ping(sent_usec: int, trip_ms := 0) -> PackedByteArray:
	var w := _start(Kind.PING)
	w.put_u64(sent_usec)
	w.put_u16(clampi(trip_ms, 0, 0xFFFF))
	return w.data_array


static func swing_result(id: int, was_hit: bool) -> PackedByteArray:
	var w := _start(Kind.SWING_RESULT)
	w.put_u16(id)
	w.put_u8(int(was_hit))
	return w.data_array


static func ask(what: Ask, number: float, text: String, other: String) -> PackedByteArray:
	var w := _start(Kind.ASK)
	w.put_u8(what)
	w.put_float(number)
	w.put_utf8_string(text.left(ID_MAX))
	w.put_utf8_string(other.left(ID_MAX))
	return w.data_array


## The passive cards this player holds: rows of [card, level, state] (CoopCards).
static func cards(rows: Array) -> PackedByteArray:
	var w := _start(Kind.CARDS)
	w.put_u8(rows.size())
	for row: Array in rows:
		var card: StringName = row[0]
		w.put_u8(CoopCards.place_of(card))
		w.put_u8(clampi(row[1], 0, 255))
		for i in CoopCards.state_of(card):
			w.put_16(clampi(row[2][i], -32768, 32767))
	return w.data_array


## One move of a held card. args as CoopCards types them, a unit by its number, 0 for nobody.
static func card_move(card: StringName, move: StringName, args: Array) -> PackedByteArray:
	var w := _start(Kind.CARD_MOVE)
	w.put_u8(CoopCards.place_of(card))
	w.put_u8(CoopCards.moves_of(card).find(move))
	var types := CoopCards.types_of(card, move)
	for i in types.size():
		match types[i]:
			TYPE_OBJECT:
				w.put_u16(args[i])
			TYPE_VECTOR3:
				_put_vector(w, args[i])
			TYPE_FLOAT:
				w.put_float(args[i])
			TYPE_INT:
				w.put_16(clampi(args[i], -32768, 32767))
			TYPE_BOOL:
				w.put_u8(int(args[i]))
	return w.data_array


## Where the units this player's sword called up are and what they do: rows of "number", "pos", "yaw", and "clip",
## "phase" and "speed" as for a unit of a snapshot. HOST_MOST of them at most.
static func host(rows: Array) -> PackedByteArray:
	var w := _start(Kind.HOST)
	_put_host(w, rows)
	return w.data_array


static func resync() -> PackedByteArray:
	return _start(Kind.RESYNC).data_array


## The player goes on purpose: the place is free at once, unlike after a broken line.
static func leave() -> PackedByteArray:
	return _start(Kind.LEAVE).data_array
#endregion


#region Server to client
## run_seed is 0 for the practice fight, which has no run around it.
static func welcome(slot: int, now: float, unix_zero: float, run_seed := 0, map := "") -> PackedByteArray:
	var w := _start(Kind.WELCOME)
	w.put_u8(slot)
	w.put_u32(run_seed)
	w.put_float(now)
	w.put_double(unix_zero)
	w.put_utf8_string(map.left(NAME_MAX))
	return w.data_array


static func reject(reason: Reject) -> PackedByteArray:
	var w := _start(Kind.REJECT)
	w.put_u8(reason)
	return w.data_array


## A host of another player, passed on: whose it is and the moment the server had it.
static func hosted(now: float, slot: int, rows: Array) -> PackedByteArray:
	var w := _start(Kind.HOSTED)
	w.put_float(now)
	w.put_u8(slot)
	_put_host(w, rows)
	return w.data_array


static func pong(sent_usec: int, now: float) -> PackedByteArray:
	var w := _start(Kind.PONG)
	w.put_u64(sent_usec)
	w.put_double(now)
	return w.data_array


## heroes: poses with "slot" and "name"; enemies: {id, pos, yaw, clip, phase, speed, hp, status}.
static func snapshot(now: float, heroes: Array[Dictionary], enemies: Array[Dictionary]) -> PackedByteArray:
	var w := _start(Kind.SNAPSHOT)
	w.put_float(now)
	w.put_u8(heroes.size())
	for pose in heroes:
		w.put_u8(int(pose["slot"]))
		_put_hero(w, pose)
	w.put_u8(enemies.size())
	for unit in enemies:
		w.put_u16(int(unit["id"]))
		_put_flat(w, unit["pos"])
		w.put_16(_centimetres((unit["pos"] as Vector3).y))
		w.put_u8(_pack_yaw(unit["yaw"]))
		w.put_u8(int(unit["clip"]))
		w.put_u8(_pack_share(unit["phase"]))
		w.put_u8(clampi(roundi(float(unit["speed"]) * 32.0), 0, 255))
		w.put_u8(_pack_share(unit["hp"]))
		w.put_u16(int(unit["status"]))
	return w.data_array


## Everything a client needs to start over: who is playing and every living unit.
static func full(seq: int, now: float, names: Dictionary, units: Array[Dictionary]) -> PackedByteArray:
	var w := _start(Kind.FULL)
	w.put_u16(seq)
	w.put_float(now)
	w.put_u8(names.size())
	for slot: int in names:
		w.put_u8(slot)
		w.put_utf8_string(names[slot])
	w.put_u8(units.size())
	for unit in units:
		_put_unit(w, unit)
	return w.data_array


static func spawn(seq: int, now: float, unit: Dictionary) -> PackedByteArray:
	var w := _start_event(Kind.SPAWN, seq, now)
	_put_unit(w, unit)
	return w.data_array


## killer: slot of the player whose blow it was, 255 for none. how: index into DEATHS. by_hero: a player
## hit it before, whoever ended it. by_sword: that blow was one of the sword.
static func death(seq: int, now: float, id: int, killer: int, how := 0, by_hero := true, by_sword := false) -> PackedByteArray:
	var w := _start_event(Kind.DEATH, seq, now)
	w.put_u16(id)
	w.put_u8(killer)
	w.put_u8(how)
	w.put_u8(int(by_hero))
	w.put_u8(int(by_sword))
	return w.data_array


static func swing(seq: int, now: float, id: int, target: int, reach: float, arc_deg: float, windup: float) -> PackedByteArray:
	var w := _start_event(Kind.SWING, seq, now)
	w.put_u16(id)
	w.put_u8(target)
	w.put_float(reach)
	w.put_float(arc_deg)
	w.put_float(windup)
	return w.data_array


## strike_reach is measured from where the unit stands as it lands, after its step.
static func swing_land(seq: int, now: float, id: int, target: int, strike_reach: float, arc_deg: float,
		damage: int, damage_type: int, knockback: float) -> PackedByteArray:
	var w := _start_event(Kind.SWING_LAND, seq, now)
	w.put_u16(id)
	w.put_u8(target)
	w.put_float(strike_reach)
	w.put_float(arc_deg)
	w.put_u16(clampi(damage, 0, 65535))
	w.put_u8(damage_type)
	w.put_float(knockback)
	return w.data_array


static func swing_cut(seq: int, now: float, id: int) -> PackedByteArray:
	var w := _start_event(Kind.SWING_CUT, seq, now)
	w.put_u16(id)
	return w.data_array


static func shot(seq: int, now: float, id: int, target: int, from: Vector3, to: Vector3, speed: float, damage: int, damage_type: int) -> PackedByteArray:
	var w := _start_event(Kind.SHOT, seq, now)
	w.put_u16(id)
	w.put_u8(target)
	_put_vector(w, from)
	_put_vector(w, to)
	w.put_float(speed)
	w.put_u16(clampi(damage, 0, 65535))
	w.put_u8(damage_type)
	return w.data_array


## Where the run stands: the waves, the Fortress, the towers. The newest one counts, so none is resent.
static func world(now: float, state: Dictionary) -> PackedByteArray:
	var w := _start(Kind.WORLD)
	w.put_float(now)
	_put_value(w, state)
	return w.data_array


## An EventBus signal of the server's run, by its place in CoopRelay.SIGNALS.
static func relayed(seq: int, now: float, index: int, args: Array) -> PackedByteArray:
	var w := _start_event(Kind.SIGNAL, seq, now)
	w.put_u8(index)
	_put_value(w, args)
	return w.data_array


## Something to see that is no unit: an effect or an object of a unit's skill (CoopScenery), or what the other
## player does (CoopGuestRun).
static func show(seq: int, now: float, what: Array) -> PackedByteArray:
	var w := _start_event(Kind.SHOW, seq, now)
	_put_value(w, what)
	return w.data_array


## A blow of unit id (0 for one that is gone) on a commander, for its own machine to judge.
static func hurt(seq: int, now: float, id: int, target: int, info: DamageInfo) -> PackedByteArray:
	var w := _start_event(Kind.HURT, seq, now)
	w.put_u16(id)
	w.put_u8(target)
	w.put_u16(clampi(info.amount, 0, 65535))
	w.put_u8(info.damage_type)
	w.put_float(info.knockback_force)
	w.put_u8(_pack_yaw(atan2(info.hit_direction.x, info.hit_direction.z)))
	w.put_u16(flags_of(info))
	w.put_float(info.hp_share)
	return w.data_array


## What units have lost, for everybody to see: rows of {id, from (slot of the player whose own machine has shown it
## already, 255 for none), amount, damage_type, flags, yaw}.
static func hits(seq: int, now: float, rows: Array) -> PackedByteArray:
	var w := _start_event(Kind.HITS, seq, now)
	w.put_u8(mini(rows.size(), 255))
	for row: Dictionary in rows.slice(0, 255):
		w.put_u16(row["id"])
		w.put_u8(row["from"])
		w.put_u16(clampi(row["amount"], 0, 65535))
		w.put_u8(row["damage_type"])
		w.put_u16(row["flags"])
		w.put_u8(_pack_yaw(row["yaw"]))
	return w.data_array


## The room before its run and after: whose it is, whether everybody goes into the run, and how much of the map has
## been loaded, in percent: by the server and by each player (slot -> percent).
static func room(owner: int, has_begun: bool, server_load := 100, loads := {}, pings := {}) -> PackedByteArray:
	var w := _start(Kind.ROOM)
	w.put_u8(owner)
	w.put_u8(int(has_begun))
	w.put_u8(server_load)
	w.put_u8(loads.size())
	for slot: int in loads:
		w.put_u8(slot)
		w.put_u8(loads[slot])
		w.put_u16(pings.get(slot, 0))
	return w.data_array


static func control(seq: int, now: float, target: int, what: Grip, seconds: float, toward := Vector3.ZERO, speed := 0.0, stop := 0.0) -> PackedByteArray:
	var w := _start_event(Kind.CONTROL, seq, now)
	w.put_u8(target)
	w.put_u8(what)
	w.put_float(seconds)
	_put_flat(w, toward)
	w.put_float(speed)
	w.put_float(stop)
	return w.data_array


## The fight stands still from here on; hp holds the final HP share of every living unit.
static func end(seq: int, now: float, hp: Dictionary) -> PackedByteArray:
	var w := _start_event(Kind.END, seq, now)
	w.put_u8(hp.size())
	for id: int in hp:
		w.put_u16(id)
		w.put_u8(_pack_share(hp[id]))
	return w.data_array
#endregion


## The fields of a packet with its "kind", or {} when it is not a whole, sane packet.
static func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty():
		return {}
	var r := Reader.new(bytes)
	var kind := r.u8()
	var out := {"kind": kind}
	if kind in EVENTS:
		out["seq"] = r.u16()
		out["at"] = r.number()
	match kind:
		Kind.HELLO:
			out["version"] = r.u16()
			out["name"] = r.text(NAME_MAX)
			# Another version may end here: it still has to be told so.
			if out["version"] != VERSION and not r.failed:
				return out
			out["code"] = r.text(NAME_MAX)
			out["ticket"] = r.u32()
		Kind.HERO:
			out["pose"] = _get_hero(r)
			out["ack"] = r.number()
		Kind.HIT:
			out["id"] = r.u16()
			out["shown_at"] = r.number()
			out["struck_at"] = r.number()
			out["from"] = r.flat()
			out["raw"] = r.number()
			out["dealt_mult"] = r.number()
			out["damage_type"] = r.u8()
			out["poise"] = r.u8()
			out["push"] = r.number()
			out["yaw"] = r.yaw()
			out["flags"] = r.u16()
			out["guard_break"] = r.number()
		Kind.EFFECT:
			out["id"] = r.u16()
			out["what"] = r.u8()
			out["x"] = r.number()
			out["y"] = r.number()
			out["way"] = r.flat()
			out["damage_type"] = r.u8() - 1
			out["source"] = r.text(NAME_MAX)
			if out["what"] >= Effect.size():
				return {}
		Kind.TAUNT:
			out["id"] = r.u16()
			out["seconds"] = r.number()
			var by_lure := r.u8() == 1
			var stands := r.flat()
			out["lure"] = stands if by_lure else null
		Kind.PING:
			out["sent"] = r.u64()
			out["trip"] = r.u16()
		Kind.SWING_RESULT:
			out["id"] = r.u16()
			out["hit"] = r.u8() == 1
		Kind.ASK:
			out["what"] = r.u8()
			out["number"] = r.number()
			out["text"] = r.text(ID_MAX)
			out["other"] = r.text(ID_MAX)
			if out["what"] >= Ask.size():
				return {}
		Kind.RESYNC, Kind.LEAVE:
			pass
		Kind.CARDS:
			var rows: Array = []
			var count := r.u8()
			if count > CoopCards.CARDS.size() + CoopCards.SWORDS.size():
				return {}
			for i in count:
				var card := CoopCards.card_at(r.u8())
				if card == &"":
					return {}
				var level := r.u8()
				var state: Array[int] = []
				for j in CoopCards.state_of(card):
					state.append(r.s16())
				rows.append([card, level, state])
			out["rows"] = rows
		Kind.CARD_MOVE:
			var card := CoopCards.card_at(r.u8())
			if card == &"":
				return {}
			var moves := CoopCards.moves_of(card)
			var place := r.u8()
			if place >= moves.size():
				return {}
			var args: Array = []
			for type: int in CoopCards.types_of(card, moves[place]):
				match type:
					TYPE_OBJECT:
						args.append(r.u16())
					TYPE_VECTOR3:
						args.append(r.vector())
					TYPE_FLOAT:
						args.append(r.number())
					TYPE_INT:
						args.append(r.s16())
					TYPE_BOOL:
						args.append(r.u8() == 1)
			out["card"] = card
			out["move"] = moves[place]
			out["args"] = args
		Kind.HOST:
			out["rows"] = _get_host(r)
		Kind.HOSTED:
			out["at"] = r.number()
			out["slot"] = r.u8()
			out["rows"] = _get_host(r)
		Kind.WELCOME:
			out["slot"] = r.u8()
			out["seed"] = r.u32()
			out["now"] = r.number()
			out["unix_zero"] = r.wide_number()
			out["map"] = StringName(r.text(NAME_MAX))
		Kind.REJECT:
			out["reason"] = r.u8()
		Kind.PONG:
			out["sent"] = r.u64()
			out["now"] = r.wide_number()
		Kind.SNAPSHOT:
			out["at"] = r.number()
			var heroes: Array[Dictionary] = []
			for i in r.u8():
				if r.failed:
					break
				var slot := r.u8()
				var pose := _get_hero(r)
				pose["slot"] = slot
				heroes.append(pose)
			out["heroes"] = heroes
			var enemies: Array[Dictionary] = []
			for i in r.u8():
				if r.failed:
					break
				var unit := {"id": r.u16(), "pos": r.flat()}
				unit["pos"].y = r._metres()
				unit["yaw"] = r.yaw()
				unit["clip"] = r.u8()
				unit["phase"] = r.share()
				unit["speed"] = r.u8() / 32.0
				unit["hp"] = r.share()
				unit["status"] = r.u16()
				enemies.append(unit)
			out["enemies"] = enemies
		Kind.FULL:
			out["seq"] = r.u16()
			out["at"] = r.number()
			var names := {}
			for i in r.u8():
				if r.failed:
					break
				var slot := r.u8()
				names[slot] = r.text(NAME_MAX)
			out["names"] = names
			var units: Array[Dictionary] = []
			for i in r.u8():
				if r.failed:
					break
				units.append(_get_unit(r))
			out["units"] = units
		Kind.SPAWN:
			out["unit"] = _get_unit(r)
		Kind.DEATH:
			out["id"] = r.u16()
			out["killer"] = r.u8()
			out["how"] = mini(r.u8(), DEATHS.size() - 1)
			out["by_hero"] = r.u8() == 1
			out["by_sword"] = r.u8() == 1
		Kind.SWING:
			out["id"] = r.u16()
			out["target"] = r.u8()
			out["reach"] = r.number()
			out["arc"] = r.number()
			out["windup"] = r.number()
		Kind.SWING_LAND:
			out["id"] = r.u16()
			out["target"] = r.u8()
			out["reach"] = r.number()
			out["arc"] = r.number()
			out["damage"] = r.u16()
			out["damage_type"] = r.u8()
			out["knockback"] = r.number()
		Kind.SWING_CUT:
			out["id"] = r.u16()
		Kind.SHOT:
			out["id"] = r.u16()
			out["target"] = r.u8()
			out["from"] = r.vector()
			out["to"] = r.vector()
			out["speed"] = r.number()
			out["damage"] = r.u16()
			out["damage_type"] = r.u8()
		Kind.WORLD:
			out["at"] = r.number()
			out["state"] = r.value(TYPE_DICTIONARY)
		Kind.SIGNAL:
			out["index"] = r.u8()
			out["args"] = r.value(TYPE_ARRAY)
		Kind.SHOW:
			out["what"] = r.value(TYPE_ARRAY)
			if (out["what"] as Array).is_empty():
				return {}
		Kind.HURT:
			out["id"] = r.u16()
			out["target"] = r.u8()
			out["damage"] = r.u16()
			out["damage_type"] = r.u8()
			out["knockback"] = r.number()
			out["yaw"] = r.yaw()
			out["flags"] = r.u16()
			out["hp_share"] = r.number()
		Kind.HITS:
			var rows: Array[Dictionary] = []
			for i in r.u8():
				if r.failed:
					break
				rows.append({"id": r.u16(), "from": r.u8(), "amount": r.u16(), "damage_type": r.u8(), "flags": r.u16(), "yaw": r.yaw()})
			out["rows"] = rows
		Kind.ROOM:
			out["owner"] = r.u8()
			out["begun"] = r.u8() == 1
			out["server_load"] = r.u8()
			var loads := {}
			var pings := {}
			for i in r.u8():
				var of_slot := r.u8()
				loads[of_slot] = r.u8()
				pings[of_slot] = r.u16()
			out["loads"] = loads
			out["pings"] = pings
		Kind.CONTROL:
			out["target"] = r.u8()
			out["what"] = r.u8()
			out["seconds"] = r.number()
			out["toward"] = r.flat()
			out["speed"] = r.number()
			out["stop"] = r.number()
		Kind.END:
			var hp := {}
			for i in r.u8():
				if r.failed:
					break
				var id := r.u16()
				hp[id] = r.share()
			out["hp"] = hp
		_:
			return {}
	return {} if r.failed or not r.at_end() else out


#region Packing
static func _start(kind: Kind) -> StreamPeerBuffer:
	var w := StreamPeerBuffer.new()
	w.put_u8(kind)
	return w


static func _start_event(kind: Kind, seq: int, now: float) -> StreamPeerBuffer:
	var w := _start(kind)
	w.put_u16(seq)
	w.put_float(now)
	return w


## Plain values only: no object is ever written or read. Only the server sends these.
static func _put_value(w: StreamPeerBuffer, value: Variant) -> void:
	var bytes := var_to_bytes(value)
	w.put_u16(bytes.size())
	w.put_data(bytes)


static func _put_flat(w: StreamPeerBuffer, at: Vector3) -> void:
	w.put_16(_centimetres(at.x))
	w.put_16(_centimetres(at.z))


static func _put_vector(w: StreamPeerBuffer, at: Vector3) -> void:
	w.put_16(_centimetres(at.x))
	w.put_16(_centimetres(at.y))
	w.put_16(_centimetres(at.z))


static func _centimetres(value: float) -> int:
	return roundi(clampf(value, -WORLD_LIMIT, WORLD_LIMIT) * 100.0)


static func _pack_yaw(yaw: float) -> int:
	return posmod(roundi(yaw / TAU * 256.0), 256)


static func _pack_share(share: float) -> int:
	return clampi(roundi(share * 255.0), 0, 255)


static func _put_host(w: StreamPeerBuffer, rows: Array) -> void:
	w.put_u8(rows.size())
	for row: Dictionary in rows:
		w.put_u8(row["number"])
		_put_flat(w, row["pos"])
		w.put_16(_centimetres((row["pos"] as Vector3).y))
		w.put_u8(_pack_yaw(row["yaw"]))
		w.put_u8(int(row["clip"]))
		w.put_u8(_pack_share(row["phase"]))
		w.put_u8(clampi(roundi(float(row["speed"]) * 32.0), 0, 255))


static func _get_host(r: Reader) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var count := r.u8()
	if count > HOST_MOST:
		r.failed = true
		return rows
	for i in count:
		var row := {"number": r.u8(), "pos": r.flat()}
		row["pos"].y = r._metres()
		row["yaw"] = r.yaw()
		row["clip"] = r.u8()
		row["phase"] = r.share()
		row["speed"] = r.u8() / 32.0
		rows.append(row)
	return rows


static func _put_hero(w: StreamPeerBuffer, pose: Dictionary) -> void:
	_put_vector(w, pose["pos"])
	_put_flat(w, pose["velocity"])
	w.put_u8(_pack_yaw(pose["yaw"]))
	w.put_u8(int(pose["clip"]))
	w.put_u8(_pack_share(pose["phase"]))
	w.put_u16(clampi(int(pose["hp"]), 0, 65535))
	w.put_u16(clampi(int(pose["max_hp"]), 1, 65535))
	w.put_u8(int(pose["flags"]))
	_put_flat(w, pose["aim"])
	var lift: Vector3 = pose["lift"]
	for axis in 3:
		w.put_8(clampi(roundi(lift[axis] * 10.0), -127, 127))
	w.put_u8(int(pose["weapon"]))


static func _get_hero(r: Reader) -> Dictionary:
	return {"pos": r.vector(), "velocity": r.flat(), "yaw": r.yaw(), "clip": r.u8(), "phase": r.share(),
		"hp": r.u16(), "max_hp": r.u16(), "flags": r.u8(), "aim": r.flat(),
		"lift": Vector3(r.s8(), r.s8(), r.s8()) / 10.0, "weapon": r.u8()}


static func _put_unit(w: StreamPeerBuffer, unit: Dictionary) -> void:
	w.put_u16(int(unit["id"]))
	w.put_u8(int(unit["type"]))
	_put_flat(w, unit["pos"])
	w.put_u8(_pack_yaw(unit["yaw"]))
	w.put_u8(_pack_share(unit["hp"]))
	w.put_u32(int(unit["max_hp"]))
	w.put_u16(int(unit["wave"]))
	w.put_float(unit["size"])
	w.put_u8(int(unit["look"]))
	w.put_u8(int(unit["armour"]))
	# Above 1 for a boss, so no shares.
	for i in 4:
		w.put_float((unit["pays"] as Vector4)[i])


static func _get_unit(r: Reader) -> Dictionary:
	var unit := {"id": r.u16(), "type": r.u8(), "pos": r.flat(), "yaw": r.yaw(), "hp": r.share(), "max_hp": r.u32(),
		"wave": r.u16(), "size": r.number(), "look": r.u8(), "armour": r.u8(), "pays": Vector4(r.number(), r.number(), r.number(), r.number())}
	if int(unit["type"]) >= UNIT_SCENES.size() or int(unit["armour"]) >= Enums.BossPhase.size():
		r.failed = true
	return unit


## Reads fields and remembers when one was missing or not a real number.
class Reader:
	var failed := false
	var _bytes: PackedByteArray
	var _at := 0

	func _init(bytes: PackedByteArray) -> void:
		_bytes = bytes

	func at_end() -> bool:
		return _at == _bytes.size()

	func _take(count: int) -> int:
		if failed or _at + count > _bytes.size():
			failed = true
			return -1
		_at += count
		return _at - count

	func u8() -> int:
		var at := _take(1)
		return _bytes.decode_u8(at) if at >= 0 else 0

	func s8() -> int:
		var at := _take(1)
		return _bytes.decode_s8(at) if at >= 0 else 0

	func u16() -> int:
		var at := _take(2)
		return _bytes.decode_u16(at) if at >= 0 else 0

	func s16() -> int:
		var at := _take(2)
		return _bytes.decode_s16(at) if at >= 0 else 0

	func u32() -> int:
		var at := _take(4)
		return _bytes.decode_u32(at) if at >= 0 else 0

	func u64() -> int:
		var at := _take(8)
		return _bytes.decode_u64(at) if at >= 0 else 0

	func number() -> float:
		var at := _take(4)
		return _finite(_bytes.decode_float(at)) if at >= 0 else 0.0

	func wide_number() -> float:
		var at := _take(8)
		return _finite(_bytes.decode_double(at)) if at >= 0 else 0.0

	func _finite(value: float) -> float:
		if is_finite(value):
			return value
		failed = true
		return 0.0

	func _metres() -> float:
		var at := _take(2)
		return _bytes.decode_s16(at) / 100.0 if at >= 0 else 0.0

	func flat() -> Vector3:
		var x := _metres()
		return Vector3(x, 0.0, _metres())

	func vector() -> Vector3:
		var x := _metres()
		var y := _metres()
		return Vector3(x, y, _metres())

	func yaw() -> float:
		return u8() / 256.0 * TAU

	func share() -> float:
		return u8() / 255.0

	func value(type: Variant.Type) -> Variant:
		var length := u16()
		var from := _take(length)
		var got: Variant = null
		# The first word names the type: checked first, so junk is not even looked into.
		if from >= 0 and length >= 4 and _bytes.decode_u16(from) == type:
			got = bytes_to_var(_bytes.slice(from, from + length))
		if typeof(got) != type:
			failed = true
			return [] if type == TYPE_ARRAY else {}
		return got

	## A string as put_utf8_string writes it, refused when longer than most characters.
	func text(most: int) -> String:
		var at := _take(4)
		var length := _bytes.decode_u32(at) if at >= 0 else 0
		if length > most * 4:
			failed = true
			return ""
		var from := _take(length)
		if from < 0:
			return ""
		return _bytes.slice(from, from + length).get_string_from_utf8().left(most)
#endregion
