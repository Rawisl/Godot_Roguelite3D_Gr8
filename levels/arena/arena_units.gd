extends RefCounted
## The units and bosses of the arena, which WaveManager sends where the map names none of its own. A script apart, so a web
## build can leave them to the pack of the arena.

const UNITS: Dictionary[StringName, PackedScene] = {
	&"grunt": preload("res://entities/enemy/grunt.tscn"),
	&"archer": preload("res://entities/enemy/archer.tscn"),
	&"brute": preload("res://entities/enemy/brute.tscn"),
	&"sniper": preload("res://entities/enemy/sniper.tscn"),
	&"rider": preload("res://entities/enemy/rider.tscn"),
	&"assassin": preload("res://entities/enemy/assassin.tscn"),
	&"suicide_squad": preload("res://entities/enemy/suicide_squad.tscn"),
	&"captain": preload("res://entities/enemy/captain.tscn"),
	&"knight": preload("res://entities/enemy/knight.tscn"),
	&"undead": preload("res://entities/enemy/undead.tscn"),
}
const BOSSES: Dictionary[StringName, PackedScene] = {
	&"bulwark": preload("res://entities/enemy/bulwark.tscn"),
	&"skeletal_centipede": preload("res://entities/enemy/skeletal_centipede.tscn"),
}
const HIDDEN_BOSS := preload("res://entities/enemy/necromancer/necromancer.tscn")
