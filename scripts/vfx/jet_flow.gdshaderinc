uniform float flow;
uniform float power;
uniform float hue_shift = 0.0;
uniform float brightness = 1.0;

// The source palette always has B >= G >= R. Rotate its hue once after the
// volumetric integration, keeping the white core and HDR range intact.
vec3 jet_tint(vec3 blue) {
	if (hue_shift == 0.0) {
		return blue * brightness;
	}
	float chroma = blue.b - blue.r;
	float hue = (4.0 - (blue.g - blue.r) / max(chroma, 0.00001)) / 6.0;
	vec3 ramp = abs(fract(hue + hue_shift + vec3(0.0, 2.0/3.0, 1.0/3.0)) * 6.0 - 3.0);
	return (blue.r + chroma * clamp(ramp - 1.0, 0.0, 1.0)) * brightness;
}

float jet_hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float jet_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(jet_hash(cell), jet_hash(cell + vec2(1, 0)), f.x),
			   mix(jet_hash(cell + vec2(0, 1)), jet_hash(cell + vec2(1, 1)), f.x), f.y);
}
