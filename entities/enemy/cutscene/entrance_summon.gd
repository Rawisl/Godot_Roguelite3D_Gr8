extends "res://levels/cave/enemies/breaks/priest.gd"
## An entrance by a rite: a circle of soul fire lights with skulls winding round it, a column of light
## stands on it, and the boss is in the column, coming slowly down out of the air.

const LAND := 0.75
const HOVER := 1.5


static func recipe() -> Dictionary:
	return {
		"length": 2.6,
		"parts": [
			[1.1, &"ranged/Ranged_Magic_Spellcasting", 0.0, 0.35],
			[1.95, &"ranged/Ranged_Magic_Raise", 0.0, 0.85],
			[2.6, &"general/Idle_A", 0.0, 0.65],
		],
		"keys": [[0.0, {}, 0],
				[LAND, {"chest": Vector3(20, 0, 0), "head": Vector3(26, 0, 0)}, 0],
				[1.05, {"chest": Vector3(12, 0, 0), "head": Vector3(18, 0, 0)}, 0],
				[1.4, {"chest": Vector3(-14, 0, 0), "head": Vector3(-12, 0, 0)}, 0],
				[1.75, {"chest": Vector3(-8, 0, 0), "head": Vector3(-4, 0, 0)}, 0],
				[2.1, {}, 0], [2.6, {}, 0]],
	}


static func place(t: float) -> Transform3D:
	var down := smoothstep(LAND, 1.7, t)
	return Transform3D(Basis(), Vector3(0.0, HOVER * (1.0 - down) + 0.08 * sin(t * 7.0) * (1.0 - down), 0.0))


## The column thins out early, so his face is seen while the name stands.
func _tick_burst(delta: float) -> void:
	super(delta)
	_light.light_energy *= 0.35
	var left := 1.0 - smoothstep(0.12, 0.5, _since)
	for pillar in _pillars:
		pillar.scale *= Vector3(0.3 + 0.7 * left, 1.0, 0.3 + 0.7 * left)
		var material := pillar.material_override as ShaderMaterial
		material.set_shader_parameter(&"strength", float(material.get_shader_parameter(&"strength")) * left)
		pillar.visible = left > 0.0
