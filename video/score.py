#!/usr/bin/env python3
"""CoolRun 介绍片 v2 的配乐/音效合成器（纯 numpy，无外部素材、无版权问题）。

思路：不做旋律，只做「垫底和声 + 极轻的脉冲 + 几个界面音效」。
理由：短介绍片的音乐一旦有旋律就容易抢戏、也最容易显得廉价；
慢速和弦铺底 + 段落切换点上的低频撞击，跟画面节奏咬合就够了。

用法：
    python3 video/score.py                    # 出 video/score.wav
    python3 video/score.py --out x.wav

段落与画面严格对齐（见 render_v2.py 的时间轴）：
    0.00 钩子  / 2.55 菜单栏落下 / 6.90 面板弹出 / 10.60 金价
    14.95 搜索 / 19.25 助手 / 23.65 九宫格 / 27.60 收尾
"""
import argparse
import wave

import numpy as np

SR = 48000
DUR = 32.0
N = int(DUR * SR)

# ---------------------------------------------------------------- 音高表
NOTE = {
    "A2": 110.00, "C3": 130.81, "E3": 164.81, "G3": 196.00,
    "F2": 87.31, "B3": 246.94, "G2": 98.00, "B2": 123.47, "D3": 146.83,
}
CHORD = {
    "Am7": ["A2", "C3", "E3", "G3"],
    "Fmaj7": ["F2", "A2", "C3", "E3"],
    "Cmaj7": ["C3", "E3", "G3", "B3"],
    "G": ["G2", "B2", "D3", "G3"],
}

# (起始, 结束, 和弦)
SECTIONS = [
    (0.00, 3.10, "Am7"),
    (3.10, 7.60, "Fmaj7"),
    (7.60, 11.30, "Cmaj7"),
    (11.30, 15.50, "Fmaj7"),
    (15.50, 19.70, "Am7"),
    (19.70, 23.90, "Cmaj7"),
    (23.90, 28.00, "G"),
    (28.00, 32.00, "Am7"),
]

rng = np.random.default_rng(7)


def fade(idx, n_in, n_out, total):
    """三角窗：进入淡入、离开淡出（单位=采样点）。"""
    env = np.ones(len(idx))
    if n_in > 0:
        k = np.clip(idx / n_in, 0, 1)
        env *= k
    if n_out > 0:
        k = np.clip((total - idx) / n_out, 0, 1)
        env *= k
    return env


def lowpass(x, cutoff, order=1.0):
    """频域软低通，避免样本级 IIR 循环。"""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    resp = 1.0 / (1.0 + (f / cutoff) ** (2 * order))
    return np.fft.irfft(spec * resp, len(x))


def place(buf, start, sig, gain=1.0, pan=0.0):
    """把 sig 叠进立体声 buf（pan: -1 左 … +1 右）。"""
    i0 = max(0, int(start * SR))
    i1 = min(N, i0 + len(sig))
    if i1 <= i0:
        return
    s = sig[: i1 - i0] * gain
    gl = np.sqrt((1 - pan) / 2)
    gr = np.sqrt((1 + pan) / 2)
    buf[i0:i1, 0] += s * gl * 1.414
    buf[i0:i1, 1] += s * gr * 1.414


