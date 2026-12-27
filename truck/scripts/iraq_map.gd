class_name TruckMap
extends Control
## خريطة العراق للقصة: المحافظات والطرق (المفتوحة ذهبية، الجاية تنبض، المقفولة رمادية)

const OUTLINE := [
	Vector2(0.04, 0.42), Vector2(0.3, 0.29), Vector2(0.36, 0.12), Vector2(0.47, 0.05), Vector2(0.58, 0.03),
	Vector2(0.7, 0.07), Vector2(0.77, 0.18), Vector2(0.71, 0.33), Vector2(0.74, 0.47), Vector2(0.87, 0.63),
	Vector2(0.95, 0.79), Vector2(0.9, 0.89), Vector2(0.81, 0.87), Vector2(0.66, 0.92), Vector2(0.42, 0.77),
	Vector2(0.21, 0.6), Vector2(0.05, 0.5),
]
const RIVERS := [
	[Vector2(0.4, 0.1), Vector2(0.45, 0.25), Vector2(0.5, 0.38), Vector2(0.53, 0.47), Vector2(0.62, 0.58), Vector2(0.75, 0.68), Vector2(0.84, 0.8), Vector2(0.88, 0.86)],
	[Vector2(0.3, 0.3), Vector2(0.37, 0.42), Vector2(0.47, 0.5), Vector2(0.56, 0.6), Vector2(0.64, 0.73), Vector2(0.76, 0.78), Vector2(0.84, 0.8)],
]

var t := 0.0
var selected := -1


func _process(dt: float) -> void:
	t += dt
	queue_redraw()


func _p(v: Vector2) -> Vector2:
	var s := minf(size.x, size.y * 1.05)
	var off := (size - Vector2(s, s / 1.05)) * 0.5
	return off + Vector2(v.x * s, v.y * s / 1.05)


func _draw() -> void:
	var poly := PackedVector2Array()
	for v in OUTLINE:
		poly.append(_p(v))
	draw_colored_polygon(poly, Color(0.16, 0.14, 0.1, 0.92))
	poly.append(poly[0])
	draw_polyline(poly, Color(1, 0.75, 0.3, 0.9), 3.0, true)
	for r in RIVERS:
		var pl := PackedVector2Array()
		for v in r:
			pl.append(_p(v))
		draw_polyline(pl, Color(0.25, 0.55, 0.85, 0.7), 2.5, true)
	var ch := int(TGame.data.get("chapter", 0))
	var f: Font = TGame.font
	for i in Contracts.CHAPTERS.size():
		var c: Dictionary = Contracts.CHAPTERS[i]
		var a := _p(Contracts.CITIES[c.from].pos)
		var b := _p(Contracts.CITIES[c.to].pos)
		var col := Color(1, 0.78, 0.2) if i < ch else (Color(0.3, 1, 0.5, 0.6 + 0.4 * sin(t * 5.0)) if i == ch else Color(0.45, 0.45, 0.45, 0.6))
		var w := 6.0 if i == selected else (4.0 if i <= ch else 2.0)
		draw_line(a, b, col, w, true)
	for k in Contracts.CITIES:
		var cc: Dictionary = Contracts.CITIES[k]
		var p := _p(cc.pos)
		var reached := false
		for i in mini(ch + 1, Contracts.CHAPTERS.size()):
			if Contracts.CHAPTERS[i].from == k or (i < ch and Contracts.CHAPTERS[i].to == k):
				reached = true
		draw_circle(p, 9.0 if reached else 6.0, Color(1, 0.85, 0.4) if reached else Color(0.6, 0.6, 0.6))
		draw_circle(p, 4.0, Color(0.1, 0.08, 0.05))
		var fs := 17
		var tw := f.get_string_size(cc.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(f, p + Vector2(-tw * 0.5, -14), cc.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, 0.9))
		draw_string(f, p + Vector2(-tw * 0.5, -14), cc.name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1) if reached else Color(0.7, 0.7, 0.7))
