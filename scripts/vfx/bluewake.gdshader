shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://scripts/vfx/jet_flow.gdshaderinc"

uniform bool peripheral = false;
uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
varying vec3 entry;
varying vec3 eye;

// Each unit box is transformed into a fixed, engine-local volume. Integrate
// light along the view ray so the cones also have depth when viewed from aft.
void vertex() {
	entry = VERTEX;
	eye = inverse(MODELVIEW_MATRIX)[3].xyz;
}

void fragment() {
	vec3 ray = normalize(entry - eye);
	vec3 spans = (vec3(0.5) - sign(ray) * entry) / max(abs(ray), vec3(0.00001));
	float path = max(0.0, min(spans.x, min(spans.y, spans.z)));
	// Only integrate gas in front of the first opaque part of the bell or hull.
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
	vec4 surface = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float ratio = -surface.z / max(0.00001, -surface.w * VERTEX.z);
	path = min(path, length(entry - eye) * max(0.0, ratio - 1.0));
	float reach = mix(0.20, 1.0, power);
	float time = flow * (peripheral ? 1.29 : 1.0);
	vec3 light = vec3(0.0);
	// Axial views look down more of the volume, especially at the narrow tip.
	int samples = peripheral ? 20 : 32;
	for (int i = 0; i < samples; i++) {
		vec3 p = entry + ray * (path * (float(i) + 0.5) / float(samples));
		float t = clamp((p.z + 0.5) / reach, 0.0, 1.0);
		vec2 uv = p.xy * 2.0;
		float eddy = jet_noise(vec2(uv.x * 3.2 + uv.y * 1.7, t * 6.0 - time * 2.4));
		float streak = jet_noise(vec2(uv.y * 9.0 - uv.x * 4.0, t * 10.0 - time * 4.2));
		float noise = 0.63 * eddy + 0.37 * streak;
		float r = length(uv);
		if (peripheral) {
			// The little side jets expand into translucent blue gas rather than sparks.
			float width = (0.26 + t * 0.56) * (0.71 + noise * 0.57);
			float mist = exp(-2.4 * r * r / (width * width)) * (1.0 - t) * (1.0 - t);
			light += mix(vec3(0.30, 0.80, 1.0), vec3(0.04, 0.25, 0.92), t)
				* mist * (1.02 + 2.2 * noise);
		} else {
			// Keep the silhouette taut. Let the gas flicker inside it, not at the tip.
			float width = (0.49 + 0.06 * smoothstep(0.0, 0.1, t)) * (1.0 - 0.94 * t);
			float radius = r / max(0.045, width * (0.965 + 0.07 * noise));
			float flame = 1.0 - smoothstep(0.38, 1.08, radius);
			float center = exp(-3.6 * radius * radius - (4.9 - power) * t);
			float skin = exp(-38.0 * (radius - 0.83) * (radius - 0.83));
			float fade = 1.0 - smoothstep(0.55, 1.0, t);
			vec3 cone = vec3(0.046, 0.42, 2.35) * flame;
			cone += vec3(0.019, 0.24, 1.58) * skin;
			cone += vec3(3.7, 5.2, 6.5) * center;
			cone += vec3(0.005, 0.048, 0.42) * exp(-5.8 * r * r) * noise;
			light += cone * fade * (0.72 + 0.50 * noise);
		}
	}
	ALBEDO = jet_tint(light) * path * (1.3 + 2.1 * power) / float(samples);
	ALPHA = smoothstep(0.015, 0.34, power);
}
