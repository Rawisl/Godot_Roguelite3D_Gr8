class_name WeatherProfile
extends Resource
## One kind of weather over the arena: how the light, the fog, the sky and the screen overlay
## look while it is on. WeatherController blends from the current look to this one. What the
## weather does to the fight is in stats, a WeatherStats file in data/weather/.

## Name used by WeatherController.set_weather() and in the save of the current weather.
@export var id: StringName = &""
## Locale key of the weather's name, for the HUD and the wave card.
@export var name_key: StringName = &""
## Multipliers this weather puts on the fight; none leaves the fight as it is.
@export var stats: WeatherStats

@export_group("Light")
@export var sun_color := Color(1, 0.83, 0.66)
@export var sun_energy := 0.96
@export var ambient_color := Color(0.72, 0.82, 0.86)
@export var ambient_energy := 0.52

@export_group("Fog")
@export var fog_color := Color(0.57, 0.665, 0.69)
## Strength of the depth fog, 0 to 1.
@export_range(0.0, 1.0) var fog_density := 0.48
## Metres from the camera where the fog starts and where it is at full strength.
@export var fog_begin := 74.0
@export var fog_end := 170.0
## Fog starts at the edge of a clear circle around the commander instead of at fog_begin from the
## camera, and near fog puffs show in the third-person view.
@export var clear_around_commander := false

@export_group("Sky")
## Multiplies the sky panorama, so a storm or a blood moon darkens and tints the clouds.
@export var sky_tint := Color.WHITE
## 0 hides the moon, 1 shows it at full size and glow.
@export_range(0.0, 1.0) var moon := 0.0
@export var moon_color := Color(1.0, 0.25, 0.2)
## 1 covers the sky with flat grey cloud in the fog colour, darker overhead.
@export_range(0.0, 1.0) var overcast := 0.0

@export_group("Screen")
## Slanted rain streaks over the screen, 0 to 1.
@export_range(0.0, 1.0) var rain := 0.0
## Dust blown sideways across the screen, 0 to 1.
@export_range(0.0, 1.0) var sand := 0.0
## Mist drifting along the bottom of the screen, 0 to 1.
@export_range(0.0, 1.0) var mist := 0.0
## Colour laid over the whole screen; its alpha is how strong it is.
@export var screen_tint := Color(0, 0, 0, 0)
## Distant lightning: a short flash of the sky and the sun now and then.
@export var lightning := false

@export_group("Sound")
## Looping ambience played on the SFX bus while this weather is on.
@export var ambience: AudioStream
@export var ambience_db := -12.0
