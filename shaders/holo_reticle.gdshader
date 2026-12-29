shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// True collimator parallax-free holographic weapon sight shader!
// Projects the reticle at optical infinity along the sight's forward axis so in VR
// the player must align their eye with the optic housing to see the centered reticle.
uniform vec4 reticle_color : source_color = vec4(1.0, 0.36, 0.12, 0.95);
uniform float reticle_scale : hint_range(1.0, 20.0) = 6.5;
uniform int reticle_style = 0; // 0: EOTech ring+dot, 1: Shotgun wide circle, 2: Precision reflex dot+chevrons

varying vec3 v_local_pos;
varying vec3 v_local_eye;

void vertex() {
	v_local_pos = VERTEX;
	v_local_eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	// View ray in local lens coordinates (lens lies on XY plane at Z=0, weapon points along -Z)
	vec3 view_dir = normalize(v_local_pos - v_local_eye);
	// Project infinity ray onto collimated plane
	vec2 uv = (view_dir.xy / max(0.08, abs(view_dir.z))) * reticle_scale;
	float r = length(uv);
	float alpha = 0.0;

	// Window frame boundary mask so reticle clips naturally inside the glass housing
	vec2 win = abs(v_local_pos.xy) * 62.0;
	float window_mask = smoothstep(1.0, 0.86, max(win.x, win.y));

	if (reticle_style == 0) {
		// EOTech Circle + Center MOA Dot + 4 Cardinal Ticks
		float dot_c = smoothstep(0.055, 0.02, r);
		float ring = smoothstep(0.045, 0.012, abs(r - 0.42));
		float tick_mask = (abs(uv.x) < 0.028 || abs(uv.y) < 0.028) && (r > 0.34 && r < 0.54) ? 1.0 : 0.0;
		alpha = clamp(dot_c + ring * 0.85 + tick_mask * 0.9, 0.0, 1.0);
	} else if (reticle_style == 1) {
		// Shotgun Breacher Wide Spread Ring + 4 Segmented Arcs
		float dot_c = smoothstep(0.065, 0.025, r);
		float ring = smoothstep(0.05, 0.015, abs(r - 0.62));
		float diag_cut = step(0.14, abs(uv.x)) * step(0.14, abs(uv.y));
		alpha = clamp(dot_c * 0.85 + ring * diag_cut, 0.0, 1.0);
	} else {
		// SMG / Pistol Crisp Reflex Dot + Horizontal Stabilizer Bars
		float dot_c = smoothstep(0.065, 0.02, r);
		float hbar = (abs(uv.y) < 0.022 && abs(uv.x) > 0.22 && abs(uv.x) < 0.42) ? 0.75 : 0.0;
		alpha = clamp(dot_c + hbar, 0.0, 1.0);
	}

	ALBEDO = reticle_color.rgb * (alpha * window_mask * 1.6);
	ALPHA = alpha * window_mask * reticle_color.a;
}
