shader_type spatial;

// RGB stores the square root of linear albedo for dark-rock precision. A marks mineral exposures.
uniform sampler2D grain_map : repeat_enable, filter_linear_mipmap;
varying vec3 rock_pos;
varying vec3 blend_weights;

void vertex() {
	rock_pos = VERTEX * 0.72;
	blend_weights = NORMAL * NORMAL;
}

void fragment() {
	// Project in local space: no polar seams, and the grain turns with the rock.
	vec3 grain_samples = vec3(texture(grain_map, rock_pos.yz).r,
		texture(grain_map, rock_pos.zx).r, texture(grain_map, rock_pos.xy).r);
	float grain = dot(grain_samples, blend_weights) - 0.5;
	float deposit = smoothstep(0.36, 0.64, COLOR.a + grain * 0.45);
	vec3 stone = COLOR.rgb * COLOR.rgb * (0.89 + grain * 1.24 + 0.19 * deposit);

	// Mix broad chiseled facets with the softer interpolated normals.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	face = dot(face, NORMAL) < 0.0 ? -face : face;
	NORMAL = normalize(mix(NORMAL, face, 0.74));
	float edge = 1.0 - max(dot(NORMAL, VIEW), 0.0);
	// A cool bounce on the underside preserves the outline without making the entire rock glow.
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	float sky = 0.5 + 0.5 * world_normal.y;
	ALBEDO = stone * mix(vec3(0.145, 0.16, 0.19), vec3(1.0, 0.88, 0.77), sky);
	ROUGHNESS = mix(0.89, 0.5, deposit);
	METALLIC = deposit * 0.34;
	SPECULAR = 0.21;
	EMISSION = stone * (0.11 + 0.15 * edge * edge + deposit * 0.06);
}
