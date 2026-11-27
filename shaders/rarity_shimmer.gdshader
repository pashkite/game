shader_type canvas_item;

uniform vec4 sheen_color : source_color = vec4(0.95, 0.71, 0.29, 0.45);
uniform float speed : hint_range(0.1, 3.0) = 0.85;
uniform float enabled : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	float diag = (UV.x * 0.75 + UV.y * 0.55);
	float wave = fract(TIME * speed * 0.45) * 2.2 - 0.5;
	float band = smoothstep(0.18, 0.0, abs(diag - wave)) * enabled;
	vec3 lit = mix(tex.rgb, tex.rgb + sheen_color.rgb * sheen_color.a, band * tex.a);
	COLOR = vec4(lit, tex.a);
}
