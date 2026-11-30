shader_type spatial;
render_mode unshaded, cull_disabled;

// Ported from Thronefall WATER_FS: Stylized Cobalt/Cerulean Flowing River + Hand-Drawn Current Curves + Crisp Shore Foam
uniform sampler2D water_norm_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 water_shallow : source_color = vec4(0.16, 0.66, 0.92, 1.0);
uniform vec4 water_deep : source_color = vec4(0.09, 0.48, 0.78, 1.0);
uniform vec4 water_line : source_color = vec4(0.05, 0.20, 0.34, 1.0);
uniform vec4 water_foam : source_color = vec4(0.90, 0.98, 1.0, 1.0);
uniform float flow_speed = 0.85;
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform bool is_paddy = false;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * flow_speed;
	vec2 wn = texture(water_norm_tex, v_world_pos.xz * 0.055 + vec2(0.0, -t * 0.11)).xy * 2.0 - 1.0;

	if (is_paddy) {
		// Calm terraced rice paddy water mirror
		vec3 col = mix(water_shallow.rgb, water_foam.rgb, 0.34);
		float rip = sin(v_world_pos.x * 2.4 + v_world_pos.z * 1.5 + t * 0.65 + wn.x * 1.4);
		float line_m = smoothstep(0.91, 0.98, rip) * 0.25;
		col = mix(col, water_foam.rgb, line_m);
		col = mix(col, col * vec3(0.46, 0.56, 0.78), night_factor);
		ALBEDO = col;
	} else {
		// UV.x in [0, 1] spans across stream width (0 & 1 = banks, 0.5 = deep channel)
		float bank_dist = min(UV.x, 1.0 - UV.x) * 2.0; // 0 at bank edge, 1 at river center
		float shallow_mix = 1.0 - smoothstep(0.14, 0.72, bank_dist);
		vec3 col = mix(water_deep.rgb, water_shallow.rgb, shallow_mix);

		// Thronefall signature hand-drawn deep-blue flowing current curves (flowing downstream along +UV.y)
		float p1 = UV.x * 4.4 + sin(UV.y * 5.5 - t * 1.9) * 0.32 + wn.x * 0.22;
		float p2 = UV.x * 6.6 - cos(UV.y * 4.8 - t * 1.45) * 0.26 + wn.y * 0.20;
		float s1 = (1.0 - smoothstep(0.0, 0.075, abs(fract(p1) - 0.5))) * smoothstep(0.15, 0.60, sin(UV.y * 4.2 - t * 2.1 + UV.x * 3.5));
		float s2 = (1.0 - smoothstep(0.0, 0.065, abs(fract(p2 + 0.39) - 0.5))) * smoothstep(0.25, 0.68, cos(UV.y * 5.0 - t * 1.7 - UV.x * 2.8));
		float current_mask = clamp(max(s1, s2 * 0.85) * smoothstep(0.12, 0.32, bank_dist), 0.0, 1.0);
		col = mix(col, water_line.rgb, current_mask * 0.68);

		// Bright white surface flow streaks (Thronefall + Fig. 6 creek sparkle lines)
		float hl = (1.0 - smoothstep(0.0, 0.042, abs(fract(p1 + 0.22) - 0.5))) * smoothstep(0.62, 0.88, sin(UV.y * 6.5 - t * 2.7 + UV.x * 4.5));
		col = mix(col, water_foam.rgb, hl * 0.68 * smoothstep(0.14, 0.38, bank_dist));

		// Crisp Thronefall shoreline wave foam hugging the visible waterline (bank_dist ~ 0.12..0.24)
		float wave = sin(UV.y * 12.0 - t * 2.4 + wn.x * 2.0) * 0.028;
		float foam_edge = 1.0 - smoothstep(0.0, 0.065, abs(bank_dist - 0.19 - wave));
		float foam_inner = (1.0 - smoothstep(0.10, 0.22, bank_dist)) * 0.78;
		col = mix(col, water_foam.rgb, clamp(foam_edge * 0.92 + foam_inner, 0.0, 0.96));

		col = mix(col, col * vec3(0.45, 0.55, 0.78), night_factor);
		ALBEDO = col;
	}
}
