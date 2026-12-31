extends Node
## IBRA DRIVE — الحالة العامة للعبة: الحفظ، السيارات، التطويرات، الرحلة الحالية

signal scene_requested(scene_name: String, arg: Variant)
signal data_changed

const SAVE_PATH := "user://ibra_drive_save.json"
const MAX_LEVEL := 5

const RES_ORDER := ["coins", "scrap", "parts", "crystals"]
const RES_NAMES := {"coins": "فلوس", "scrap": "خردة", "parts": "قطع غيار", "crystals": "أحجار نادرة"}
const RES_COLORS := {
	"coins": Color(1.0, 0.82, 0.25),
	"scrap": Color(0.75, 0.77, 0.8),
	"parts": Color(0.35, 0.72, 1.0),
	"crystals": Color(0.82, 0.45, 1.0),
}

# speed = السرعة القصوى (متر/ثانية)، accel = قوة التسارع، grip = التماسك، offroad = الطرق الوعرة
const CARS := [
	{"id": "pickup", "name": "بيك أب الصحراء", "desc": "سيارة البداية. قوية ومتوازنة وتمشي على الرمل.",
		"price": {}, "body": "pickup", "drive": "awd", "paint": Color(0.93, 0.93, 0.9), "skin": "D01",
		"speed": 33.0, "accel": 1.0, "grip": 0.82, "offroad": 0.75, "fuel": 100.0, "mass": 1400.0},
	{"id": "buggy", "name": "باگي الرمال", "desc": "خفيفة وسريعة بالتسارع، ملكة الكثبان.",
		"price": {"coins": 700, "scrap": 60}, "body": "buggy", "drive": "rwd", "paint": Color(1.0, 0.55, 0.1), "skin": "D02",
		"speed": 36.0, "accel": 1.3, "grip": 0.74, "offroad": 0.95, "fuel": 70.0, "mass": 750.0},
	{"id": "sedan", "name": "سيدان فخمة", "desc": "سيدان فضية فخمة. مجانية ومن البداية، وتكدر تبدلها للشكل الكلاسيكي وتصبغها.",
		"price": {}, "body": "sedan", "drive": "rwd", "paint": Color(0.93, 0.92, 0.88), "skin": "A05",
		"speed": 42.0, "accel": 1.15, "grip": 0.9, "offroad": 0.7, "fuel": 95.0, "mass": 1350.0},
	{"id": "jeep", "name": "جيب الجبال", "desc": "دفع رباعي حقيقي، تصعد الجبال وتمشي بالثلج.",
		"price": {"coins": 1500, "parts": 30}, "body": "jeep", "drive": "awd", "paint": Color(0.3, 0.42, 0.25), "skin": "A01",
		"speed": 32.0, "accel": 1.05, "grip": 0.88, "offroad": 1.05, "fuel": 120.0, "mass": 1600.0},
	{"id": "rally", "name": "سيارة الرالي", "desc": "تفحيط وسرعة بكل الأرضيات.",
		"price": {"coins": 3000, "parts": 60, "crystals": 6}, "body": "rally", "drive": "awd", "paint": Color(0.85, 0.1, 0.12), "skin": "bmw_e30", "skin_only": true,
		"speed": 47.0, "accel": 1.4, "grip": 0.9, "offroad": 0.85, "fuel": 100.0, "mass": 1100.0},
	{"id": "truck", "name": "شاحنة الاستكشاف", "desc": "خزان ضخم وتجمع غنائم أكثر (+25%).",
		"price": {"coins": 4000, "parts": 90, "crystals": 12}, "body": "truck", "drive": "awd", "paint": Color(0.95, 0.75, 0.15), "skin": "D06",
		"speed": 29.0, "accel": 0.9, "grip": 0.9, "offroad": 1.0, "fuel": 220.0, "mass": 2800.0, "loot_bonus": 0.25},
	{"id": "monster", "name": "مونستر تراك", "desc": "تايرات عملاقة تعبر أي شي.",
		"price": {"coins": 7000, "parts": 120, "crystals": 25}, "body": "monster", "drive": "awd", "paint": Color(0.1, 0.75, 0.35), "skin": "D07",
		"speed": 35.0, "accel": 1.25, "grip": 0.85, "offroad": 1.2, "fuel": 150.0, "mass": 2200.0},
	# سيارات مكتبة IBRA (مجسمات مصممة) — شكلها ثابت من المجسم
	{"id": "taxi", "name": "تاكسي سايبا", "desc": "التاكسي الأصفر المعروف. خفيف واقتصادي بالبانزين.",
		"price": {"coins": 1200}, "body": "sedan", "drive": "rwd", "paint": Color(0.98, 0.78, 0.1), "skin": "V04", "skin_only": true,
		"speed": 37.0, "accel": 1.0, "grip": 0.84, "offroad": 0.6, "fuel": 130.0, "mass": 1050.0},
	{"id": "electric", "name": "الكهربائية الزرقة", "desc": "سيارة كهربائية هادئة وتسارعها خرافي. بطاريتها تطول.",
		"price": {"coins": 5000, "parts": 40, "crystals": 8}, "body": "sedan", "drive": "awd", "paint": Color(0.12, 0.2, 0.42), "skin": "A04", "skin_only": true,
		"speed": 44.0, "accel": 1.55, "grip": 0.92, "offroad": 0.62, "fuel": 150.0, "mass": 1700.0},
	{"id": "kia", "name": "كيا حمل", "desc": "كيا البضاعة البيضاء. تشيل غنائم أكثر (+15%).",
		"price": {"coins": 2200, "parts": 25}, "body": "pickup", "drive": "rwd", "paint": Color(0.95, 0.95, 0.95), "skin": "V03", "skin_only": true,
		"speed": 30.0, "accel": 0.95, "grip": 0.82, "offroad": 0.72, "fuel": 120.0, "mass": 1500.0, "loot_bonus": 0.15},
	{"id": "armored", "name": "مدرعة كوغر 6×6", "desc": "مدرعة عسكرية مقاومة للألغام (MRAP) بست عجلات ودرع ثقيل. ما يوكفها شي.",
		"price": {"coins": 12000, "parts": 150, "crystals": 30}, "body": "truck", "drive": "awd", "paint": Color(0.42, 0.45, 0.3), "skin": "V05", "skin_only": true,
		"speed": 31.0, "accel": 1.15, "grip": 0.95, "offroad": 1.15, "fuel": 260.0, "mass": 3600.0, "loot_bonus": 0.2},
	# سيارات جديدة من مكتبتك
	{"id": "e30", "name": "بي إم E30", "desc": "الكلاسيكية الأشهر بشوارع العراق. خفيفة وتفحّط.",
		"price": {"coins": 2600, "parts": 30}, "body": "sedan", "drive": "rwd", "paint": Color(0.85, 0.1, 0.1), "skin": "bmw_e30", "skin_only": true,
		"speed": 41.0, "accel": 1.25, "grip": 0.86, "offroad": 0.6, "fuel": 95.0, "mass": 1150.0},
	{"id": "e36", "name": "بي إم E36 كوبيه", "desc": "كوبيه رياضية من التسعينات.",
		"price": {"coins": 3400, "parts": 40}, "body": "sedan", "drive": "rwd", "paint": Color(0.85, 0.1, 0.1), "skin": "bmw_e36", "skin_only": true,
		"speed": 44.0, "accel": 1.3, "grip": 0.9, "offroad": 0.58, "fuel": 100.0, "mass": 1300.0},
	{"id": "e34", "name": "بي إم E34", "desc": "سيدان ألمانية قوية ومريحة.",
		"price": {"coins": 3000, "parts": 35}, "body": "sedan", "drive": "rwd", "paint": Color(0.1, 0.1, 0.1), "skin": "bmw_e34", "skin_only": true,
		"speed": 42.0, "accel": 1.15, "grip": 0.88, "offroad": 0.6, "fuel": 110.0, "mass": 1500.0},
	{"id": "g80", "name": "بي إم M3 الحديثة", "desc": "أسرع سيارة بالكراج على الإسفلت.",
		"price": {"coins": 9000, "parts": 80, "crystals": 12}, "body": "sedan", "drive": "awd", "paint": Color(0.0, 0.5, 0.45), "skin": "bmw_g80", "skin_only": true,
		"speed": 52.0, "accel": 1.7, "grip": 0.98, "offroad": 0.55, "fuel": 110.0, "mass": 1700.0},
	{"id": "olds", "name": "أولدزموبيل كتلاس 71", "desc": "الأولدزموبيل العراقية الأصيلة. ثقيلة ومحركها V8.",
		"price": {"coins": 2000, "parts": 20}, "body": "sedan", "drive": "rwd", "paint": Color(0.2, 0.35, 0.6), "skin": "oldsmobile", "skin_only": true,
		"speed": 39.0, "accel": 1.05, "grip": 0.8, "offroad": 0.62, "fuel": 120.0, "mass": 1700.0},
	{"id": "gclass", "name": "مرسيدس جي كلاس", "desc": "دفع رباعي فخم يصعد الجبال.",
		"price": {"coins": 8000, "parts": 70, "crystals": 10}, "body": "jeep", "drive": "awd", "paint": Color(0.1, 0.1, 0.1), "skin": "gclass", "skin_only": true,
		"speed": 40.0, "accel": 1.3, "grip": 0.9, "offroad": 1.05, "fuel": 130.0, "mass": 2500.0},
	{"id": "muscle", "name": "موسل كار", "desc": "محرك جبار وتفحيط بالخطوط.",
		"price": {"coins": 6000, "parts": 60, "crystals": 6}, "body": "sedan", "drive": "rwd", "paint": Color(0.7, 0.05, 0.08), "skin": "muscle_car", "skin_only": true,
		"speed": 48.0, "accel": 1.6, "grip": 0.84, "offroad": 0.55, "fuel": 100.0, "mass": 1600.0},
	# سيارات الأجرة — تنشرى وتنطور من كراج التكسي والكوستر
	{"id": "taxi_white", "name": "تكسي أبيض وبرتقالي", "desc": "تكسي بغداد المعروف.",
		"price": {}, "body": "sedan", "drive": "rwd", "paint": Color(0.95, 0.95, 0.95), "skin": "car_taxi", "skin_only": true, "hidden": true, "fare": "taxi",
		"speed": 39.0, "accel": 1.05, "grip": 0.86, "offroad": 0.6, "fuel": 120.0, "mass": 1150.0},
	{"id": "taxi_modern", "name": "تكسي حديث للتطبيقات", "desc": "سيدان حديثة ونظيفة.",
		"price": {}, "body": "sedan", "drive": "rwd", "paint": Color(0.93, 0.92, 0.88), "skin": "A05", "skin_only": true, "hidden": true, "fare": "taxi",
		"speed": 42.0, "accel": 1.15, "grip": 0.9, "offroad": 0.6, "fuel": 110.0, "mass": 1350.0},
	{"id": "coaster", "name": "كوستر أبيض", "desc": "كوستر الخطوط.",
		"price": {}, "body": "bus", "drive": "rwd", "paint": Color(0.95, 0.95, 0.95), "skin": "car_minibus", "skin_only": true, "hidden": true, "fare": "bus",
		"speed": 29.0, "accel": 0.85, "grip": 0.86, "offroad": 0.55, "fuel": 200.0, "mass": 3600.0},
	{"id": "kia_bus", "name": "كيا 25 راكب", "desc": "كيا كبيرة ومريحة.",
		"price": {}, "body": "bus", "drive": "rwd", "paint": Color(0.95, 0.95, 0.95), "skin": "bus_kia", "skin_only": true, "hidden": true, "fare": "bus",
		"speed": 30.0, "accel": 0.9, "grip": 0.88, "offroad": 0.55, "fuel": 220.0, "mass": 4200.0},
	{"id": "coach", "name": "باص سفر كبير", "desc": "باص السفر بين المحافظات.",
		"price": {}, "body": "coach", "drive": "rwd", "paint": Color(0.95, 0.95, 0.95), "skin": "bus_coach", "skin_only": true, "hidden": true, "fare": "bus",
		"speed": 31.0, "accel": 1.0, "grip": 0.95, "offroad": 0.5, "fuel": 400.0, "mass": 9500.0},
	# رؤوس التريلات — تنشرى وتنطور من كراج الشاحنات (ما تطلع بالكراج القديم)
	{"id": "semi_rafidain", "name": "قاطرة الرافدين", "desc": "رأس تريلة بكابينة مسطحة. شاحنة البداية بشركة النقل.",
		"price": {}, "body": "semi", "drive": "rwd", "paint": Color(0.78, 0.1, 0.08), "hidden": true, "truck": true, "skin": "T01",
		"speed": 26.0, "accel": 1.25, "grip": 0.95, "offroad": 0.7, "fuel": 420.0, "mass": 7500.0},
	{"id": "semi_dijla", "name": "قاطرة دجلة", "desc": "بوز طويل ومحرك أقوى، تسحب مقطورتين براحة.",
		"price": {"coins": 9000}, "body": "semi_long", "drive": "rwd", "paint": Color(0.12, 0.32, 0.62), "hidden": true, "truck": true,
		"speed": 28.0, "accel": 1.6, "grip": 1.0, "offroad": 0.75, "fuel": 540.0, "mass": 8000.0},
	{"id": "semi_babil", "name": "قاطرة بابل V8", "desc": "ملكة الطريق. كروم، محرك V8 وخزان ضخم.",
		"price": {"coins": 22000, "parts": 60}, "body": "semi_v8", "drive": "awd", "paint": Color(0.06, 0.06, 0.07), "hidden": true, "truck": true,
		"speed": 31.0, "accel": 1.95, "grip": 1.05, "offroad": 0.85, "fuel": 680.0, "mass": 8600.0},
]

