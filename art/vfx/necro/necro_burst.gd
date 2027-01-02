class_name NecroBurst
extends NecroSpell
## A one-shot effect of the Necromancer: an impact, a slash, bones bursting from the ground. It
## shows and hurts nothing. The boss ticks it like its other spells; one that must outlive the boss
## (its death) sets self_timed and counts its own time.

var lifetime: float = 1.0
## Counts its own time and frees itself, for a burst the boss no longer ticks.
var self_timed: bool = false
## Which of the functions below made it and with what, for the players of a co-op run.
var recipe := []

var _t: float = 0.0
var _updates: Array[Callable] = []
var _rng := RandomNumberGenerator.new()


func _init(p_lifetime: float = 1.0) -> void:
	lifetime = p_lifetime
	_rng.randomize()


func tick(delta: float) -> bool:
	_t += delta
	for update in _updates:
		update.call(_t, clampf(_t / lifetime, 0.0, 1.0))
	return _t < lifetime


func _process(delta: float) -> void:
	if self_timed and not tick(delta):
		queue_free()


## Adds node, moved by update(seconds, share of the life) every tick.
func part(node: Node3D, update: Callable = Callable()) -> Node3D:
	add_child(node)
	if update.is_valid():
		_updates.append(update)
		update.call(0.0, 0.0)
	return node


#region Pieces
## A ring of the ground racing out to radius.
func shockwave(radius: float, duration: float, delay: float = 0.0) -> void:
	var ring := NecroFx.ground(NecroFx.BAND, radius, {&"band_inner": 0.62})
	ring.position.y = 0.09
	part(ring, func(t: float, _k: float) -> void:
		var k := clampf((t - delay) / duration, 0.0, 1.0)
		var eased := 1.0 - (1.0 - k) * (1.0 - k)
		ring.visible = t >= delay and k < 1.0
		ring.scale = Vector3(1, 0, 1) * maxf(0.05, eased) + Vector3.UP
		NecroFx.set_param(ring, &"fade", 1.0 - k * k))


## A scorched star burnt into the ground, fading over the burst's whole life.
func scorch(radius: float) -> void:
	var mark := NecroFx.ground(NecroFx.SCORCH, radius)
	mark.position.y = 0.05
	mark.rotation.y = _rng.randf() * TAU
	part(mark, func(t: float, k: float) -> void:
		NecroFx.set_param(mark, &"progress", clampf(t / 0.18, 0.0, 1.0))
		NecroFx.set_param(mark, &"fade", clampf((1.0 - k) * 2.0, 0.0, 1.0)))


## A rune circle that draws itself and fades.
func sigil(radius: float, at: Vector3 = Vector3.ZERO, colour: Color = NecroFx.MID, light: Color = NecroFx.LIGHT) -> void:
	var circle := NecroFx.ground(NecroFx.SIGIL, radius, {&"color_mid": colour, &"color_light": light})
	circle.position = at + Vector3.UP * 0.07
	part(circle, func(t: float, k: float) -> void:
		NecroFx.set_param(circle, &"progress", clampf(t / 0.25, 0.0, 1.0))
		NecroFx.set_param(circle, &"fade", clampf((1.0 - k) * 3.0, 0.0, 1.0)))


## A short bright ball, softer with Reduce flashing.
func flash(size: float, height: float = 0.6, duration: float = 0.22) -> void:
	var peak := 0.45 if NecroFx.reduce_flash() else 0.95
	var glow := NecroFx.mesh_node(NecroFx.ball(12, 6), NecroFx.energy({&"alpha_max": peak, &"tile_u": 4.0}))
	glow.position.y = height
	part(glow, func(t: float, _k: float) -> void:
		var k := clampf(t / duration, 0.0, 1.0)
		glow.visible = k < 1.0
		glow.scale = Vector3.ONE * size * lerpf(0.35, 1.0, sqrt(k))
		NecroFx.set_param(glow, &"fade", 1.0 - k * k))