# ---------------------------------------------------------------- 1. 铺底和声
pad = np.zeros((N, 2))
for si, (a, b, name) in enumerate(SECTIONS):
    i0, i1 = int(a * SR), int(b * SR)
    idx = np.arange(i1 - i0)
    t = idx / SR
    # 前后各 0.7s 交叠，和弦之间自然过渡
    env = fade(idx, int(0.7 * SR), int(0.7 * SR), len(idx))
    env = env ** 1.4
    for k, nt in enumerate(CHORD[name]):
        f0 = NOTE[nt]
        # 两个轻微失谐的振荡器，得到缓慢的「呼吸」拍频
        for det in (-0.0016, 0.0016):
            f = f0 * (1 + det)
            sig = (np.sin(2 * np.pi * f * t + k)
                   + 0.32 * np.sin(2 * np.pi * 2 * f * t)
                   + 0.10 * np.sin(2 * np.pi * 3 * f * t))
            sig *= 0.5 + 0.5 * np.sin(2 * np.pi * (0.07 + 0.02 * k) * t + k * 2)
            g = 0.150 / (1 + 0.45 * k)
            # 低音偏左、高音偏右，铺开一点声场
            pan = -0.35 + 0.28 * k
            gl = np.sqrt((1 - pan) / 2)
            gr = np.sqrt((1 + pan) / 2)
            pad[i0:i1, 0] += sig * env * g * gl * 1.414
            pad[i0:i1, 1] += sig * env * g * gr * 1.414

pad = np.stack([lowpass(pad[:, 0], 1600), lowpass(pad[:, 1], 1600)], axis=1)

# ---------------------------------------------------------------- 2. 低音
bass = np.zeros((N, 2))
for a, b, name in SECTIONS:
    root = NOTE[CHORD[name][0]] / 2
    i0, i1 = int(a * SR), int(b * SR)
    idx = np.arange(i1 - i0)
    t = idx / SR
    env = fade(idx, int(0.9 * SR), int(0.9 * SR), len(idx))
    sig = np.sin(2 * np.pi * root * t) + 0.25 * np.sin(2 * np.pi * 2 * root * t)
    sig *= env * 0.16
    bass[i0:i1, 0] += sig
    bass[i0:i1, 1] += sig

# ---------------------------------------------------------------- 3. 脉冲
pulse = np.zeros((N, 2))
beat = 60.0 / 96.0          # 96 BPM
t0, t1 = 6.90, 27.60
n_beats = int((t1 - t0) / beat)
for i in range(n_beats):
    t = t0 + i * beat
    if t >= t1:
        break
    strong = (i % 4 == 0)
    # 轻点的木质脉冲
    ln = int(0.10 * SR)
    tt = np.arange(ln) / SR
    f = 420 if strong else 620
    click = np.sin(2 * np.pi * f * tt) * np.exp(-tt * 55)
    click += rng.normal(0, 1, ln) * np.exp(-tt * 180) * 0.25
    place(pulse, t, click, 0.085 if strong else 0.045, pan=0.12)
    if strong:
        # 每四拍一个很轻的低频心跳
        ln2 = int(0.5 * SR)
        tt2 = np.arange(ln2) / SR
        thump = np.sin(2 * np.pi * (72 - 26 * tt2 / 0.5) * tt2) * np.exp(-tt2 * 9)
        place(pulse, t, thump, 0.20, pan=0.0)

# ---------------------------------------------------------------- 4. 音效
fx = np.zeros((N, 2))


def whoosh(dur, f_from, f_to, amp):
    ln = int(dur * SR)
    tt = np.arange(ln) / SR
    noise = rng.normal(0, 1, ln)
    noise = lowpass(noise, f_to, 1.2)
    # 频域再做一次随时间变化的粗略扫频：分三段滤波后拼接
    out = np.zeros(ln)
    step = ln // 24
    for i in range(24):
        a, b = i * step, (i + 1) * step if i < 23 else ln
        fc = f_from + (f_to - f_from) * (i / 23.0)
        seg = lowpass(noise[a:b], fc, 1.0)
        out[a:b] = seg
    env = np.sin(np.pi * np.clip(tt / dur, 0, 1)) ** 1.6
    return out * env * amp


# 面板弹出：一段上扬的气流 + 低频撞击
place(fx, 6.28, whoosh(0.95, 700, 4200, 0.16), 1.0, pan=0.45)
ln = int(0.9 * SR)
tt = np.arange(ln) / SR
boom = np.sin(2 * np.pi * (88 - 46 * np.clip(tt / 0.35, 0, 1)) * tt) * np.exp(-tt * 5.5)
place(fx, 6.90, boom, 0.34, pan=0.35)

