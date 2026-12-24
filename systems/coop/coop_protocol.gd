class_name CoopProtocol
extends RefCounted
## Packets of the co-op prototype: what goes over the wire and how it is packed. Every packet is one
## byte of kind and then fixed fields. decode() trusts nothing: a packet that is too short, too long,
## of an unknown kind or with a number that is not finite comes back as an empty Dictionary.
## Times are game seconds on the server's clock.

## Both sides refuse to play with another version. Raise it whenever a packet changes.
const VERSION := 2
## A client never sends a packet longer than this.
const MAX_CLIENT_PACKET := 256
const NAME_MAX := 16
const MAX_ENEMIES := 200
## Metres from the origin a position may lie, well past the edge of any map.
const WORLD_LIMIT := 320.0

enum Kind {
	# Client to server.
	HELLO = 1, HERO, HIT, TAUNT, PING, SWING_RESULT, RESYNC,
	# Server to client.
	WELCOME = 32, REJECT, SNAPSHOT, PONG, FULL,
	SPAWN, DEATH, SWING, SWING_LAND, SWING_CUT, SHOT, END,
}
## Sent once and in order: each carries the sequence number that shows a lost one.
const EVENTS: Array[Kind] = [Kind.SPAWN, Kind.DEATH, Kind.SWING, Kind.SWING_LAND, Kind.SWING_CUT, Kind.SHOT, Kind.END]

enum Reject { VERSION = 1, FULL, BAD_PACKET }

## Flags of a hero.
const HERO_DODGING := 1
const HERO_DEAD := 2
## Not on the field: in the fortress quarter, or its client has gone silent.
const HERO_AWAY := 4
const HERO_UNTOUCHABLE := 8

## Units on the wire: index into this list.
const UNITS: Array[StringName] = [&"grunt", &"archer"]
const UNIT_SCENES: Array[String] = ["res://entities/enemy/grunt.tscn", "res://entities/enemy/archer.tscn"]


#region Client to server
static func hello(player_name: String) -> PackedByteArray:
	var w := _start(Kind.HELLO)
	w.put_u16(VERSION)
	w.put_utf8_string(player_name.left(NAME_MAX))
	return w.data_array


## ack: time of the newest snapshot received, so the server can stop sending to a blocked line.
static func hero(pose: Dictionary, ack: float) -> PackedByteArray:
	var w := _start(Kind.HERO)
	_put_hero(w, pose)
	w.put_float(ack)
	return w.data_array


## shown_at: the moment of the fight the player was looking at when the hit landed. struck_at: the server's
## time when it did; in a stall the picture stands still while the player's sword does not.
static func hit(id: int, shown_at: float, struck_at: float, from: Vector3, info: DamageInfo) -> PackedByteArray:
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
	return w.data_array


static func taunt(id: int, seconds: float) -> PackedByteArray:
	var w := _start(Kind.TAUNT)
	w.put_u16(id)
	w.put_float(seconds)
	return w.data_array


static func ping(sent_usec: int) -> PackedByteArray:
	var w := _start(Kind.PING)
	w.put_u64(sent_usec)
	return w.data_array


static func swing_result(id: int, was_hit: bool) -> PackedByteArray:
	var w := _start(Kind.SWING_RESULT)
	w.put_u16(id)
	w.put_u8(int(was_hit))
	return w.data_array


static func resync() -> PackedByteArray:
	return _start(Kind.RESYNC).data_array
#endregion


#region Server to client
static func welcome(slot: int, now: float, unix_zero: float) -> PackedByteArray:
	var w := _start(Kind.WELCOME)
	w.put_u8(slot)
	w.put_float(now)
	w.put_double(unix_zero)
	return w.data_array


static func reject(reason: Reject) -> PackedByteArray:
	var w := _start(Kind.REJECT)
	w.put_u8(reason)
	return w.data_array


static func pong(sent_usec: int, now: float) -> PackedByteArray:
	var w := _start(Kind.PONG)
	w.put_u64(sent_usec)
	w.put_double(now)
	return w.data_array


## heroes: poses with "slot" and "name"; enemies: {id, pos, yaw, clip, phase, speed, hp}.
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
		w.put_8(clampi(roundi((unit["pos"] as Vector3).y * 10.0), -127, 127))
		w.put_u8(_pack_yaw(unit["yaw"]))
		w.put_u8(int(unit["clip"]))
		w.put_u8(_pack_share(unit["phase"]))
		w.put_u8(clampi(roundi(float(unit["speed"]) * 32.0), 0, 255))
		w.put_u8(_pack_share(unit["hp"]))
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


static func death(seq: int, now: float, id: int, killer: int) -> PackedByteArray:
	var w := _start_event(Kind.DEATH, seq, now)
	w.put_u16(id)
	w.put_u8(killer)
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
		Kind.TAUNT:
			out["id"] = r.u16()
			out["seconds"] = r.number()
		Kind.PING:
			out["sent"] = r.u64()
		Kind.SWING_RESULT:
			out["id"] = r.u16()
			out["hit"] = r.u8() == 1
		Kind.RESYNC:
			pass
		Kind.WELCOME:
			out["slot"] = r.u8()
			out["now"] = r.number()
			out["unix_zero"] = r.wide_number()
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
				unit["pos"].y = r.s8() / 10.0
				unit["yaw"] = r.yaw()
				unit["clip"] = r.u8()
				unit["phase"] = r.share()
				unit["speed"] = r.u8() / 32.0
				unit["hp"] = r.share()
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


static func _put_hero(w: StreamPeerBuffer, pose: Dictionary) -> void:
	_put_vector(w, pose["pos"])
	_put_flat(w, pose["velocity"])
	w.put_u8(_pack_yaw(pose["yaw"]))
	w.put_u8(int(pose["clip"]))
	w.put_u8(_pack_share(pose["phase"]))
	w.put_u16(clampi(int(pose["hp"]), 0, 65535))
	w.put_u16(clampi(int(pose["max_hp"]), 1, 65535))
	w.put_u8(int(pose["flags"]))


static func _get_hero(r: Reader) -> Dictionary:
	return {"pos": r.vector(), "velocity": r.flat(), "yaw": r.yaw(), "clip": r.u8(), "phase": r.share(),
		"hp": r.u16(), "max_hp": r.u16(), "flags": r.u8()}


static func _put_unit(w: StreamPeerBuffer, unit: Dictionary) -> void:
	w.put_u16(int(unit["id"]))
	w.put_u8(int(unit["type"]))
	_put_flat(w, unit["pos"])
	w.put_u8(_pack_yaw(unit["yaw"]))
	w.put_u8(_pack_share(unit["hp"]))


static func _get_unit(r: Reader) -> Dictionary:
	var unit := {"id": r.u16(), "type": r.u8(), "pos": r.flat(), "yaw": r.yaw(), "hp": r.share()}
	if int(unit["type"]) >= UNITS.size():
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
