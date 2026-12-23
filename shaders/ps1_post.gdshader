shader_type canvas_item;
// Post-process for the low-res world view (applied to the SubViewportContainer).
// PS1-style colour reduction with ordered dithering, plus a head-camera look:
// vignette, film grain, slight colour split at the edges.

uniform float color_levels = 32.0;     // per channel; PS1 used 5 bits = 32
uniform float dither_strength = 1.0;
uniform float vignette = 0.45;
uniform float grain = 0.05;
uniform float chroma_split = 0.0025;   // UV units at the screen edge
uniform vec3 tint = vec3(1.0);         // per-world colour grade
uniform float signal_loss = 0.0;       // 0..1, set by gameplay when something is close

const float BAYER[16] = float[](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec2 px = UV / TEXTURE_PIXEL_SIZE;

	// Signal loss: horizontal line tearing.
	if (signal_loss > 0.0) {
		float line = floor(px.y / 3.0);
		float tear = step(1.0 - signal_loss * 0.35, hash(vec2(line, floor(TIME * 24.0))));
		uv.x += tear * (hash(vec2(line, TIME)) - 0.5) * 0.08 * signal_loss;
	}

	vec2 from_center = uv - 0.5;
	float edge = dot(from_center, from_center);
	vec2 split = from_center * chroma_split * edge * 8.0;
	vec3 col;
	col.r = texture(TEXTURE, uv + split).r;
	col.g = texture(TEXTURE, uv).g;
	col.b = texture(TEXTURE, uv - split).b;
	col *= tint;

	// Grain (in low-res pixel space so it stays chunky).
	float g = hash(floor(px) + fract(TIME) * 100.0) - 0.5;
	col += g * grain * (1.0 + signal_loss * 4.0);

	// Ordered dither + quantize.
	ivec2 ip = ivec2(mod(floor(px), 4.0));
	float threshold = (BAYER[ip.y * 4 + ip.x] / 16.0 - 0.5) * dither_strength;
	col = floor(col * (color_levels - 1.0) + 0.5 + threshold) / (color_levels - 1.0);

	// Vignette.
	col *= 1.0 - vignette * smoothstep(0.08, 0.55, edge * 1.6);

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
