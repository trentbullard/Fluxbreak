shader_type spatial;

// Eye vertices are in the Look pivot's local space. Keep the iris stationary
// under the moving eyelid and steer both pupils with one per-character track.
instance uniform vec3 gaze = vec3(0.056, -0.058, 0.007);
uniform vec2 eye_scale = vec2(50.8);
uniform vec3 iris_light = vec3(0.392, 0.105, 0.031);
uniform vec3 iris_shade = vec3(0.212, 0.051, 0.017);
uniform vec3 iris_rim = vec3(0.021, 0.010, 0.015);
varying vec2 eye;

void vertex() {
	eye = VERTEX.xy * eye_scale - vec2(VERTEX.x > 0.0 ? gaze.x : gaze.y, gaze.z) * eye_scale.y;
}

void fragment() {
	float radius = 0.0;
	for (int i = 0; i < 5; i++) {
		float angle = float(i) * PI / 5.0;
		radius = max(radius, abs(dot(eye, vec2(cos(angle), sin(angle)))));
	}
	vec3 color = mix(vec3(0.0052, 0.0048, 0.0086), iris_light, step(0.455, radius));
	color = mix(color, iris_shade, step(0.635, radius));
	color = mix(color, iris_rim, step(0.730, radius));
	color = mix(color, vec3(0.973, 0.799, 0.610), step(0.818, radius));
	color = mix(color, vec3(0.701, 0.503, 0.371), step(1.0, radius));
	float glint = 1.0 - smoothstep(0.119, 0.178, distance(eye, vec2(-0.234, 0.310)));
	ALBEDO = mix(color, vec3(2.3, 2.15, 1.93), glint);
	EMISSION = ALBEDO * 0.235;
	SPECULAR = 0.18;
	ROUGHNESS = 0.32;
}
