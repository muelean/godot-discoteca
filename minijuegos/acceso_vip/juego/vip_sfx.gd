class_name VipSfx
extends Node
## Efectos de sonido sintetizados al vuelo (no hacen falta archivos de audio).
## Si tenéis sonidos propios, sustituid las entradas de `sounds` por vuestros AudioStream.

const RATE := 22050

var sounds := {}
var players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.volume_db = -6.0
		add_child(p)
		players.append(p)
	sounds["slap"] = _wav(_gen_slap())
	sounds["bonk"] = _wav(_gen_bonk())
	sounds["whoosh"] = _wav(_gen_whoosh())
	sounds["ding"] = _wav(_gen_ding())
	sounds["buzz"] = _wav(_gen_buzz())
	sounds["boing"] = _wav(_gen_boing())
	sounds["win"] = _wav(_gen_notes([523.0, 659.0, 784.0, 1047.0], 0.11, false))
	sounds["lose"] = _wav(_gen_notes([392.0, 370.0, 349.0, 262.0], 0.28, true))


func play(sound_name: String, pitch := 1.0, random_pitch := true) -> void:
	if not sounds.has(sound_name):
		return
	for p in players:
		if not p.playing:
			p.stream = sounds[sound_name]
			p.pitch_scale = pitch * (randf_range(0.92, 1.08) if random_pitch else 1.0)
			p.play()
			return


func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w


func _buf(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * dur))
	return b


func _gen_slap() -> PackedFloat32Array:
	var b := _buf(0.25)
	var lp := 0.0
	for i in b.size():
		var tt := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.6)
		b[i] = lp * exp(-tt * 26.0) * 1.1 + sin(TAU * 150.0 * tt) * exp(-tt * 22.0) * 0.6
	return b


func _gen_bonk() -> PackedFloat32Array:
	var b := _buf(0.3)
	var ph := 0.0
	for i in b.size():
		var tt := float(i) / RATE
		ph += TAU * (650.0 * exp(-tt * 9.0) + 170.0) / RATE
		b[i] = sin(ph) * exp(-tt * 14.0) * 0.8 + randf_range(-1.0, 1.0) * exp(-tt * 250.0) * 0.6
	return b


func _gen_whoosh() -> PackedFloat32Array:
	var b := _buf(0.22)
	var lp := 0.0
	for i in b.size():
		var tt := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.1 + tt * 0.8)
		b[i] = lp * sin(PI * tt / 0.22) * 1.4
	return b


func _gen_ding() -> PackedFloat32Array:
	var b := _buf(0.45)
	for i in b.size():
		var tt := float(i) / RATE
		b[i] = (sin(TAU * 988.0 * tt) + 0.5 * sin(TAU * 1480.0 * tt)) * exp(-tt * 7.0) * 0.35
	return b


func _gen_buzz() -> PackedFloat32Array:
	var b := _buf(0.45)
	for i in b.size():
		var tt := float(i) / RATE
		var sq := signf(sin(TAU * 98.0 * tt)) + 0.6 * signf(sin(TAU * 104.0 * tt))
		b[i] = sq * 0.22 * (1.0 - tt / 0.45)
	return b


func _gen_boing() -> PackedFloat32Array:
	var b := _buf(0.4)
	var ph := 0.0
	for i in b.size():
		var tt := float(i) / RATE
		ph += TAU * (260.0 + 160.0 * sin(tt * 45.0) * exp(-tt * 4.0) + tt * 300.0) / RATE
		b[i] = sin(ph) * exp(-tt * 6.0) * 0.45
	return b


func _gen_notes(freqs: Array, note_len: float, vibrato: bool) -> PackedFloat32Array:
	var b := _buf(note_len * freqs.size() + 0.2)
	var per := int(RATE * note_len)
	var ph := 0.0
	for i in b.size():
		var n := mini(i / per, freqs.size() - 1)
		var local_t := float(i - n * per) / RATE
		var f: float = freqs[n]
		if vibrato:
			f *= 1.0 + sin(local_t * 35.0) * 0.03
		ph += TAU * f / RATE
		var env := exp(-local_t * (3.0 if vibrato else 8.0))
		if n == freqs.size() - 1:
			env = exp(-local_t * 3.0)
		b[i] = (sin(ph) + 0.3 * signf(sin(ph))) * env * 0.3
	return b
