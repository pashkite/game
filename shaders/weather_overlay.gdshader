shader_type canvas_item;

uniform int weather_mode = 0; // 0=clear, 1=rain, 2=snow, 3=ember_wind
uniform float intensity : hint_range(0.0, 1.0) = 0.45;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	if (weather_mode == 0 || intensity <= 0.01) {
		COLOR = vec4(0.0);
	} else {
		vec2 uv = UV;
		float alpha = 0.0;
		vec3 col = vec3(0.85, 0.90, 1.0);
		if (weather_mode == 1) {
			vec2 g = vec2(uv.x * 42.0 + uv.y * 6.0, uv.y * 12.0 - TIME * 4.5);
			vec2 cell = floor(g);
			vec2 f = fract(g);
			float r = hash12(cell);
			if (r > 0.86) {
				alpha = smoothstep(0.12, 0.0, abs(f.x - 0.5)) * (1.0 - f.y) * 0.42 * intensity;
			}
			col = vec3(0.70, 0.82, 0.98);
		} else if (weather_mode == 2) {
			vec2 g = vec2(uv.x * 26.0 + sin(TIME + uv.y * 4.0) * 0.4, uv.y * 26.0 - TIME * 1.2);
			vec2 cell = floor(g);
			vec2 f = fract(g) - 0.5;
			if (hash12(cell) > 0.88) {
				alpha = smoothstep(0.22, 0.05, length(f)) * 0.60 * intensity;
			}
			col = vec3(0.95, 0.97, 1.0);
		} else {
			vec2 g = vec2(uv.x * 22.0 - TIME * 1.4, uv.y * 22.0 + TIME * 1.6);
			vec2 cell = floor(g);
			vec2 f = fract(g) - 0.5;
			if (hash12(cell) > 0.90) {
				alpha = smoothstep(0.20, 0.04, length(f)) * 0.72 * intensity;
			}
			col = vec3(0.95, 0.58, 0.20);
		}
		COLOR = vec4(col, alpha);
	}
}
