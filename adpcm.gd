extends RefCounted
# IMA ADPCM: 4 бита на отсчёт. Пакет: предсказание (int16), индекс шага, затем полубайты.
const STEPS := [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const INDEX := [-1, -1, -1, -1, 2, 4, 6, 8]

static func encode(samples: PackedFloat32Array) -> PackedByteArray:
	var out := PackedByteArray()
	var predictor := 0
	var index := 0
	out.resize(3 + (samples.size() + 1) / 2)
	out[0] = 0
	out[1] = 0
	out[2] = 0
	var high := false
	var pos := 3
	for s in samples:
		var target := clampi(int(s * 32767.0), -32768, 32767)
		var step: int = STEPS[index]
		var diff := target - predictor
		var code := 0
		if diff < 0:
			code = 8
			diff = -diff
		var delta := step >> 3
		if diff >= step:
			code |= 4
			diff -= step
			delta += step
		if diff >= step >> 1:
			code |= 2
			diff -= step >> 1
			delta += step >> 1
		if diff >= step >> 2:
			code |= 1
			delta += step >> 2
		predictor = clampi(predictor - delta if code & 8 else predictor + delta, -32768, 32767)
		index = clampi(index + INDEX[code & 7], 0, 88)
		if high:
			out[pos] = out[pos] | (code << 4)
			pos += 1
		else:
			out[pos] = code
		high = not high
	return out

static func decode(data: PackedByteArray, count: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var predictor := 0
	var index := 0
	var n := mini(count, (data.size() - 3) * 2)
	out.resize(maxi(n, 0))
	for i in range(maxi(n, 0)):
		var byte := data[3 + i / 2]
		var code := (byte >> 4) & 15 if i % 2 == 1 else byte & 15
		var step: int = STEPS[index]
		var delta := step >> 3
		if code & 4:
			delta += step
		if code & 2:
			delta += step >> 1
		if code & 1:
			delta += step >> 2
		predictor = clampi(predictor - delta if code & 8 else predictor + delta, -32768, 32767)
		index = clampi(index + INDEX[code & 7], 0, 88)
		out[i] = predictor / 32768.0
	return out
