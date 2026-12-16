shader_type spatial;
#include "res://scripts/main_menu/bay_noise.gdshaderinc"

// Metal, stencil paint and light strips share the Blender palette. The coordinates
// are local metres so the lift's scuffs will travel with the platform.
uniform vec3 enamel : source_color;
uniform vec3 primer : source_color;
uniform float metal : hint_range(0, 1);
uniform float rough : hint_range(0, 1);
uniform float wear : hint_range(0, 1);
uniform float grain_scale = 1.0;
uniform float glow = 0.0;

varying vec3 surface_position;

void vertex() {
	surface_position = VERTEX * grain_scale;
}

void fragment() {
	vec3 paint = enamel;
	float finish = rough;
	if (wear > 0.0) {
		vec3 p = surface_position;
		float oil = grain(p) * 0.55 + grain(p * 3.8) * 0.45;
		float scoring = grain(p * vec3(14.3, 3.2, 2.0));
		float pits = mix(grain(p * 17.0), grain(p * 47.0), 0.4);
		float soil = (oil - 0.5) * 1.1 + (scoring - 0.5) * 0.45 + (pits - 0.5) * 0.45;
		paint *= 1.0 + wear * (soil - 0.1);
		paint = mix(paint, primer, smoothstep(0.22, 0.36, abs(mix(oil, pits, 0.58) - 0.5)) * wear);
		finish += (0.54 - oil) * wear * 0.45;
	}
	// Match the falloff of the Blender gallery lights, not the planet beyond the gate.
	float haze = clamp((length(VERTEX) - 22.0) / 143.0, 0.0, 1.0);
	float mist = haze * (glow > 0.0 ? 0.92 : 0.56);
	ALBEDO = max(paint, vec3(0.0)) * (1.0 - mist);
	ROUGHNESS = clamp(finish, 0.08, 1.0);
	METALLIC = metal;
	EMISSION = mix(enamel * glow, vec3(0.041, 0.085, 0.102), mist);
}
