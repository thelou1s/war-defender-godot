extends Node
## Runtime-synthesised sound effects plus the looping music bed.

const SR := 22050
const RNGSCRIPT := preload("res://src/rng.gd")

var streams: Dictionary = {}
var pool: Array[AudioStreamPlayer] = []
var music: AudioStreamPlayer
var rng: WarRng
var _idx := 0
var muted := false

func _ready() -> void:
	rng = RNGSCRIPT.new(4242)
	_build()
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		pool.append(p)
	music = AudioStreamPlayer.new()
	music.bus = "Master"
	music.volume_db = -16.0
	add_child(music)
	var path := "res://assets/happy1.mp3"
	if ResourceLoader.exists(path):
		var st = load(path)
		if st != null:
			if st is AudioStreamMP3:
				st.loop = true
			music.stream = st
			music.play()

func play(nm: String, vol := 0.0, pitch := 1.0) -> void:
	if muted:
		return
	var s = streams.get(nm, null)
	if s == null:
		return
	var p := pool[_idx % pool.size()]
	_idx += 1
	p.stream = s
	p.volume_db = vol
	p.pitch_scale = clampf(pitch * rng.range(0.94, 1.07), 0.3, 3.0)
	p.play()

func _build() -> void:
	streams["bow"] = _wav(_gen(0.18, func(t: float) -> float:
		var env := exp(-t * 26.0)
		var n: float = (rng.next() * 2.0 - 1.0)
		var s := sin(TAU * t * (760.0 - 520.0 * t)) * 0.35
		return (n * 0.5 + s) * env))
	streams["boom"] = _wav(_gen(0.7, func(t: float) -> float:
		var env := exp(-t * 5.0)
		var f := 92.0 * exp(-t * 2.2) + 34.0
		var n: float = (rng.next() * 2.0 - 1.0) * exp(-t * 9.0)
		return (sin(TAU * t * f) * 0.7 + n * 0.55) * env))
	streams["zap"] = _wav(_gen(0.3, func(t: float) -> float:
		var env := exp(-t * 13.0)
		var n: float = (rng.next() * 2.0 - 1.0)
		var f := 1700.0 - 4200.0 * t
		return (sin(TAU * t * maxf(f, 200.0)) * 0.5 + n * 0.35) * env))
	streams["hit"] = _wav(_gen(0.08, func(t: float) -> float:
		var env := exp(-t * 60.0)
		return (rng.next() * 2.0 - 1.0) * env * 0.7))
	streams["death"] = _wav(_gen(0.36, func(t: float) -> float:
		var env := exp(-t * 7.0)
		var f := 300.0 * exp(-t * 5.0) + 70.0
		var saw := fmod(t * f, 1.0) * 2.0 - 1.0
		return (saw * 0.4 + (rng.next() * 2.0 - 1.0) * 0.2) * env))
	streams["coin"] = _wav(_gen(0.24, func(t: float) -> float:
		var a := sin(TAU * t * 1320.0) * exp(-t * 24.0) * 0.35
		var b := sin(TAU * t * 1760.0) * exp(-maxf(t - 0.06, 0.0) * 18.0) * (0.4 if t > 0.06 else 0.0)
		return a + b))
	streams["build"] = _wav(_gen(0.5, func(t: float) -> float:
		var thud := sin(TAU * t * 110.0) * exp(-t * 18.0) * 0.6
		var ch := sin(TAU * t * 660.0) * exp(-maxf(t - 0.1, 0.0) * 9.0) * (0.35 if t > 0.1 else 0.0)
		return thud + ch + (rng.next() * 2.0 - 1.0) * exp(-t * 40.0) * 0.2))
	streams["ui"] = _wav(_gen(0.05, func(t: float) -> float:
		return sin(TAU * t * 900.0) * exp(-t * 70.0) * 0.3))
	streams["boss"] = _wav(_gen(1.5, func(t: float) -> float:
		var env := exp(-t * 1.6)
		var f := 58.0 + 6.0 * sin(t * 5.0)
		var saw := fmod(t * f, 1.0) * 2.0 - 1.0
		return (saw * 0.45 + sin(TAU * t * f * 2.0) * 0.2) * env))
	streams["leak"] = _wav(_gen(0.6, func(t: float) -> float:
		var env := exp(-t * 4.0)
		var f := 220.0 * exp(-t * 2.6) + 60.0
		return (fmod(t * f, 1.0) * 2.0 - 1.0) * env * 0.5))
	streams["wave"] = _wav(_gen(1.1, func(t: float) -> float:
		var env := exp(-t * 2.2)
		var f := 330.0 if t < 0.28 else (440.0 if t < 0.56 else 554.0)
		return sin(TAU * t * f) * env * 0.32))

func _gen(dur: float, fn: Callable) -> PackedFloat32Array:
	var n := int(dur * SR)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		out[i] = fn.call(float(i) / float(SR))
	return out

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = SR
	w.stereo = false
	w.data = data
	return w

func toggle_mute() -> void:
	muted = not muted
	if music != null:
		music.volume_db = -80.0 if muted else -16.0