# 菜单栏落下：极轻的一声「嗒」
ln = int(0.18 * SR)
tt = np.arange(ln) / SR
tick = np.sin(2 * np.pi * 1400 * tt) * np.exp(-tt * 90)
place(fx, 2.56, tick, 0.10, pan=0.55)

# 状态项亮起 / 金价数字滚动
place(fx, 4.10, tick * 0.8, 0.09, pan=0.55)
place(fx, 10.62, whoosh(0.45, 1800, 5200, 0.075), 1.0, pan=0.40)

# 搜索框聚焦
ln = int(0.22 * SR)
tt = np.arange(ln) / SR
blip = np.sin(2 * np.pi * 960 * tt) * np.exp(-tt * 42)
place(fx, 14.98, blip, 0.11, pan=0.30)

# 收尾：面板收起的气流 + 一段明亮的长尾
place(fx, 27.55, whoosh(0.7, 3000, 600, 0.12), 1.0, pan=0.40)
ln = int(2.4 * SR)
tt = np.arange(ln) / SR
bellsig = np.zeros(ln)
for k, nt in enumerate(["A2", "E3", "A2", "C3"]):
    f = NOTE[nt] * (2 if k % 2 else 4)
    bellsig += np.sin(2 * np.pi * f * tt) * np.exp(-tt * (2.2 + 0.7 * k)) * (0.5 ** k)
place(fx, 28.30, bellsig, 0.085, pan=-0.1)

# ---------------------------------------------------------------- 5. 混响（多抽头）
def reverb(x, taps=((0.037, 0.30), (0.061, 0.24), (0.089, 0.19),
                   (0.127, 0.14), (0.173, 0.10), (0.229, 0.07))):
    out = x.copy()
    for delay, g in taps:
        d = int(delay * SR)
        out[d:] += x[:-d] * g
    return out


wet = reverb(pad * 0.55 + fx * 0.9)
mix = pad + bass + pulse + fx + wet * 0.55

# ---------------------------------------------------------------- 6. 收尾电平
def eq(x):
    """低频收一点（笔记本喇叭放不出 55Hz）、中高频抬一点。"""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    gain = np.ones_like(f)
    gain *= 1.0 / (1.0 + (110.0 / np.maximum(f, 1e-6)) ** 3) ** 1.0 * 0.42 + 0.58
    gain *= 1.0 + 0.35 * np.exp(-((np.log(np.maximum(f, 1e-6) / 1800.0)) ** 2) / 0.35)
    gain *= 1.0 / (1.0 + (f / 15000.0) ** 4)
    return np.fft.irfft(spec * gain, len(x))


mix[:, 0] = eq(mix[:, 0])
mix[:, 1] = eq(mix[:, 1])
# 开头 0.3s / 结尾 1.2s 淡入淡出
n_in, n_out = int(0.30 * SR), int(1.20 * SR)
mix[:n_in] *= np.linspace(0, 1, n_in)[:, None] ** 1.5
mix[-n_out:] *= np.linspace(1, 0, n_out)[:, None] ** 1.2

rms = np.sqrt((mix ** 2).mean())
peak = np.abs(mix).max()
target_rms = 0.102
mix *= target_rms / max(rms, 1e-9)
if np.abs(mix).max() > 0.89:
    mix *= 0.89 / np.abs(mix).max()

print(f"rms={np.sqrt((mix ** 2).mean()):.4f} peak={np.abs(mix).max():.3f} "
      f"(≈{20 * np.log10(np.abs(mix).max()):.1f} dBFS peak)")

pcm = np.clip(mix, -1, 1)
pcm = (pcm * 32767).astype("<i2")

ap = argparse.ArgumentParser()
ap.add_argument("--out", default="video/score.wav")
a = ap.parse_args()
with wave.open(a.out, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(pcm.tobytes())
print("wrote", a.out, f"{len(pcm) / SR:.2f}s")
