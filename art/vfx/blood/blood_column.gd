class_name BloodColumn
extends BloodPicture
## Blood that winds itself up out of the ground: low and wide over a rite that drinks, tall and thin where it is drunk.

const LOOK := preload("res://art/materials/blood_column.tres")
const RISE_TIME := 0.5
const FALL_TIME := 0.35

var _wide := 1.0
var _tall := 1.0


## Stands for time seconds; let_go() ends it sooner.
static func rise(parent: Node, at: Vector3, wide: float, tall: float, time: float, look: DemonFxLook, top: float = 0.5) -> BloodColumn:
	CoopMode.echo(&"blood_column", &"rise", [parent, at, wide, tall, time, look, top])
	var column := BloodColumn.new()
	column.name = "BloodColumn"
	column._wide = wide
	column._tall = tall
	column.seconds = time
	column.mesh = BloodShapes.hoop(top, 36, 6)
	column.material_override = LOOK
	column.begin(parent, Vector3(at.x, 0.03, at.z), look)
	CoopMode.track(column)
	return column


func let_go() -> void:
	CoopMode.refine(self, &"let_go", [])
	seconds = minf(seconds, age + FALL_TIME)


func swell(wide: float, tall: float) -> void:
	CoopMode.refine(self, &"swell", [wide, tall])
	_wide = wide
	_tall = tall


func show_at(_share: float) -> void:
	var up := smoothstep(0.0, RISE_TIME, age)
	var left := clampf((seconds - age) / FALL_TIME, 0.0, 1.0)
	scale = Vector3(_wide * lerpf(1.3, 1.0, up), maxf(_tall * up * lerpf(0.5, 1.0, left), 0.02), _wide * lerpf(1.3, 1.0, up))
	put(&"clock", age)
	put(&"left", left * up)
