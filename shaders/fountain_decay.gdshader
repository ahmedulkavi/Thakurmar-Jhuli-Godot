shader_type canvas_item;

uniform float corruption : hint_range(0.0, 1.0) = 0.0;

float distance_to_segment(vec2 point, vec2 start, vec2 end) {
	vec2 direction = end - start;
	float along = clamp(dot(point - start, direction) / dot(direction, direction), 0.0, 1.0);
	return length(point - (start + along * direction));
}

float fracture(vec2 point, vec2 start, vec2 bend, vec2 end, float spread) {
	vec2 tip = mix(bend, end, clamp(spread * 2.0 - 1.0, 0.0, 1.0));
	vec2 middle = mix(start, bend, clamp(spread * 2.0, 0.0, 1.0));
	float near_crack = distance_to_segment(point, start, middle + vec2(0.00001));
	float near_tip = distance_to_segment(point, bend, tip + vec2(0.00001));
	float distance = spread > 0.5 ? min(near_crack, near_tip) : near_crack;
	return 1.0 - smoothstep(0.0015, 0.007, distance);
}

void fragment() {
	if (corruption > 0.0) {
		vec3 painted = COLOR.rgb;
		float value = dot(painted, vec3(0.299, 0.587, 0.114));
		float decay = smoothstep(0.02, 0.91, corruption);
		float stains = sin(UV.x * 103.0 + sin(UV.y * 54.0)) * sin(UV.y * 47.0 - UV.x * 23.0);
		vec3 withered_stone = value * vec3(0.69, 0.61, 0.58) + vec3(0.033, 0.020, 0.021);
		withered_stone *= 0.86 + stains * 0.23;
		vec3 stone = mix(painted, withered_stone, decay);

		// Match the painted basin and the curve of the falling stream.
		float basin = 1.0 - smoothstep(0.94, 1.0, length((UV - vec2(0.5, 0.425)) / vec2(0.365, 0.079)));
		float pedestal = (1.0 - smoothstep(0.079, 0.110, abs(UV.x - 0.5))) * (1.0 - smoothstep(0.382, 0.408, UV.y));
		float stream_x = mix(0.501, 0.513, smoothstep(0.183, 0.390, UV.y));
		float stream_width = mix(0.019, 0.013, smoothstep(0.19, 0.40, UV.y));
		float stream = 1.0 - smoothstep(stream_width - 0.006, stream_width, abs(UV.x - stream_x));
		stream *= smoothstep(0.167, 0.189, UV.y) * (1.0 - smoothstep(0.406, 0.421, UV.y));
		float water = max(basin * (1.0 - pedestal), stream);

		float murk = smoothstep(0.06, 0.54, corruption);
		float blood = smoothstep(0.66, 0.96, corruption);
		float ripples = 0.92 + 0.08 * sin(UV.y * 210.0 - TIME * 3.4 + sin(UV.x * 29.0));
		vec3 murky_water = vec3(0.046, 0.044, 0.025) + value * vec3(0.31, 0.29, 0.12);
		vec3 blood_water = (vec3(0.19, 0.005, 0.018) + value * vec3(0.61, 0.045, 0.069)) * ripples;
		vec3 fluid = mix(mix(painted, murky_water, murk), blood_water, blood);

		// Cracks spread across the front and branch away from the spout.
		vec2 point = UV * vec2(2.25, 1.0);
		float spread = smoothstep(0.21, 0.90, corruption);
		float cracks = fracture(point, vec2(1.45, 0.478), vec2(1.48, 0.64), vec2(1.38, 0.82), spread);
		cracks = max(cracks, fracture(point, vec2(0.55, 0.485), vec2(0.61, 0.60), vec2(0.56, 0.81), spread));
		cracks = max(cracks, fracture(point, vec2(1.48, 0.64), vec2(1.58, 0.70), vec2(1.64, 0.83), spread * spread));
		cracks = max(cracks, fracture(point, vec2(1.23, 0.135), vec2(1.20, 0.24), vec2(1.29, 0.34), spread));
		stone *= 1.0 - cracks * smoothstep(0.22, 0.52, corruption) * 0.83;

		// Irregular bites wear away the crown and the basin's outer corners.
		float chipped = max(0.0, 0.92 - length((UV - vec2(0.548, 0.044)) / vec2(0.044, 0.072)));
		chipped = max(chipped, 0.92 - length((UV - vec2(0.061, 0.359)) / vec2(0.039, 0.062)));
		chipped = max(chipped, 0.92 - length((UV - vec2(0.938, 0.354)) / vec2(0.050, 0.089)));
		float jagged_edge = chipped + 0.075 * stains;
		float erosion = smoothstep(0.54, 1.0, corruption);
		COLOR.a *= 1.0 - smoothstep(0.94 - erosion * 0.77, 0.98 - erosion * 0.77, jagged_edge);
		COLOR.rgb = mix(stone, fluid, water);
	}
}
