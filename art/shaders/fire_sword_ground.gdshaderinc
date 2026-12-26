// Shared by the two parts of the strip of ground the fire sword's last blow sets on fire
// (fire_ground.gd): when each place catches fire and how hot it still is.
// Seconds since the blow, and those the fire takes to reach the far end.
uniform float now = 1.0;
uniform float spread_time = 0.7;
// Seconds the strip burns, then the ones it takes to go out.
uniform float life = 5.0;
uniform float fade_time = 0.6;
// Metres it is long, and half of those across it.
uniform float whole = 9.0;
uniform float half_width = 1.2;
uniform float seed = 0.0;
// Seconds the fire takes to spread one metre sideways.
uniform float side_lag = 0.075;

// BurningGround.SPREAD_POWER
const float SPREAD_POWER = 1.8;

// Seconds a place has burnt, aside metres from the middle and this many along the strip; below 0 the wave has
// not passed it yet. The fire runs ahead in the middle, behind the wave's tip.
float burning_for(float aside, float metres) {
	float share = clamp(metres / whole, 0.0, 1.0);
	return now - (1.0 - pow(1.0 - share, 1.0 / SPREAD_POWER)) * spread_time - abs(aside) * side_lag;
}

// 1 as the wave passes, falling to 0 within a second.
float fresh(float burnt) {
	return exp(-max(burnt, 0.0) * 2.6);
}

// 1 while the strip burns, 0 once out; grain (0..1) lets places go out one after the other.
float still_burning(float grain) {
	return 1.0 - smoothstep(0.0, 0.45, (now - life) / fade_time - grain * 0.5);
}
