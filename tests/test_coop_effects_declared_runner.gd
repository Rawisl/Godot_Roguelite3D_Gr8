extends Node
## Run headless: godot --headless res://tests/test_coop_effects_declared_runner.tscn
## Reads the sources and fails, with file and line, when an effect, a call, a passive card or a boss was added that the
## players of a co-op run would not get (systems/coop/EFFECTS.md). Builds no scene.

const SOURCES: Array[String] = ["res://art", "res://audio", "res://entities", "res://levels", "res://systems"]
## Where bosses ask for their effects.
const BOSS_CODE: Array[String] = ["res://entities/enemy/demon/boss/", "res://entities/enemy/stakes/", "res://levels/cave/enemies/",
	"res://entities/enemy/bulwark.gd", "res://entities/enemy/skeletal_centipede.gd"]
const SKIPPED: Array[String] = ["/demon_lord/", "/cutscene/", "/preview/", "/breaks/", "_death.gd", "_model.gd"]
## Effects a boss asks for that reach the players another way: "Class.function" -> why.
const SHOWN_OTHERWISE: Dictionary[String, String] = {
	"AbyssSparks.stream": "the copy builds it itself, by the call of the boss it hangs on",
	"AbyssBladeFire.hang_on": "the copy hangs it itself, by the calls that light and turn its blades",
	"AbyssFire.set_tongue": "sets one tongue of a fire that is already there",
	"BroodFire.set_flame": "sets one flame of a bed that is already there",
	"DragonFlame.fill": "fills a mesh that is already there",
	"DragonFlame.put": "sets one flame of a mesh that is already there",
}
## Functions that give their own effect back and need no refine: "Class.function" -> why.
const NOT_REFINED: Dictionary[String, String] = {}
## Boss ids whose scene has another name.
const SCENE_OF: Dictionary[String, String] = {
	"gatebreaker": "bulwark", "iron_wall": "bulwark", "butcher": "bulwark",
	"white_bone": "skeletal_centipede", "stinger": "skeletal_centipede", "night_blade": "skeletal_centipede",
	"viem_long": "dragon_boss",
}
const MODES: Array[StringName] = [&"campaign", &"cave", &"inferno", &"dark_point"]
const CARD_BASE := "res://systems/skill/passive/passive_effect.gd"

