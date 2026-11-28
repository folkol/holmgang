shader_type spatial;
render_mode unshaded, shadows_disabled;

// Soft offshore bands and haze without reflections, extra passes or texture imports.
varying vec2 on_water;

void vertex() {
	on_water = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float offshore = length(on_water);
	float haze = smoothstep(9.0, 42.0, offshore);
	float ripple = sin(offshore * 5.4 - TIME * 0.9 + sin(on_water.x * 0.52) * 0.55);
	float fleck = smoothstep(0.84, 0.99, ripple) * (sin(on_water.x * 2.6 + on_water.y * 1.2) * 0.5 + 0.5);
	vec3 shallows = vec3(0.16, 0.28, 0.33) + fleck * vec3(0.04, 0.07, 0.07);
	ALBEDO = mix(shallows, vec3(0.12, 0.18, 0.23), haze);
}
