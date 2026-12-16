shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://scripts/vfx/jet_flow.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform float intensity = 1.0;
uniform bool compact = false;
uniform float heat_ratio = 1.0;

void fragment() {
	// Bluewake's distant, cold trail emits a little light but doesn't refract.
	float t = compact ? min(1.0, UV.y * heat_ratio / (0.4 + 0.8 * power)) : UV.y;
	vec2 p = vec2(UV.x * 3.5, t * 8.0 - flow * 2.3);
	float wave = jet_noise(p * 0.64 + vec2(flow * 0.4, 0.0));
	vec2 ripple = vec2(jet_noise(p + wave * 1.7), jet_noise(p.yx + 14.0 - wave)) - 0.5;
	ripple += (jet_noise(p * 2.7 + flow) - 0.5) * 0.4;
	// Ripple the view around and beyond the visible flame. Scale in world units
	// rather than a fixed screen fraction, and cap displacement in close-up.
	float radius = 0.43 + 0.52 * sin(t * 2.7) + 0.23 * wave;
	float edge = 1.0 - smoothstep(0.16, radius, abs(UV.x));
	float envelope = smoothstep(0.01, 0.17, t) * (1.0 - smoothstep(0.63, 1.0, t));
	float pixels = min(48.0, 0.49 / max(fwidth(UV.x), 0.001));
	if (compact) {
		envelope *= smoothstep(0.06, 0.34, t) * smoothstep(0.01, 0.22, power);
		// From aft the hot gas projects over the hardware; keep the lips legible.
		pixels *= mix(0.12, 1.0, smoothstep(0.42, 1.0, COLOR.r));
	}
	vec2 offset = ripple * pixels * intensity * sqrt(power) * edge / VIEWPORT_SIZE;
	ALBEDO = textureLod(screen, SCREEN_UV + offset, 0.0).rgb;
	ALPHA = 0.95 * edge * envelope;
}
