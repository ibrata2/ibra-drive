shader_type spatial;
// أسفلت الطريق الدولي + الخطوط مرسومة بالشيدر: UV.x = البعد الجانبي d بالمتر، UV.y = المسافة s
#include "res://truck/shaders/noise.gdshaderinc"

uniform float median = 1.4;
uniform float lane_w = 3.6;
uniform float lanes = 3.0;
uniform float shoulder = 2.6;
uniform float wet = 0.0;
uniform float ramp_mode = 0.0;      // 1 = شارع مخرج (خطوط مختلفة)
uniform float ramp_w = 8.4;
// إنارة الشارع بالليل: أعمدة على الجزرة كل 50 م بذراعين
uniform float night = 0.0;
uniform float lamp_spacing = 50.0;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.82, 0.55);
uniform float dash_off = 0.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float line(float x, float c, float w) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.03, abs(x - c));
}

void fragment() {
	float d = UV.x;
	float s = UV.y;
	float ad = abs(d);
	// أسفلت: حبيبات + بقع + آثار تايرات أغمق بنص كل مسار
	float n = vnoise(wpos.xz * 3.1) * 0.5 + vnoise(wpos.xz * 0.35) * 0.5;
	float grain = vnoise(wpos.xz * 22.0);
	vec3 asph = vec3(0.235, 0.228, 0.22) * (0.8 + n * 0.32 + grain * 0.14);
	float edge = median + lane_w * lanes;
	float paint = 0.0;
	vec3 pcol = vec3(0.92);
	if (ramp_mode < 0.5) {
		float lane_u = (ad - median) / lane_w;
		if (ad > median && ad < edge) {
			float in_lane = fract(lane_u);
			float tyre = exp(-pow((in_lane - 0.28) * 9.0, 2.0)) + exp(-pow((in_lane - 0.72) * 9.0, 2.0));
			asph *= 1.0 - tyre * 0.18;
		}
		// خط أصفر متصل يم الجزرة
		float y = line(ad, median, 0.15);
		paint = max(paint, y);
		pcol = mix(pcol, vec3(0.95, 0.72, 0.1), y);
		// خطوط متقطعة بين المسارات
		float dash = step(fract((s + dash_off) / 12.0), 0.33);
		for (int i = 1; i < 4; i++) {
			if (float(i) < lanes) {
				paint = max(paint, line(ad, median + lane_w * float(i), 0.15) * dash);
			}
		}
		// خط أبيض متصل بحافة الطريق
		paint = max(paint, line(ad, edge, 0.2));
		// الكتف أفتح وأخشن
		if (ad > edge + 0.1) {
			asph = mix(asph, vec3(0.2, 0.19, 0.17) * (0.85 + n * 0.3), 0.7);
		}
	} else {
		float hw = ramp_w * 0.5;
		paint = max(line(d, -hw + 0.25, 0.15), line(d, hw - 0.25, 0.15));
		// خط متقطع بين مساري المخرج
		paint = max(paint, line(d, 0.0, 0.13) * step(fract(s / 9.0), 0.4));
		// أسهم اتجاه على شارع النزول
		float a = fract(s / 40.0);
		if (a > 0.45 && a < 0.55 && abs(d) < 0.6) {
			float ay = (a - 0.45) / 0.1;
			paint = max(paint, step(abs(d), 0.18 + (1.0 - ay) * 0.4 * step(0.6, ay)));
		}
	}
	paint *= 0.75 + vnoise(wpos.xz * 9.0) * 0.25;
	vec3 c = mix(asph, pcol, paint);
	float wetv = wet * (0.6 + vnoise(wpos.xz * 0.6) * 0.4);
	c *= 1.0 - wetv * 0.35;
	ALBEDO = c;
	if (night > 0.01 && ramp_mode < 0.5) {
		float ds = fract(s / lamp_spacing + 0.5) - 0.5;
		ds *= lamp_spacing;
		float dd = ad - 6.0;
		float pool = exp(-ds * ds / (2.0 * 11.0 * 11.0)) * exp(-dd * dd / (2.0 * 6.5 * 6.5));
		EMISSION = c * lamp_color * pool * night * 5.0 + lamp_color * pool * night * 0.02;
	}
	ROUGHNESS = mix(mix(0.86, 0.55, paint), 0.12, wetv);
	SPECULAR = mix(0.4, 0.7, wetv);
}
