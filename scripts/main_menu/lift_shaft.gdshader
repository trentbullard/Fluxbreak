shader_type spatial;
#include "res://scripts/main_menu/bay_noise.gdshaderinc"

// The inside of the freight lift is only exposed while a ship is in transit.
// A single open cylinder carries the rails, steel bays and recessed guide lights.
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float depth = 6.5 - local.y;
	float section = atan(local.x, local.z) * (24.0 / TAU);
	float rail = abs(fract(section) - 0.5);
	float seam = abs(fract(depth / 1.45) - 0.5);
	float spill = exp(-0.48 * depth);
	float steel = 0.48 + grain(local * vec3(4.0, 1.0, 4.0)) * 0.55;
	steel *= 0.42 + 0.58 * step(0.055, seam);
	steel *= 1.0 - 0.66 * step(0.39, rail) + 0.9 * step(0.47, rail);
	float strip = (1.0 - smoothstep(0.21, 0.23, rail)) * (1.0 - smoothstep(0.026, 0.055, seam));
	vec3 lamp = mix(vec3(0.055, 0.21, 0.39), vec3(0.85, 0.09, 0.025), mod(floor(section), 2.0));
	ALBEDO = vec3(0.10, 0.14, 0.16) * steel;
	ROUGHNESS = 0.75;
	METALLIC = 0.48;
	EMISSION = spill * (vec3(0.021, 0.043, 0.054) * steel + lamp * strip);
}
