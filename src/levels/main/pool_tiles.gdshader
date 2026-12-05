shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec4 tile_color : source_color = vec4(0.84, 0.89, 0.85, 1.0);
uniform vec4 grout_color : source_color = vec4(0.53, 0.65, 0.62, 1.0);
uniform float tile_size = 0.32;
uniform float grout_width = 0.018;
uniform float surface_roughness = 0.32;
varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Integral of the tile face over a repeating unit cell, for pixel-area filtering.
vec2 face_integral(vec2 t, float border) {
	float span = 1.0 - 2.0 * border;
	return floor(t) * span + clamp(fract(t) - vec2(border), vec2(0.0), vec2(span));
}

void fragment() {
	vec3 n = abs(normalize(world_normal));
	vec2 p = world_position.xz;
	if (n.x > n.y && n.x > n.z) { p = world_position.zy; }
	else if (n.z > n.y) { p = world_position.xy; }
	vec2 uv = p / max(tile_size, 0.001);
	// Derivatives must come from continuous coordinates, before fract/floor.
	vec2 footprint = max(fwidth(uv), vec2(0.0001));
	float border = clamp(grout_width, 0.0, 0.49);
	vec2 coverage = clamp((face_integral(uv + footprint * 0.5, border)
		- face_integral(uv - footprint * 0.5, border)) / footprint, vec2(0.0), vec2(1.0));
	float resolved = 1.0 - smoothstep(0.25, 1.0, max(footprint.x, footprint.y));
	float average_face = (1.0 - 2.0 * border) * (1.0 - 2.0 * border);
	float face = mix(average_face, coverage.x * coverage.y, resolved);
	float variation = sin(floor(uv.x) * 7.13 + floor(uv.y) * 3.71) * 0.018 * resolved;
	ALBEDO = mix(grout_color.rgb, tile_color.rgb + variation, face);
	ROUGHNESS = mix(0.85, surface_roughness, face);
	SPECULAR = 0.38;
}
