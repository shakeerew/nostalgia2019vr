"""Генерирует оригинальные мелодии для радио в игре (стерео WAV)."""
import os, wave
import numpy as np

RATE, SECONDS = 44100, 128
os.makedirs("music", exist_ok=True)
SCALE = [0, 2, 4, 7, 9]  # мажорная пентатоника
CHORDS = [[0, 4, 7], [9, 12, 16], [5, 9, 12], [7, 11, 14]]

def freq(base, semi):
    return base * 2 ** (semi / 12)

for track, (bpm, base) in enumerate([(92, 261.6), (108, 293.7), (76, 220.0), (120, 329.6), (84, 246.9)]):
    rng = np.random.default_rng(track + 2019)
    out = np.zeros((RATE * SECONDS, 2))
    beat = 60 / bpm

    def add(start, length, f, vol, pan, decay):
        a = int(start * RATE)
        n = min(int(length * RATE), len(out) - a)
        if n <= 0:
            return
        t = np.arange(n) / RATE
        tone = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t) + 0.1 * np.sin(6 * np.pi * f * t)
        tone *= np.exp(-t * decay) * np.minimum(t * 200, 1) * np.minimum((n / RATE - t) * 50, 1) * vol
        out[a:a + n, 0] += tone * (1 - pan)
        out[a:a + n, 1] += tone * pan

    step = 0
    for i in range(int(SECONDS / (beat / 2))):
        time = i * beat / 2
        chord = CHORDS[(i // 16) % 4]
        if i % 16 == 0:
            for c in chord:
                add(time, beat * 8, freq(base / 2, c), 0.07, 0.3 + 0.2 * rng.random(), 0.35)
        if i % 4 == 0:
            add(time, beat * 1.5, freq(base / 4, chord[0]), 0.22, 0.5, 2.5)
        if rng.random() < 0.72:
            step = int(np.clip(step + rng.integers(-2, 3), 0, 9))
            add(time, beat, freq(base, SCALE[step % 5] + 12 * (step // 5)), 0.14, 0.35 + 0.3 * rng.random(), 4.0)
        if i % 2 == 1:  # щётки
            a = int(time * RATE)
            n = min(2500, len(out) - a)
            if n > 0:
                out[a:a + n] += (rng.standard_normal((n, 2)) * np.exp(-np.arange(n) / 500)[:, None]) * 0.025
    out += rng.standard_normal(out.shape) * 0.0015  # мягкий "виниловый" шум
    data = (np.clip(out, -1, 1) * 32000).astype("<i2")
    with wave.open(f"music/track_{track}.wav", "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())
    print("track", track, "ok")
