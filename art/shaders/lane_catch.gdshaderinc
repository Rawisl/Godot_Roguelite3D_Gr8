// How the fire of a lane catches, one crystal after another from the spawn zone in. LaneGuide sets level and catch_front.

// 0 asleep, 1 fully awake.
uniform float level : hint_range(0.0, 1.0) = 0.0;
// Metres along the lane the fire has come so far, and metres a second it runs.
uniform float catch_front = 0.0;
uniform float catch_speed = 16.0;

// 0 before the fire is there, 1 a moment after.
float caught(float along) {
	return clamp((catch_front - along) / (catch_speed * 0.12), 0.0, 1.0) * level;
}

// The blaze as it catches, 1 at first and gone within a second.
float blaze(float along) {
	return along > catch_front ? 0.0 : exp((along - catch_front) / catch_speed * 3.5) * level;
}
