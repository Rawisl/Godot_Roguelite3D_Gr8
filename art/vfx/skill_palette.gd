class_name SkillPalette
extends Resource
## The colours of the Whirlwind, Sword Wave and area skill visuals (skill_palette.tres), or of the cut marks one
## sword leaves (skill_palette_<sword>.tres). The first six are the colour
## parameters of the skill shaders; spark colours the sparks that fly with the effect.

@export var core: Color = Color.WHITE
@export var rim: Color = Color.WHITE
@export var band: Color = Color.WHITE
@export var shard: Color = Color.WHITE
@export var mid: Color = Color.WHITE
@export var tail: Color = Color.WHITE
@export var spark: Color = Color.WHITE

var _deep: SkillPalette


## The same colours one step deeper: the core is this rim, the rim this band. For looks that add up their light (ghost
## swords, auras, runes), which would burn out to white with the bright ones and hide which sword they are of.
func deep() -> SkillPalette:
	if _deep == null:
		_deep = duplicate() as SkillPalette
		_deep.core = rim
		_deep.rim = band
		_deep.spark = shard
	return _deep


## Writes the six shader colours onto material.
func apply_to(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"core_color", core)
	material.set_shader_parameter(&"rim_color", rim)
	material.set_shader_parameter(&"band_color", band)
	material.set_shader_parameter(&"shard_color", shard)
	material.set_shader_parameter(&"mid_color", mid)
	material.set_shader_parameter(&"tail_color", tail)