## Where the swords' numbers are read, and what of each the others see: "file:function" that draws it from that number,
## or why it is nothing to draw. A new effect of a sword comes with a new number, so one left out fails here.
const SWORD_CODE := "res://entities/commander/"
const SWORD_PARAMS: Dictionary[StringName, String] = {
	&"ally_blast_mult": "the demons it calls up are not shown to the others yet",
	&"ally_blast_radius": "the demons it calls up are not shown to the others yet",
	&"ally_count": "the demons it calls up are not shown to the others yet",
	&"ally_damage_mult": "the demons it calls up are not shown to the others yet",
	&"ally_time": "the demons it calls up are not shown to the others yet",
	&"bolt_damage_pct": "what it does to the units, which the server tells",
	&"bolt_radius": "res://entities/commander/thunder_dragon.gd:_touch",
	&"boss_chance": "the demons it calls up are not shown to the others yet",
	&"boss_elite_max": "the demons it calls up are not shown to the others yet",
	&"boss_units": "the demons it calls up are not shown to the others yet",
	&"burn_duration": "what it does to the units, which the server tells",
	&"burn_total_pct": "what it does to the units, which the server tells",
	&"chain_damage_pct": "what it does to the units, which the server tells",
	&"chain_max_targets": "what it does to the units, which the server tells",
	&"chain_radius": "what it does to the units, which the server tells",
	&"combo_swings": "which swings come is told by the clips",
	&"dragon_charges": "res://entities/commander/dragon_swings.gd:show_full",
	&"dragon_time": "res://systems/coop/coop_ally_sword.gd:_holds_dragons",
	&"elite_max": "the demons it calls up are not shown to the others yet",
	&"elite_min": "the demons it calls up are not shown to the others yet",
	&"floor_duration": "res://systems/coop/coop_ally_fx.gd:_land_blow",
	&"freeze_damage_pct": "what it does to the units, which the server tells",
	&"freeze_duration": "res://systems/coop/coop_ally_sword.gd:freeze",
	&"freeze_radius": "res://systems/coop/coop_ally_sword.gd:freeze",
	&"frost_duration": "what it does to the units, which the server tells",
	&"frost_slow_pct": "what it does to the units, which the server tells",
	&"ground_arm_deg": "res://entities/commander/burning_ground.gd:arms_of",
	&"ground_arms": "res://entities/commander/burning_ground.gd:arms_of",
	&"ground_duration": "res://entities/commander/burning_ground.gd:lay",
	&"ground_length": "res://entities/commander/burning_ground.gd:lay",
	&"ground_total_pct": "what it does to the units, which the server tells",
	&"ground_width": "res://entities/commander/burning_ground.gd:lay",
	&"heaven_radius": "res://entities/commander/heaven_bolts.gd:_aim",
	&"knockback_mult": "what it does to the units, which the server tells",
	&"last_arc_deg": "what it does to the units, which the server tells",
	&"last_blow_mult": "what it does to the units, which the server tells",
	&"launch_stun": "what it does to the units, which the server tells",
	&"leap_distance": "res://entities/commander/dragon_swings.gd:gather_storm",
	&"lifesteal": "heals its holder, whose health is told",
	&"magic_share": "what it does to the units, which the server tells",
	&"move_speed_mult": "their fox moves as told",
	&"rage_max": "the demons it calls up are not shown to the others yet",
	&"shock_chains": "what it does to the units, which the server tells",
	&"shock_radius": "res://entities/commander/thunder_shock.gd:send",
	&"slam_every": "res://systems/coop/coop_ally_sword.gd:_on_cut_begun",
	&"storm_bolt_damage_pct": "what it does to the units, which the server tells",
	&"storm_bolt_radius": "res://entities/commander/heaven_bolts.gd:tick",
	&"storm_bolts": "res://entities/commander/heaven_bolts.gd:rain",
	&"storm_height": "what it does to the units, which the server tells",
	&"storm_push": "what it does to the units, which the server tells",
	&"storm_radius": "what it does to the units, which the server tells",
	&"storm_time": "res://entities/commander/sword_tornadoes.gd:call_up",
	&"swift_attack_speed_mult": "their swings keep the pace of their clips",
	&"swing_arc_deg": "what it does to the units, which the server tells",
	&"swing_targets": "what it does to the units, which the server tells",
	&"tornado_angle": "res://entities/commander/sword_tornadoes.gd:_break_storm",
	&"tornado_count": "res://entities/commander/sword_tornadoes.gd:_break_storm",
	&"tornado_height": "what it does to the units, which the server tells",
	&"tornado_radius": "what it does to the units, which the server tells",
	&"tornado_speed": "res://entities/commander/sword_tornadoes.gd:_break_storm",
	&"tornado_time": "res://entities/commander/sword_tornadoes.gd:_break_storm",
	&"turn_chance": "the demons it calls up are not shown to the others yet",
	&"turn_damage_pct": "what it does to the units, which the server tells",
	&"turn_radius": "res://entities/commander/dragon_swings.gd:turn",
	&"wear_mult": "what it does to the units, which the server tells",
}
## The sword effects the commander loads that the others are not shown -> why.
const SWORD_NOT_SHOWN: Dictionary[String, String] = {}
## What draws the swords of the other players.
const SWORD_COPIES: Array[String] = ["res://systems/coop/coop_ally_sword.gd", "res://systems/coop/coop_ally_fx.gd"]

var _passed := 0
var _failed := 0
## Path -> source.
var _code: Dictionary[String, String] = {}


