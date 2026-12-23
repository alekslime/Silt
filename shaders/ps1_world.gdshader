shader_type spatial;
// PS1-style world material for gray-box geometry.
// - Snaps vertices to a coarse screen grid (the PS1 "wobble").
// - Generates a pixelated, blotchy concrete texture from world position,
//   so gray-box levels look gritty without any texture assets.
// Swap in a real texture later via `albedo_texture` + `use_texture`.

render_mode diffuse_lambert, specular_disabled;

uniform vec4 albedo : source_color = vec4(0.45, 0.46, 0.5, 1.0);
uniform sampler2D albedo_texture : source_color, filter_nearest, repeat_enable;
uniform bool use_texture = false;
uniform float texel_density = 8.0;   // pixels per metre of the fake texture
uniform float noise_amount = 0.22;
uniform float stain_amount = 0.35;
uniform float snap_resolution = 120.0; // vertical grid cells; lower = more wobble

varying vec3 world_pos;
varying vec3 world_normal;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = vec2(snap_resolution * (VIEWPORT_SIZE.x / VIEWPORT_SIZE.y), snap_resolution);
	clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = clip;
}

void fragment() {
	vec3 n = abs(world_normal);
	vec2 uv = n.y > 0.5 ? world_pos.xz : (n.x > n.z ? world_pos.zy : world_pos.xy);
	vec2 px = floor(uv * texel_density) / texel_density; // pixelate
	vec3 base = albedo.rgb;
	if (use_texture) {
		base *= texture(albedo_texture, uv).rgb;
	}
	float grain = hash(floor(uv * texel_density));
	float blotch = value_noise(px * 0.6);
	float stain = smoothstep(0.55, 0.9, value_noise(px * 0.15 + 7.0));
	float shade = 1.0 - noise_amount + noise_amount * (grain * 0.5 + blotch * 0.5) * 2.0;
	shade *= 1.0 - stain * stain_amount;
	// Floors get darker near walls-ish variation from a second octave.
	ALBEDO = base * shade;
	ROUGHNESS = 1.0;
}
