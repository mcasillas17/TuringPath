shader_type canvas_item;

// GL Compatibility 2D water gradient + animated current shimmer + reflection wave.
uniform vec4 shallow_color : source_color = vec4(0.094, 0.431, 0.584, 0.55);
uniform vec4 deep_color : source_color = vec4(0.075, 0.216, 0.353, 0.94);
uniform vec4 shimmer_color : source_color = vec4(0.714, 0.961, 0.914, 0.42);
uniform float flow_time = 0.0;
uniform float flow_dir = 1.0;
uniform float wave_strength = 0.008;

void fragment() {
	float depth = smoothstep(0.0, 0.85, UV.y);
	vec4 base = mix(shallow_color, deep_color, depth);
	float band_y = floor(UV.y * 36.0);
	float wave = sin(UV.x * 18.0 + flow_time * 3.2 * flow_dir + band_y * 1.7);
	float fleck_x = fract(UV.x * 9.0 - flow_time * 0.14 * flow_dir + band_y * 0.37);
	float fleck_mask = step(0.84, fleck_x) * step(0.45, wave);
	vec3 rgb = mix(base.rgb, shimmer_color.rgb, fleck_mask * shimmer_color.a * (1.0 - depth * 0.35));
	float alpha = clamp(base.a + fleck_mask * 0.12, 0.0, 1.0);
	COLOR = vec4(rgb, alpha) * COLOR;
}