func _ready() -> void:
	for root in SOURCES:
		_read(root)
	test_reader()
	test_rules_on_samples()
	_none(_wrong_echoes(), "every echo names its file, its own static function and all its arguments")
	_none(_silent_makers(), "every file in ECHOED tells of something")
	_none(_wrong_repeats(), "every repeat is in a file the players build, with its arguments")
	_none(_gone_files(), "every listed file is there")
	_none(_wrong_limb_calls(), "every act_out names a function of LIMB_CALLS, with arguments that fit it")
	_none(_unused_limbs(), "every name in LIMB_CALLS is told somewhere")
	_none(_bare_each_tick(), "what comes each tick is in LIMB_CALLS and takes an argument")
	_none(_wrong_refines(), "every refine is in a file whose things the players know, with its arguments")
	_none(_unrefined_chains(), "every function that adds to a tracked effect tells of it")
	_none(_untold_effects(), "every effect a boss asks for is told to the players")
	_none(_unlisted_cards(_card_ids(), CoopCards.CARDS, CoopCards.NOT_SHOWN), "every passive card is shown to the others or says why not")
	_none(_wrong_card_tells(), "every tell of a card is a move of CoopCards in the function of that name, and every move is told")
	_none(_wrong_card_states(), "every card packs as many values as CoopCards says")
	_none(_own_listening(), "no card connects in _ready, plays a sound or draws the mark past PassiveEffect")
	test_card_rules_on_samples()
	_none(_unlisted_params(SWORD_PARAMS), "every number of a sword says what the others see of it")
	_none(_unshown_sword_scenes(SWORD_NOT_SHOWN), "every sword effect the commander loads is drawn by the others or says why not")
	_none(_wrong_swords(), "every sword of CoopCards is a weapon, packs what it says and names numbers its weapon has")
	_none(_wrong_sword_tells(), "every move of a sword is told in one place, with its arguments")
	test_sword_rules_on_samples()
	test_boss_scenes()
	print("TEST SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func assert_true(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
		print("  [PASS] ", what)
	else:
		_failed += 1
		printerr("  [FAIL] ", what)


func _none(wrong: Array[String], what: String) -> void:
	assert_true(wrong.is_empty(), what if wrong.is_empty() else "%s: %s" % [what, ", ".join(wrong)])


func _read(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_read(folder.path_join(sub))
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			var path := folder.path_join(file)
			_code[path] = FileAccess.get_file_as_string(path).replace("\r\n", "\n")


## The parts of the list that opens at `from` (a bracket), split at its own commas.
static func _items(text: String, from: int) -> PackedStringArray:
	var out := PackedStringArray()
	var depth := 0
	var current := ""
	var quote := ""
	for i in range(from, text.length()):
		var c := text[i]
		if not quote.is_empty():
			if c == quote and text[i - 1] != "\\":
				quote = ""
		elif c == "\"" or c == "'":
			quote = c
		elif c in ["(", "[", "{"]:
			depth += 1
			if depth == 1:
				continue
		elif c in [")", "]", "}"]:
			depth -= 1
			if depth == 0:
				break
		elif c == "," and depth == 1:
			out.append(current.strip_edges())
			current = ""
			continue
		current += c
	if not current.strip_edges().is_empty():
		out.append(current.strip_edges())
	return out


## Every declared function of a source: name -> {"count": parameters, "static": bool, "returns": type, "line": int}.
static func _functions(text: String) -> Dictionary:
	var out := {}
	var pattern := RegEx.create_from_string("(?m)^(static )?func (\\w+)\\(")
	for found in pattern.search_all(text):
		var open := found.get_end() - 1
		var close := _closing(text, open)
		var colon := text.find(":\n", close)
		var tail := text.substr(close + 1, colon - close - 1).strip_edges()
		out[found.get_string(2)] = {"count": _items(text, open).size(), "required": _required(text, open), "static": not found.get_string(1).is_empty(),
				"returns": tail.trim_prefix("->").strip_edges(), "line": text.count("\n", 0, found.get_start()) + 1}
	return out


## How many of the parameters of the list opening at `open` have no default.
static func _required(text: String, open: int) -> int:
	return Array(_items(text, open)).filter(func(part: String) -> bool: return not part.contains("=")).size()


static func _closing(text: String, open: int) -> int:
	var depth := 0
	for i in range(open, text.length()):
		if text[i] == "(":
			depth += 1
		elif text[i] == ")":
			depth -= 1
			if depth == 0:
				return i
	return text.length()


## The calls of `call` in a source: {"at": "file:line", "args": parts, "in": the function around it}.
func _calls(path: String, call_of: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var text := _code[path]
	var from := text.find(call_of + "(")
	var header := RegEx.create_from_string("(?m)^(static )?func (\\w+)\\(")
	while from >= 0:
		var around := ""
		for found in header.search_all(text.substr(0, from)):
			around = found.get_string(2)
		var line_start := text.rfind("\n", from) + 1
		if not text.substr(line_start, from - line_start).contains("#"):
			out.append({"at": "%s:%d" % [path.get_file(), text.count("\n", 0, from) + 1],
					"args": _items(text, from + call_of.length()), "in": around})
		from = text.find(call_of + "(", from + 1)
	return out


static func _name_of(part: String) -> StringName:
	return StringName(part.trim_prefix("&").trim_prefix("\"").trim_suffix("\""))


func test_reader() -> void:
	var sample := "static func make(a: int, b := Vector3(1, 2, 3)) -> Node3D:\n\tCoopMode.echo(&\"x\", &\"make\",\n\t\t\t[a])\n"
	var args := _items(sample, sample.find("echo(") + 4)
	var known: Dictionary = _functions(sample)["make"]
	assert_true(known["count"] == 2 and known["required"] == 1 and args.size() == 3 and _items(args[2], 0).size() == 1,
			"the reader counts nested and broken lines, so a missing argument shows (%s)" % [args])


## Each rule against a few lines that break it, and one that does not.
func test_rules_on_samples() -> void:
	var sear := "res://art/vfx/dragon/dragon_sear.gd"
	var vfx := "res://art/vfx/sample/sample_fx.gd"
	var boss := "res://entities/enemy/demon/boss/sample/sample_boss.gd"
	var made := "class_name SampleFx\nextends SampleBase\n\n\nstatic func pop(at: Vector3) -> SampleFx:\n\treturn null\n\n\nstatic func flash(at: Vector3) -> void:\n\tpass\n"
	var base := "class_name SampleBase\nextends MeshInstance3D\n"
	var asks := "func a() -> void:\n\tSampleFx.pop(Vector3.ZERO)\n\tSampleFx.flash(Vector3.ZERO)\n"
	var kept := _code
	_code = {vfx: made, "res://art/vfx/sample/sample_base.gd": base, boss: asks}
	var effects := _untold_effects()
	_code = {sear: "static func lay(a: int, b: int = 1) -> void:\n\tCoopMode.echo(&\"dragon_sear\", &\"lay\", [a])\n"}
	var echoes := _wrong_echoes()
	_code = {boss: "func act(m: StringName, t: float, s: float = 0.0) -> void:\n\tCoopMode.act_out(self, &\"act\", [m, t, s, 1])\n"}
	var extra := _wrong_limb_calls()
	_code = {boss: "func act(m: StringName, t: float, s: float = 0.0) -> void:\n\tCoopMode.act_out(self, &\"act\", [m, t])\n"}
	var fine := _wrong_limb_calls()
	_code = {boss: "func hop() -> void:\n\tCoopMode.act_out(self, &\"hop\", [])\n"}
	var unknown := _wrong_limb_calls()
	_code = {boss: "func aim() -> void:\n\tpass\n"}
	var bare := _bare_each_tick()
	_code = {vfx: "class_name SampleFx\nextends MeshInstance3D\n\n\nstatic func pop() -> SampleFx:\n\tCoopMode.track(null)\n\treturn null\n\n\nfunc more() -> SampleFx:\n\treturn self\n"}
	var chain := _unrefined_chains()
	_code = {boss: "func build(a: int) -> void:\n\tCoopMode.repeat(self, &\"build\", [a])\n"}
	var repeats := _wrong_repeats()
	_code = kept
	assert_true(effects.size() == 2, "a static effect without echo is caught, with a node back or nothing (%s)" % [effects])
	assert_true(echoes.size() == 1, "so is an echo short of a parameter with a default")
	assert_true(extra.size() == 1 and fine.is_empty() and unknown.size() == 1, "and an act_out with too many, or of no known name, but not one without a default")
	assert_true(bare.has("aim"), "and a call of each tick that takes nothing")
	assert_true(chain.size() == 1, "and an added function without refine")
	assert_true(repeats.size() == 1, "and a repeat in a file the players do not build")


func _wrong_echoes() -> Array[String]:
	var wrong: Array[String] = []
	for path in _code:
		for one in _calls(path, "CoopMode.echo"):
			var args: PackedStringArray = one["args"]
			if args.size() != 3 or not args[2].begins_with("["):
				continue
			var method := String(_name_of(args[1]))
			var known: Dictionary = _functions(_code[path]).get(method, {})
			if CoopScenery.ECHOED.get(_name_of(args[0]), "") != path or known.is_empty() or not known["static"] or one["in"] != method \
					or known["count"] != _items(args[2], 0).size():
				wrong.append(one["at"])
	return wrong


func _silent_makers() -> Array[String]:
	var silent: Array[String] = []
	for path: String in CoopScenery.ECHOED.values():
		if _calls(path, "CoopMode.echo").is_empty():
			silent.append(path.get_file())
	return silent


static func _fits(known: Dictionary, given: int) -> bool:
	return given >= known["required"] and given <= known["count"]


## Whether the players build what this file makes: it is listed, or a listed one extends it.
func _is_built_there(path: String) -> bool:
	var listed: Array[String] = CoopThings.BY_CALLS + CoopThings.BY_FIELDS
	if path in listed:
		return true
	var found := RegEx.create_from_string("(?m)^class_name (\\w+)").search(_code.get(path, ""))
	var base := found.get_string(1) if found != null else ""
	return listed.any(func(other: String) -> bool:
		var source: String = _code.get(other, "")
		return source.contains("extends \"%s\"" % path) or not base.is_empty() and source.contains("extends %s\n" % base))


func _wrong_repeats() -> Array[String]:
	var wrong: Array[String] = []
	for path in _code:
		for one in _calls(path, "CoopMode.repeat"):
			var args: PackedStringArray = one["args"]
			if args.size() != 3 or args[0] != "self" or not args[2].begins_with("["):
				continue
			var known: Dictionary = _functions(_code[path]).get(String(_name_of(args[1])), {})
			if not _is_built_there(path) or known.is_empty() or not _fits(known, _items(args[2], 0).size()):
				wrong.append(one["at"])
	return wrong


func _gone_files() -> Array[String]:
	var listed: Array[String] = CoopThings.BY_CALLS + CoopThings.BY_FIELDS + CoopScenery.PROPS + CoopScenery.WORN
	for path: String in CoopThings.BY_STATE:
		listed.append(path)
	var gone: Array[String] = []
	for path in listed:
		if not FileAccess.file_exists(path):
			gone.append(path)
	return gone


## Every declared function of the sources read, by name.
func _by_name() -> Dictionary:
	var out := {}
	for path in _code:
		var known := _functions(_code[path])
		for name: String in known:
			if not out.has(name):
				out[name] = []
			out[name].append(known[name])
	return out


func _wrong_limb_calls() -> Array[String]:
	var all := _by_name()
	var wrong: Array[String] = []
	for path in _code:
		for one in _calls(path, "CoopMode.act_out"):
			var args: PackedStringArray = one["args"]
			if args.size() != 3 or not args[2].begins_with("["):
				continue
			var method := String(_name_of(args[1]))
			var given := _items(args[2], 0).size()
			var here: Dictionary = _functions(_code[path]).get(method, {})
			# A call on another node is to any function of that name that takes them.
			var fits: bool = not here.is_empty() and _fits(here, given) if args[0] == "self" \
					else (all.get(method, []) as Array).any(func(known: Dictionary) -> bool: return _fits(known, given))
			if StringName(method) not in CoopScenery.LIMB_CALLS or not fits:
				wrong.append(one["at"])
	return wrong


func _unused_limbs() -> Array[String]:
	var used := {}
	for path in _code:
		for one in _calls(path, "CoopMode.act_out"):
			if one["args"].size() == 3:
				used[_name_of(one["args"][1])] = true
	var unused: Array[String] = []
	for method in CoopScenery.LIMB_CALLS:
		if not used.has(method):
			unused.append(String(method))
	return unused


func _bare_each_tick() -> Array[String]:
	var all := _by_name()
	var bare: Array[String] = []
	for method in CoopScenery.EACH_TICK:
		if method not in CoopScenery.LIMB_CALLS or not (all.get(String(method), []) as Array).any(func(known: Dictionary) -> bool: return known["count"] > 0):
			bare.append(String(method))
	return bare


func _wrong_refines() -> Array[String]:
	var wrong: Array[String] = []
	for path in _code:
		if path == "res://systems/coop/coop_mode.gd":
			continue
		for one in _calls(path, "CoopMode.refine"):
			var args: PackedStringArray = one["args"]
			var known: Dictionary = _functions(_code[path]).get(String(_name_of(args[1])), {})
			var heard: bool = _code[path].contains("CoopMode.track(") or path in CoopThings.BY_CALLS
			if not heard or known.is_empty() or not _fits(known, _items(args[2], 0).size()):
				wrong.append(one["at"])
	return wrong


func _unrefined_chains() -> Array[String]:
	var wrong: Array[String] = []
	for path in _code:
		if not path.begins_with("res://art/vfx/") or not _code[path].contains("CoopMode.track("):
			continue
		var found := RegEx.create_from_string("(?m)^class_name (\\w+)").search(_code[path])
		if found == null:
			continue
		var known := _functions(_code[path])
		for method: String in known:
			if known[method]["static"] or method.begins_with("_") or known[method]["returns"] != found.get_string(1):
				continue
			var key := "%s.%s" % [found.get_string(1), method]
			if not _calls(path, "CoopMode.refine").any(func(one: Dictionary) -> bool: return one["in"] == method) and not NOT_REFINED.has(key):
				wrong.append("%s:%d %s" % [path.get_file(), known[method]["line"], key])
	return wrong


## Whether the class a script names is drawn in the world, following what it extends to the engine's class.
func _is_drawn(path: String, classes: Dictionary) -> bool:
	var parent := RegEx.create_from_string("(?m)^extends (\\w+)").search(_code[path])
	while parent != null and classes.has(parent.get_string(1)):
		parent = RegEx.create_from_string("(?m)^extends (\\w+)").search(_code[classes[parent.get_string(1)]])
	return parent != null and parent.get_string(1).ends_with("3D")


func _untold_effects() -> Array[String]:
	var classes := {}
	var named := RegEx.create_from_string("(?m)^class_name (\\w+)")
	for path in _code:
		var found := named.search(_code[path])
		if found != null:
			classes[found.get_string(1)] = path
	# "Class.function" of every static that draws -> whether it tells of itself.
	var makers := {}
	for name: String in classes:
		var path: String = classes[name]
		if not path.begins_with("res://art/vfx/") or not _is_drawn(path, classes):
			continue
		var known := _functions(_code[path])
		for method: String in known:
			var back: String = known[method]["returns"]
			if known[method]["static"] and not method.begins_with("_") and (back in [name, "void", "Node3D"] or back.ends_with("Instance3D")):
				makers["%s.%s" % [name, method]] = _calls(path, "CoopMode.echo").any(func(one: Dictionary) -> bool: return one["in"] == method)
	var wrong: Array[String] = []
	var call_of := RegEx.create_from_string("\\b([A-Z]\\w+)\\.([a-z]\\w*)\\(")
	for path in _code:
		if not BOSS_CODE.any(func(root: String) -> bool: return path.begins_with(root)) or SKIPPED.any(func(part: String) -> bool: return path.contains(part)):
			continue
		# What the players build or play themselves draws its own effects there.
		if _is_built_there(path) or CoopThings.BY_STATE.has(path) or path in CoopScenery.DRAWN_THERE:
			continue
		for found in call_of.search_all(_code[path]):
			var key := "%s.%s" % [found.get_string(1), found.get_string(2)]
			if makers.has(key) and not makers[key] and not SHOWN_OTHERWISE.has(key):
				wrong.append("%s:%d %s" % [path.get_file(), _code[path].count("\n", 0, found.get_start()) + 1, key])
	return wrong


static func _card_ids() -> Array:
	return PassiveRunner.PASSIVES.map(func(data: SkillData) -> StringName: return data.id)


static func _unlisted_cards(ids: Array, shown: Dictionary, not_shown: Dictionary) -> Array[String]:
	var wrong: Array[String] = []
	for id: StringName in ids:
		if int(shown.has(id)) + int(not_shown.has(id) and not String(not_shown[id]).is_empty()) != 1:
			wrong.append(String(id))
	for id: StringName in shown.keys() + not_shown.keys():
		if id not in ids:
			wrong.append("%s is no card" % id)
	return wrong


## The tells of one file against the moves it may tell.
func _wrong_tells(path: String, moves: Dictionary) -> Array[String]:
	var wrong: Array[String] = []
	var known := _functions(_code[path])
	var told := {}
	for one in _calls(path, "tell"):
		var args: PackedStringArray = one["args"]
		# Its own declaration reads like a call.
		if args.size() != 2 or not args[1].begins_with("["):
			continue
		var move := _name_of(args[0])
		var given := _items(args[1], 0).size()
		told[move] = true
		if not moves.has(move) or given != (moves[move] as Array).size() or one["in"] != String(move) or known[String(move)]["count"] != given:
			wrong.append(one["at"])
	for move: StringName in moves:
		if not told.has(move):
			wrong.append("%s never tells %s" % [path.get_file(), move])
	return wrong


func _wrong_card_tells() -> Array[String]:
	var wrong := _wrong_tells(CARD_BASE, CoopCards.EVERY_CARD)
	for data in PassiveRunner.PASSIVES:
		if CoopCards.CARDS.has(data.id):
			wrong.append_array(_wrong_tells(data.passive_effect.resource_path, CoopCards.CARDS[data.id]["moves"]))
		else:
			wrong.append_array(_wrong_tells(data.passive_effect.resource_path, {}))
	return wrong


func _wrong_card_states() -> Array[String]:
	var wrong: Array[String] = []
	for data in PassiveRunner.PASSIVES:
		if not CoopCards.CARDS.has(data.id):
			continue
		var card := data.passive_effect.new() as PassiveEffect
		if card.pack_state().size() != int(CoopCards.CARDS[data.id]["state"]):
			wrong.append(String(data.id))
		card.free()
	return wrong


func _own_listening(paths: Array = []) -> Array[String]:
	if paths.is_empty():
		paths = PassiveRunner.PASSIVES.map(func(data: SkillData) -> String: return data.passive_effect.resource_path)
	var banned := RegEx.create_from_string("func _ready\\(|EventBus\\.sfx_requested|(look|fx\\(\\))\\.counter\\(")
	var wrong: Array[String] = []
	for path: String in paths:
		for found in banned.search_all(_code[path]):
			wrong.append("%s:%d %s" % [path.get_file(), _code[path].count("\n", 0, found.get_start()) + 1, found.get_string()])
	return wrong


## Each rule for the cards against a few lines that break it.
func test_card_rules_on_samples() -> void:
	var card := "res://systems/skill/passive/sample_passive.gd"
	var moves := {&"hunt": [TYPE_OBJECT]}
	var kept := _code
	_code = {card: "func hunt(prey: Enemy) -> void:\n\ttell(&\"hunt\", [prey])\n"}
	var fine := _wrong_tells(card, moves)
	var untold := _wrong_tells(card, {&"hunt": [TYPE_OBJECT], &"bite": []})
	_code = {card: "func hunt(prey: Enemy) -> void:\n\ttell(&\"hunt\", [prey, 1])\n"}
	var extra := _wrong_tells(card, moves)
	_code = {card: "func leap(prey: Enemy) -> void:\n\ttell(&\"hunt\", [prey])\n"}
	var elsewhere := _wrong_tells(card, moves)
	_code = {card: "func _ready() -> void:\n\tEventBus.sfx_requested.emit(&\"x\", Vector3.ZERO, -1)\n\tlook.counter(null)\n\tfx().counter(null)\n"}
	var listening := _own_listening([card])
	_code = kept
	assert_true(fine.is_empty() and untold.size() == 1 and extra.size() == 1 and not elsewhere.is_empty(),
			"a move not told, one with too many, and one told from another function are caught (%s, %s, %s, %s)" % [fine, untold, extra, elsewhere])
	assert_true(listening.size() == 4, "so are a _ready, a sound and a mark past the base (%s)" % [listening])
	assert_true(_unlisted_cards([&"a", &"b"], {&"a": {}}, {&"a": "x", &"c": "y"}).size() == 3, "and a card left out, listed twice or gone")


## get_param of a name -> "file:line" of one that reads it, in the sword code.
func _params_read() -> Dictionary:
	var read := {}
	var pattern := RegEx.create_from_string("get_param\\(&\"(\\w+)\"")
	for path in _code:
		if not path.begins_with(SWORD_CODE):
			continue
		for found in pattern.search_all(_code[path]):
			read[StringName(found.get_string(1))] = "%s:%d" % [path.get_file(), _code[path].count("\n", 0, found.get_start()) + 1]
	return read


func _unlisted_params(listed: Dictionary) -> Array[String]:
	var read := _params_read()
	var wrong: Array[String] = []
	for name: StringName in read:
		if String(listed.get(name, "")).is_empty():
			wrong.append("%s %s" % [read[name], name])
	for name: StringName in listed:
		if not read.has(name):
			wrong.append("%s is read nowhere" % name)
			continue
		var drawn := String(listed[name])
		if not drawn.begins_with("res://"):
			continue
		var cut := drawn.rfind(":")
		if not _functions(_code.get(drawn.left(cut), "")).has(drawn.substr(cut + 1)):
			wrong.append("%s: no %s" % [name, drawn])
	return wrong


## A scene of a sword the commander's code preloads is drawn when the copies name the class that preloads it, or the
## constant it is in.
func _unshown_sword_scenes(not_shown: Dictionary) -> Array[String]:
	var copies := ""
	for path in SWORD_COPIES:
		copies += _code.get(path, "")
	var pattern := RegEx.create_from_string("const (\\w+) := preload\\(\"(res://art/vfx/(?:\\w+_sword|twin_blades)/[^\"]+\\.tscn)\"\\)")
	var wrong: Array[String] = []
	var loaded := {}
	for path in _code:
		if not path.begins_with(SWORD_CODE):
			continue
		var named := RegEx.create_from_string("(?m)^class_name (\\w+)").search(_code[path])
		for found in pattern.search_all(_code[path]):
			var scene := found.get_string(2)
			loaded[scene] = true
			var is_drawn := copies.contains("COMMANDER." + found.get_string(1)) \
					or named != null and RegEx.create_from_string("\\b%s\\b" % named.get_string(1)).search(copies) != null
			if is_drawn == not_shown.has(scene):
				wrong.append("%s of %s" % [scene.get_file(), path.get_file()])
	for scene: String in not_shown:
		if not loaded.has(scene) or String(not_shown[scene]).is_empty():
			wrong.append("%s is loaded by nobody or gives no reason" % scene.get_file())
	return wrong


func _wrong_swords() -> Array[String]:
	var wrong: Array[String] = []
	for sword: StringName in CoopCards.SWORDS:
		if sword not in CoopProtocol.WEAPONS:
			wrong.append("%s is no weapon" % sword)
			continue
		var weapon := load(CoopCards.WEAPON_PATH % sword) as WeaponData
		for param: StringName in CoopCards.SWORDS[sword].get("lies", []):
			if not weapon.params.has(param):
				wrong.append("%s has no %s" % [sword, param])
		if CoopCards.state_of(sword) == 0:
			continue
		# The dragons of the lightning sword are the only thing a sword gathers.
		var swings := DragonSwings.new()
		if swings.pack_state().size() != CoopCards.state_of(sword):
			wrong.append("%s packs %d" % [sword, swings.pack_state().size()])
		swings.free()
	return wrong


func _wrong_sword_tells() -> Array[String]:
	var told := {}
	var wrong: Array[String] = []
	for path in _code:
		for one in _calls(path, "CoopMode.tell_card"):
			var args: PackedStringArray = one["args"]
			# The cards' own goes through one place with the move in a variable.
			if args.size() != 3 or not args[1].begins_with("&") or not args[2].begins_with("["):
				continue
			var move := _name_of(args[1])
			told[move] = int(told.get(move, 0)) + 1
			var given := _items(args[2], 0).size()
			if not CoopCards.SWORDS.values().any(func(entry: Dictionary) -> bool:
					return entry["moves"].has(move) and (entry["moves"][move] as Array).size() == given):
				wrong.append(one["at"])
	for sword: StringName in CoopCards.SWORDS:
		for move: StringName in CoopCards.SWORDS[sword]["moves"]:
			if int(told.get(move, 0)) != 1:
				wrong.append("%s of %s is told %d times" % [move, sword, int(told.get(move, 0))])
	return wrong


## Each rule for the swords against a few lines that break it.
func test_sword_rules_on_samples() -> void:
	var sword := "res://entities/commander/sample_swings.gd"
	var scene := "res://art/vfx/sample_sword/sample.tscn"
	var kept := _code
	_code = {sword: "class_name SampleSwings\nconst FX := preload(\"%s\")\n\n\nfunc hit(w: WeaponData) -> void:\n\tw.get_param(&\"sample_radius\")\n" % scene}
	var unlisted := _unlisted_params({})
	var listed := _unlisted_params({&"sample_radius": "a number only"})
	var stale := _unlisted_params({&"sample_radius": "a number only", &"gone": "x", })
	var unshown := _unshown_sword_scenes({})
	var said := _unshown_sword_scenes({scene: "why"})
	_code[SWORD_COPIES[0]] = "var one: SampleSwings\n"
	var drawn := _unshown_sword_scenes({})
	_code = {sword: "func a() -> void:\n\tCoopMode.tell_card(weapon.id, &\"lay\", [from, 1.0])\n"}
	var tells := _wrong_sword_tells()
	_code = kept
	assert_true(unlisted.size() == 1 and listed.is_empty() and stale.size() == 1,
			"a number left out or one nobody reads is caught (%s, %s, %s)" % [unlisted, listed, stale])
	assert_true(unshown.size() == 1 and said.is_empty() and drawn.is_empty(), "so is an effect nobody draws (%s, %s, %s)" % [unshown, said, drawn])
	assert_true(tells.size() == 2, "and a move told short of an argument, or not at all (%s)" % [tells])


func test_boss_scenes() -> void:
	var scenes := CoopProtocol.UNIT_SCENES.map(func(path: String) -> String: return path.get_file().get_basename())
	var missing: Array[String] = []
	for id in MODES:
		var mode := GameModeData.load_mode(id)
		var bosses: Array[StringName] = mode.boss_pool.duplicate()
		if mode.final_boss != &"":
			bosses.append(mode.final_boss)
		for boss in bosses:
			if SCENE_OF.get(String(boss), String(boss)) not in scenes:
				missing.append("%s of %s" % [boss, id])
	_none(missing, "every boss of the four maps has its scene in UNIT_SCENES")
