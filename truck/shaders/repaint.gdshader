shader_type spatial;
// صبغ تصميم GLB: يبدّل الأجزاء الحمرة بلون الصبغ اللي اشتريته (ويحافظ على الظل والتفاصيل)
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool has_normal = false;
uniform bool has_orm = false;
uniform vec3 paint : source_color = vec3(0.6, 0.1, 0.06);
uniform float paint_metal = 0.3;
uniform float base_rough = 0.5;
uniform float base_metal = 0.0;

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec3 h = rgb2hsv(c);
	float hd = min(h.x, 1.0 - h.x);
	float mask = smoothstep(0.09, 0.03, hd) * smoothstep(0.3, 0.5, h.y) * smoothstep(0.06, 0.15, h.z);
	vec3 painted = paint * clamp(h.z / 0.62, 0.25, 1.6);
	ALBEDO = mix(c, painted, mask);
	float r = base_rough;
	float m = base_metal;
	if (has_orm) {
		vec3 o = texture(orm_tex, UV).rgb;
		r = o.g;
		m = o.b;
	}
	ROUGHNESS = mix(r, mix(r, 0.18, paint_metal), mask);
	METALLIC = mix(m, paint_metal, mask);
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
	}
}
