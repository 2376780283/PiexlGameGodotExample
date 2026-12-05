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

void fragment() {
	vec3 n = abs(normalize(world_normal));
	vec2 p = world_position.xz;
	if (n.x > n.y && n.x > n.z) { p = world_position.zy; }
	else if (n.z > n.y) { p = world_position.xy; }
	vec2 cell = fract(p / tile_size);
	vec2 edge = min(cell, 1.0 - cell);
	float d = min(edge.x, edge.y);
	float aa = max(fwidth(d), 0.001);
	float face = smoothstep(grout_width, grout_width + aa, d);
	float variation = sin(floor(p.x / tile_size) * 7.13 + floor(p.y / tile_size) * 3.71) * 0.018;
	ALBEDO = mix(grout_color.rgb, tile_color.rgb + variation, face);
	ROUGHNESS = mix(0.85, surface_roughness, face);
	SPECULAR = 0.38;
}
