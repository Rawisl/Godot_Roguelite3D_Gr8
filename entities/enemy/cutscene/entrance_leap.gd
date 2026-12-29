extends "res://entities/enemy/cutscene/gatebreaker_break.gd"
## A Bulwark's entrance: he drops out of the sky with his weapon over his head and drives it into the
## ground as he lands, drags it out, and bellows. The ground shivers under his shadow until then.

const LAND := 0.75
const HEIGHT := 13.0

var _shadow: MeshInstance3D


static func recipe() -> Dictionary:
	var falling := {"chest": Vector3(-16, 0, 0), "head": Vector3(14, 0, 0),
			"upperleg.l": Vector3(-62, 0, 0), "lowerleg.l": Vector3(74, 0, 0),
			"upperleg.r": Vector3(-18, 0, 0), "lowerleg.r": Vector3(62, 0, 0)}
	var pressed := {"chest": Vector3(14, 0, 0), "head": Vector3(6, 0, 0), "lift": Vector3(0, -0.08, 0)}
	var drag := {"chest": Vector3(6, 10, 0), "head": Vector3(2, 0, 0),
			"hand.r": Vector3(-0.35, -0.3, 1.0), "elbow.r": Vector3(-1, -0.2, -0.3), "point.r": Vector3(-0.25, 0.2, 1)}
	var aloft := {"chest": Vector3(-20, 8, 0), "head": Vector3(-24, 0, 0),
			"hand.r": Vector3(-0.3, 1.05, 0.25), "elbow.r": Vector3(-1, 0.1, -0.2), "point.r": Vector3(0.1, 0.95, -0.3),
			"hand.l": Vector3(0.3, -0.85, -0.3), "elbow.l": Vector3(1, 0, -1)}
	return {
		"length": 2.6,
		"parts": [
			[0.60, &"melee/Melee_2H_Slam", 0.5, 0.6],
			[LAND, &"melee/Melee_2H_Slam", 0.7, 1.0],
			[1.05, &"melee/Melee_2H_Slam", 1.0, 1.5],
			[1.45, &"melee/Melee_2H_Slam", 1.9, 2.5],
			[2.6, &"general/Idle_A", 0.0, 1.15],
		],
		"keys": [[0.0, falling, Clips.SOFT], [0.58, falling, Clips.SOFT],
				[LAND, pressed, Clips.SNAP],
				[0.88, {"chest": Vector3(21, 0, 0), "head": Vector3(12, 0, 0), "lift": Vector3(0, -0.16, 0)}, Clips.SETTLE],
				[1.04, pressed, Clips.SOFT],
				[1.2, drag, Clips.SOFT],
				[1.42, aloft, Clips.SOFT],
				[1.52, aloft.merged({"chest": Vector3(-23, 11, 0), "head": Vector3(-29, 8, 0)}, true), Clips.SOFT],
				[1.62, aloft.merged({"chest": Vector3(-21, 5, 0), "head": Vector3(-27, -8, 0)}, true), Clips.SOFT],
				[1.72, aloft, Clips.SOFT],
				[2.05, {}, Clips.SOFT], [2.6, {}, Clips.SOFT]],
	}


## Where the model is, from where it stands, at t seconds.
static func place(t: float) -> Transform3D:
	var left := 1.0 - clampf(t / LAND, 0.0, 1.0)
	# Faster and faster, and from a little behind, so he comes over toward the lens.
	var up := 1.0 - pow(1.0 - left, 1.7)
	return Transform3D(Basis(Vector3.RIGHT, 0.16 * left), Vector3(0.0, HEIGHT * up, -5.0 * up))


func _build() -> void:
	super()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.01
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dark.albedo_color = Color(0, 0, 0, 0)
	_shadow = _add(disc, dark)
	_shadow.position.y = 0.05


func _tick_charge(delta: float) -> void:
	super(delta)
	_shadow.scale = Vector3(1.0, 1.0, 1.0) * lerpf(4.2, 1.5, _charge) * _size
	(_shadow.material_override as StandardMaterial3D).albedo_color.a = 0.55 * _charge


func _burst() -> void:
	super()
	_shadow.hide()
	# And where his feet came down.
	Fx.ring(self, global_position, 8.0 * _size, _color.lerp(Color.WHITE, 0.4), 0.55)


## The lens is close: small rubble, kept low, and a light that does not wash him out.
func _scatter(count: int, at: Vector3, size: Vector3, albedo: Color, out: float, up: float, metal := 0.6) -> void:
	super(count, at, size * 0.5, albedo, out, up * 0.6, metal)


func _tick_burst(delta: float) -> void:
	super(delta)
	_light.light_energy *= 0.4
