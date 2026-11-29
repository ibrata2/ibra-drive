shader_type spatial;
#include "res://shaders/noise.gdshaderinc"

uniform float night = 0.0;
uniform float wet = 0.0;
uniform sampler2D plaster_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D plaster_n : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float seed = hash12(origin.xz * 0.37);
	vec3 base = mix(vec3(0.78, 0.72, 0.62), vec3(0.55, 0.58, 0.62), seed);
	base = mix(base, vec3(0.86, 0.82, 0.74), step(0.7, hash12(origin.xz * 1.7)));
	if (wnorm.y > 0.5) {
		ALBEDO = pow(base * 0.55, vec3(2.2));
		ROUGHNESS = 0.9;
	} else {
		float u = abs(wnorm.x) > 0.5 ? wpos.z : wpos.x;
		float y = wpos.y - origin.y;
		vec2 cell = vec2(u / 2.6, y / 3.2);
		vec2 f = fract(cell);
		float win = step(0.22, f.x) * step(f.x, 0.78) * step(0.25, f.y) * step(f.y, 0.8) * step(1.0, y);
		float lit = step(0.55, hash12(floor(cell) + origin.xz)) * night;
		vec3 glass = mix(vec3(0.12, 0.16, 0.2), vec3(0.3, 0.38, 0.45), hash12(floor(cell)));
		vec2 puv = vec2(u, wpos.y) * 0.22;
		float pd = texture(plaster_tex, puv).r * 1.12;
		// أوساخ تنزل من الشبابيك وقرب الأرض
		float grime = (1.0 - smoothstep(0.0, 2.5, y)) * 0.18 + smoothstep(0.75, 0.25, f.y) * step(0.22, f.x) * step(f.x, 0.78) * 0.05;
		vec3 wall = base * pd * (0.92 + 0.08 * vnoise(wpos.xz)) * (1.0 - grime);
		ALBEDO = pow(mix(wall, glass, win), vec3(2.2));
		NORMAL_MAP = mix(texture(plaster_n, puv).rgb, vec3(0.5, 0.5, 1.0), win);
		NORMAL_MAP_DEPTH = 0.8;
		ROUGHNESS = mix(0.88 - pd * 0.06, 0.12, win);
		METALLIC = win * 0.4;
		EMISSION = vec3(1.0, 0.78, 0.45) * win * lit * 1.6;
	}
	ALBEDO *= mix(1.0, 0.8, wet);
}
