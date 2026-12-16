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
	vec3 color = mix(vec3(0.002, 0.014, 0.040), vec3(0.002, 0.042, 0.136), smoothstep(550.0, 578.0, r));
	color = mix(color, vec3(0.010, 0.105, 0.364), smoothstep(578.0, 587.0, r));
	color = mix(color, vec3(0.054, 0.386, 0.776), smoothstep(587.0, 593.0, r));
	color = mix(color, vec3(0.317, 1.201, 1.75), smoothstep(593.0, 596.0, r));
	color = mix(color, vec3(1.899, 3.077, 3.4), smoothstep(596.0, 597.3, r));
	color = mix(color, vec3(0.198, 0.768, 1.62), smoothstep(597.3, 598.6, r));
	color = mix(color, vec3(0.017, 0.149, 0.470), smoothstep(598.6, 602.0, r));
	color = mix(color, vec3(0.006, 0.037, 0.144), smoothstep(602.0, 610.0, r));
	color = mix(color, vec3(0.004, 0.016, 0.053), smoothstep(610.0, 630.0, r));
	color = mix(color, vec3(0.002, 0.008, 0.024), smoothstep(630.0, 666.0, r));
	// Stretch the noise parallel to the horizon, as on the station's orbital card.
	vec3 p = orbit_position * vec3(0.031, 0.22, 0.091);
	float clouds = grain(p) * 0.55 + grain(p * 2.1) * 0.3 + grain(p * 4.3) * 0.15;
	ALBEDO = color * mix(0.22, 1.36, clouds);
}
