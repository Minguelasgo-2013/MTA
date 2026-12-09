extends Node
# Todos los sonidos y las radios se sintetizan por código (sin archivos de audio).

const RATE := 22050
const STATION_NAMES := ["Radio apagada", "Miguelasgo FM", "Radio Siesta Lo-Fi", "Turbo Latino 96"]

var sounds := {}
var pool: Array = []
var pool_i := 0
var eng: AudioStreamPlayer
var horn: AudioStreamPlayer
var amb: AudioStreamPlayer
var radio: AudioStreamPlayer
var tracks: Array = [null, null, null]
var station := 0


func _ready() -> void:
	sounds["shoot"] = gen_shoot()
	sounds["explosion"] = gen_explosion()
	sounds["crash"] = gen_crash()
	sounds["step"] = gen_step()
	sounds["punch"] = gen_punch()
	sounds["hit"] = gen_hit()
	sounds["click"] = gen_click()
	sounds["cash"] = gen_notes([880.0, 1109.0, 1319.0], 0.09)
	sounds["pass"] = gen_notes([523.0, 659.0, 784.0, 1047.0], 0.16)
	sounds["fail"] = gen_wasted()
	sounds["siren"] = gen_siren()
	for i in 12:
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		pool.append(ap)
	eng = AudioStreamPlayer.new()
	eng.stream = gen_engine()
	add_child(eng)
	horn = AudioStreamPlayer.new()
	horn.stream = gen_horn()
	horn.volume_db = -6.0
	add_child(horn)
	amb = AudioStreamPlayer.new()
	amb.stream = gen_ambient()
	amb.volume_db = -20.0
	add_child(amb)
	radio = AudioStreamPlayer.new()
	radio.volume_db = -7.0
	add_child(radio)
	gen_all_tracks()


func to_wav(buf: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w


func buf_for(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * dur))
	return b


# ---------------------------------------------------------------- EFECTOS
func gen_shoot() -> AudioStreamWAV:
	var b := buf_for(0.3)
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * (0.55 * exp(-t * 12.0) + 0.06)
		var thump := sin(TAU * (55.0 * t + 2.0 * (1.0 - exp(-40.0 * t)))) * exp(-t * 18.0) * 0.6
		b[i] = y * exp(-t * 14.0) * 1.4 + thump
	return to_wav(b)


func gen_explosion() -> AudioStreamWAV:
	var b := buf_for(1.8)
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * (0.03 + 0.35 * exp(-t * 3.0))
		b[i] = y * exp(-t * 2.0) * 2.4 + sin(TAU * 38.0 * t) * exp(-t * 2.5) * 0.5
	return to_wav(b)


func gen_crash() -> AudioStreamWAV:
	var b := buf_for(0.45)
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * (0.35 * exp(-t * 8.0) + 0.05)
		b[i] = y * exp(-t * 9.0) * 1.8 + sin(TAU * 210.0 * t) * exp(-t * 22.0) * 0.2 + sin(TAU * 70.0 * t) * exp(-t * 14.0) * 0.4
	return to_wav(b)


func gen_step() -> AudioStreamWAV:
	var b := buf_for(0.1)
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.15
		b[i] = y * exp(-t * 45.0) * 0.8
	return to_wav(b)


func gen_punch() -> AudioStreamWAV:
	var b := buf_for(0.18)
	var y := 0.0
	for i in b.size():
		var t := float(i) / RATE
		y += (randf_range(-1.0, 1.0) - y) * 0.2
		b[i] = sin(TAU * 90.0 * t) * exp(-t * 28.0) * 0.8 + y * exp(-t * 40.0) * 0.5
	return to_wav(b)


func gen_hit() -> AudioStreamWAV:
	var b := buf_for(0.14)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(TAU * (140.0 - 300.0 * t) * t) * exp(-t * 30.0) * 0.7
	return to_wav(b)


func gen_click() -> AudioStreamWAV:
	var b := buf_for(0.06)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(TAU * 700.0 * t) * exp(-t * 60.0) * 0.5
	return to_wav(b)


