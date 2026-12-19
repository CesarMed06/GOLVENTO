from pathlib import Path
import math
import random
import struct
import wave

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "audio" / "sfx"
RATE = 22050


def save(name, samples):
    frames = bytearray()
    for value in samples:
        clamped = max(-1.0, min(1.0, value))
        frames += struct.pack("<h", int(clamped * 26000))
    with wave.open(str(OUT / (name + ".wav")), "wb") as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(RATE)
        handle.writeframes(bytes(frames))


def square(phase):
    return 1.0 if (phase % 1.0) < 0.5 else -1.0


def sine(phase):
    return math.sin(phase * math.tau)


def tone(freq_start, freq_end, duration, volume=0.4, wave_fn=square, release=0.05):
    count = int(duration * RATE)
    out = []
    phase = 0.0
    for index in range(count):
        t = index / count
        freq = freq_start + (freq_end - freq_start) * t
        phase += freq / RATE
        env = min(1.0, index / (0.004 * RATE))
        tail = count - index
        if tail < release * RATE:
            env = min(env, tail / (release * RATE))
        out.append(wave_fn(phase) * env * volume)
    return out


def mix(parts):
    length = max(offset + len(part) for offset, part in parts)
    out = [0.0] * length
    for offset, part in parts:
        for index, value in enumerate(part):
            out[offset + index] += value
    return out


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    save("click", tone(940, 780, 0.045, 0.22, release=0.02))
    save("whistle", mix([
        (0, tone(2050, 2250, 0.16, 0.28, wave_fn=sine, release=0.02)),
        (0, tone(4100, 4500, 0.16, 0.06, wave_fn=sine, release=0.02)),
        (int(0.17 * RATE), tone(2300, 2000, 0.24, 0.28, wave_fn=sine, release=0.06)),
        (int(0.17 * RATE), tone(4600, 4000, 0.24, 0.06, wave_fn=sine, release=0.06)),
    ]))
    notes = [523.25, 659.25, 783.99, 1046.5, 783.99, 1046.5]
    jingle = []
    cursor = 0
    for index, freq in enumerate(notes):
        duration = 0.1 if index < 4 else 0.18
        jingle.append((cursor, tone(freq, freq, duration, 0.26, release=0.035)))
        jingle.append((cursor, tone(freq * 2.0, freq * 2.0, duration, 0.06, wave_fn=sine, release=0.035)))
        cursor += int((0.095 if index < 4 else 0.1) * RATE)
    save("goal", mix(jingle))
    save("kick", mix([
        (0, tone(190, 90, 0.07, 0.36, release=0.03)),
        (0, tone(900, 300, 0.025, 0.12, wave_fn=sine, release=0.015)),
    ]))
    noise = random.Random(7)
    count = int(0.11 * RATE)
    thud = [noise.uniform(-1.0, 1.0) * 0.2 * (1.0 - index / count) for index in range(count)]
    save("save", mix([
        (0, thud),
        (0, tone(160, 110, 0.11, 0.3, release=0.04)),
    ]))
    save("miss", tone(540, 220, 0.18, 0.2, wave_fn=sine, release=0.08))


if __name__ == "__main__":
    build()
    print("sfx built")
