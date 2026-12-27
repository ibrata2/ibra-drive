class_name TruckAudio
extends Node
## صوت مولّد بالكود: محرك ديزل حسب الدورات والحمل، تيربو، فرامل هواء، صرير الإطارات،
## صوت الإشارة، صدمات. البوري من ملفات حقيقية (sounds/) وإذا ما موجودة يتولد بالكود.
## الصوت يتغير داخل الكابينة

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
var horn_p: AudioStreamPlayer      # بوري التريلة الهوائي (يدوم طول ما ماسكه)
var song_p: AudioStreamPlayer      # هورن الأغنية العراقي
var rival_p: AudioStreamPlayer     # بوري المنافس
var horn_vol := 0.0


func _snd(file: String, loop := false, loop_from := 0.0) -> AudioStreamPlayer:
	var path := "res://truck/sounds/" + file
	if not ResourceLoader.exists(path):
		return null
	var st = load(path)
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		st.loop = loop
		st.loop_offset = loop_from
	var p := AudioStreamPlayer.new()
	p.stream = st
	add_child(p)
	return p


func play_song() -> bool:
	if song_p == null:
		return false
	if song_p.playing:
		song_p.stop()
		return false
	song_p.play()
	return true


## بوري المنافس: أعلى كل ما كان أقرب
func rival_honk(dist: float) -> void:
	if rival_p == null or rival_p.playing:
		return
	rival_p.volume_db = clampf(-2.0 - absf(dist) * 0.18, -30.0, -2.0) - (5.0 if inside else 0.0)
	rival_p.pitch_scale = rng.randf_range(0.94, 1.04)
	rival_p.play()


func _ready() -> void:
	var hf := Custom.horn_file()
	horn_p = _snd(hf, true, 0.4 if hf == "horn_air.ogg" else 0.6) if hf != "" else null
	song_p = _snd("horn_song.ogg")
	rival_p = _snd("horn_rival.ogg")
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
	if horn_p:
		# البوري الحقيقي: يبدي من أوله ويدوم بالتكرار، ويطفى بنعومة من تشيل إيدك
		if horn and not horn_p.playing:
			horn_p.play()
			horn_vol = 1.0
		elif not horn and horn_p.playing:
			horn_vol -= _dt * 7.0
			if horn_vol <= 0.0:
				horn_p.stop()
		horn_p.volume_db = linear_to_db(maxf(horn_vol, 0.001)) - (6.0 if inside else 0.0)
	if song_p:
		song_p.volume_db = -6.0 if inside else 0.0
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
		horn_env = lerpf(horn_env, 1.0 if horn and horn_p == null else 0.0, 0.002)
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