func gen_notes(freqs: Array, nlen: float) -> AudioStreamWAV:
	var per := int(RATE * nlen)
	var b := PackedFloat32Array()
	b.resize(per * freqs.size() + int(RATE * 0.25))
	for k in freqs.size():
		var f: float = freqs[k]
		for i in range(per + int(RATE * 0.25)):
			var idx := k * per + i
			if idx >= b.size():
				break
			var t := float(i) / RATE
			b[idx] += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 2.0 * t)) * exp(-t * 7.0) * 0.35
	return to_wav(b)


func gen_wasted() -> AudioStreamWAV:
	var b := buf_for(1.8)
	for i in b.size():
		var t := float(i) / RATE
		var ph := TAU * 220.0 * (1.0 - exp(-0.8 * t)) / 0.8
		b[i] = (sin(ph) + 0.4 * sin(ph * 2.0)) * exp(-t * 1.4) * 0.5
	return to_wav(b)


func gen_siren() -> AudioStreamWAV:
	var T := 1.5
	var b := buf_for(T)
	for i in b.size():
		var t := float(i) / RATE
		var ph := TAU * (850.0 * t) - 350.0 * T * cos(TAU * t / T) + 350.0 * T
		b[i] = (signf(sin(ph)) * 0.25 + sin(ph) * 0.3) * 0.8
	return to_wav(b, true)


func gen_engine() -> AudioStreamWAV:
	var b := buf_for(1.0)
	var f0 := 55.0
	for i in b.size():
		var ph := TAU * f0 * float(i) / RATE
		var s := sin(ph) * 0.5 + sin(2.0 * ph) * 0.35 + sin(3.0 * ph) * 0.25 + sin(5.0 * ph) * 0.12 + sin(7.0 * ph) * 0.06
		s += (fposmod(ph / TAU * 2.0, 1.0) - 0.5) * 0.3
		b[i] = s * 0.5
	return to_wav(b, true)


func gen_horn() -> AudioStreamWAV:
	var b := buf_for(0.2)
	for i in b.size():
		var t := float(i) / RATE
		var s1 := sin(TAU * 420.0 * t)
		var s2 := sin(TAU * 520.0 * t)
		b[i] = (signf(s1) * 0.2 + s1 * 0.2 + signf(s2) * 0.2 + s2 * 0.2) * 0.8
	return to_wav(b, true)


func gen_ambient() -> AudioStreamWAV:
	var b := buf_for(3.0)
	var y := 0.0
	for i in b.size():
		y += (randf_range(-1.0, 1.0) - y) * 0.02
		b[i] = y * 1.8
	return to_wav(b, true)


# ---------------------------------------------------------------- REPRODUCCIÓN
func play(sname: String, pitch: float = 1.0, db: float = 0.0) -> void:
	var ap: AudioStreamPlayer = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	ap.stream = sounds[sname]
	ap.pitch_scale = pitch
	ap.volume_db = db
	ap.play()


