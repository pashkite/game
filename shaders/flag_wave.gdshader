shader_type canvas_item;

uniform float wave_speed : hint_range(0.0, 8.0) = 3.2;
uniform float wave_amp : hint_range(0.0, 0.08) = 0.032;

void vertex() {
	float pin = clamp(UV.x, 0.0, 1.0);
	VERTEX.y += sin(TIME * wave_speed + UV.x * 7.0) * (wave_amp * 120.0) * pin;
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * COLOR;
}
