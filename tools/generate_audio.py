#!/usr/bin/env python3
"""合成 VirtualPet 的短音效与 BGM（仿 8-bit / 音乐盒音色，纯标准库）。

用法（仓库根目录）：python3 tools/generate_audio.py
输出：VirtualPet/VirtualPet/Audio/ 下 14 个 sfx_*.m4a + bgm_main.m4a
依赖：Python 3 标准库 + macOS 自带 afconvert（WAV → AAC m4a）
"""
import array
import math
import os
import random
import subprocess
import tempfile
import wave

RATE = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(ROOT, "VirtualPet", "VirtualPet", "Audio")
TAU = 2.0 * math.pi

BELL = ((1, 1.0), (2, 0.30), (3, 0.12))
WARM = ((1, 1.0), (2, 0.25), (3, 0.08))
SOFT = ((1, 1.0), (2, 0.20))


def note(freq, dur, amp=0.4, attack=0.005, decay=None, harmonics=SOFT, vib=0.0, vib_rate=5.0):
    """正弦音符：attack 线性升起后指数衰减；结尾 8ms 淡出防爆音"""
    if decay is None:
        decay = dur / 3.0
    n = int(RATE * dur)
    out = [0.0] * n
    phases = [(mult, h_amp) for mult, h_amp in harmonics]
    for i in range(n):
        t = i / RATE
        env = min(1.0, t / attack) if attack > 0 else 1.0
        env *= math.exp(-max(0.0, t - attack) / decay)
        tail = dur - t
        if tail < 0.008:
            env *= max(0.0, tail / 0.008)
        p = TAU * freq * t
        if vib:
            p += vib * math.sin(TAU * vib_rate * t)
        s = 0.0
        for mult, h_amp in phases:
            s += h_amp * math.sin(p * mult)
        out[i] = amp * env * s
    return out


def glide(f0, f1, dur, amp=0.35, attack=0.01, decay=None):
    """频率从 f0 线性滑到 f1 的柔和音"""
    if decay is None:
        decay = dur / 2.0
    n = int(RATE * dur)
    out = [0.0] * n
    phase = 0.0
    for i in range(n):
        t = i / RATE
        f = f0 + (f1 - f0) * (t / dur)
        phase += TAU * f / RATE
        env = min(1.0, t / attack) * math.exp(-max(0.0, t - attack) / decay)
        tail = dur - t
        if tail < 0.008:
            env *= max(0.0, tail / 0.008)
        out[i] = amp * env * math.sin(phase)
    return out


def water_noise(dur, amp=0.25, tau=0.2, smooth=0.08, seed=7):
    """低通白噪声（水声 / 气泡底噪）"""
    rng = random.Random(seed)
    n = int(RATE * dur)
    out = [0.0] * n
    y = 0.0
    for i in range(n):
        t = i / RATE
        y += smooth * (rng.uniform(-1.0, 1.0) - y)
        env = min(1.0, t / 0.01) * math.exp(-t / tau)
        out[i] = amp * env * y
    return out


def mix(buf, start_sec, samples):
    start = int(RATE * start_sec)
    for i, v in enumerate(samples):
        idx = start + i
        if 0 <= idx < len(buf):
            buf[idx] += v


def buf_for(dur):
    return [0.0] * int(RATE * dur)


# MARK: - 短音效


def sfx_tap():
    buf = buf_for(0.07)
    mix(buf, 0.0, note(1150, 0.07, amp=0.5, attack=0.002, decay=0.012, harmonics=((1, 1.0), (2, 0.25))))
    return buf


def sfx_purchase():
    buf = buf_for(0.34)
    mix(buf, 0.0, note(987.77, 0.12, amp=0.42, attack=0.003, decay=0.05, harmonics=BELL))
    mix(buf, 0.07, note(1318.51, 0.27, amp=0.40, attack=0.003, decay=0.09, harmonics=BELL))
    return buf


def sfx_feed():
    buf = buf_for(0.30)
    mix(buf, 0.0, note(540, 0.08, amp=0.40, attack=0.004, decay=0.035, harmonics=SOFT))
    mix(buf, 0.09, note(470, 0.08, amp=0.38, attack=0.004, decay=0.035, harmonics=SOFT))
    mix(buf, 0.18, note(580, 0.10, amp=0.40, attack=0.004, decay=0.045, harmonics=SOFT))
    return buf


def sfx_bath():
    buf = buf_for(0.46)
    mix(buf, 0.0, water_noise(0.46, amp=0.28, tau=0.22, smooth=0.06))
    mix(buf, 0.0, glide(480, 880, 0.42, amp=0.22, attack=0.03, decay=0.35))
    mix(buf, 0.10, note(760, 0.07, amp=0.16, attack=0.004, decay=0.03, harmonics=SOFT))
    mix(buf, 0.22, note(900, 0.07, amp=0.16, attack=0.004, decay=0.03, harmonics=SOFT))
    return buf