## Chunks thrown up and out that fall back and shrink away.
func debris(count: int, palette: StringName, size: float, speed: float, mesh: Mesh = null) -> void:
	var material := NecroFx.solid(palette)
	var shape: Mesh = mesh if mesh != null else NecroFx.chunk()
	for i in count:
		var piece := NecroFx.mesh_node(shape, material)
		var angle := TAU * (float(i) + _rng.randf()) / float(count)
		var velocity := Vector3(cos(angle), 0.0, sin(angle)) * speed * _rng.randf_range(0.35, 1.0)
		velocity.y = speed * _rng.randf_range(0.6, 1.3)
		var spin := Vector3(_rng.randf(), _rng.randf(), _rng.randf()) * 9.0
		var this_size := size * _rng.randf_range(0.6, 1.3)
		part(piece, func(t: float, k: float) -> void:
			var fall := Vector3.DOWN * 9.0 * t * t
			var at := velocity * t + fall
			at.y = maxf(at.y, 0.0)
			piece.position = at + Vector3.UP * 0.2
			piece.rotation = spin * minf(t, 0.6)
			piece.scale = Vector3.ONE * this_size * clampf((1.0 - k) * 2.5, 0.001, 1.0))


## Toon smoke balls rolling outward.
func dust(count: int, radius: float, size: float, palette: StringName = &"smoke") -> void:
	var puffs := NecroFx.particles(NecroFx.ball(8, 4), NecroFx.solid(palette), count, minf(0.8, lifetime), size)
	NecroFx.from_ball(puffs, radius * 0.45, radius * 0.5, radius * 1.1)
	puffs.flatness = 0.85
	puffs.damping_min = radius * 1.2
	puffs.damping_max = radius * 1.8
	puffs.gravity = Vector3.UP * 1.2
	puffs.one_shot = true
	puffs.explosiveness = 1.0
	puffs.position.y = 0.3
	part(puffs)
	puffs.emitting = true


## Sharp things that push up out of the ground on a ring, stay, and sink back.
func spikes(count: int, ring_radius: float, height: float, palette: StringName) -> void:
	var material := NecroFx.solid(palette)
	for i in count:
		var spike := NecroFx.mesh_node(NecroFx.spike(), material)
		var angle := TAU * (float(i) + _rng.randf_range(-0.2, 0.2)) / float(count)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		spike.position = out * ring_radius * _rng.randf_range(0.9, 1.0)
		var lean := Basis(out.cross(Vector3.DOWN).normalized(), _rng.randf_range(0.15, 0.45))
		var tall := height * _rng.randf_range(0.6, 1.25)
		var delay := _rng.randf() * 0.06
		part(spike, func(t: float, _k: float) -> void:
			var up := clampf((t - delay) / 0.09, 0.0, 1.0)
			var sink := clampf((t - (lifetime - 0.3)) / 0.3, 0.0, 1.0)
			var now := maxf(0.001, tall * up * (1.0 - sink))
			spike.basis = lean * Basis.from_scale(Vector3(tall * 0.42, now, tall * 0.42)))


## Skulls that climb out of the ground, turn and go.
func skulls(count: int, ring_radius: float, size: float, climb: float, soul_colour: bool = false) -> void:
	var material: Material = NecroFx.solid(&"soul" if soul_colour else &"bone")
	for i in count:
		var skull := NecroFx.mesh_node(NecroFx.skull(), material)
		var angle := TAU * float(i) / float(count) + _rng.randf()
		var at := Vector3(cos(angle), 0.0, sin(angle)) * ring_radius
		var box := skull.mesh.get_aabb()
		var fit := size / maxf(0.01, box.get_longest_axis_size())
		part(skull, func(t: float, k: float) -> void:
			var rise := clampf(t / (lifetime * 0.7), 0.0, 1.0)
			var now := fit * clampf(minf(t / 0.15, (1.0 - k) * 3.0), 0.001, 1.0)
			skull.position = at + Vector3.UP * (climb * (1.0 - (1.0 - rise) * (1.0 - rise)) - size * 0.3)
			skull.rotation = Vector3(-0.25, angle + t * 3.0, 0.0)
			skull.scale = Vector3.ONE * now)
#endregion


#region Whole effects
## A rock or a column hitting the ground: everything stays inside radius.
static func impact(radius: float, heavy: bool) -> NecroBurst:
	var burst := NecroBurst.new(1.3 if heavy else 0.7)
	burst.recipe = [&"impact", [radius, heavy]]
	burst.shockwave(radius, 0.3)
	burst.flash(radius * (1.2 if heavy else 0.8))
	if heavy:
		burst.scorch(radius)
		burst.debris(9, &"rock", radius * 0.17, radius * 2.0)
		burst.dust(10, radius * 0.7, radius * 0.34)
	else:
		burst.debris(5, &"crystal", radius * 0.09, radius * 1.4)
	return burst


