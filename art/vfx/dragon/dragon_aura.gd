class_name DragonAura
extends Node3D
## What hangs about the Black Dragon in its last stage: lumps of dark smoke that crawl round its feet and embers that rise
## off it. Thin, no shell round the body. It hangs under the dragon and goes with it.

var _smoke: DragonSmoke
var _embers: AbyssSparks


static func rise(dragon: Node3D, look: DemonFxLook) -> DragonAura:
	CoopMode.echo(&"dragon_aura", &"rise", [dragon, look])
	var aura := DragonAura.new()
	aura.name = "Aura"
	dragon.add_child(aura)
	aura._smoke = DragonSmoke.trail(aura, 12, look, 1.0, 0.85)
	aura._smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	aura._smoke.emission_ring_axis = Vector3.UP
	aura._smoke.emission_ring_height = 0.3
	aura._smoke.emission_ring_radius = 3.2
	aura._smoke.emission_ring_inner_radius = 1.8
	aura._smoke.lifetime = 1.7
	aura._smoke.gravity = Vector3(0.0, 0.7, 0.0)
	aura._smoke.position.y = 0.3
	aura._embers = AbyssSparks.stream(aura, AbyssSparks.Kind.MOTE, 14, look)
	aura._embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	aura._embers.emission_box_extents = Vector3(1.8, 1.2, 3.2)
	aura._embers.position.y = 1.2
	aura._embers.initial_velocity_max = 0.8
	aura._embers.flow(true)
	CoopMode.track(aura)
	return aura


func _process(delta: float) -> void:
	rotation.y += delta * 0.7 * TimeManager.arena_scale_for(self)
