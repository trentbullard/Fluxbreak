shader_type canvas_item;
render_mode unshaded;

instance uniform float fill_ratio : hint_range(0.0, 1.0) = 0.0;

// Five slanted cells in a 196 x 9 design row. Leave the last pixel clear
// so the two rows have an open seam, even when both resources are full.
const vec2 ROW = vec2(196.0, 9.0);
const float HEIGHT = ROW.y - 1.0;
const float SKEW = 3.25;
const float SPAN = ROW.x - SKEW;
const float CELLS = 5.0;
const float CELL = SPAN / CELLS;

vec3 glass(vec3 tint, float u, float v) {
	// Dark waist, bright upper reflection and a narrow lower bounce.
	float waist = 1.0 - smoothstep(0.0, 0.32, abs(v - 0.50));
	vec3 body = tint * (1.0 - 0.19 * waist);
	float sheen = 0.34 * (1.0 - smoothstep(0.36, 0.44, v));
	sheen += 0.40 * (1.0 - smoothstep(0.0, 0.12, abs(v - 0.19)));
	sheen += 0.24 * (1.0 - smoothstep(0.0, 0.15, abs(v - 0.84)));
	// Reflections cross the whole bank rather than repeating on each cell.
	float band = fract(u * 3.45 + v * 0.10 - 0.32);
	sheen += 0.14 * smoothstep(0.0, 0.025, band) * (1.0 - smoothstep(0.03, 0.30, band));
	float glint = 1.0 - smoothstep(0.0, 0.035, abs(u - 0.30));
	sheen += glint * 0.32 * (1.0 - smoothstep(0.0, 0.18, abs(v - 0.19)));
	return mix(body, vec3(1.0), min(sheen, 1.0));
}

void fragment() {
	vec2 p = UV * ROW;
	float v = p.y / HEIGHT;
	float x = p.x - SKEW * (1.0 - v);
	float index = clamp(floor(x / CELL), 0.0, CELLS - 1.0);
	float local_x = x - index * CELL;
	float side = min(local_x, CELL - local_x) - 0.70;
	float edge = min(side, min(p.y, HEIGHT - p.y));

	// Analytic coverage keeps the fine etched outlines visible as plates shrink.
	float aa = 0.5 * fwidth(p.y);
	float outer = smoothstep(-aa, aa, edge);
	float remaining = fill_ratio * SPAN - x;
	float fill = smoothstep(-aa, aa, remaining);
	float inner = smoothstep(-aa, aa, edge - mix(0.78, 0.48, fill));
	float shine = max(1.0 - v, 1.0 - smoothstep(0.0, 1.4, local_x));
	vec3 rim = mix(vec3(0.31, 0.41, 0.52), vec3(0.78, 0.89, 0.95), shine);
	vec3 body = glass(COLOR.rgb, x / SPAN, v);
	body = mix(body, vec3(1.0), 0.8 * (1.0 - smoothstep(0.0, 0.95, abs(remaining))));
	// No backing: only the rim and the continuous live portion cover the scene.
	COLOR = vec4(mix(rim, body, inner * fill), COLOR.a * (outer - inner * (1.0 - fill)));
}
