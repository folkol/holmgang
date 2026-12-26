shader_type spatial;
render_mode unshaded;

// View-space key keeps faces readable as the camera travels around the ring.
uniform vec4 paint : source_color = vec4(1.0);
void fragment() {
	vec3 base = COLOR.rgb * paint.rgb;
	float key = dot(normalize(NORMAL), normalize(vec3(-0.45, 0.72, 0.55)));
	float rim = 1.0 - max(0.0, dot(NORMAL, VIEW));
	vec3 shade = mix(vec3(0.42, 0.38, 0.61), vec3(0.78, 0.72, 0.86), smoothstep(-0.24, -0.18, key));
	shade = mix(shade, vec3(1.0, 0.98, 0.95), smoothstep(0.22, 0.27, key));
	vec3 edge = vec3(1.0, 0.65, 0.28) * smoothstep(0.66, 0.74, rim) * smoothstep(0.0, 0.5, NORMAL.y);
	ALBEDO = base * shade + edge * 0.53 + vec3(0.08, 0.06, 0.03) * smoothstep(0.90, 0.94, key);
}
