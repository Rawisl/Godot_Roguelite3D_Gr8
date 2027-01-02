extends RefCounted

const DEFAULTS := {
	&"sword_base": preload("res://art/materials/palettes/skill_palette_sword_base.tres"),
	&"frost": preload("res://art/materials/palettes/skill_palette_frost.tres"),
	&"chain_lightning": preload("res://art/materials/palettes/skill_palette_chain_lightning.tres"),
	&"burn": preload("res://art/materials/palettes/skill_palette_burn.tres"),
	&"rampage": preload("res://art/materials/palettes/skill_palette_rampage.tres"),
	&"swift": preload("res://art/materials/palettes/skill_palette_swift.tres"),
}


## The colours of a weapon. The other form of a sword keeps those of the sword it turns from. Looked up through the
## swords listed above: a folder cannot be listed in an exported game.
static func of(weapon_id: StringName) -> SkillPalette:
	if DEFAULTS.has(weapon_id):
		return DEFAULTS[weapon_id]
	for own: StringName in DEFAULTS:
		var path := "res://data/weapons/%s.tres" % own
		var weapon := load(path) as WeaponData if ResourceLoader.exists(path) else null
		if weapon != null and weapon.form != null and weapon.form.id == weapon_id:
			return DEFAULTS[own]
	return DEFAULTS[&"sword_base"]
