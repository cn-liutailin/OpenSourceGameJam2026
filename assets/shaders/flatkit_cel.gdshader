shader_type spatial;
render_mode ambient_light_disabled, diffuse_lambert, specular_disabled;

// Ported from Thronefall FlatKit/Stylized Surface hard-cut cel shader
uniform vec4 base_color : source_color = vec4(0.933, 0.855, 0.639, 1.0);
uniform vec4 dim_color : source_color = vec4(0.651, 0.376, 0.263, 1.0);
uniform vec4 extra_color : source_color = vec4(0.08, 0.12, 0.22, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.10, 0.16, 0.28, 1.0);

uniform float self_shading_size : hint_range(0.05, 0.96) = 0.80;
uniform float self_shading_extra : hint_range(0.02, 0.90) = 0.35;
uniform bool use_extra_band = false;
uniform bool use_flat_normals = true;
uniform bool receive_shadows = true;

// Optional Thronefall ground micro-grain (GroundNoise + Normal_Noise_Ground_A)
uniform bool use_ground_noise = false;
uniform sampler2D ground_noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_norm_tex : filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.09;

// Dynamic runtime states (Day/Night, Hit Flash, Gaze Illumination)
uniform float night_factor : hint_range(0.0, 1.0) = 0.0;
uniform vec4 night_lit_tint : source_color = vec4(0.68, 0.77, 0.92, 1.0);
uniform vec4 night_dim_tint : source_color = vec4(0.42, 0.50, 0.72, 1.0);
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform int hit_flash_mode = 0; // 0 = DmgFlash (white/black), 1 = PlayerDmgFlash (white/gold #fff900)
uniform float gaze_boost : hint_range(0.0, 1.0) = 0.0;
uniform float emissive_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_smooth_world_n;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_smooth_world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 smooth_wn = normalize(v_smooth_world_n);
	vec3 wn = smooth_wn;
	if (use_flat_normals) {
		vec3 flat_n = cross(dFdx(v_world_pos), dFdy(v_world_pos));
		float fl = length(flat_n);
		if (fl > 1e-6) {
			flat_n /= fl;
			// Platform-independent orientation guard (Metal/Vulkan/OpenGL dFdy sign safe)
			if (dot(flat_n, smooth_wn) < 0.0) {
				flat_n = -flat_n;
			}
			wn = flat_n;
		}
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float e_hi = clamp(self_shading_size, 0.05, 0.96);
	float e_lo = clamp(min(self_shading_extra, e_hi - 0.05), 0.02, 0.90);

	float s_lit = smoothstep(e_hi - 0.012, e_hi + 0.012, ndl);
	float s_mid = use_extra_band ? smoothstep(e_lo - 0.012, e_lo + 0.012, ndl) : 1.0;

	vec3 lit_col = base_color.rgb;
	vec3 dim_col = dim_color.rgb;
	vec3 ext_col = extra_color.rgb;

	if (use_ground_noise) {
		float gn = texture(ground_noise_tex, v_world_pos.xz * noise_scale).r;
		vec3 gnm = texture(ground_norm_tex, v_world_pos.xz * (noise_scale * 0.85)).xyz * 2.0 - 1.0;
		float micro = (gn - 0.5) * 0.08 + gnm.x * 0.025;
		lit_col = clamp(lit_col * (1.0 + micro), vec3(0.0), vec3(1.0));
		dim_col = clamp(dim_col * (1.0 + micro * 0.8), vec3(0.0), vec3(1.0));
	}

	vec3 col = mix(ext_col, dim_col, s_mid);
	col = mix(col, lit_col, s_lit);

	// Hard cast shadow matching Thronefall shadow cutoff
	if (receive_shadows) {
		float in_shadow = 1.0 - smoothstep(0.35, 0.60, ATTENUATION);
		vec3 sh_col = mix(dim_col * 0.82, shadow_tint.rgb, 0.35);
		col = mix(col, sh_col, in_shadow * (1.0 - emissive_strength));
	}

	// Night atmosphere shift while keeping crisp silhouette readability
	vec3 night_mul = mix(night_dim_tint.rgb, night_lit_tint.rgb, s_lit);
	col = mix(col, col * night_mul, night_factor * (1.0 - emissive_strength * 0.8));

	// Subtle illumination when under active gaze
	col = mix(col, min(col * 1.16 + vec3(0.04, 0.035, 0.015), vec3(1.0)), gaze_boost * 0.55);

	// Unlit emissive override (for Fire/Crown/VFX 2-band particles)
	col = mix(col, lit_col, emissive_strength);

	// Thronefall MaterialFlasherFX dual-mode flash:
	// mode 0 = DmgFlash (#ffffff lit / #020202 dim); mode 1 = PlayerDmgFlash (#ffffff lit / #fff900 dim)
	vec3 flash_dim = (hit_flash_mode == 1) ? vec3(1.0, 0.94, 0.0) : vec3(0.008, 0.010, 0.014);
	vec3 flash_col = mix(flash_dim, vec3(1.0, 0.995, 0.96), s_lit);
	col = mix(col, flash_col, hit_flash);

	DIFFUSE_LIGHT += col;
}