## A small spray of crystal: a star hitting, the boss leaving a spot.
static func pop(size: float) -> NecroBurst:
	var burst := NecroBurst.new(0.45)
	burst.recipe = [&"pop", [size]]
	burst.flash(size * 1.6, 0.0, 0.18)
	burst.debris(6, &"star", size * 0.25, size * 3.5)
	return burst


## The summons clawing out: a soul-green rune, bones and skulls.
static func eruption(radius: float) -> NecroBurst:
	var burst := NecroBurst.new(1.1)
	burst.recipe = [&"eruption", [radius]]
	burst.sigil(radius * 1.6, Vector3.ZERO, Color(0.2, 0.72, 0.55), NecroFx.SOUL)
	burst.spikes(6, radius, radius * 0.9, &"bone")
	burst.skulls(1, 0.0, radius * 0.9, radius * 2.2, true)
	burst.dust(8, radius, radius * 0.35)
	return burst


## The ground breaking under a phantom's slam: a crown of stone inside the hit circle.
static func crown(radius: float) -> NecroBurst:
	var burst := NecroBurst.new(1.0)
	burst.recipe = [&"crown", [radius]]
	burst.shockwave(radius, 0.28)
	burst.scorch(radius)
	var spike_height := 0.5 + radius * 0.14
	burst.spikes(roundi(radius * 3.5), radius * 0.86, spike_height, &"rock")
	burst.spikes(roundi(radius * 1.5), radius * 0.45, spike_height * 0.7, &"crystal")
	burst.debris(10, &"rock", radius * 0.07, radius * 1.3)
	burst.dust(14, radius * 0.75, radius * 0.16)
	return burst


## A crescent swept across a claw's box: length along +Z, width across, both centred on the node.
static func slash(length: float, width: float, height: float) -> NecroBurst:
	var burst := NecroBurst.new(0.28)
	burst.recipe = [&"slash", [length, width, height]]
	var arc := NecroFx.mesh_node(NecroFx.crescent(), NecroFx.energy({&"tile_u": 2.0, &"scroll": 6.0}))
	var reach := maxf(length, width) * 0.5
	burst.part(arc, func(_t: float, k: float) -> void:
		arc.position = Vector3(0.0, height - k * 0.35, -reach * 0.55 + k * reach * 0.6)
		arc.scale = Vector3(width * 0.5, 1.0, length * 0.55) * lerpf(0.7, 1.0, sqrt(k))
		NecroFx.set_param(arc, &"fade", 1.0 - k * k))
	return burst


## A ring snapping shut on the boss as the vortex yanks.
static func collapse(radius: float) -> NecroBurst:
	var burst := NecroBurst.new(0.35)
	burst.recipe = [&"collapse", [radius]]
	var ring := NecroFx.ground(NecroFx.BAND, radius, {&"band_inner": 0.8})
	ring.position.y = 0.1
	burst.part(ring, func(_t: float, k: float) -> void:
		ring.scale = Vector3(1, 0, 1) * maxf(0.08, 1.0 - k * k) + Vector3.UP
		NecroFx.set_param(ring, &"fade", 1.0 - k * k * k))
	return burst


## The ground turning in toward the boss over the vortex's windup: how far it reaches and which way.
static func whirl(radius: float, duration: float) -> NecroBurst:
	var burst := NecroBurst.new(duration + 0.1)
	burst.recipe = [&"whirl", [radius, duration]]
	var streaks := NecroFx.ground(NecroFx.WHIRL, radius)
	streaks.position.y = 0.08
	burst.part(streaks, func(t: float, k: float) -> void:
		NecroFx.set_param(streaks, &"fade", clampf(minf(t / 0.3, (1.0 - k) * 8.0), 0.0, 1.0)))
	var motes := NecroFx.particles(NecroFx.chunk(), NecroFx.solid(&"crystal"), 46, 0.7, 0.32)
	NecroFx.from_ring(motes, radius * 0.92, radius * 3.4, 1.2)
	motes.local_coords = true
	motes.position.y = 0.4
	burst.part(motes)
	motes.emitting = true
	return burst


