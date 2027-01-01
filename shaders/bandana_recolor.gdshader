shader_type canvas_item;

// GL Compatibility bandana cloth + 7x7 stitch motif recoloring shader.
// Mask channels: R = cloth fill (>0.5), G = zone (0.0 shadow, 0.5 base, 1.0 highlight), A = coverage.
uniform vec4 fabric_base : source_color = vec4(0.867, 0.239, 0.271, 1.0);
uniform vec4 fabric_shadow : source_color = vec4(0.671, 0.157, 0.243, 1.0);
uniform vec4 fabric_highlight : source_color = vec4(1.0, 0.459, 0.384, 1.0);
uniform sampler2D motif_tex : filter_nearest, repeat_disable;
uniform vec2 cloth_center_uv = vec2(0.5, 0.5);
uniform vec2 motif_scale = vec2(1.0, 1.0);
uniform float has_motif = 1.0;

void fragment() {
	vec4 mask = texture(TEXTURE, UV);
	if (mask.a < 0.5) {
		discard;
	}
	vec4 out_col = fabric_base;
	if (mask.g < 0.25) {
		out_col = fabric_shadow;
	} else if (mask.g > 0.75) {
		out_col = fabric_highlight;
	}
	if (has_motif > 0.5) {
		vec2 motif_uv = ((UV - cloth_center_uv) * motif_scale + vec2(3.5, 2.4)) / vec2(7.0, 7.0);
		if (motif_uv.x >= 0.0 && motif_uv.x < 1.0 && motif_uv.y >= 0.0 && motif_uv.y < 1.0) {
			vec4 stitch = texture(motif_tex, motif_uv);
			if (stitch.a > 0.5) {
				out_col = stitch;
			}
		}
	}
	COLOR = vec4(out_col.rgb, out_col.a * mask.a);
}
