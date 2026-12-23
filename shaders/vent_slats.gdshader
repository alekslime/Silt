shader_type canvas_item;
// Looking out of a locker through its vents: black, with a few horizontal
// slits in the middle of the view.

uniform float slats = 6.0;
uniform float slit_open = 0.55;     // fraction of each slat band that is open
uniform vec2 vent_min = vec2(0.18, 0.27);
uniform vec2 vent_max = vec2(0.82, 0.71);
uniform float softness = 0.01;

void fragment() {
	vec2 uv = UV;
	vec2 inside = smoothstep(vent_min, vent_min + softness, uv) * (1.0 - smoothstep(vent_max - softness, vent_max, uv));
	float band = fract((uv.y - vent_min.y) / (vent_max.y - vent_min.y) * slats);
	float slit = smoothstep(0.5 - slit_open * 0.5 - 0.03, 0.5 - slit_open * 0.5, band)
			* (1.0 - smoothstep(0.5 + slit_open * 0.5, 0.5 + slit_open * 0.5 + 0.03, band));
	float open = inside.x * inside.y * slit;
	COLOR = vec4(0.0, 0.0, 0.0, 1.0 - open * 0.97);
}