def sfx_play():
    buf = buf_for(0.42)
    for idx, freq in enumerate((523.25, 659.25, 783.99, 1046.50)):
        mix(buf, idx * 0.07, note(freq, 0.16, amp=0.34, attack=0.004, decay=0.07, harmonics=BELL))
    return buf


def sfx_hello():
    buf = buf_for(0.36)
    mix(buf, 0.0, note(659.25, 0.14, amp=0.38, attack=0.006, decay=0.06, harmonics=WARM))
    mix(buf, 0.11, note(880.00, 0.24, amp=0.38, attack=0.006, decay=0.09, harmonics=WARM))
    return buf


def sfx_sleep():
    buf = buf_for(0.62)
    for idx, freq in enumerate((440.00, 349.23, 293.66)):
        mix(buf, idx * 0.16, note(freq, 0.24, amp=0.30, attack=0.04, decay=0.12, harmonics=SOFT))
    return buf


def sfx_wake():
    buf = buf_for(0.38)
    mix(buf, 0.0, note(392.00, 0.14, amp=0.36, attack=0.006, decay=0.06, harmonics=WARM))
    mix(buf, 0.09, note(587.33, 0.26, amp=0.36, attack=0.006, decay=0.10, harmonics=WARM))
    return buf


def sfx_levelup():
    buf = buf_for(0.78)
    for idx, freq in enumerate((523.25, 659.25, 783.99, 1046.50)):
        mix(buf, idx * 0.09, note(freq, 0.18, amp=0.34, attack=0.004, decay=0.08, harmonics=BELL))
    mix(buf, 0.36, note(1046.50, 0.40, amp=0.26, attack=0.004, decay=0.16, harmonics=BELL))
    mix(buf, 0.36, note(1318.51, 0.40, amp=0.20, attack=0.006, decay=0.16, harmonics=BELL))
    mix(buf, 0.36, note(1567.98, 0.40, amp=0.14, attack=0.008, decay=0.16, harmonics=SOFT))
    return buf


def sfx_claim():
    buf = buf_for(0.40)
    mix(buf, 0.0, note(783.99, 0.14, amp=0.38, attack=0.004, decay=0.06, harmonics=BELL))
    mix(buf, 0.09, note(1046.50, 0.30, amp=0.38, attack=0.004, decay=0.11, harmonics=BELL))
    return buf


def sfx_sick():
    buf = buf_for(0.58)
    mix(buf, 0.0, note(466.16, 0.24, amp=0.32, attack=0.02, decay=0.12, harmonics=SOFT, vib=0.35, vib_rate=6.0))
    mix(buf, 0.20, note(392.00, 0.36, amp=0.32, attack=0.02, decay=0.16, harmonics=SOFT, vib=0.35, vib_rate=6.0))
    return buf


def sfx_heal():
    buf = buf_for(0.60)
    mix(buf, 0.0, note(659.25, 0.14, amp=0.34, attack=0.004, decay=0.06, harmonics=BELL))
    mix(buf, 0.10, note(880.00, 0.14, amp=0.34, attack=0.004, decay=0.06, harmonics=BELL))
    mix(buf, 0.20, note(1318.51, 0.38, amp=0.34, attack=0.004, decay=0.14, harmonics=BELL))
    return buf


def sfx_crack():
    buf = buf_for(0.32)
    mix(buf, 0.0, water_noise(0.12, amp=0.22, tau=0.035, smooth=0.55, seed=11))
    mix(buf, 0.0, note(1650.00, 0.06, amp=0.30, attack=0.002, decay=0.018, harmonics=BELL))
    mix(buf, 0.11, water_noise(0.16, amp=0.28, tau=0.04, smooth=0.6, seed=13))
    mix(buf, 0.11, note(1380.00, 0.08, amp=0.26, attack=0.002, decay=0.022, harmonics=BELL))
    return buf


def sfx_hatch():
    buf = buf_for(0.82)
    mix(buf, 0.0, water_noise(0.20, amp=0.30, tau=0.06, smooth=0.5, seed=17))
    mix(buf, 0.0, glide(520.00, 1040.00, 0.18, amp=0.20, attack=0.005, decay=0.10))
    for idx, freq in enumerate((523.25, 659.25, 783.99, 1046.50)):
        mix(buf, 0.12 + idx * 0.08, note(freq, 0.20, amp=0.34, attack=0.004, decay=0.085, harmonics=BELL))
    mix(buf, 0.44, note(1318.51, 0.34, amp=0.32, attack=0.005, decay=0.14, harmonics=BELL))
    return buf


