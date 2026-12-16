shader_type spatial;
#include "res://scripts/main_menu/bay_noise.gdshaderinc"
render_mode unshaded, fog_disabled;

varying vec3 orbit_position;

void vertex() {
	orbit_position = VERTEX;
}

// The planetary limb is a world-scale arc, not a screen-space backdrop.
void fragment() {
	float r = distance(orbit_position, vec3(265.0, -528.0, -456.0));
	// The last warm light fades around the limb into the cold night side.
	float dusk = 1.0 - smoothstep(8.0, 125.0, orbit_position.x);
	vec3 rim = mix(vec3(0.085, 0.19, 0.36), vec3(0.68, 0.11, 0.047), dusk);
	vec3 color = mix(vec3(0.003, 0.006, 0.016), vec3(0.010, 0.024, 0.052), smoothstep(550.0, 585.0, r));
	color = mix(color, vec3(0.033, 0.058, 0.104), smoothstep(585.0, 593.0, r));
	color = mix(color, rim, smoothstep(593.0, 596.4, r));
	color = mix(color, rim * 2.3 + vec3(0.56, 0.48, 0.43), smoothstep(596.4, 597.3, r));
	color = mix(color, rim, smoothstep(597.3, 598.4, r));
	color = mix(color, rim * 0.2, smoothstep(598.4, 602.0, r));
	color = mix(color, vec3(0.012, 0.012, 0.033), smoothstep(602.0, 610.0, r));
	color = mix(color, vec3(0.002, 0.005, 0.016), smoothstep(610.0, 656.0, r));
	// Stretch the noise parallel to the horizon, as on the station's orbital card.
	vec3 p = orbit_position * vec3(0.031, 0.22, 0.091);
	float clouds = grain(p) * 0.55 + grain(p * 2.1) * 0.3 + grain(p * 4.3) * 0.15;
	ALBEDO = color * mix(0.22, 1.36, clouds);
}
