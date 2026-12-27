shader_type spatial;
// صبغ قاطرة بدون تكستشر حسب المنطقة: الكابينة بلون الصبغ، الشاصي والصدام غامق، الشبابيك زجاج
uniform vec3 paint : source_color = vec3(0.6, 0.1, 0.06);
uniform vec3 box_min = vec3(-1.0, 0.0, -3.0);
uniform vec3 box_size = vec3(2.0, 3.0, 6.0);
uniform bool front_pos_z = true;
varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 q = (lp - box_min) / box_size;
	float h = q.y;
	float fz = front_pos_z ? 1.0 - q.z : q.z;   // 0 = الواجهة
	vec3 n = normalize(ln);
	vec3 col = paint;
	float rough = 0.32;
	float metal = 0.45;
	bool cab = fz < 0.42;
	if (!cab || h < 0.27) {
		col = vec3(0.07, 0.07, 0.08);
		rough = 0.55;
		metal = 0.6;
	}
	bool wind = cab && h > 0.56 && h < 0.86 && fz < 0.07 && abs(n.z) > 0.45;
	bool side = cab && h > 0.58 && h < 0.85 && fz > 0.03 && fz < 0.2 && abs(n.x) > 0.65;
	if (wind || side) {
		col = vec3(0.03, 0.05, 0.07);
		rough = 0.05;
		metal = 0.2;
	}
	// خط كروم تحت الشبابيك
	if (cab && abs(h - 0.53) < 0.012) {
		col = vec3(0.85);
		metal = 1.0;
		rough = 0.15;
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
}