# MARK: - BGM（约 19 秒可循环的舒缓音乐盒）


def bgm_main():
    unit = 0.3
    bars = [
        ((130.81, 196.00, 329.63),
         ("E5", "G5", "C6", "A5", "G5", "E5", "D5", "E5")),
        ((110.00, 164.81, 261.63),
         ("A5", "G5", "E5", "D5", "C5", "D5", "E5", "G5")),
        ((174.61, 220.00, 261.63),
         ("A5", "C6", "A5", "G5", "E5", "G5", "A5", "C6")),
        ((196.00, 246.94, 293.66),
         ("G5", "A5", "G5", "E5", "D5", "E5", "G5", "E5")),
        ((130.81, 196.00, 329.63),
         ("C6", "G5", "E5", "G5", "A5", "C6", "A5", "G5")),
        ((110.00, 164.81, 261.63),
         ("E5", "G5", "A5", "G5", "E5", "D5", "C5", "D5")),
        ((174.61, 220.00, 261.63),
         ("E5", "A5", "C6", "A5", "G5", "A5", "G5", "E5")),
        ((130.81, 196.00, 329.63),
         ("G5", "E5", "D5", "E5", "C5", "D5", "E5", "C5")),
    ]
    freq_of = {
        "C5": 523.25, "D5": 587.33, "E5": 659.25, "G5": 783.99, "A5": 880.00, "C6": 1046.50,
    }
    bar_dur = unit * 8
    total = bar_dur * len(bars)
    buf = buf_for(total)

    for bar_idx, (chord, melody) in enumerate(bars):
        bar_start = bar_idx * bar_dur
        # 和弦铺底
        for freq in chord:
            mix(buf, bar_start, note(freq, bar_dur + 0.4, amp=0.05, attack=0.5, decay=3.0, harmonics=SOFT))
        # 音乐盒旋律
        for i, name in enumerate(melody):
            mix(
                buf,
                bar_start + i * unit,
                note(freq_of[name], 0.9, amp=0.22, attack=0.004, decay=0.26, harmonics=BELL),
            )

    # 轻柔海浪底噪（缓慢起伏）
    rng = random.Random(11)
    smooth = 0.015
    y = 0.0
    for i in range(len(buf)):
        t = i / RATE
        y += smooth * (rng.uniform(-1.0, 1.0) - y)
        wave_env = 0.5 + 0.5 * math.sin(TAU * t / 6.0 - 1.2)
        buf[i] += 0.05 * wave_env * y

    # 循环接缝：首尾各 30ms 淡入淡出
    fade = int(RATE * 0.03)
    for i in range(fade):
        k = i / fade
        buf[i] *= k
        buf[-1 - i] *= k
    return buf


SFX = {
    "sfx_tap": sfx_tap,
    "sfx_purchase": sfx_purchase,
    "sfx_feed": sfx_feed,
    "sfx_bath": sfx_bath,
    "sfx_play": sfx_play,
    "sfx_hello": sfx_hello,
    "sfx_sleep": sfx_sleep,
    "sfx_wake": sfx_wake,
    "sfx_levelup": sfx_levelup,
    "sfx_claim": sfx_claim,
    "sfx_sick": sfx_sick,
    "sfx_heal": sfx_heal,
    "sfx_crack": sfx_crack,
    "sfx_hatch": sfx_hatch,
}


def write_wav(path, samples, normalize=False):
    peak = max((abs(v) for v in samples), default=1.0) or 1.0
    scale = (0.92 / peak) if normalize and peak > 0.92 else 0.92
    data = array.array(
        "h",
        (int(max(-1.0, min(1.0, v * scale)) * 32767) for v in samples),
    )
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def convert(wav_path, m4a_path, bitrate):
    subprocess.run(
        ["afconvert", "-f", "m4af", "-d", "aac", "-b", str(bitrate), wav_path, m4a_path],
        check=True,
    )


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        for name, fn in SFX.items():
            wav = os.path.join(tmp, name + ".wav")
            write_wav(wav, fn())
            convert(wav, os.path.join(OUT_DIR, name + ".m4a"), 64000)
        bgm_wav = os.path.join(tmp, "bgm_main.wav")
        write_wav(bgm_wav, bgm_main(), normalize=True)
        convert(bgm_wav, os.path.join(OUT_DIR, "bgm_main.m4a"), 96000)
    for f in sorted(os.listdir(OUT_DIR)):
        if f.endswith(".m4a"):
            size = os.path.getsize(os.path.join(OUT_DIR, f))
            print(f"{f}\t{size} bytes")


if __name__ == "__main__":
    main()
