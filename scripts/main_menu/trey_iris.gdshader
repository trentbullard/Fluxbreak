shader_type spatial;

// The corneal UVs are in iris radii, centered on the gaze in Trey's resting pose.
void fragment() {
	float radius = 0.0;
	for (int i = 0; i < 5; i++) {
		float angle = float(i) * PI / 5.0;
		radius = max(radius, abs(dot(UV, vec2(cos(angle), sin(angle)))));
	}

	vec3 color = vec3(0.0052, 0.0048, 0.0086);
	color = mix(color, vec3(0.392, 0.105, 0.031), step(0.455, radius));
	color = mix(color, vec3(0.212, 0.051, 0.017), step(0.635, radius));
	color = mix(color, vec3(0.021, 0.010, 0.015), step(0.730, radius));
	color = mix(color, vec3(0.973, 0.799, 0.610), step(0.818, radius));
	color = mix(color, vec3(0.701, 0.503, 0.371), step(1.0, radius));
	float glint = 1.0 - smoothstep(0.119, 0.178, distance(UV, vec2(-0.234, 0.310)));
	ALBEDO = mix(color, vec3(2.3, 2.15, 1.93), glint);
	EMISSION = ALBEDO * 0.235;
	SPECULAR = 0.18;
	ROUGHNESS = 0.32;
}
