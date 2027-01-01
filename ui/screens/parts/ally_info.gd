class_name AllyInfo
extends PanelContainer
## Everything about one hero, beside the list of the ally screen: what it is for, its numbers at level 1 against the best
## of all heroes, its skills with the level that opens each, and the button that picks it for the party or leaves it out.

signal join_pressed(id: StringName)

const SKILL_ROW := preload("res://ui/screens/parts/ally_skill_row.tscn")
## Name of a number, how it is read off a hero, and its unit.
static var STATS: Array[Array] = [
	[&"allies.stat.hp", func(hero: AllyData) -> float: return hero.max_hp, ""],
	[&"allies.stat.attack", func(hero: AllyData) -> float: return hero.attack, ""],
	[&"allies.stat.rate", func(hero: AllyData) -> float: return 1.0 / hero.attack_interval, ""],
	[&"allies.stat.range", func(hero: AllyData) -> float: return hero.attack_range, " m"],
	[&"allies.stat.speed", func(hero: AllyData) -> float: return hero.move_speed, " m/s"],
]

var id: StringName

@onready var _face: TextureRect = %Face
@onready var _name: Label = %HeroName
@onready var _role: Label = %Role
@onready var _about: Label = %About
@onready var _stats: StatPentagon = %Stats
@onready var _skills: VBoxContainer = %Skills
@onready var _join: Button = %Join


func _ready() -> void:
	_join.pressed.connect(func() -> void: join_pressed.emit(id))


## picked is whether it is in the party now, full whether there is no room for one more.
func show_hero(hero: AllyData, lives: int, picked: bool, full: bool) -> void:
	id = hero.id
	_face.texture = hero.avatar
	_name.text = tr(hero.name_key)
	_role.text = "%s  ·  %s" % [tr(AllyData.ROLE_KEYS[hero.role]),
			UiFormat.tr_fmt(&"allies.lives", {"lives": lives}) if lives > 0 else tr(&"allies.none")]
	_about.text = tr(hero.description_key)
	_fill_stats(hero)
	_fill_skills(hero)
	_join.disabled = lives <= 0 or (full and not picked)
	_join.text = tr(&"allies.none" if lives <= 0 else &"allies.leave" if picked else &"allies.full" if full else &"allies.join")


func _fill_stats(hero: AllyData) -> void:
	var named: Array[PackedStringArray] = []
	var shares := PackedFloat32Array()
	for stat in STATS:
		var read: Callable = stat[1]
		var value: float = read.call(hero)
		named.append(PackedStringArray([tr(stat[0]), UiFormat.num(value) + stat[2]]))
		shares.append(value / AllyRoster.all().map(read).max())
	_stats.show_stats(named, shares)


func _fill_skills(hero: AllyData) -> void:
	_clear(_skills)
	for index in hero.skill_levels.size():
		var row := SKILL_ROW.instantiate() as AllySkillRow
		_skills.add_child(row)
		row.show_skill(hero.skill_at(index), hero.skill_levels[index])


func _clear(list: Node) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