func play3d(sname: String, pos: Vector3, db: float = 0.0, pitch: float = 1.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = sounds[sname]
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 14.0
	p.max_distance = 220.0
	add_child(p)
	p.position = pos
	p.finished.connect(p.queue_free)
	p.play()


func set_ambient(on: bool) -> void:
	if on and not amb.playing:
		amb.play()
	elif not on:
		amb.stop()


func set_engine(on: bool, spd: float, thr: float) -> void:
	if not on:
		if eng.playing:
			eng.stop()
		return
	if not eng.playing:
		eng.play()
	var g := clampi(int(spd / 7.0), 0, 4)
	var frac := clampf(spd / 7.0 - float(g), 0.0, 1.2)
	eng.pitch_scale = 0.75 + frac * 0.8 + float(g) * 0.12
	eng.volume_db = -16.0 + thr * 5.0 + clampf(spd / 30.0, 0.0, 1.0) * 3.0


func horn_on(on: bool) -> void:
	if on and not horn.playing:
		horn.play()
	elif not on and horn.playing:
		horn.stop()


func set_station(i: int) -> void:
	station = i
	if i == 0:
		radio.stop()
		return
	var tr = tracks[i - 1]
	if tr != null:
		radio.stream = tr
		radio.play()


# ---------------------------------------------------------------- MÚSICA DE RADIO
func gen_all_tracks() -> void:
	for s in 3:
		var tr: AudioStreamWAV = await gen_track(s)
		tracks[s] = tr
		if station == s + 1:
			radio.stream = tr
			radio.play()


func gen_track(style: int) -> AudioStreamWAV:
	var bpm := 104.0
	var root := 110.0
	var bars: Array = [0, -4, 3, -2]
	var chords: Array = [[0, 3, 7], [-4, 0, 3], [3, 7, 10], [-2, 2, 5]]
	var bass_pat: Array = []
	var kick: Array = []
	var snare: Array = []
	var hat: Array = []
	var lead_pat: Array = []
	var pad_gain := 0.05
	if style == 0:
		bass_pat = [0, -99, -99, 0, -99, -99, 12, -99, 0, -99, 7, -99, -99, 0, -99, 10]
		kick = [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0]
		snare = [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]
		hat = [1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 1]
		lead_pat = [-99, -99, 12, -99, 15, -99, -99, 19, -99, 15, -99, 12, -99, -99, 10, -99]
	elif style == 1:
		bpm = 80.0
		root = 130.81
		bars = [0, -3, 2, -5]
		chords = [[0, 4, 7, 11], [-3, 0, 4, 7], [2, 5, 9, 12], [-5, -1, 2, 5]]
		bass_pat = [0, -99, -99, -99, -99, -99, 0, -99, -99, -99, 7, -99, -99, -99, -99, -99]
		kick = [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0]
		snare = [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]
		hat = [1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0]
		lead_pat = [12, -99, -99, 16, -99, 19, -99, -99, 16, -99, -99, 14, -99, -99, 12, -99]
		pad_gain = 0.045
	else:
		bpm = 96.0
		root = 98.0
		bars = [0, -4, -2, -4]
		chords = [[0, 3, 7], [-4, 0, 3], [-2, 2, 5], [-4, 0, 3]]
		bass_pat = [0, -99, -99, 0, -99, -99, 0, -99, -99, 0, -99, -99, 7, -99, 0, -99]
		kick = [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]
		snare = [0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1, 0]
		hat = [1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0]
		lead_pat = [12, -99, 15, -99, 19, -99, 15, -99, 12, -99, -99, 10, -99, 12, -99, -99]
	var step_len := 60.0 / bpm / 4.0
	var steps := 64
	var n := int(round(float(steps) * step_len * RATE))
	var T := float(n) / RATE
	var buf := PackedFloat32Array()
	buf.resize(n)
	# frecuencias del pad cuantizadas para que el bucle sea continuo
	var pads: Array = []
	for bi in 4:
		var fl: Array = []
		for c in chords[bi]:
			var f: float = root * 2.0 * pow(2.0, (float(bars[bi]) + float(c)) / 12.0)
			fl.append(roundf(f * T) / T)
		pads.append(fl)
	for i in n:
		var tt := float(i) / RATE
		var gstep := mini(int(tt / step_len), steps - 1)
		var local := tt - float(gstep) * step_len
		var s16 := gstep % 16
		var bar := gstep >> 4
		var rs: float = bars[bar]
		var s := 0.0
		if kick[s16] == 1:
			s += sin(TAU * (45.0 * local + 3.0 * (1.0 - exp(-30.0 * local)))) * exp(-local * 9.0) * 0.8
		if snare[s16] == 1:
			s += (randf_range(-1.0, 1.0) * 0.35 + sin(TAU * 185.0 * local) * 0.3) * exp(-local * 20.0)
		if hat[s16] == 1:
			s += randf_range(-1.0, 1.0) * 0.12 * exp(-local * 70.0)
		var bp: int = bass_pat[s16]
		if bp != -99:
			var bf: float = root * pow(2.0, (rs + float(bp)) / 12.0)
			s += (sin(TAU * bf * local) + 0.4 * sin(TAU * bf * 2.0 * local)) * exp(-local * 3.5) * 0.34
		var lp: int = lead_pat[s16]
		if lp != -99:
			var lf: float = root * 2.0 * pow(2.0, (rs + float(lp)) / 12.0)
			s += (sin(TAU * lf * local) + 0.5 * sin(TAU * lf * 2.0 * local)) * exp(-local * 5.0) * 0.14
		for f in pads[bar]:
			s += sin(TAU * f * tt) * pad_gain
		var fade := minf(1.0, float(n - i) / 200.0)
		buf[i] = tanh(s * 0.9) * 0.7 * fade
		if i % 7000 == 0:
			await get_tree().process_frame
	return to_wav(buf, true)
