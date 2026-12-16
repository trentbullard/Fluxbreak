float noise_hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 i = floor(p);
	vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	vec3 d = vec3(0.0, 1.0, 0.0);
	return mix(
		mix(mix(noise_hash(i), noise_hash(i + d.yxx), f.x),
			mix(noise_hash(i + d.xyx), noise_hash(i + d.yyx), f.x), f.y),
		mix(mix(noise_hash(i + d.xxy), noise_hash(i + d.yxy), f.x),
			mix(noise_hash(i + d.xyy), noise_hash(i + d.yyy), f.x), f.y), f.z);
}
