shader_type canvas_item;

// Full-screen overlay: vignette, hit flashes, low-health pulse, Storm Mantle
// aura, cinematic dim and fade-to-dark. Everything is plain alpha compositing
// so it works the same on every renderer.

uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 0.0);
uniform float dim = 0.0;
uniform float fade = 0.0;
uniform float low_hp = 0.0;
uniform float aura = 0.0;
uniform vec3 aura_color : source_color = vec3(0.35, 0.78, 1.0);

vec4 over(vec4 dst, vec4 src) {
	float a = src.a + dst.a * (1.0 - src.a);
	vec3 c = (src.rgb * src.a + dst.rgb * dst.a * (1.0 - src.a)) / max(a, 0.0001);
	return vec4(c, a);
}

void fragment() {
	vec2 uv = UV - vec2(0.5);
	float d = length(uv * vec2(1.0, 0.85));
	float edge = smoothstep(0.36, 0.86, d);
	vec4 col = vec4(0.03, 0.0, 0.06, edge * 0.5);
	float pulse = 0.55 + 0.45 * sin(TIME * 6.0);
	col = over(col, vec4(0.8, 0.03, 0.03, low_hp * pulse * smoothstep(0.22, 0.8, d) * 0.7));
	col = over(col, vec4(aura_color, aura * smoothstep(0.28, 0.85, d) * 0.38));
	col = over(col, vec4(flash_color.rgb, flash_color.a));
	col = over(col, vec4(0.0, 0.0, 0.02, dim));
	col = over(col, vec4(0.03, 0.015, 0.05, fade));
	COLOR = col;
}
