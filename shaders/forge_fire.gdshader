shader_type canvas_item;

uniform float speed : hint_range(0.2, 6.0) = 2.6;
uniform float intensity : hint_range(0.0, 2.0) = 1.0;
uniform vec4 core_color : source_color = vec4(1.0, 0.96, 0.80, 1.0);
uniform vec4 mid_color : source_color = vec4(0.95, 0.71, 0.29, 1.0);
uniform vec4 outer_color : source_color = vec4(0.91, 0.48, 0.17, 0.92);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * speed;
	float n1 = noise2(vec2(uv.x * 5.0, uv.y * 5.0 + t));
	float n2 = noise2(vec2(uv.x * 10.0 - 0.5, uv.y * 9.0 + t * 1.45));
	float flame_noise = (n1 * 0.65 + n2 * 0.35);
	float shape = (1.0 - uv.y) * 1.15 - abs(uv.x - 0.5) * 1.65 + (flame_noise - 0.42) * 0.62 * intensity;
	float mask = smoothstep(0.18, 0.55, shape);
	vec4 col = mix(outer_color, mid_color, smoothstep(0.32, 0.68, shape));
	col = mix(col, core_color, smoothstep(0.62, 0.88, shape));
	COLOR = vec4(col.rgb, col.a * mask * COLOR.a);
}
