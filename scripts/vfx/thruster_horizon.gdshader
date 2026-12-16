shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
#include "res://scripts/vfx/jet_flow.gdshaderinc"

// A sharp limb and moving cloud bands give the refractive wake a visible reference.
varying vec2 ground;
void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 layer = ground * vec2(0.061, 0.05);
	layer += vec2(jet_noise(layer * 0.31), jet_noise(layer * 0.35 + 42.0)) * 2.2;
	float clouds = jet_noise(layer) * 0.30 + jet_noise(layer * 2.7) * 0.25
		+ jet_noise(layer * 6.1) * 0.22 + jet_noise(layer * 12.5) * 0.14
		+ jet_noise(layer * 25.7) * 0.09;
	float limb = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float haze = exp(-limb * 6.0);
	vec3 ocean = mix(vec3(0.002, 0.004, 0.012), vec3(0.018, 0.073, 0.15), clouds * clouds);
	ocean += vec3(0.08, 0.13, 0.20) * smoothstep(0.54, 0.81, clouds);
	ALBEDO = ocean * (1.0 - haze) + vec3(0.014, 0.105, 0.26) * haze
		+ vec3(0.6, 1.4, 1.9) * exp(-limb * 33.0);
}