## A drip of poison landing.
static func splash(radius: float) -> NecroBurst:
	var burst := NecroBurst.new(0.4)
	burst.recipe = [&"splash", [radius]]
	burst.shockwave(radius, 0.35)
	burst.debris(4, &"crystal", 0.22, 2.6)
	return burst


## The rune where a summon is about to come out, drawing itself over the windup.
static func mark(radius: float, duration: float) -> NecroBurst:
	var burst := NecroBurst.new(duration)
	burst.recipe = [&"mark", [radius, duration]]
	var circle := NecroFx.ground(NecroFx.SIGIL, radius, {&"color_mid": Color(0.2, 0.72, 0.55),
			&"color_light": NecroFx.SOUL, &"spin": 2.0})
	circle.position.y = 0.1
	burst.part(circle, func(t: float, k: float) -> void:
		NecroFx.set_param(circle, &"progress", clampf(t / maxf(0.01, duration * 0.8), 0.0, 1.0))
		NecroFx.set_param(circle, &"fade", clampf((1.0 - k) * 8.0, 0.0, 1.0)))
	var souls := NecroFx.particles(NecroFx.shard(), NecroFx.solid(&"soul"), 8, 0.7, 0.26)
	NecroFx.from_ring(souls, radius * 0.6, 0.0, 2.4)
	burst.part(souls)
	souls.emitting = true
	return burst


## The last shield's cage: bones round the fallen boss, and a rune that runs out as the shield does.
static func cage(radius: float, duration: float) -> NecroBurst:
	var burst := NecroBurst.new(duration)
	burst.recipe = [&"cage", [radius, duration]]
	var clock := NecroFx.ground(NecroFx.SIGIL, radius * 1.35, {&"spin": 0.6})
	clock.position.y = 0.08
	burst.part(clock, func(t: float, k: float) -> void:
		NecroFx.set_param(clock, &"progress", 1.0 - k)
		NecroFx.set_param(clock, &"fade", clampf(t / 0.3, 0.0, 1.0)))
	burst.spikes(14, radius, radius * 0.75, &"bone")
	burst.skulls(4, radius * 1.05, radius * 0.3, radius * 0.5)
	return burst


## The boss touching down for stage two.
static func landing(radius: float) -> NecroBurst:
	var burst := NecroBurst.new(0.9)
	burst.recipe = [&"landing", [radius]]
	burst.sigil(radius * 0.8)
	burst.shockwave(radius, 0.4)
	burst.dust(14, radius * 0.8, radius * 0.16)
	burst.debris(10, &"crystal", 0.3, radius * 1.2)
	return burst


## The ground bursting open under the portal's pillar, out to its radius.
static func eruption_ring(radius: float) -> NecroBurst:
	var burst := NecroBurst.new(1.1)
	burst.recipe = [&"eruption_ring", [radius]]
	burst.shockwave(radius, 0.4)
	burst.shockwave(radius, 0.4, 0.18)
	burst.scorch(radius)
	burst.debris(22, &"rock", radius * 0.05, radius * 1.1)
	burst.dust(20, radius * 0.9, radius * 0.11)
	return burst


## The boss coming apart: its souls go free.
static func soul_release(size: float) -> NecroBurst:
	var burst := NecroBurst.new(2.4)
	burst.recipe = [&"soul_release", [size]]
	burst.sigil(size * 2.6)
	burst.flash(size * 3.0, size * 1.2, 0.35)
	burst.shockwave(size * 4.0, 0.5)
	burst.skulls(5, size * 0.9, size * 0.7, size * 3.4, true)
	burst.debris(12, &"bone", size * 0.2, size * 3.0)
	var souls := NecroFx.particles(NecroFx.shard(), NecroFx.solid(&"soul"), 28, 1.3, size * 0.3)
	NecroFx.from_ball(souls, size * 0.8, 0.4, 1.6)
	souls.gravity = Vector3.UP * 3.0
	souls.position.y = size
	souls.one_shot = true
	souls.explosiveness = 0.6
	burst.part(souls)
	souls.emitting = true
	return burst
#endregion
