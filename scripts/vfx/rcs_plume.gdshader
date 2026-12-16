shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://scripts/vfx/jet_flow.gdshaderinc"

// All outlets share a single box and material. X: effort, Y: simulation time.
instance uniform vec2 pulse = vec2(1.0, 0.0);
varying vec3 entry;
varying vec3 eye;

void vertex() {
	entry = VERTEX;
	eye = inverse(MODELVIEW_MATRIX)[3].xyz;
}

void fragment() {
	// Integrate through a short, expanding gas volume, including end-on views.
	// Unlike the main engine there is no history, screen copy or refraction.
	vec3 ray = normalize(entry - eye);
	vec3 spans = (0.5 - sign(ray) * entry) / max(abs(ray), vec3(0.00001));
	float path = max(0.0, min(spans.x, min(spans.y, spans.z)));
	float reach = 0.33 + 0.67 * sqrt(pulse.x);
	float time = pulse.y * 5.5;
	float surge = jet_noise(vec2(time, pulse.y));
	vec3 radiance = vec3(0.0);
	const int STEPS = 10;
	for (int i = 0; i < STEPS; i++) {
		vec3 p = entry + ray * (path * (float(i) + 0.5) / float(STEPS));
		float t = (p.z + 0.5) / reach;
		float eddy = jet_noise(vec2(8.0 * p.x + 6.0 * p.y, 6.0 * t - time));
		float swell = jet_noise(vec2(5.0 * p.y - p.x, 3.5 * t - time * 0.74));
		float radius = length(p.xy + (vec2(eddy, swell) - 0.5) * t * 0.075);
		float width = 0.071 + t * (0.15 + 0.18 * eddy);
		float gas = exp(-1.6 * radius * radius / (width * width));
		float core = exp(-420.0 * radius * radius - 10.0 * t);
		float fade = 1.0 - smoothstep(0.04, 1.0, t);
		vec3 mist = mix(vec3(0.44, 0.83, 1.0), vec3(0.08, 0.31, 0.64), smoothstep(0.0, 0.82, t));
		radiance += mist * gas * fade * fade * (0.33 + 2.6 * eddy * swell);
		radiance += vec3(3.0, 4.1, 4.8) * core;
	}
	ALBEDO = radiance * (path / float(STEPS)) * (8.5 + 3.0 * surge);
	ALPHA = pulse.x;
}
