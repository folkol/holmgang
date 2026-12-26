shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D illustration : source_color, filter_linear_mipmap_anisotropic;
void fragment() {
	vec4 sand = texture(illustration, UV);
	if (sand.a < 0.5) { discard; }
	ALBEDO = sand.rgb;
	EMISSION = sand.rgb * vec3(0.52, 0.41, 0.63);
}
void light() {
	DIFFUSE_LIGHT += ALBEDO * vec3(0.48, 0.59, 0.37) * ATTENUATION;
}
