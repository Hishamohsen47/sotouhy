extends RefCounted
## "Between Roofs", an original eight-bar Bayati radio loop. The lead answers
## itself in the second half, over plucked drones and a quiet hand-drum rhythm.

const RATE := 22050
const BEAT := 0.48
const ROOT := 146.832
const SCALE := [0.0, 1.5, 3.0, 5.0, 7.0, 8.5, 10.0, 12.0]
const BARS := [
	[0, -1, 1, 2, 3, -1, 2, 1], [0, -1, 4, -1, 3, 2, 1, -1],
	[2, 3, 4, -1, 5, 4, 3, 2], [1, -1, 2, 1, 0, -1, -1, -1],
	[4, -1, 5, 6, 7, -1, 6, 5], [4, 3, 2, -1, 4, 3, 2, 1],
	[0, 2, 3, -1, 2, 1, 2, -1], [3, 2, 1, -1, 0, -1, -1, -1],
]
const TITLE_BARS := [
	[0, -1, 2, -1, 4, 3, 2, -1], [1, -1, 2, 3, 2, -1, 0, -1],
	[0, 2, -1, 4, 5, -1, 4, 3], [2, -1, 1, -1, 0, -1, -1, -1],
	[3, -1, 4, 5, 6, -1, 5, -1], [4, -1, 3, 2, 3, -1, 4, -1],
	[2, -1, 4, -1, 3, 2, 1, -1], [0, -1, 2, 1, 0, -1, -1, -1],
]

const FOLKLORE_BARS := [
	[0, 2, 1, -1, 0, 3, 2, -1], [1, 4, 3, 2, -1, 1, 0, -1],
	[0, -1, 3, 4, 6, 5, 4, 3], [2, 3, 2, -1, 1, -1, 0, -1],
]

static func render(reprise := false, title_theme := false, folklore := false) -> AudioStreamWAV:
	var bars := TITLE_BARS if title_theme else BARS
	var beat := 0.58 if title_theme else BEAT
	var root := 130.813 if title_theme else ROOT
	if folklore:
		bars = FOLKLORE_BARS
		beat = 0.43
		root = 110.0
	var samples := PackedFloat32Array()
	samples.resize(roundi(RATE * beat * 4.0 * bars.size()))
	for bar in bars.size():
		for eighth in 8:
			var start := roundi((bar * 4.0 + eighth * 0.5) * beat * RATE)
			var melody_bar := (bar + 4) % bars.size() if reprise else bar
			var note: int = bars[melody_bar][eighth]
			if note >= 0:
				var hz := root * 2.0 * pow(2.0, SCALE[note] / 12.0)
				_pluck(samples, start, hz, 0.22, 0.29)
				if title_theme:
					_pluck(samples, start + roundi(RATE * beat * 0.75), hz, 0.035, 0.32)
			if eighth in [0, 3, 6]:
				var bass := root if bar in [0, 3, 6, 7] else root * pow(2.0, 5.0 / 12.0)
				_pluck(samples, start, bass, 0.12, 0.45)
			if eighth in ([0, 4, 7] if reprise or title_theme else [0, 3, 4, 6, 7]):
				_drum(samples, start, eighth == 0 or eighth == 4)
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for index in samples.size():
		pcm.encode_s16(index * 2, roundi(clampf(samples[index], -1.0, 1.0) * 32767))
	var track := AudioStreamWAV.new()
	track.format = AudioStreamWAV.FORMAT_16_BITS
	track.mix_rate = RATE
	track.data = pcm
	track.loop_mode = AudioStreamWAV.LOOP_FORWARD
	track.loop_end = samples.size()
	return track

static func _pluck(samples: PackedFloat32Array, start: int, hz: float, volume: float, length: float) -> void:
	for i in roundi(length * RATE):
		var t := float(i) / RATE
		var phase := TAU * hz * t
		var decay := minf(t * 170.0, 1.0) * pow(1.0 - t / length, 2.7)
		var tone := sin(phase) + 0.24 * sin(phase * 2.003) + 0.10 * sin(phase * 3.01)
		var position := (start + i) % samples.size()
		samples[position] += tone * decay * volume

static func _drum(samples: PackedFloat32Array, start: int, low: bool) -> void:
	for i in roundi(RATE * 0.09):
		var t := float(i) / RATE
		var decay := pow(1.0 - t / 0.09, 3.0) * minf(t * 600.0, 1.0)
		var timbre := sin(TAU * (94.0 * t - 240.0 * t * t)) if low else sin(TAU * 260.0 * t) * sin(TAU * 763.0 * t)
		var position := (start + i) % samples.size()
		samples[position] += timbre * decay * (0.16 if low else 0.08)
