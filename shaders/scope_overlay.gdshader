shader_type canvas_item;
// Sniper scope lens: circular mask with soft rim, chromatic rim and vignette.

uniform float lens_radius : hint_range(0.05, 0.6) = 0.30;
uniform float softness : hint_range(0.001, 0.08) = 0.012;
uniform vec4 rim_color : source_color = vec4(0.55, 1.0, 0.78, 1.0);
uniform float rim_strength : hint_range(0.0, 2.0) = 0.85;
uniform float vignette : hint_range(0.0, 1.0) = 0.85;
uniform float aberration : hint_range(0.0, 0.02) = 0.004;
uniform float aspect : hint_range(0.5, 3.0) = 1.777;

void fragment() {
	vec2 uv = UV - vec2(0.5);
	uv.x *= aspect;
	float d = length(uv);
	float edge = lens_radius;

	// Outside the lens: fully opaque black (blocking the world).
	float outside = smoothstep(edge - softness, edge + softness, d);

	// Inside: subtle vignette + chromatic fringe near the rim.
	float inner = smoothstep(edge, edge * 0.55, d);
	float aberr = smoothstep(edge * 0.55, edge, d) * aberration * 60.0;
	vec3 fringe = vec3(aberr * 0.6, 0.0, -aberr * 0.6);

	float rim = smoothstep(edge * 0.90, edge, d) * (1.0 - smoothstep(edge, edge + 1.0, d));
	vec3 col = vec3(0.0);
	float alpha = outside;
	vec4 final = vec4(col + fringe * rim * 0.35 + rim_color.rgb * rim * rim_strength * 0.12,
		clamp(max(alpha, rim * rim_strength * 0.25 + inner * vignette * 0.10), 0.0, 1.0));
	COLOR = final;
}
