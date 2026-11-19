extends RefCounted
## コードで合成する短い効果音。Webでも再生できるPCM WAVを生成する。

const RATE := 22050

## notes: [[freq, start, dur, gain, end_freq(省略可)], ...]
static func make(notes: Array, noise: Array = []) -> AudioStreamWAV:
	var total := 0.0
	for n: Array in notes:
		total = maxf(total, float(n[1]) + float(n[2]))
	for z: Array in noise:
		total = maxf(total, float(z[0]) + float(z[1]))
	var frames := int(total * RATE) + 64
	var buf := PackedFloat32Array()
	buf.resize(frames)
	for n: Array in notes:
		var f0: float = float(n[0])
		var start := int(float(n[1]) * RATE)
		var length := int(float(n[2]) * RATE)
		var gain: float = float(n[3])
		var f1: float = float(n[4]) if n.size() > 4 else f0
		var phase := 0.0
		for i in length:
			var idx := start + i
			if idx >= frames:
				break
			var p: float = float(i) / float(maxi(1, length - 1))
			var env: float = minf(1.0, float(i) / (RATE * 0.004)) * pow(1.0 - p, 1.4)
			var f: float = lerpf(f0, f1, p)
			phase += TAU * f / float(RATE)
			var s: float = sin(phase) + 0.28 * sin(phase * 2.0) + 0.1 * sin(phase * 3.0)
			buf[idx] += s * gain * env
	for z: Array in noise:
		var start2 := int(float(z[0]) * RATE)
		var length2 := int(float(z[1]) * RATE)
		var gain2: float = float(z[2])
		var rng := RandomNumberGenerator.new()
		rng.seed = 1234
		var lp := 0.0
		for i in length2:
			var idx2 := start2 + i
			if idx2 >= frames:
				break
			var p2: float = float(i) / float(maxi(1, length2 - 1))
			var env2: float = sin(p2 * PI)
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.35)
			buf[idx2] += lp * gain2 * env2
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in frames:
		var v: int = clampi(int(buf[i] * 22000.0), -32767, 32767)
		bytes.encode_s16(i * 2, v)
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.loop_mode = AudioStreamWAV.LOOP_DISABLED
	st.data = bytes
	return st

static func build_all() -> Dictionary:
	return {
		"ui.confirm": make([[660.0, 0.0, 0.08, 0.35], [990.0, 0.06, 0.12, 0.3]]),
		"ui.cancel": make([[520.0, 0.0, 0.08, 0.3], [380.0, 0.06, 0.12, 0.28]]),
		"ui.select": make([[780.0, 0.0, 0.05, 0.25]]),
		"game.pause": make([[600.0, 0.0, 0.06, 0.25], [450.0, 0.05, 0.08, 0.22]]),
		"sfx.point": make([[784.0, 0.0, 0.1, 0.3], [1175.0, 0.07, 0.22, 0.28]]),
		"sfx.ace": make([[523.0, 0.0, 0.1, 0.3], [659.0, 0.07, 0.1, 0.3], [784.0, 0.14, 0.1, 0.3], [1047.0, 0.21, 0.35, 0.34]], [[0.0, 0.18, 0.1]]),
		"sfx.block": make([[180.0, 0.0, 0.22, 0.6, 55.0], [900.0, 0.0, 0.05, 0.2]], [[0.0, 0.1, 0.25]]),
		"sfx.whistle": make([[2650.0, 0.0, 0.28, 0.2, 2950.0], [2650.0, 0.34, 0.45, 0.2, 2900.0]]),
		"sfx.cheer": make([], [[0.0, 0.9, 0.5], [0.15, 0.7, 0.3]]),
		"sfx.cutin": make([[220.0, 0.0, 0.45, 0.35, 1400.0], [880.0, 0.35, 0.5, 0.3], [1318.0, 0.38, 0.5, 0.22]], [[0.0, 0.4, 0.15]]),
		"sfx.grow": make([[784.0, 0.0, 0.08, 0.25], [988.0, 0.06, 0.08, 0.25], [1175.0, 0.12, 0.08, 0.25], [1568.0, 0.18, 0.25, 0.28]]),
		"game.victory": make([[523.0, 0.0, 0.18, 0.32], [659.0, 0.16, 0.18, 0.32], [784.0, 0.32, 0.18, 0.32], [1047.0, 0.48, 0.7, 0.36], [784.0, 0.48, 0.7, 0.2], [659.0, 0.48, 0.7, 0.2]]),
		"game.defeat": make([[392.0, 0.0, 0.3, 0.3], [330.0, 0.28, 0.3, 0.3], [262.0, 0.56, 0.7, 0.32]]),
	}
