shader_type particles;
// Moves every loose bit of the element swords' effects. One shader for all their emitters, so the Web build
// compiles one process program for the lot; what an emitter does is set in its own material.
// Particles start on the line from_point..to_point (the blade, the way the wave goes) or on a ring round it,
// and fly off by `throw`, a share of `push` (the world speed of what sheds them) and up.
// CUSTOM: x a random turn, y the age 0..1, z the size, w the kind, drawn by the element's own
// shader (fire_sword_bit, frost_sword_bit, thunder_sword_bit, rampage_sword_bit). The names below are what they are in the fire: a
// tongue also is a needle of ice or a crack of lightning, a coal a shard of ice or a dot of light.
render_mode disable_velocity;

uniform vec3 from_point = vec3(0.0);
uniform vec3 to_point = vec3(0.0);
uniform float ring = 0.0;
uniform float scatter = 0.05;
uniform vec3 push = vec3(0.0);
// Metres a second away from the line or the ring's middle, and straight up.
uniform vec2 throw = vec2(0.0, 0.4);
uniform vec2 rise = vec2(0.2, 0.6);
// Metres a second squared upward: fire climbs, sparks and coals fall.
uniform float lift = 0.8;
uniform float spark_lift = -2.0;
uniform float drag = 1.5;
uniform vec2 size = vec2(0.6, 1.2);
// Shares of flame tongues and of smoke, the rest are sparks; with `coals` the smoke is lumps of coal instead.
uniform float tongues = 0.4;
uniform float smoke = 0.15;
uniform bool coals = false;
// Seconds of its own flight a spark is drawn long by.
uniform float streak = 0.05;
uniform float longest_streak = 0.32;
// Places the bits are shared out between, for effects that run in several places at once: the line and the ring above are
// then told from each of them. xyz a place in the world, w its size. None with 0.
uniform vec4 spots[8];
uniform int spot_count = 0;
// Ways the bits are shared out between that fan out from the emitter's own place, and the radians from one to the next.
uniform int arms = 1;
uniform float arm_turn = 0.0;

const float TONGUE = 0.0;
const float SPARK = 1.0;
const float SMOKE = 2.0;
const float COAL = 3.0;

float rand(inout uint state) {
	state = state * 747796405u + 2891336453u;
	uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
	return float((word >> 22u) ^ word) / 4294967295.0;
}

void lay(vec3 velocity, float wide, float kind, inout mat4 xf) {
	// Its Y column is the way it points and how long it is, X only carries the width.
	vec3 way = vec3(0.0, wide, 0.0);
	if (kind == SPARK) {
		way = velocity * min(streak, longest_streak / max(length(velocity), 0.001)) + vec3(0.0, 0.0001, 0.0);
	} else if (kind == TONGUE) {
		way = normalize(vec3(0.0, 1.0, 0.0) + velocity * 0.25) * wide * 1.7;
	}
	xf[0] = vec4(wide, 0.0, 0.0, 0.0);
	xf[1] = vec4(way, 0.0);
	xf[2] = vec4(0.0, 0.0, 1.0, 0.0);
}

void start() {
	uint state = NUMBER * 1973u + RANDOM_SEED * 9277u + 26699u;
	float t = rand(state);
	float turn = rand(state) * 6.2831853;
	vec3 out_way = vec3(cos(turn), 0.0, sin(turn));
	vec3 local = mix(from_point, to_point, t) + out_way * ring;
	local += (vec3(rand(state), rand(state), rand(state)) - 0.5) * 2.0 * scatter;
	float room = 1.0;
	if (spot_count > 0) {
		vec4 spot = spots[int(NUMBER) % spot_count];
		room = spot.w;
		local = local * room + spot.xyz;
	}
	float arm = (float(int(NUMBER) % max(arms, 1)) - float(max(arms, 1) - 1) * 0.5) * arm_turn;
	mat2 round_up = mat2(vec2(cos(arm), -sin(arm)), vec2(sin(arm), cos(arm)));
	local.xz = round_up * local.xz;
	float pick = rand(state);
	float kind = pick < tongues ? TONGUE : (pick < tongues + smoke ? (coals ? COAL : SMOKE) : SPARK);
	float speed = mix(throw.x, throw.y, rand(state)) * (kind == SPARK ? 1.5 : 1.0);
	float push_share = rand(state);
	float grown = mix(size.x, size.y, rand(state));
	CUSTOM = vec4(rand(state), 0.0, grown, kind);
	vec3 thrown = (out_way * speed + vec3(0.0, mix(rise.x, rise.y, rand(state)), 0.0)) * room;
	TRANSFORM[3] = EMISSION_TRANSFORM * vec4(local, 1.0);
	vec3 pushed = push;
	pushed.xz = round_up * pushed.xz;
	VELOCITY = thrown + pushed * push_share;
	COLOR = vec4(1.0);
	lay(VELOCITY, grown, kind, TRANSFORM);
}

void process() {
	CUSTOM.y = min(CUSTOM.y + DELTA / LIFETIME, 1.0);
	VELOCITY.y += (CUSTOM.w == SPARK || CUSTOM.w == COAL ? spark_lift : lift) * DELTA;
	VELOCITY *= max(1.0 - drag * DELTA, 0.0);
	TRANSFORM[3].xyz += VELOCITY * DELTA;
	lay(VELOCITY, CUSTOM.z, CUSTOM.w, TRANSFORM);
}
