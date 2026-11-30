shader_type canvas_item;

uniform float corruption : hint_range(0.0, 1.0) = 0.0;
uniform float detail_retention : hint_range(0.0, 1.0) = 0.0;
uniform vec2 eye_center = vec2(-100.0);

void fragment() {
	if (COLOR.a < 0.035) { discard; }
	if (corruption > 0.0) {
		vec3 painted = COLOR.rgb;
		float value = dot(painted, vec3(0.299, 0.587, 0.114));
		float warm = smoothstep(0.025, 0.16, painted.r - painted.b);
		float cool = smoothstep(0.015, 0.20, painted.b - painted.r);
		vec3 obsidian = vec3(0.035, 0.018, 0.028) + value * vec3(0.16, 0.049, 0.065);
		vec3 crimson = value * vec3(1.32, 0.16, 0.28);
		vec3 demon = mix(painted * vec3(0.65, 0.43, 0.49), obsidian, warm);
		demon = mix(demon, crimson, cool);
		demon = mix(demon, painted * vec3(0.90, 0.42, 0.51), detail_retention);
		COLOR.rgb = mix(painted, demon, corruption);

		// Atlas UVs carry the eye with the sprite when the pose is mirrored.
		vec2 eye_offset = UV / TEXTURE_PIXEL_SIZE - eye_center;
		float halo = 1.0 - smoothstep(0.12, 1.0, length(eye_offset / vec2(12.0, 8.0)));
		float core = 1.0 - smoothstep(0.27, 1.0, length(eye_offset / vec2(5.5, 3.5)));
		float glow = smoothstep(0.08, 0.80, corruption);
		COLOR.rgb += vec3(0.44, 0.006, 0.025) * halo * glow;
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.12, 0.18), core * glow);
	}
}