const UPGRADES := [
	{"id": "engine", "name": "المحرك", "desc": "سرعة قصوى وتسارع أعلى", "mult": 1.3},
	{"id": "tires", "name": "التايرات", "desc": "تماسك أقوى على الرمل والثلج والطين", "mult": 1.0},
	{"id": "suspension", "name": "العوارض", "desc": "ثبات أحسن بالطرق الوعرة والقفزات", "mult": 0.9},
	{"id": "tank", "name": "خزان الوقود", "desc": "تروح أبعد قبل لا يخلص البانزين", "mult": 0.8},
	{"id": "nitro", "name": "النيترو", "desc": "دفعة سرعة بزر Shift", "mult": 1.5},
	{"id": "magnet", "name": "المغناطيس", "desc": "يسحب الأغراض القريبة للسيارة", "mult": 1.1},
]

const PAINTS := [
	Color(0.93, 0.93, 0.9), Color(0.08, 0.08, 0.09), Color(0.85, 0.1, 0.12), Color(0.12, 0.3, 0.7),
	Color(1.0, 0.55, 0.1), Color(0.95, 0.75, 0.15), Color(0.1, 0.75, 0.35), Color(0.3, 0.42, 0.25),
	Color(0.55, 0.2, 0.75), Color(0.35, 0.8, 0.9), Color(0.78, 0.66, 0.48), Color(0.6, 0.62, 0.65),
]

