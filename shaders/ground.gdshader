shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/noise.gdshaderinc"

uniform float wetness = 0.0;
uniform float snow_cover = 0.0;
uniform float ripples = 0.0;
uniform vec3 snow_color : source_color = vec3(0.94, 0.96, 1.0);
// تفاصيل PBR قابلة للتكرار بدون فواصل (textures/*.png) — game-textures
uniform sampler2D detail_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform sampler2D detail_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float detail_strength = 1.0;
// 1 = حاسبة (تفاصيل أكثر: ضوضاء ملتوية + إزاحة بارالاكس)، 0 = موبايل
uniform float hq = 1.0;
uniform int pom_steps = 0;
uniform float pom_depth = 0.05;
// محاكاة الرمل/الثلج: خريطة إزاحة حول السيارة تنحفر بيها التايرات (0.5 = أرض مستوية)
uniform sampler2D trail_tex : filter_linear, repeat_disable, hint_default_white;
uniform vec2 trail_origin = vec2(0.0);
uniform float trail_size = 64.0;
uniform float trail_texel = 0.002;
uniform float trail_on = 0.0;
uniform vec3 trail_tint : source_color = vec3(0.78, 0.72, 0.66);

varying vec3 wpos;
varying vec3 wnorm;

float trail_h(vec2 uv) {
	return texture(trail_tex, uv).r - 0.5;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// مماس ثابت على محور X لأن الخامات ملفوفة بإحداثيات العالم (xz) — حتى خريطة النورمال تشتغل حتى لو المجسم ما بيه مماسات
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(TANGENT, NORMAL));
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(2.2));
	// 01 Procedural Noise: ثلاث طبقات ضوضاء + بقع كبيرة ملتوية (domain warp) حتى الأرض ما تبين مكررة
	float n = vnoise(wpos.xz * 0.35) * 0.45 + vnoise(wpos.xz * 2.2) * 0.35 + vnoise(wpos.xz * 9.0) * 0.2;
	c *= 0.86 + n * 0.28;
	vec2 warp = vec2(0.0);
	if (hq > 0.5) {
		warp = vec2(vnoise(wpos.xz * 0.011 + 3.1), vnoise(wpos.xz * 0.011 + 7.7));
	}
	float macro = fbm(wpos.xz * 0.018 + warp * 2.4);
	c *= mix(vec3(0.84, 0.82, 0.8), vec3(1.1, 1.06, 1.0), macro);
	// المنحدرات: لون أغمق وطبقات صخرية أفقية
	float steep = 1.0 - smoothstep(0.62, 0.88, wnorm.y);
	c *= mix(vec3(1.0), vec3(0.78, 0.72, 0.66) * (1.0 + 0.09 * sin(wpos.y * 2.6 + n * 4.0)), steep * 0.7);

	// 02 Displacement Map: إزاحة بارالاكس من خريطة الارتفاع (الحاسبة) — الحبيبات والحصى تبين بارزة
	vec2 uv = wpos.xz * 0.21;
	float cam_d = length(CAMERA_POSITION_WORLD - wpos);
	if (pom_steps > 0 && cam_d < 30.0) {
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float fade = 1.0 - smoothstep(18.0, 30.0, cam_d);
		vec2 delta = -vw.xz / max(vw.y, 0.25) * pom_depth * 0.21 * fade / float(pom_steps);
		float layer = 1.0;
		float step_d = 1.0 / float(pom_steps);
		vec2 cur = uv;
		float hgt = texture(detail_tex, cur).r;
		for (int i = 0; i < 16; i++) {
			if (i >= pom_steps || hgt >= layer) {
				break;
			}
			cur += delta;
			layer -= step_d;
			hgt = texture(detail_tex, cur).r;
		}
		uv = cur;
	}
	// تفصيل الخامة بمقياسين حتى ما يبين التكرار
	float d1 = texture(detail_tex, uv).r;
	float d2 = texture(detail_tex, wpos.xz * 0.043 + vec2(0.37, 0.71)).r;
	c *= mix(1.0, (d1 * 0.6 + d2 * 0.4) * 1.18, detail_strength);

	// 03 Normal Map: خريطتين نورمال بمقياسين + نورمال تموجات الرمل الحقيقية بدل ما تكون لون بس
	vec3 nm1 = texture(detail_n, uv).rgb * 2.0 - 1.0;
	vec3 nm2 = texture(detail_n, wpos.xz * 0.057 + vec2(0.13, 0.52)).rgb * 2.0 - 1.0;
	vec3 nm = normalize(vec3(nm1.xy + nm2.xy * 0.6, nm1.z));
	float rip_ph = wpos.x * 1.7 + wpos.z * 0.6 + vnoise(wpos.xz * 0.15) * 9.0;
	float rip = sin(rip_ph);
	c *= 1.0 + rip * 0.035 * ripples;
	vec3 wn_off = vec3(1.7, 0.0, 0.6) * cos(rip_ph) * 0.06 * ripples * (1.0 - steep);

	// 11 Sand Simulation: حفر التايرات بالرمل والثلج (خريطة الإزاحة الحية)
	float rut = 0.0;
	if (trail_on > 0.0) {
		vec2 tuv = (wpos.xz - trail_origin) / trail_size + 0.5;
		if (tuv.x > 0.01 && tuv.x < 0.99 && tuv.y > 0.01 && tuv.y < 0.99) {
			float edge = smoothstep(0.0, 0.08, min(min(tuv.x, tuv.y), min(1.0 - tuv.x, 1.0 - tuv.y)));
			float th = trail_h(tuv) * edge;
			float hx = trail_h(tuv + vec2(trail_texel, 0.0)) - trail_h(tuv - vec2(trail_texel, 0.0));
			float hz = trail_h(tuv + vec2(0.0, trail_texel)) - trail_h(tuv - vec2(0.0, trail_texel));
			wn_off += vec3(-hx, 0.0, -hz) * 10.0 * trail_on * edge;
			rut = clamp(-th * 4.5, 0.0, 1.0) * clamp(trail_on * 1.4, 0.0, 1.0);
			c *= 1.0 + clamp(th, 0.0, 0.5) * 0.6 * trail_on;
		}
	}
	if (length(wn_off) > 0.0) {
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(wn_off, 0.0)).xyz);
	}

	// ثلج يتراكم على الأسطح المستوية
	float flatness = smoothstep(0.55, 0.9, wnorm.y);
	float s = clamp(flatness * snow_cover * 1.4 - (1.0 - n) * 0.35, 0.0, 1.0);
	c = mix(c, snow_color * (0.92 + n * 0.1), s);
	// الأخدود: الرمل المضغوط أغمق، والثلج المحفور يطلع ظله أزرق
	c *= mix(vec3(1.0), mix(trail_tint * 0.82, vec3(0.55, 0.64, 0.82), s), rut);

	// 04 Roughness Map: الخشونة من الخامة نفسها + برك ماي لماعة بالمطر
	float wet = wetness * (1.0 - s);
	float puddle = 0.0;
	if (wetness > 0.35) {
		puddle = smoothstep(0.56, 0.66, fbm(wpos.xz * 0.07 + 11.0)) * flatness * smoothstep(0.35, 0.8, wetness) * (1.0 - s);
	}
	c *= mix(1.0, 0.62, wet);
	c *= mix(1.0, 0.55, puddle);
	ALBEDO = c;
	NORMAL_MAP = mix(nm * 0.5 + 0.5, vec3(0.5, 0.5, 1.0), puddle);
	NORMAL_MAP_DEPTH = 0.75 * detail_strength * (1.0 - s * 0.7);
	float rough = mix(0.97 - d1 * 0.16 - macro * 0.05, 0.86, s * 0.6);
	rough = mix(rough, 0.32, wet);
	ROUGHNESS = mix(rough, 0.04, puddle);
	SPECULAR = mix(mix(0.25, 0.6, wet), 0.7, puddle);
}
