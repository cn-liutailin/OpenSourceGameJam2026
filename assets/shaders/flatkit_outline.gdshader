shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// Thronefall FlatKit Inverted-Hull Backface Extrusion Outline
uniform vec4 outline_color : source_color = vec4(0.015, 0.02, 0.035, 1.0);
uniform float outline_px : hint_range(0.0, 6.0) = 1.45;
uniform float depth_bias = 0.00025;

void vertex() {
	vec4 clip_pos = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 view_n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 clip_n = PROJECTION_MATRIX * vec4(view_n, 0.0);
	vec2 dir = clip_n.xy;
	float dlen = length(dir);
	if (dlen > 1e-5) {
		dir /= dlen;
	}
	vec2 offset = dir * (outline_px * 2.0 / max(VIEWPORT_SIZE, vec2(1.0))) * clip_pos.w;
	clip_pos.xy += offset;
	// Godot 4.3+ Forward+ uses Reversed-Z (near=1.0, far=0.0): subtract bias to push outline slightly behind front faces
	clip_pos.z -= depth_bias * clip_pos.w;
	POSITION = clip_pos;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
