shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;

// VR Comfort Vignette + Damage/Shield Feedback Peripheral Overlay attached to XRCamera3D
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.0;
uniform float damage_flash : hint_range(0.0, 1.0) = 0.0;
uniform float shield_flash : hint_range(0.0, 1.0) = 0.0;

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

	// Peripheral damage / shield impact pulse
	float edge_pulse = smoothstep(0.48, 1.18, dist);
	float dmg_a = edge_pulse * damage_flash * 0.72;
	float shd_a = edge_pulse * shield_flash * 0.55;

	vec3 col = vec3(0.02, 0.025, 0.035) * vig;
	col = mix(col, vec3(0.95, 0.12, 0.10), clamp(dmg_a, 0.0, 1.0));
	col = mix(col, vec3(0.15, 0.78, 1.0), clamp(shd_a, 0.0, 1.0));

	float final_alpha = clamp(max(vig * 0.94, max(dmg_a, shd_a)), 0.0, 0.95);
	ALBEDO = col;
	ALPHA = final_alpha;
}
