shader_type spatial;
// أرض العراق: مزارع، بساتين، أرض جرداء ورمل — اللون من المجسم (COLOR) + تفاصيل إجرائية
#include "res://truck/shaders/noise.gdshaderinc"

uniform float wet = 0.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float n = vnoise(wpos.xz * 0.08) * 0.5 + vnoise(wpos.xz * 0.6) * 0.3 + vnoise(wpos.xz * 4.0) * 0.2;
	c *= 0.82 + n * 0.32;
	// خطوط زراعة بالمزارع (COLOR.a = نسبة المزرعة)
	float rows = 0.5 + 0.5 * sin(dot(wpos.xz, vec2(0.7, 0.71)) * 2.4);
	c *= mix(1.0, 0.86 + rows * 0.2, COLOR.a);
	// حصى ناعم
	c *= 0.94 + step(0.82, vnoise(wpos.xz * 9.0)) * 0.12;
	c *= 1.0 - wet * 0.3;
	ALBEDO = c;
	ROUGHNESS = mix(0.95, 0.5, wet);
	SPECULAR = 0.25;
}
