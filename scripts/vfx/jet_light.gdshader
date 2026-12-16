shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://scripts/vfx/jet_flow.gdshaderinc"

uniform int profile = 1;

void fragment() {
	// MSAA can evaluate the last strip triangle just outside its UV range.
	float t = clamp(UV.y, 0.0, 1.0);
	float hot = 1.0 - t;
	float drift = jet_noise(vec2(t * 6.0 - flow * 1.7, flow * 0.52)) - 0.5;
	float grain = jet_noise(vec2(UV.x * 9.0, t * 7.0 - flow * 3.1));
	float fringe = jet_noise(vec2(UV.x * 21.0 + drift * 2.0, t * 12.0 - flow * 5.5));
	float flicker = grain * 0.7 + fringe * 0.3 - 0.5;
	float width = 0.30;
	float pressure = 1.0;
	float turbulence = 0.10;
	vec3 edge;
	vec3 body;
	if (profile == 0) {
		// Tight throat, long ion filament.
		width *= mix(0.21, 1.0, exp(-5.8 * t)) * (1.0 - t * 0.64);
		edge = vec3(0.0, 0.58, 0.92);
		body = vec3(0.31, 1.0, 0.91);
	} else if (profile == 1) {
		// Alternating compression diamonds shorten down the supersonic core.
		float cell = abs(fract(t * (4.0 + t * 2.2) - 0.036 * sin(flow * 3.0)) * 2.0 - 1.0);
		width *= pow(hot, 0.73) * (0.33 + 0.78 * cell);
		pressure = 0.35 + 3.1 * pow(1.0 - cell, 2.0);
		turbulence = 0.16;
		edge = vec3(0.13, 0.19, 1.0);
		body = vec3(0.13, 0.79, 1.0);
	} else {
		// Flared turbulent mantle with a short, white-hot center.
		width = (0.28 + 0.34 * smoothstep(0.0, 0.34, t)) * pow(hot, 0.82);
		pressure = 0.98 + flicker * 0.85;
		turbulence = 0.43;
		edge = vec3(1.0, 0.115, 0.022);
		body = vec3(1.0, 0.54, 0.14);
	}
	float x = UV.x + turbulence * t * drift;
	width *= (0.84 + 0.16 * power) * (1.0 + flicker * turbulence * 1.9);
	float r = abs(x) / max(0.014, width);
	float core = exp(-r * r * 3.0);
	float flame = exp(-r * r * 0.93);
	float halo = exp(-x * x / (0.054 + 2.6 * width * width));
	float wisps = smoothstep(0.27, 0.84, grain + fringe * 0.21);
	float taper = (1.0 - smoothstep(0.5 + 0.18 * flicker, 0.99, t)) * pow(hot, 0.74);
	vec3 color = vec3(1.0, 0.92, 0.79) * core * (5.4 * exp(-14.0 * t) + 0.38 * pressure);
	color += body * flame * (0.68 + 0.68 * wisps) * pressure;
	color += edge * halo * (0.16 + 0.75 * wisps) * (0.28 + 0.62 * hot);
	// Confine the source to the bore; release the halo outside the metal lip.
	float aperture = mix(0.21, 1.0, smoothstep(0.004, 0.18, t));
	color *= taper * (0.41 + power * 0.70) * (1.0 - smoothstep(aperture, aperture * 1.3, abs(UV.x)));
	ALBEDO = color;
	ALPHA = smoothstep(0.0, 0.22, power);
}
