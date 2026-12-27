class_name TruckAudio
extends Node
## صوت مولّد بالكود (بدون ملفات): محرك ديزل حسب الدورات والحمل، تيربو، فرامل هواء،
## صرير الإطارات، بوري التريلة، صوت الإشارة، صدمات. الصوت يتغير داخل الكابينة

const RATE := 22050.0

var player: AudioStreamPlayer
var pb: AudioStreamGeneratorPlayback
var phase := 0.0
var phase2 := 0.0
var turbo_ph := 0.0
var horn_ph := 0.0
var horn_ph2 := 0.0
var lp := 0.0
var lp2 := 0.0
var rpm := 700.0
var load := 0.0
var turbo := 0.0
var hiss := 0.0
var screech := 0.0
var horn := false
var horn_env := 0.0
var blink := false
var blink_click := 0.0
var bump := 0.0
var inside := false
var rumble := 0.0
var last_blink_state := false
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	player = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.12
	player.stream = gen
	add_child(player)
	player.play()
	pb = player.get_stream_playback()


func air_brake() -> void:
	hiss = 1.0


func impact(sev: float) -> void:
	bump = clampf(bump + sev * 0.08, 0.0, 1.0)


func _process(_dt: float) -> void:
	if pb == null:
		return
	var n := pb.get_frames_available()
	var fire := rpm / 60.0 * 3.0   # ستة سلندرات = 3 نبضات بالدورة
	var t_target := clampf(load * (rpm - 900.0) / 1400.0, 0.0, 1.0)
	var blink_on := blink and fmod(Time.get_ticks_msec() / 1000.0 * 1.6, 1.0) < 0.5
	if blink_on != last_blink_state and blink:
		blink_click = 1.0
	last_blink_state = blink_on
	var vol_in := 0.75 if inside else 1.0
	for i in n:
		turbo = lerpf(turbo, t_target, 0.0004)
		phase = fmod(phase + fire / RATE, 1.0)
		phase2 = fmod(phase2 + fire * 0.5 / RATE, 1.0)
		# نبضات الديزل: موجة سن منشار + نص تردد (خشونة) + ضوضاء احتراق
		var saw := phase * 2.0 - 1.0
		var pulse := exp(-phase * 7.0) * 2.0 - 0.6
		var sub := sin(phase2 * TAU)
		var noise := rng.randf() * 2.0 - 1.0
		var eng := pulse * (0.35 + load * 0.4) + saw * 0.12 + sub * 0.25 + noise * (0.05 + load * 0.12)
		# فلتر تمرير منخفض (أعمق داخل الكابينة)
		var k := 0.12 + rpm / 2500.0 * 0.25
		if inside:
			k *= 0.55
		lp += (eng - lp) * k
		lp2 += (lp - lp2) * k
		var out := lp2 * 0.42 * vol_in
		# تيربو (صفير)
		turbo_ph = fmod(turbo_ph + (2200.0 + turbo * 2600.0) / RATE, 1.0)
		out += sin(turbo_ph * TAU) * turbo * 0.035
		# فرامل الهواء (هسهسة)
		if hiss > 0.001:
			out += noise * hiss * 0.22
			hiss *= 0.99985
		# صرير الإطارات
		if screech > 0.01:
			out += sin(turbo_ph * TAU * 0.37 + noise * 0.6) * screech * 0.12
		# البوري: نغمتين قويتين
		horn_env = lerpf(horn_env, 1.0 if horn else 0.0, 0.002)
		if horn_env > 0.001:
			horn_ph = fmod(horn_ph + 311.0 / RATE, 1.0)
			horn_ph2 = fmod(horn_ph2 + 392.0 / RATE, 1.0)
			var sq := (1.0 if horn_ph < 0.5 else -1.0) * 0.5 + (1.0 if horn_ph2 < 0.5 else -1.0) * 0.5
			out += sq * horn_env * 0.16
		# الإشارة (تك تك)
		if blink_click > 0.001:
			out += noise * blink_click * 0.25
			blink_click *= 0.996
		# صدمة
		if bump > 0.001:
			rumble += (noise - rumble) * 0.05
			out += rumble * bump * 1.6
			bump *= 0.9996
		out = clampf(out, -1.0, 1.0)
		pb.push_frame(Vector2(out, out))
