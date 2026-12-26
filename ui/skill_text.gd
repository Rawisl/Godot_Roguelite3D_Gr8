class_name SkillText
extends RefCounted
## The words of a skill with its numbers read from its SkillData, so a balance change shows in the
## text by itself. A translation writes {key} for a key of SkillData.values: it becomes the value at the
## given skill level and tier with its unit (the same as the detail panel's rows). {key:pct} writes a
## share as a percent (0.5 -> 50%), {key:num} the plain number. A {key} the skill does not have stays
## as it is, so a test can find it.

static var _pattern: RegEx


## The skill's description with its numbers filled.
static func description(data: SkillData, level: int = 1, high: bool = false) -> String:
	if data == null or data.description_key == &"":
		return ""
	return fill(TranslationServer.translate(data.description_key), data, level, high)


## The names of the enemies a passive card answers best that can come in the run of tree, as one line; empty when it
## names none of them.
static func counters(data: SkillData, tree: SceneTree) -> String:
	if data == null or data.counters.is_empty() or tree == null:
		return ""
	var waves := tree.get_first_node_in_group(&"wave_manager") as WaveManager
	var names := PackedStringArray()
	for id in data.counters:
		if waves == null or waves.wave_script == null or waves.wave_script.enemy_ids.has(id):
			names.append(TranslationServer.translate("enemy.%s" % id))
	return UiFormat.tr_fmt(&"reward.card.counters", {"names": ", ".join(names)}) if not names.is_empty() else ""


## Every {key}, {key:pct} and {key:num} of text filled from the skill's values.
static func fill(text: String, data: SkillData, level: int = 1, high: bool = false) -> String:
	if data == null or not text.contains("{"):
		return text
	if _pattern == null:
		_pattern = RegEx.create_from_string("\\{([a-z_]+)(?::(pct|num))?\\}")
	var out := ""
	var from := 0
	for found in _pattern.search_all(text):
		var key := StringName(found.get_string(1))
		out += text.substr(from, found.get_start() - from)
		from = found.get_end()
		if not data.values.has(key):
			out += found.get_string()
			continue
		var value := tier_value(data, key, level, high)
		match found.get_string(2):
			"pct":
				out += "%s%%" % UiFormat.num(value * 100.0)
			"num":
				out += UiFormat.num(value)
			_:
				out += value_text(key, value)
	return out + text.substr(from)


## The value of a key as one hit of the skill deals it: the table's number, or for Blade Rain's high tier
## the hit of one of its big swords.
static func tier_value(data: SkillData, key: StringName, level: int, high: bool) -> float:
	var value := data.get_tier_value(key, level, high)
	if data.id == &"blade_rain":
		value *= BladeRainSkill.sword_scale(key, high)
	return value


## A value of a skill key with its unit: percent for damage, metres for areas and reach, seconds for
## durations, metres a second for a pull, degrees for a cone, a percent for a share (slow, attack speed).
static func value_text(key: StringName, value: float) -> String:
	var number := UiFormat.num(value)
	if key in SkillDetailPanel.DAMAGE_KEYS:
		return "%s%%" % number
	if key == &"cone":
		return "%s°" % number
	if key == &"cost_pct" or key == &"slow" or key == &"attack_speed":
		return "%s%%" % UiFormat.num(value * 100.0)
	# How far the enemies slide out (the nudge of wind step, torrent and the spirit shield), in metres.
	if key == &"push" or key == &"burst_push" or key == &"back":
		return "%s m" % number
	if key == &"pull_speed":
		return "%s m/s" % number
	if key in SkillCollection.CONFIG.area_keys or key in [&"cast_range", &"jump_range", &"bounce_range", &"touch_radius",
			&"hit_radius", &"trigger_radius", &"star_radius"]:
		return "%s m" % number
	if key in SkillCollection.CONFIG.duration_keys or key in [&"hit_interval", &"fuse", &"freeze", &"shield_time"]:
		return "%s s" % number
	return number
