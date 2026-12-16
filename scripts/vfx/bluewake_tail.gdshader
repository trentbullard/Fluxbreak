shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://scripts/vfx/jet_flow.gdshaderinc"

uniform float trail_ratio = 1.0;

void fragment() {
	float t = clamp(UV.y * trail_ratio, 0.0, 1.0);
	// Each sample carries the throttle at the time it left the bell, not the
	// current throttle. The residual light travels away as the engine cuts.
	float drift = jet_noise(vec2(t * 5.3 - flow * 0.83, flow * 0.34)) - 0.5;
	float x = UV.x + drift * t * 0.17;
	float thread = exp(-x * x / (0.008 + 0.022 * t));
	float haze = exp(-x * x / (0.084 + 0.09 * t));
	float falloff = smoothstep(0.06, 0.22, t) * (1.0 - smoothstep(0.24, 1.0, t));
	ALBEDO = jet_tint(vec3(0.10, 0.45, 1.0) * thread + vec3(0.03, 0.13, 0.44) * haze);
	float visibility = COLOR.r * smoothstep(2.0, 5.0, -VERTEX.z);
	ALPHA = visibility * COLOR.a * falloff * (0.15 + 0.045 * drift);
}
