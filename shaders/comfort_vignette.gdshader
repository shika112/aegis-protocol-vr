shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;

// VR Comfort Vignette + Directional Hit Arc + Shield/Low-HP Peripheral Overlay attached to XRCamera3D
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.0;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform float shield_flash : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp_pulse : hint_range(0.0, 1.0) = 0.0;
uniform vec2 hit_dir_uv = vec2(0.0, -1.0);
uniform float hit_dir_strength : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	// Keep quad locked directly in front of camera clip space in stereo VR & desktop
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float dist = length(centered);

	// Comfort vignette tunnel
	float inner_radius = mix(1.15, 0.42, vignette_strength);
	float vig = smoothstep(inner_radius, inner_radius + 0.36, dist) * step(0.01, vignette_strength);

	// Peripheral damage / shield / low-HP pulse
	float edge_pulse = smoothstep(0.48, 1.18, dist);
	float dmg_a = edge_pulse * max(damage_flash * 0.72, low_hp_pulse * 0.42);
	float shd_a = edge_pulse * shield_flash * 0.55;

	// Directional damage crescent arc on peripheral rim
	vec2 norm_uv = centered / max(dist, 0.001);
	vec2 dir_ref = normalize(hit_dir_uv + vec2(0.0001, 0.0));
	float align = smoothstep(0.42, 0.96, dot(norm_uv, dir_ref));
	float rim_band = smoothstep(0.52, 0.92, dist) * (1.0 - smoothstep(1.12, 1.38, dist));
	float dir_arc = align * rim_band * hit_dir_strength * 0.92;

	vec3 col = vec3(0.02, 0.025, 0.035) * vig;
	col = mix(col, vec3(0.96, 0.11, 0.09), clamp(max(dmg_a, dir_arc), 0.0, 1.0));
	col = mix(col, vec3(0.15, 0.78, 1.0), clamp(shd_a, 0.0, 1.0));

	float final_alpha = clamp(max(vig * 0.94, max(max(dmg_a, shd_a), dir_arc)), 0.0, 0.95);
	ALBEDO = col;
	ALPHA = final_alpha;
}
