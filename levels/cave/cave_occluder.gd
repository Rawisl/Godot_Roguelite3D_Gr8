extends FortressOccluder
## The camp's wall fades the way the arena's Fortress does. Its glowing parts are lit materials with
## emission, which the dither copy would lose: it goes into the copy's glow.


func _dither_version(material: Material) -> Material:
	var made := super(material)
	var standard := material as StandardMaterial3D
	if standard != null and standard.emission_enabled and made is ShaderMaterial:
		(made as ShaderMaterial).set_shader_parameter(&"glow", standard.emission)
		(made as ShaderMaterial).set_shader_parameter(&"glow_energy", standard.emission_energy_multiplier)
	return made