var data: Dictionary = {}
var run: Dictionary = {}
var current_place: int = 0
var last_result: Dictionary = {}
var test_car := ""
var drive_spec: Dictionary = {}
var scene_arg: Variant = null
var arabic_font: SystemFont


func _ready() -> void:
	arabic_font = SystemFont.new()
	arabic_font.font_names = PackedStringArray(["Segoe UI", "Tahoma", "Arial", "Noto Sans Arabic", "Noto Sans", "DejaVu Sans"])
	if is_mobile():
		Engine.physics_ticks_per_second = 60
		Engine.max_fps = 60
	_setup_input()
	load_game()


# ---------------------------------------------------------------- التحكم
func _setup_input() -> void:
	var keys := {
		"accelerate": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN],
		"steer_left": [KEY_A, KEY_LEFT], "steer_right": [KEY_D, KEY_RIGHT],
		"handbrake": [KEY_SPACE], "nitro": [KEY_SHIFT], "camera": [KEY_C],
		"interact": [KEY_E], "reset_car": [KEY_R], "tow": [KEY_T],
		"pause": [KEY_ESCAPE], "headlights": [KEY_L], "horn": [KEY_H], "photo": [KEY_P],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.15)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	_joy_axis("accelerate", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_joy_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_joy_axis("steer_left", JOY_AXIS_LEFT_X, -1.0)
	_joy_axis("steer_right", JOY_AXIS_LEFT_X, 1.0)
	_joy_btn("handbrake", JOY_BUTTON_A)
	_joy_btn("nitro", JOY_BUTTON_X)
	_joy_btn("camera", JOY_BUTTON_Y)
	_joy_btn("interact", JOY_BUTTON_B)
	_joy_btn("reset_car", JOY_BUTTON_BACK)
	_joy_btn("pause", JOY_BUTTON_START)


func _joy_axis(action: String, axis: int, val: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = val
	InputMap.action_add_event(action, ev)


func _joy_btn(action: String, b: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- الحفظ
func default_data() -> Dictionary:
	return {
		"version": 1, "stars": {}, "checkpoints": {}, "album": {}, "schema_version": 2, "coins": 250, "scrap": 0, "parts": 0, "crystals": 0, "xp": 0,
		"owned": ["pickup", "sedan"], "car": "sedan", "upgrades": {}, "paint": {},
		"treasures": [], "visits": {}, "trips": 0, "items_total": 0,
		"deco": {}, "truck": {}, "story": {}, "school": {}, "license": {}, "player_name": "", "asked_skill": false,
	}


var save_locked := false
var revision := 0
const SCHEMA := 2

func _read_slot(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return {}
	var doc = JSON.parse_string(file.get_as_text())
	if not doc is Dictionary or not doc.get("owned") is Array:
		return {}
	if typeof(doc.get("coins")) not in [TYPE_FLOAT, TYPE_INT]:
		return {}
	for key in ["story", "upgrades", "truck", "stars", "checkpoints", "album"]:
		if doc.has(key) and not doc[key] is Dictionary:
			return {}
	return doc


func load_game() -> void:
	data = default_data()
	var best := {}
	var exists := false
	revision = -1
	save_locked = false
	for suffix in ["", ".tmp", ".bak"]:
		var path: String = SAVE_PATH + suffix
		exists = exists or FileAccess.file_exists(path)
		var doc := _read_slot(path)
		if doc.is_empty():
			continue
		if int(doc.get("schema_version", doc.get("version", 1))) > SCHEMA:
			save_locked = true
			continue
		var rev := int(doc.get("save_revision", 0))
		if rev > revision:
			best = doc
			revision = rev
	if exists and best.is_empty():
		save_locked = true
	if save_locked:
		push_error("Save protected. Check backups or use the newer game version.")
	data.merge(best, true)
	data["schema_version"] = SCHEMA
	for k in RES_ORDER:
		data[k] = int(data[k])
	if not data["owned"].has("sedan"):
		data["owned"].append("sedan")
	data["xp"] = int(data["xp"])


func _write_slot(path: String, snapshot: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	var encoded := JSON.stringify(snapshot)
	file.store_string(encoded)
	file.flush()
	var status := file.get_error()
	file.close()
	return status == OK and FileAccess.get_file_as_string(path) == encoded and not _read_slot(path).is_empty()


func save_game() -> bool:
	if save_locked:
		return false
	var main := ProjectSettings.globalize_path(SAVE_PATH)
	var temp := main + ".tmp"
	var old := _read_slot(main)
	# Preserve a recovered temporary slot before reusing its name.
	var recovered := _read_slot(temp)
	if not recovered.is_empty() and int(recovered.get("save_revision", 0)) == revision:
		old = recovered
	if not old.is_empty() and int(old.get("save_revision", 0)) >= revision:
		if not _write_slot(main + ".bak.tmp", old):
			return false
		if DirAccess.rename_absolute(main + ".bak.tmp", main + ".bak") != OK:
			return false
	data["schema_version"] = SCHEMA
	data["save_revision"] = revision + 1
	if not _write_slot(temp, data):
		return false
	if DirAccess.rename_absolute(temp, main) != OK:
		return false
	revision += 1
	data_changed.emit()
	return true


func reset_save() -> void:
	data = default_data()
	save_game()


# ---------------------------------------------------------------- السيارات
func get_car(id: String) -> Dictionary:
	for c in CARS:
		if c["id"] == id:
			return c
	return CARS[0]


func owns(id: String) -> bool:
	return data["owned"].has(id)


func car_paint(id: String) -> Color:
	var p = data["paint"].get(id, null)
	if p is String:
		return Color.from_string(p, get_car(id)["paint"])
	return get_car(id)["paint"]


## خامات التفاصيل (ثابتة، تنحمل مرة وحدة) للأرض والبنايات
func apply_detail(m: ShaderMaterial) -> void:
	m.set_shader_parameter("detail_tex", load("res://textures/ground_detail.png"))
	m.set_shader_parameter("detail_n", load("res://textures/ground_n.png"))
	m.set_shader_parameter("plaster_tex", load("res://textures/plaster_detail.png"))
	m.set_shader_parameter("plaster_n", load("res://textures/plaster_n.png"))


## رمز المجسم المستخدم للسيارة ("" = الشكل الكلاسيكي المرسوم بالكود)
func car_skin(id: String) -> String:
	var c := get_car(id)
	var sk: String = c.get("skin", "")
	if sk == "" or c.get("skin_only", false):
		return sk
	return "" if car_deco(id).has("classic") else sk


func toggle_classic(id: String) -> void:
	var d := car_deco(id).duplicate()
	if d.has("classic"):
		d.erase("classic")
	else:
		d.append("classic")
	set_deco(id, d)


func car_deco(id: String) -> Array:
	var d = data.get("deco", {}).get(id, [])
	return d if d is Array else []


func set_deco(id: String, list: Array) -> void:
	if not data.has("deco") or not (data["deco"] is Dictionary):
		data["deco"] = {}
	data["deco"][id] = list
	save_game()


func set_paint(id: String, c: Color) -> void:
	data["paint"][id] = c.to_html(false)
	save_game()


func buy_car(id: String) -> bool:
	var c := get_car(id)
	if owns(id) or not can_afford(c["price"]):
		return false
	pay(c["price"])
	data["owned"].append(id)
	data["car"] = id
	save_game()
	return true


func select_car(id: String) -> void:
	if owns(id):
		data["car"] = id
		save_game()


func upgrade_level(car_id: String, up_id: String) -> int:
	var u = data["upgrades"].get(car_id, {})
	return int(u.get(up_id, 0))


func _up_mult(up_id: String) -> float:
	for u in UPGRADES:
		if u["id"] == up_id:
			return u["mult"]
	return 1.0


func upgrade_cost(car_id: String, up_id: String, next_level: int) -> Dictionary:
	var m := _up_mult(up_id)
	var tier := 1.0
	if car_id.begins_with("semi") or car_id == "truck":
		tier = 1.45
	elif car_id in ["monster", "armored"]:
		tier = 1.6
	elif car_id in ["rally", "buggy"]:
		tier = 1.35
	elif car_id == "jeep":
		tier = 1.25
	elif car_id not in ["pickup", "sedan"]:
		tier = 1.15
	m *= tier
	var i := clampi(next_level, 1, 5) - 1
	var c := {"coins": roundi(float([120,280,550,950,1600][i]) * m / 10.0) * 10,
		"scrap": ceili(float([8,16,25,40,60][i]) * m)}
	if i > 0:
		c["parts"] = [0,3,6,10,16][i]
	if i >= 3:
		c["crystals"] = [0,0,0,2,4][i]
	return c


func buy_upgrade(car_id: String, up_id: String) -> bool:
	var lvl := upgrade_level(car_id, up_id)
	if lvl >= MAX_LEVEL:
		return false
	var cost := upgrade_cost(car_id, up_id, lvl + 1)
	if not can_afford(cost):
		return false
	pay(cost)
	if not data["upgrades"].has(car_id):
		data["upgrades"][car_id] = {}
	data["upgrades"][car_id][up_id] = lvl + 1
	save_game()
	return true


func car_stats(car_id: String) -> Dictionary:
	var c := get_car(car_id)
	var e := upgrade_level(car_id, "engine")
	var t := upgrade_level(car_id, "tires")
	var s := upgrade_level(car_id, "suspension")
	var k := upgrade_level(car_id, "tank")
	var n := upgrade_level(car_id, "nitro")
	var m := upgrade_level(car_id, "magnet")
	return {
		"top_speed": c["speed"] * (1.0 + 0.07 * e),
		"accel": c["accel"] * (1.0 + 0.09 * e),
		"grip": c["grip"] + 0.035 * t,
		"offroad": c["offroad"] + 0.06 * t + 0.04 * s,
		"susp": 1.0 + 0.12 * s,
		"fuel": c["fuel"] * (1.0 + 0.25 * k),
		"nitro": 0.0 if n == 0 else 2.0 + n * 1.2,
		"magnet": 0.0 if m == 0 else 5.0 + m * 3.0,
		"mass": c["mass"], "body": c["body"], "drive": c["drive"],
		"loot_bonus": c.get("loot_bonus", 0.0),
	}


# ---------------------------------------------------------------- الموارد
func can_afford(cost: Dictionary) -> bool:
	for k in cost:
		if int(data.get(k, 0)) < int(cost[k]):
			return false
	return true


func pay(cost: Dictionary) -> void:
	for k in cost:
		data[k] = int(data[k]) - int(cost[k])


func cost_text(cost: Dictionary) -> String:
	if cost.is_empty():
		return "مجاني"
	var parts: PackedStringArray = []
	for k in RES_ORDER:
		if cost.has(k):
			parts.append("%d %s" % [int(cost[k]), RES_NAMES[k]])
	return " • ".join(parts)


## شنو ينقصك حتى تشتري
func missing_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k in RES_ORDER:
		if cost.has(k) and int(data.get(k, 0)) < int(cost[k]):
			parts.append("%d %s" % [int(cost[k]) - int(data.get(k, 0)), RES_NAMES[k]])
	return " • ".join(parts)


func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or OS.get_cmdline_user_args().has("--touch")


func active_car() -> String:
	return test_car if test_car != "" else data["car"]


func level() -> int:
	return 1 + int(floor(sqrt(float(data["xp"]) / 60.0)))


func xp_for_level(l: int) -> int:
	return int(60 * (l - 1) * (l - 1))


func has_treasure(place_idx: int) -> bool:
	for t in data["treasures"]:
		if int(t) == place_idx:
			return true
	return false


func visits(place_idx: int) -> int:
	return int(data["visits"].get(str(place_idx), 0))


# ---------------------------------------------------------------- الرحلة
func start_trip(place_idx: int) -> void:
	current_place = place_idx
	run = {"coins": 0, "scrap": 0, "parts": 0, "crystals": 0, "xp": 0, "items": 0, "treasure": false}
	scene_requested.emit("world", place_idx)


func run_add(k: String, n: int) -> void:
	run[k] = int(run.get(k, 0)) + n


func mark_treasure(place_idx: int) -> void:
	if not has_treasure(place_idx):
		data["treasures"].append(place_idx)
	run["treasure"] = true


## يحفظ غنائم الرحلة. fraction = نسبة اللي توصل (1.0 لو رجعت بنفسك للكراج)
func end_trip(fraction: float, how: String) -> void:
	var got := {}
	for k in RES_ORDER:
		var n := int(floor(float(run.get(k, 0)) * fraction))
		data[k] = int(data[k]) + n
		got[k] = n
	var lvl_before := level()
	data["xp"] = int(data["xp"]) + int(run.get("xp", 0))
	var key := str(current_place)
	data["visits"][key] = int(data["visits"].get(key, 0)) + 1
	data["trips"] = int(data["trips"]) + 1
	data["items_total"] = int(data["items_total"]) + int(run.get("items", 0))
	last_result = {"got": got, "how": how, "items": run.get("items", 0), "xp": run.get("xp", 0),
		"treasure": run.get("treasure", false), "place": current_place,
		"level_up": level() > lvl_before, "new_level": level()}
	save_game()
	scene_requested.emit("garage", null)


func goto(scene_name: String, arg: Variant = null) -> void:
	scene_requested.emit(scene_name, arg)
