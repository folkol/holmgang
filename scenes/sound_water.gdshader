shader_type spatial;
render_mode unshaded, shadows_disabled;
varying vec2 world;
uniform vec2 sunset;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float r = length(world);
	float a = atan(world.y, world.x);
	float swell = sin(world.x * 2.4 + TIME) + sin(world.y * 3.7 - TIME * 0.8);
	float chop = sin(world.x * 5.7 + world.y * 8.9 + swell * 2.0 + TIME * 0.6);
	float wave = sin(15.0 * world.y - world.x * 6.3 + swell + TIME * 1.3);
	float crest = (chop + wave) * 0.5;
	// Fade small marks before the distant waves become subpixel glitter.
	float detail = 1.0 - smoothstep(8.0, 29.0, length(world - CAMERA_POSITION_WORLD.xz));
	float glint = smoothstep(0.85, 0.93, crest) * detail;
	vec3 sea = mix(vec3(0.11, 0.38, 0.57), vec3(0.28, 0.75, 0.79), smoothstep(6.0, 29.0, r));
	sea += vec3(0.02, 0.09, 0.09) * smoothstep(0.2, 0.36, swell) * detail;
	sea += vec3(0.31, 0.27, 0.21) * glint;
	float rollers = sin(r * 2.4 - TIME + sin(a * 31.0));
	sea += vec3(0.16, 0.12, 0.11) * smoothstep(0.91, 0.99, rollers) * (1.0 - smoothstep(26.0, 60.0, r));
	vec2 sight = normalize(world - CAMERA_POSITION_WORLD.xz);
	float shine = smoothstep(0.971, 0.999, dot(sight, sunset) + 0.005 * swell * detail);
	sea = mix(sea, vec3(1.0, 0.83, 0.49), shine * (0.35 + 0.55 * smoothstep(-0.15, 0.12, crest) * detail));
	float shore = r - 6.05 - 0.16 * sin(5.0*a) - 0.12 * cos(9.0*a) - 0.08 * sin(17.0*a);
	sea = mix(sea, vec3(0.15, 0.82, 0.77), 0.68 * (1.0 - smoothstep(0.2, 1.9, shore)));
	float wash = shore + 0.09 * swell + 0.04 * chop + 0.12 * sin(TIME * 1.65 + a * 4.0);
	float foam = 1.0 - smoothstep(0.07, 0.10, wash);
	foam += (1.0 - smoothstep(0.02, 0.055, abs(wash - 0.34))) * smoothstep(-0.75, -0.5, swell);
	ALBEDO = mix(sea, vec3(0.91, 1.0, 0.89), min(1.0, foam));
}
