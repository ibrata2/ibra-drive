shader_type spatial;
render_mode unshaded;
// الإضاءة الاستعراضية (LED): أنماط ثابت / متسلسل / نبضات / أمواج / قوس قزح
uniform int pattern = 1;
uniform float on = 1.0;
uniform vec3 base_color : source_color = vec3(0.2, 0.6, 1.0);
uniform float speed = 1.0;
uniform float energy = 3.0;
instance uniform float idx = 0.0;

vec3 hsv(float h) {
	vec3 k = vec3(1.0, 2.0 / 3.0, 1.0 / 3.0);
	return clamp(abs(fract(vec3(h) + k) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
}

void fragment() {
	float t = TIME * speed;
	float k = 1.0;
	vec3 c = base_color;
	if (pattern == 1) {
		k = step(0.5, fract(idx * 0.25 - t * 1.5));
	} else if (pattern == 2) {
		k = 0.35 + 0.65 * (0.5 + 0.5 * sin(t * 6.0));
	} else if (pattern == 3) {
		k = 0.2 + 0.8 * (0.5 + 0.5 * sin(idx * 0.7 - t * 5.0));
	} else if (pattern == 4) {
		c = hsv(fract(idx * 0.06 - t * 0.4));
	}
	ALBEDO = c * (0.15 + k * on * energy);
}
