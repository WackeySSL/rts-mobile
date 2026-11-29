extends RefCounted
## The processing step of the voice tool (ADR 0057 sections 5 and 7): one raw text-to-speech
## response (16-bit little-endian mono PCM, ElevenLabs' "pcm_<rate>" format) becomes the shipped
## WAV: resample, optional radio edit (band pass and gentle saturation), trim, fades, peak
## normalise, 16-bit mono. Every number comes from the line's "edits". Deterministic: the same raw
## bytes and edits give the same WAV bytes on one platform and Godot version (as tools/sfxgen).

const FULL_SCALE: float = 32767.0


## The shipped WAV bytes of `raw` (rate `raw_rate`) under `edits`, or {"error": ...}.
static func process(raw: PackedByteArray, raw_rate: int, edits: Dictionary) -> Dictionary:
	if raw.size() < 2 or raw_rate <= 0:
		return {"error": "empty raw response"}
	var rate: int = int(edits["out_rate"])
	var samples: PackedFloat64Array = resample(decode_pcm(raw), raw_rate, rate)
	var radio: Variant = edits.get("radio")
	if radio is Dictionary:
		samples = radio_edit(samples, rate, radio)
	samples = trim(samples, rate, float(edits["trim_threshold_dbfs"]), float(edits["trim_pad_ms"]))
	if samples.is_empty():
		return {"error": "no sound above the trim threshold"}
	if samples.size() > int(float(edits["max_seconds"]) * rate):
		return {"error": "longer than max_seconds after the trim"}
	samples = fade(samples, rate, float(edits["fade_in_ms"]), float(edits["fade_out_ms"]))
	samples = normalise(samples, float(edits["peak_dbfs"]))
	return {"wav": wav_bytes(samples, rate)}


static func decode_pcm(raw: PackedByteArray) -> PackedFloat64Array:
	var out: PackedFloat64Array = PackedFloat64Array()
	out.resize(raw.size() / 2)
	for i: int in out.size():
		out[i] = raw.decode_s16(i * 2) / 32768.0
	return out


## Linear interpolation from `from_rate` to `to_rate` (ask the API for the shipped rate to skip it).
static func resample(src: PackedFloat64Array, from_rate: int, to_rate: int) -> PackedFloat64Array:
	if from_rate == to_rate or src.is_empty():
		return src
	var out: PackedFloat64Array = PackedFloat64Array()
	out.resize(maxi(1, src.size() * to_rate / from_rate))
	for i: int in out.size():
		var pos: float = float(i) * from_rate / to_rate
		var j: int = mini(int(pos), src.size() - 1)
		var k: int = mini(j + 1, src.size() - 1)
		out[i] = lerpf(src[j], src[k], pos - j)
	return out


## One-pole high pass at `low_cut_hz`, one-pole low pass at `high_cut_hz` (0 turns either off) and
## tanh saturation scaled back to unity by `drive` (0 turns it off).
static func radio_edit(src: PackedFloat64Array, rate: int, radio: Dictionary) -> PackedFloat64Array:
	var out: PackedFloat64Array = src.duplicate()
	var dt: float = 1.0 / rate
	var low: float = float(radio["low_cut_hz"])
	var high: float = float(radio["high_cut_hz"])
	var drive: float = float(radio["drive"])
	if low > 0.0:
		var rc: float = 1.0 / (TAU * low)
		var a: float = rc / (rc + dt)
		var prev_x: float = 0.0
		var prev_y: float = 0.0
		for i: int in out.size():
			var x: float = out[i]
			prev_y = a * (prev_y + x - prev_x)
			prev_x = x
			out[i] = prev_y
	if high > 0.0:
		var b: float = dt / (1.0 / (TAU * high) + dt)
		var y: float = 0.0
		for i: int in out.size():
			y += b * (out[i] - y)
			out[i] = y
	if drive > 0.0:
		var unity: float = tanh(drive)
		for i: int in out.size():
			out[i] = tanh(drive * out[i]) / unity
	return out


## The samples from the first to the last one at or above `threshold_dbfs`, padded by `pad_ms` on
## each side; empty when none reaches it.
static func trim(
	src: PackedFloat64Array, rate: int, threshold_dbfs: float, pad_ms: float
) -> PackedFloat64Array:
	var threshold: float = db_to_linear(threshold_dbfs)
	var first: int = -1
	var last: int = -1
	for i: int in src.size():
		if absf(src[i]) >= threshold:
			if first < 0:
				first = i
			last = i
	if first < 0:
		return PackedFloat64Array()
	var pad: int = int(pad_ms * rate / 1000.0)
	return src.slice(maxi(0, first - pad), mini(src.size(), last + pad + 1))


## Linear fade in over `in_ms` and fade out over `out_ms`.
static func fade(
	src: PackedFloat64Array, rate: int, in_ms: float, out_ms: float
) -> PackedFloat64Array:
	var out: PackedFloat64Array = src.duplicate()
	var n_in: int = mini(out.size(), int(in_ms * rate / 1000.0))
	var n_out: int = mini(out.size(), int(out_ms * rate / 1000.0))
	for i: int in n_in:
		out[i] *= float(i) / n_in
	for i: int in n_out:
		out[out.size() - 1 - i] *= float(i) / n_out
	return out


## Scales the samples so the peak sits at `peak_dbfs`.
static func normalise(src: PackedFloat64Array, peak_dbfs: float) -> PackedFloat64Array:
	var peak: float = 0.0
	for x: float in src:
		peak = maxf(peak, absf(x))
	var out: PackedFloat64Array = src.duplicate()
	if peak <= 0.0:
		return out
	var gain: float = db_to_linear(peak_dbfs) / peak
	for i: int in out.size():
		out[i] *= gain
	return out


## A canonical 44-byte-header RIFF WAVE file: PCM, mono, 16 bit.
static func wav_bytes(samples: PackedFloat64Array, rate: int) -> PackedByteArray:
	var data_size: int = samples.size() * 2
	var out: PackedByteArray = PackedByteArray()
	out.resize(44 + data_size)
	out.encode_u32(0, 0x46464952)  # "RIFF"
	out.encode_u32(4, 36 + data_size)
	out.encode_u32(8, 0x45564157)  # "WAVE"
	out.encode_u32(12, 0x20746D66)  # "fmt "
	out.encode_u32(16, 16)
	out.encode_u16(20, 1)
	out.encode_u16(22, 1)
	out.encode_u32(24, rate)
	out.encode_u32(28, rate * 2)
	out.encode_u16(32, 2)
	out.encode_u16(34, 16)
	out.encode_u32(36, 0x61746164)  # "data"
	out.encode_u32(40, data_size)
	for i: int in samples.size():
		var value: int = clampi(roundi(samples[i] * FULL_SCALE), -32767, 32767)
		out.encode_s16(44 + i * 2, value)
	return out


static func sha256(bytes: PackedByteArray) -> String:
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish().hex_encode()
