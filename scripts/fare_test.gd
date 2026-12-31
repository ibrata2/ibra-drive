extends Node
## فحص طور الأجرة بدون شاشة: تكسي بالشارع وبالتطبيق، خط كوستر، وكراوي بين المحافظات — كلها بالقيادة الآلية
## godot --headless --fixed-fps 60 --path . -- --fare-test   (يطبع FARE TESTS DONE)

var passed := 0
var failed := 0


func _check(name: String, ok: bool, info := "") -> void:
	if ok:
		passed += 1
	else:
		failed += 1
	print(("PASS " if ok else "FAIL ") + name + "  " + info)


func _dw():
	var a = get_tree().root.find_children("*", "", true, false).filter(func(n): return n.get("fare") != null and n.has_method("_deliver"))
	return a[0] if a.size() > 0 else null


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	Fares.store()
	Game.data["coins"] = 60000
	_check("buy_coaster", Fares.buy("coaster") and Fares.owns("coaster"))
	_check("upgrade_ac", Fares.upgrade("taxi", "ac") and Fares.level("taxi", "ac") == 1)
	# 1) تكسي بالشارع
	var sp1 := Fares.taxi_spec("baghdad", false, 10.0)
	sp1.seed = 21
	Game.goto("drive", sp1)
	await get_tree().create_timer(3.0).timeout
	var w = _dw()
	_check("taxi_world", w != null and w.style == "city" and w.total_km < 10.0, "km=%.1f" % (w.total_km if w else -1.0))
	w.fare.toggle_auto()
	w.auto_kmh = 55.0
	var max_on := 0
	var coins0 := int(Game.data["coins"])
	for i in 600:
		await get_tree().create_timer(1.0).timeout
		max_on = maxi(max_on, w.fare.onboard.size())
		if w.fare.rides >= 2:
			break
	_check("taxi_two_rides", w.fare.rides >= 2 and int(Game.data["coins"]) > coins0, "rides=%d earned=%d" % [w.fare.rides, w.fare.earned])
	_check("taxi_one_fare_at_a_time", max_on <= 1, "max onboard=%d" % max_on)
	# 2) التطبيق
	var sp2 := Fares.taxi_spec("baghdad", true, 10.0)
	sp2.seed = 22
	Game.goto("drive", sp2)
	await get_tree().create_timer(3.0).timeout
	w = _dw()
	w.fare.toggle_auto()
	var got := false
	for i in 300:
		await get_tree().create_timer(1.0).timeout
		if not w.fare.requests.is_empty() and w.fare.accepted.is_empty() and w.fare.onboard.is_empty():
			w.fare.accept(0)
		if w.fare.rides >= 1:
			got = true
			break
	_check("app_ride", got, "rides=%d" % w.fare.rides)
	# 3) خط مدرسة الصبح
	var sp3 := Fares.line_spec("baghdad", "school", true)
	sp3.seed = 23
	Game.goto("drive", sp3)
	await get_tree().create_timer(3.0).timeout
	w = _dw()
	var n: int = w.fare.riders.size()
	w.fare.toggle_auto()
	w.auto_kmh = 55.0
	for i in 1100:
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(w) or w.finished:
			break
	if is_instance_valid(w) and not w.finished:
		print("  line not done: s=%.0f served=%d onboard=%d" % [w.car_s, w.fare.served_riders, w.fare.onboard.size()])
	_check("school_line", is_instance_valid(w) and w.finished and w.fare.served_riders == n and n > 0 and n <= w.fare.seats, "served %d/%d" % [w.fare.served_riders if is_instance_valid(w) else -1, n])
	# 4) خط الظهر (كل واحد ينزل ببيته)
	var sp4 := Fares.line_spec("baghdad", "office", false)
	sp4.seed = 4
	Game.goto("drive", sp4)
	await get_tree().create_timer(3.0).timeout
	w = _dw()
	n = w.fare.riders.size()
	w.fare.toggle_auto()
	w.auto_kmh = 55.0
	for i in 1100:
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(w) or w.finished:
			break
	_check("noon_line_homes", is_instance_valid(w) and w.finished and w.fare.served_riders == n, "served %d/%d" % [w.fare.served_riders if is_instance_valid(w) else -1, n])
	# 5) كراوي بين المحافظات
	var sp5 := Fares.intercity_spec("baghdad", "hillah")
	sp5.seed = 25
	Game.goto("drive", sp5)
	await get_tree().create_timer(4.0).timeout
	w = _dw()
	n = w.fare.riders.size()
	w.fare.toggle_auto()
	w.auto_kmh = 110.0
	var mid_drop := false
	for i in 900:
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(w) or w.finished:
			break
		if w.fare.served_riders > 0 and w.car_s < w.route_len - 60.0:
			mid_drop = true
	_check("intercity", is_instance_valid(w) and w.finished and w.fare.served_riders == n and not mid_drop, "served %d/%d" % [w.fare.served_riders if is_instance_valid(w) else -1, n])
	print("FARE TESTS DONE: %d passed, %d failed" % [passed, failed])
	get_tree().quit()
