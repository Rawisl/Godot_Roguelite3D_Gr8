class_name DragonRift
extends RefCounted
## Ground broken by the Black Dragon: AbyssRupture without the sheets of light that well up out of its cracks. The fire
## that stands over them is the dragon's own.


static func burst(parent: Node, middle: Vector3, radius: float, rays: int, look: DemonFxLook, weight: float = 1.0) -> AbyssRupture:
	CoopMode.echo(&"dragon_rift", &"burst", [parent, middle, radius, rays, look, weight])
	var rift := AbyssRupture.burst(parent, middle, radius, rays, look, weight)
	rift._gush.mesh = null
	CoopMode.track(rift)
	return rift
