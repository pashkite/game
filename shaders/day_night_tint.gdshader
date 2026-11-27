shader_type canvas_item;

uniform float time_of_day : hint_range(0.0, 1.0) = 0.35;
uniform float strength : hint_range(0.0, 1.0) = 0.65;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 dawn = vec3(0.96, 0.78, 0.66);
	vec3 day = vec3(1.0, 1.0, 1.0);
	vec3 dusk = vec3(0.90, 0.60, 0.42);
	vec3 night = vec3(0.35, 0.43, 0.60);

	vec3 tint = day;
	if (time_of_day < 0.22) {
		tint = mix(night, dawn, time_of_day / 0.22);
	} else if (time_of_day < 0.35) {
		tint = mix(dawn, day, (time_of_day - 0.22) / 0.13);
	} else if (time_of_day < 0.70) {
		tint = day;
	} else if (time_of_day < 0.84) {
		tint = mix(day, dusk, (time_of_day - 0.70) / 0.14);
	} else {
		tint = mix(dusk, night, (time_of_day - 0.84) / 0.16);
	}
	vec3 final_rgb = mix(tex.rgb, tex.rgb * tint, strength);
	COLOR = vec4(final_rgb, tex.a) * COLOR;
}
