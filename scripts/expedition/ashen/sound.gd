extends Node
# Sounds synthesised in code, so the region needs no audio files.

const RATE := 22050
static var _bank := {}
static var silenced := false # one switch for the village and the expedition

var players: Array = []
var next := 0
var wind: AudioStreamPlayer
var muted := false

static func bank() -> Dictionary:
	if _bank.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		_bank = {
			"hit": _make(0.12, func(t, n): return n * exp(-t * 35.0), rng, 0.5),
			"boom": _make(0.9, func(t, n): return (sin(TAU * 55.0 * t * (1.0 - t * 0.3)) + n * 0.6) * exp(-t * 4.5), rng, 0.15),
			"roar": _make(1.6, func(t, n): return (fmod(t * 70.0 + sin(t * 23.0) * 0.4, 1.0) - 0.5 + n * 0.5) * sin(PI * t / 1.6), rng, 0.25),
			"chime": _make(1.1, func(t, _n): return (sin(TAU * 523.0 * t) + sin(TAU * 784.0 * t) * 0.6 + sin(TAU * 1046.0 * t) * 0.3) * exp(-t * 3.0) * 0.5, rng, 1.0),
			"dodge": _make(0.25, func(t, n): return n * sin(PI * t / 0.25) * 0.6, rng, 0.2),
			"swing": _make(0.18, func(t, n): return n * sin(PI * t / 0.18) * exp(-t * 6.0), rng, 0.35),
			"tap": _make(0.08, func(t, _n): return sin(TAU * 660.0 * t) * exp(-t * 55.0), rng, 1.0),
			"build": _make(0.5, func(t, n): return (sin(TAU * 110.0 * t) + n * 0.5) * exp(-fmod(t, 0.16) * 30.0), rng, 0.3),
			"coin": _make(0.3, func(t, _n): return sin(TAU * (988.0 if t < 0.08 else 1319.0) * t) * exp(-t * 9.0), rng, 1.0),
			"deny": _make(0.22, func(t, _n): return signf(sin(TAU * 140.0 * t)) * exp(-t * 9.0), rng, 0.2),
			"wind": _make(4.0, func(t, n): return n * (0.65 + 0.35 * sin(TAU * t / 4.0)), rng, 0.04),
		}
		var loop: AudioStreamWAV = _bank["wind"]
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_end = loop.data.size() / 2
	return _bank

# `soft` below 1 muffles the sound with a simple low-pass filter.
static func _make(seconds: float, wave: Callable, rng: RandomNumberGenerator, soft: float) -> AudioStreamWAV:
	var count := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var last := 0.0
	var peak := 0.001
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in range(count):
		last = lerpf(last, float(wave.call(float(i) / RATE, rng.randf_range(-1.0, 1.0))), soft)
		samples[i] = last
		peak = maxf(peak, absf(last))
	for i in range(count):
		data.encode_s16(i * 2, int(samples[i] / peak * 26000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream

func _ready() -> void:
	bank()
	for i in range(6):
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	wind = AudioStreamPlayer.new()
	wind.stream = _bank["wind"]
	wind.volume_db = -18.0
	add_child(wind)
	wind.play()
	muted = silenced
	wind.stream_paused = muted

func play(name: String, volume_db: float = -6.0) -> void:
	if muted or silenced:
		return
	var player: AudioStreamPlayer = players[next]
	next = (next + 1) % players.size()
	player.stream = _bank[name]
	player.volume_db = volume_db
	player.play()

func toggle() -> void:
	muted = not muted
	silenced = muted
	wind.stream_paused = muted
