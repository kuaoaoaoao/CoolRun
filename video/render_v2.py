#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""CoolRun 介绍片 v2 —— 逐帧程序化渲染（Pillow + numpy，管道喂 ffmpeg）。

用法：
    python3 video/render_v2.py --probe 1.8,8.2,12.0    # 只出静帧，核对版式
    python3 video/render_v2.py --frames 60             # 只渲前 60 帧
    python3 video/render_v2.py                         # 整片（无音轨）

v1 → v2 的改动：
  · 版面按当前代码重画：面板 360×536（内容 344×520 + 8pt 外边距），
    顶部是「图标 + 文字」的横向标签栏，默认只显示四个模块 + ⋯，
    不再是 v1 那种竖排导轨（那是更早的设计）。
  · 一个连续镜头：菜单栏落下 → 面板从状态项长出 → 内容逐段推进 → 收回。
  · 排版：左侧统一边距的陈述句 + 等宽数字 + 细竖线，金色只跟金价绑定。
"""

import math
import os
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

# ---------------------------------------------------------------- 基本参数

W, H = 1920, 1080
SS = 1.5                      # 超采样：世界坐标 → 画布像素
FPS = 30
DUR = 32.0

PS = 1.6                      # 面板放大倍数（真实 360×536 → 576×858）
PW, PH = 360 * PS, 536 * PS
PX, PY = 1920 - PW - 152, 96
RADIUS = 15 * PS
MB_H = 46                     # 菜单栏高度

# ---------------------------------------------------------------- 配色

DESK = (10, 13, 18)
DESK_HI = (26, 33, 45)
GLASS = (26, 31, 42)
TEXT = (237, 242, 247)
DIM = (140, 151, 166)
GOLD = (222, 150, 48)
GREEN = (52, 199, 102)
RED = (242, 84, 84)
BLUE = (94, 168, 255)
CYAN = (92, 200, 214)

SF = "/System/Library/Fonts/SFNS.ttf"
SFM = "/System/Library/Fonts/SFNSMono.ttf"
CJK = "/System/Library/Fonts/Hiragino Sans GB.ttc"

_fonts = {}


def FF(size, weight="Regular", mono=False, cjk=False):
    size = max(6, int(round(size)))
    key = (size, weight, mono, cjk)
    if key in _fonts:
        return _fonts[key]
    if cjk:
        f = ImageFont.truetype(CJK, size, index=2 if weight in ("Bold", "Heavy", "Semibold") else 0)
    else:
        f = ImageFont.truetype(SFM if mono else SF, size)
        try:
            f.set_variation_by_name(weight)
        except Exception:
            pass
    _fonts[key] = f
    return f


# ---------------------------------------------------------------- 数值工具


def clamp(x, a=0.0, b=1.0):
    return a if x < a else (b if x > b else x)


def lerp(a, b, t):
    return a + (b - a) * t


def seg(t, a, b):
    if b <= a:
        return 1.0 if t >= b else 0.0
    return clamp((t - a) / (b - a))


def eo(x):
    x = clamp(x)
    return 1 - (1 - x) ** 3


def eio(x):
    x = clamp(x)
    return 4 * x ** 3 if x < 0.5 else 1 - ((-2 * x + 2) ** 3) / 2


def spring(x):
    x = clamp(x)
    if x >= 1:
        return 1.0
    return 1 - math.exp(-7.5 * x) * math.cos(9.5 * x)


def smoothstep(x):
    x = clamp(x)
    return x * x * (3 - 2 * x)


def alpha(c, a):
    return (c[0], c[1], c[2], int(round(255 * clamp(a))))


def interp_keys(t, keys):
    if t <= keys[0][0]:
        return keys[0][1]
    for i in range(len(keys) - 1):
        t0, v0 = keys[i]
        t1, v1 = keys[i + 1]
        if t0 <= t <= t1:
            return lerp(v0, v1, smoothstep((t - t0) / (t1 - t0)))
    return keys[-1][1]


# ---------------------------------------------------------------- 绘制封装


class D(object):
    """按世界坐标作画：k = 每世界单位多少像素；cam = (zoom, ox, oy)。"""

    def __init__(self, img, k, cam=None):
        self.img = img
        self.d = ImageDraw.Draw(img, "RGBA")
        self.k = k
        self.cam = cam

    def P(self, x, y):
        if self.cam:
            z, ox, oy = self.cam
            return (((x - 960) * z + 960 + ox) * self.k,
                    ((y - 540) * z + 540 + oy) * self.k)
        return x * self.k, y * self.k

    def S(self, v):
        return v * (self.cam[0] if self.cam else 1.0) * self.k

    def box(self, x, y, w, h):
        x1, y1 = self.P(x, y)
        return x1, y1, x1 + self.S(w), y1 + self.S(h)

    def rr(self, x, y, w, h, r, fill=None, outline=None, width=1.0):
        x1, y1, x2, y2 = self.box(x, y, w, h)
        rad = max(0.0, min(self.S(r), (x2 - x1) / 2, (y2 - y1) / 2))
        if fill is not None or outline is not None:
            self.d.rounded_rectangle([x1, y1, x2 - 1, y2 - 1], radius=rad, fill=fill,
                                     outline=outline,
                                     width=max(1, int(round(self.S(width)))))

    def rect(self, x, y, w, h, fill):
        x1, y1, x2, y2 = self.box(x, y, w, h)
        self.d.rectangle([x1, y1, x2 - 1, y2 - 1], fill=fill)

    def ell(self, cx, cy, rx, ry, fill=None, outline=None, width=1.0):
        x1, y1 = self.P(cx - rx, cy - ry)
        x2, y2 = self.P(cx + rx, cy + ry)
        self.d.ellipse([x1, y1, x2 - 1, y2 - 1], fill=fill, outline=outline,
                       width=max(1, int(round(self.S(width)))))

    def line(self, pts, fill, width=1.0):
        self.d.line([self.P(x, y) for x, y in pts], fill=fill,
                    width=max(1, int(round(self.S(width)))), joint="curve")

    def poly(self, pts, fill):
        self.d.polygon([self.P(x, y) for x, y in pts], fill=fill)

    def _text(self, px, py, s, font, fill, anchor="lm"):
        """Pillow 11 的 ImageDraw(..., "RGBA") 会**忽略文字自带的 alpha**
        （实测 alpha 0/60/128/255 画出来一模一样）。于是所有文字都硬邦邦地
        整块出现，淡入淡出全丢。这里改成「临时 RGBA 图层 + 掩膜粘贴」，
        让 alpha 真正参与混合。"""
        if not (len(fill) == 4 and fill[3] < 255):
            self.d.text((px, py), s, font=font, fill=fill, anchor=anchor)
            return
        if fill[3] <= 0:
            return
        bb = self.d.textbbox((px, py), s, font=font, anchor=anchor)
        pad = 3
        x0, y0 = int(bb[0]) - pad, int(bb[1]) - pad
        x1, y1 = int(bb[2]) + pad + 1, int(bb[3]) + pad + 1
        iw, ih = self.img.size
        cz0, cz1 = max(0, x0), max(0, y0)
        cz2, cz3 = min(iw, x1), min(ih, y1)
        if cz2 <= cz0 or cz3 <= cz1:
            return
        tmp = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        ImageDraw.Draw(tmp).text((px - x0, py - y0), s, font=font,
                                 fill=(fill[0], fill[1], fill[2], fill[3]), anchor=anchor)
        tmp = tmp.crop((cz0 - x0, cz1 - y0, cz2 - x0, cz3 - y0))
        self.img.paste(tmp.convert("RGB"), (cz0, cz1), tmp.getchannel("A"))

    def txt(self, x, y, s, size, fill, weight="Regular", mono=False, cjk=False, anchor="lm"):
        f = FF(self.S(size), weight, mono, cjk)
        px, py = self.P(x, y)
        self._text(px, py, s, f, fill, anchor)

    def twidth(self, s, size, weight="Regular", mono=False, cjk=False):
        f = FF(self.S(size), weight, mono, cjk)
        return self.d.textlength(s, font=f) / self.S(1)

    def runs(self, s):
        """把字符串切成「中日韩」与「其它」两类连续片段。"""
        out, cur, cur_cjk = [], "", None
        for ch in s:
            is_cjk = ord(ch) > 0x2E7F
            if cur_cjk is None or is_cjk == cur_cjk:
                cur += ch
                cur_cjk = is_cjk
            else:
                out.append((cur, cur_cjk))
                cur, cur_cjk = ch, is_cjk
        if cur:
            out.append((cur, cur_cjk))
        return out

    def mtext(self, x, y, s, size, fill, weight="Regular", mono=False, anchor="lm"):
        """混排：中文走 Hiragino，其余走 SF / SF Mono（⌘⌥ 这类符号只有 SF 有）。"""
        px, py = self.P(x, y)
        for run, is_cjk in self.runs(s):
            f = FF(self.S(size), weight, mono and not is_cjk, is_cjk)
            self._text(px, py, run, f, fill,
                        anchor="lm" if anchor == "lm" else "rm")
            w = self.d.textlength(run, font=f)
            px += w if anchor == "lm" else -w
        return px

    def tracked(self, x, y, s, size, fill, track=2.0, weight="Medium"):
        px, py = self.P(x, y)
        for ch in s:
            is_cjk = ord(ch) > 0x2E7F
            f = FF(self.S(size), weight, not is_cjk, is_cjk)
            self._text(px, py, ch, f, fill, "lm")
            px += self.d.textlength(ch, font=f) + self.S(track)


# ---------------------------------------------------------------- 镜头

CAM_KEYS = [(0.0, 1.000, 0, 0), (2.6, 1.015, 0, -4), (6.2, 1.005, 0, 0),
            (7.8, 1.045, -6, -8), (10.6, 1.055, -8, -10), (14.8, 1.020, 0, -4),
            (19.2, 1.040, -6, -8), (23.6, 1.010, 0, -2), (27.8, 1.000, 0, 0),
            (31.0, 1.030, 0, -6)]


def cam(t):
    return (interp_keys(t, [(k[0], k[1]) for k in CAM_KEYS]),
            interp_keys(t, [(k[0], k[2]) for k in CAM_KEYS]),
            interp_keys(t, [(k[0], k[3]) for k in CAM_KEYS]))


# ---------------------------------------------------------------- 背景 / 投影


def make_bg():
    w, h = int(W * SS), int(H * SS)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    cx, cy = w * 0.74, h * 0.30
    r = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) / (w * 0.62)
    t = np.clip(r, 0, 1)[..., None]
    img = np.array(DESK, np.float32)[None, None, :] * (1 - t) + \
        np.array(DESK_HI, np.float32)[None, None, :] * t
    grid = np.zeros((h, w), np.float32)
    step = int(64 * SS)
    grid[::step, :] = 1.0
    grid[:, ::step] = 1.0
    img += grid[..., None] * 7.0
    vig = np.clip(1.0 - (r * 0.85) ** 2, 0, 1)[..., None]
    img *= 0.55 + 0.45 * vig
    rs = np.random.RandomState(7)
    img += rs.normal(0, 1.6, (h, w, 1)).astype(np.float32)
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


def make_shadow():
    m = 120
    img = Image.new("RGBA", (int((PW + 2 * m) * SS), int((PH + 2 * m) * SS)), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x0, y0 = m * SS, (m + 8) * SS
    d.rounded_rectangle([x0, y0, x0 + PW * SS, y0 + PH * SS],
                        radius=RADIUS * SS, fill=(0, 0, 0, 150))
    return img.filter(ImageFilter.GaussianBlur(34 * SS)), m


GLOWS = {}
GLOW_SOLID = {}

SECTION_W = [("monitor", 6.9, 10.6, (58, 190, 140)),
             ("gold", 10.6, 14.85, (216, 146, 52)),
             ("search", 14.95, 19.15, (92, 160, 250)),
             ("ai", 19.25, 23.5, (210, 150, 70)),
             ("wall", 23.65, 27.6, (150, 165, 195))]


def make_glow(color):
    w, h = 360, 202
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    d2 = ((xx / w * 1920 - 1240) ** 2 + (yy / h * 1080 - 430) ** 2) / (760.0 ** 2)
    a = np.clip(1 - d2, 0, 1) ** 2.4
    img = Image.new("L", (w, h))
    img.putdata((a * 255).astype(np.uint8).flatten().tolist())
    return img


def section_weights(t):
    out = []
    for mode, a, b, color in SECTION_W:
        w = clamp(seg(t, a - 0.35, a + 0.1)) * (1 - clamp(seg(t, b - 0.1, b + 0.35)))
        if w > 0.004:
            out.append((mode, w, color))
    return out


def apply_glow(canvas, t):
    total = 0.0
    for mode, w, color in section_weights(t):
        total += w
        if mode not in GLOWS:
            GLOWS[mode] = make_glow(color)
            GLOW_SOLID[mode] = Image.new("RGB", canvas.size, color)
        m = GLOWS[mode].point(lambda v, w=w: int(v * w * 0.30))
        m = m.resize(canvas.size, Image.BILINEAR)
        canvas.paste(GLOW_SOLID[mode], (0, 0), m)


BG = None
SHADOW = None


# ---------------------------------------------------------------- 菜单栏


def mb_y(t):
    return lerp(-MB_H - 4, 0, spring(seg(t, 2.55, 3.45)))


def draw_menu_bar(d, t, price, price_alpha, glow):
    if t < 2.5:
        return
    y = mb_y(t)
    d.rect(0, y, W, MB_H, (16, 20, 27, 235))
    d.line([(0, y + MB_H), (W, y + MB_H)], (255, 255, 255, 16), 1)
    ax, ay = 44, y + MB_H / 2
    d.ell(ax, ay - 1, 6.2, 7.2, fill=(210, 215, 222, 200))
    d.ell(ax + 3.4, ay - 5.6, 3.4, 3.4, fill=(210, 215, 222, 200))
    x = ax + 18
    for i, s in enumerate(("访达", "文件", "编辑", "显示")):
        d.txt(x, ay, s, 14, (198, 205, 214, 190 if i == 0 else 140), cjk=True)
        x += 40 if i == 0 else 38
    rx = W - 36
    d.txt(rx, ay, "20:16", 14, (205, 212, 221, 190), mono=True, anchor="rm")
    rx -= 62
    d.rr(rx - 26, ay - 6, 24, 12, 3, outline=(200, 207, 216, 150), width=1)
    d.rect(rx - 24.5, ay - 4.5, 15, 9, (200, 207, 216, 150))
    rx -= 74
    for rr_ in (3.0, 6.0, 9.0):
        d.d.arc([*d.P(rx - rr_, ay - rr_ * 0.55), *d.P(rx + rr_, ay + rr_ * 0.55)],
                start=200, end=340, fill=(200, 207, 216, 130),
                width=max(1, int(2 * d.S(1))))
    ix = rx - 96
    if glow > 0.01:
        d.ell(ix - 4, ay, 19, 19, fill=(GOLD[0], GOLD[1], GOLD[2], int(30 * glow)))
    d.ell(ix, ay, 7.4, 7.4, fill=alpha(GOLD, 0.95))
    d.ell(ix, ay, 4.2, 4.2, fill=(30, 26, 18, 255))
    if price_alpha > 0.01:
        d.txt(ix + 14, ay, "¥%.2f" % price, 13.5,
              (236, 226, 205, int(240 * price_alpha)), mono=True)


# ---------------------------------------------------------------- 面板小件


def card(d, x, y, w, h, am=1.0, radius=10):
    s = PS
    d.rr(x, y, w, h, radius * s, fill=(255, 255, 255, int(9 * am)))
    d.rr(x, y, w, h, radius * s, outline=(255, 255, 255, int(16 * am)), width=1)


def mono_num(d, x, y, v, size, color, am=1.0, fmt="%.0f", suffix="", anchor="lm"):
    d.txt(x, y, fmt % v + suffix, size, alpha(color, am), weight="Medium",
          mono=True, anchor=anchor)


def spark(d, x, y, w, h, data, grow, color, am=1.0):
    n = len(data)
    cnt = max(2, int(round(n * clamp(grow))))
    pts = [(x + w * i / (n - 1), y + h - h * data[i]) for i in range(cnt)]
    if len(pts) > 2:
        d.poly(pts + [(pts[-1][0], y + h), (pts[0][0], y + h)],
               (color[0], color[1], color[2], int(26 * am)))
    d.line(pts, alpha(color, am), 2.0)
    return pts


def tab_bar(d, t, active, t0=6.80):
    """顶部标签栏：11pt 字号、图标+文字、选中浅底；默认只四个模块 + ⋯。"""
    s = PS
    tabs = [("监控", "monitor"), ("金价", "gold"), ("备忘录", "notes"), ("剪切板", "clipboard")]
    x, y, h = 8 * s, 7 * s, 29 * s
    glyph = {"monitor": "monitor", "gold": "gold", "notes": "notes", "clipboard": "clip"}
    for i, (name, key) in enumerate(tabs):
        a = eo(seg(t, t0 + i * 0.075, t0 + i * 0.075 + 0.34))
        if a <= 0.001:
            continue
        tw = d.twidth(name, 11, "Medium", cjk=True)
        w = max(46 * s, tw + 30 * s)
        yy = y + h / 2 - (1 - a) * 6
        sel = (key == active)
        col = alpha(GOLD, 0.95 * a) if sel else (168, 177, 190, int(230 * a))
        if sel:
            d.rr(x, yy - h / 2, w, h, 6 * s,
                 fill=(GOLD[0], GOLD[1], GOLD[2], int(40 * a)))
        icon(d, glyph[key], x + 12 * s, yy, 6.0 * s, col)
        d.txt(x + 22 * s, yy, name, 11, col,
              weight="Semibold" if sel else "Medium", cjk=True)
        x += w + 2 * s
    # 「更多模块」
    for i in range(3):
        d.ell(x + 10 * s + i * 3.4 * s, y + h / 2, 1.3 * s, 1.3 * s,
              fill=(150, 160, 174, 200))
    # 搜索
    d.ell(PW - 26 * s, y + h / 2 - 0.6 * s, 4.6 * s, 4.6 * s,
          outline=(150, 160, 174, 200), width=1.3)
    d.line([(PW - 22.6 * s, y + h / 2 + 2.6 * s), (PW - 19.4 * s, y + h / 2 + 6 * s)],
           (150, 160, 174, 200), 1.3)


# ---------------------------------------------------------------- 图标


def icon(d, kind, cx, cy, s, col):
    lw = max(1.0, s * 0.13)
    if kind == "today":
        d.ell(cx, cy, s * 0.32, s * 0.32, outline=col, width=lw)
        for i in range(8):
            a = i * math.pi / 4
            d.line([(cx + math.cos(a) * s * 0.48, cy + math.sin(a) * s * 0.48),
                    (cx + math.cos(a) * s * 0.66, cy + math.sin(a) * s * 0.66)], col, lw)
    elif kind == "monitor":
        for i, hh in enumerate((0.34, 0.6, 0.9)):
            d.rr(cx - s * 0.42 + i * s * 0.42, cy + s * 0.45 - s * hh,
                 s * 0.24, s * hh, s * 0.09, fill=col)
    elif kind == "gold":
        d.txt(cx, cy, "¥", s * 1.2, col, weight="Semibold", anchor="mm")
    elif kind == "calendar":
        d.rr(cx - s * 0.66, cy - s * 0.55, s * 1.32, s * 1.2, s * 0.2, outline=col, width=lw)
        d.line([(cx - s * 0.66, cy - s * 0.18), (cx + s * 0.66, cy - s * 0.18)], col, lw)
        d.ell(cx - s * 0.26, cy + s * 0.26, s * 0.08, s * 0.08, fill=col)
        d.ell(cx + s * 0.26, cy + s * 0.26, s * 0.08, s * 0.08, fill=col)
    elif kind == "english":
        d.txt(cx, cy, "Aa", s * 1.0, col, weight="Medium", anchor="mm")
    elif kind == "notes":
        d.rr(cx - s * 0.58, cy - s * 0.66, s * 1.16, s * 1.32, s * 0.18, outline=col, width=lw)
        for i in range(3):
            yy = cy - s * 0.26 + i * s * 0.3
            d.line([(cx - s * 0.3, yy), (cx + s * 0.3, yy)], col, lw)
    elif kind == "clip":
        d.rr(cx - s * 0.52, cy - s * 0.56, s * 1.04, s * 1.26, s * 0.18, outline=col, width=lw)
        d.rr(cx - s * 0.2, cy - s * 0.76, s * 0.4, s * 0.26, s * 0.09, fill=col)
    elif kind == "diag":
        d.line([(cx - s * 0.8, cy), (cx - s * 0.32, cy), (cx - s * 0.08, cy - s * 0.55),
                (cx + s * 0.18, cy + s * 0.55), (cx + s * 0.4, cy), (cx + s * 0.8, cy)],
               col, lw)
    elif kind == "gear":
        d.ell(cx, cy, s * 0.34, s * 0.34, outline=col, width=lw)
        for i in range(6):
            ang = i * math.pi / 3
            d.line([(cx + math.cos(ang) * s * 0.5, cy + math.sin(ang) * s * 0.5),
                    (cx + math.cos(ang) * s * 0.78, cy + math.sin(ang) * s * 0.78)], col, lw)
    elif kind == "ai":
        d.ell(cx, cy, s * 0.46, s * 0.46, outline=col, width=lw)
        for dx, dy, r in ((0, -s * 0.86, 0.15), (s * 0.8, -s * 0.14, 0.11),
                          (-s * 0.76, s * 0.32, 0.09)):
            d.ell(cx + dx, cy + dy, s * r, s * r, fill=col)
    else:
        d.ell(cx, cy, s * 0.46, s * 0.46, fill=col)


# ---------------------------------------------------------------- 面板内容


def content_monitor(d, t, x, y, w, h, p):
    s = PS
    a = eo(seg(p, 0.02, 0.4))
    card(d, x, y, w, 128 * s, a)
    d.txt(x + 14 * s, y + 15 * s, "负载概览", 10.5, (150, 160, 174, int(240 * a)),
          weight="Medium", cjk=True)
    d.txt(x + w - 14 * s, y + 15 * s, "实时", 10, (120, 130, 145, int(220 * a)),
          cjk=True, anchor="rm")
    cpu = 0.42 * eo(seg(p, 0.10, 0.72))
    mem = 0.68 * eo(seg(p, 0.16, 0.80))
    ch1 = [0.30 + 0.11 * math.sin(i * 0.7 + 0.4) + 0.05 * math.sin(i * 1.9) for i in range(28)]
    ch2 = [0.55 + 0.09 * math.sin(i * 0.45 + 1.2) + 0.05 * math.cos(i * 1.3) for i in range(28)]
    grow = eo(seg(p, 0.12, 0.85))
    cx0 = x + 52 * s
    cw = w - 52 * s - 70 * s
    spark(d, cx0, y + 34 * s, cw, 26 * s, ch1, grow, GREEN, a)
    spark(d, cx0, y + 72 * s, cw, 26 * s, ch2, grow, CYAN, a)
    d.txt(x + 14 * s, y + 40 * s, "CPU", 10, (162, 172, 186, int(235 * a)), weight="Medium")
    d.txt(x + 14 * s, y + 78 * s, "内存", 10, (162, 172, 186, int(235 * a)), cjk=True)
    mono_num(d, x + w - 14 * s, y + 40 * s, cpu * 100, 18, GREEN, a, "%.0f", "%", "rm")
    mono_num(d, x + w - 14 * s, y + 78 * s, mem * 100, 18, CYAN, a, "%.0f", "%", "rm")

    rows = [("储存", 0.71, "%", 0.18), ("电池", 0.45, "%", 0.23),
            ("温度", 0.48, "°C", 0.28), ("网络", None, "", 0.33),
            ("运行时间", None, "", 0.38)]
    for i, (k, v, unit, dl) in enumerate(rows):
        aa = eo(seg(p, dl, dl + 0.4))
        yy = y + 140 * s + i * 38 * s - (1 - aa) * 8 * s
        card(d, x, yy, w, 31 * s, aa, radius=9)
        d.txt(x + 14 * s, yy + 15.5 * s, k, 10.5, (170, 180, 193, int(240 * aa)), cjk=True)
        if k == "温度":
            mono_num(d, x + w - 14 * s, yy + 15.5 * s, 48 / 1.0, 12.5, GOLD, aa, "%.0f", "°C", "rm")
        elif k == "网络":
            d.txt(x + w - 14 * s, yy + 15.5 * s, "↓16.5 KB/s", 11, alpha(BLUE, aa),
                  mono=True, anchor="rm")
        elif k == "运行时间":
            d.mtext(x + w - 14 * s, yy + 15.5 * s, "1 天 9 时", 10.5,
                    (190, 199, 212, int(240 * aa)), anchor="rm")
        else:
            barw = w - 118 * s
            d.rr(x + 62 * s, yy + 13 * s, barw, 5 * s, 2.5 * s,
                 fill=(255, 255, 255, int(14 * aa)))
            d.rr(x + 62 * s, yy + 13 * s,
                 max(3 * s, barw * eo(seg(p, dl + 0.1, dl + 0.75)) * v / 0.9), 5 * s, 2.5 * s,
                 fill=alpha(GREEN if v < 0.6 else GOLD, aa))
            mono_num(d, x + w - 14 * s, yy + 15.5 * s, v * 100, 12.5,
                     GREEN if v < 0.6 else GOLD, aa, "%.0f", "%", "rm")

    aa = eo(seg(p, 0.44, 0.82))
    d.txt(x, y + 344 * s, "进程 TOP 3", 10, (140, 150, 164, int(230 * aa)), cjk=True)
    for i, (n, v) in enumerate([("WindowServer", "12.4%"), ("Xcode", "8.1%"), ("CoolRun", "2.3%")]):
        ab = eo(seg(p, 0.48 + i * 0.06, 0.82 + i * 0.06))
        yy = y + 364 * s + i * 23 * s
        d.txt(x + 2 * s, yy, n, 10.5, (188, 197, 210, int(240 * ab)))
        d.txt(x + w - 2 * s, yy, v, 10.5, (150, 160, 174, int(230 * ab)), mono=True, anchor="rm")


GOLD_DATA = [0.32, 0.30, 0.36, 0.34, 0.41, 0.38, 0.44, 0.47, 0.43, 0.49, 0.52, 0.48,
             0.55, 0.51, 0.58, 0.62, 0.57, 0.63, 0.68, 0.64, 0.71, 0.69, 0.75, 0.72,
             0.79, 0.83, 0.80, 0.88]


def content_gold(d, t, x, y, w, h, p):
    s = PS
    a = eo(seg(p, 0.02, 0.35))
    d.txt(x, y + 4 * s, "浙商积存金", 12.5, (205, 213, 224, int(250 * a)),
          weight="Semibold", cjk=True)
    d.txt(x + w, y + 4 * s, "刚刚更新", 9.5, (132, 142, 156, int(220 * a)), cjk=True, anchor="rm")
    price = 1082.45 * eo(seg(p, 0.06, 0.62))
    pstr = "%.2f" % price
    d.txt(x, y + 30 * s, "¥", 19, alpha(GOLD, 0.9 * a), weight="Medium")
    d.txt(x + 14 * s, y + 30 * s, pstr, 34, (240, 244, 249, int(255 * a)), weight="Regular")
    d.txt(x + 14 * s + d.twidth(pstr, 34, "Regular") + 12 * s, y + 35 * s, "▲ 1.24%", 11.5,
          alpha(RED, 0.95 * eo(seg(p, 0.24, 0.6))), weight="Medium", mono=True)

    # 走势
    gy0, gh = y + 76 * s, 132 * s
    for i in range(4):
        yy = gy0 + gh * i / 3.0
        d.line([(x, yy), (x + w, yy)], (255, 255, 255, int(9 * a)), 1)
    pts = spark(d, x, gy0, w, gh, GOLD_DATA, eio(seg(p, 0.16, 0.86)), RED, a)
    if len(pts) > 2:
        lx, ly = pts[-1]
        d.ell(lx, ly, 3.6 * s, 3.6 * s, fill=alpha(RED, a))
        pulse = (t * 1.6) % 1.0
        d.ell(lx, ly, (3.6 + 11 * pulse) * s, (3.6 + 11 * pulse) * s,
              outline=(RED[0], RED[1], RED[2], int(90 * (1 - pulse) * a)), width=1.2)
        ltx = min(lx, x + w - 26 * s)
        d.txt(ltx, ly - 14 * s, "1082.45", 9, alpha(RED, a), mono=True,
              anchor="mm" if lx < x + w - 26 * s else "rm")

    # 技术指标
    at = eo(seg(p, 0.34, 0.66))
    stats = [("MA5", "1,076"), ("RSI6", "62.4"), ("振幅", "0.86%")]
    cwid = (w - 2 * 8 * s) / 3
    for i, (k, v) in enumerate(stats):
        xx = x + i * (cwid + 8 * s)
        card(d, xx, y + 220 * s, cwid, 46 * s, at, radius=9)
        d.mtext(xx + 10 * s, y + 233 * s, k, 9, (140, 150, 164, int(230 * at)))
        d.txt(xx + 10 * s, y + 250 * s, v, 12, (216, 224, 234, int(245 * at)), mono=True)

    # 建议
    ab = eo(seg(p, 0.44, 0.8))
    card(d, x, y + 278 * s, w, 96 * s, ab)
    d.rect(x, y + 278 * s, 3 * s, 96 * s, alpha(GOLD, ab))
    d.txt(x + 14 * s, y + 296 * s, "当前建议", 9.5, (150, 160, 174, int(235 * ab)), cjk=True)
    d.txt(x + w - 14 * s, y + 296 * s, "13%  把握", 9.5, alpha(GOLD, 0.9 * ab), cjk=True, anchor="rm")
    d.txt(x + 14 * s, y + 320 * s, "观望为主", 21, (238, 242, 248, int(250 * ab)),
          weight="Semibold", cjk=True)
    d.txt(x + 14 * s, y + 346 * s, "信号不够统一，没把握时先等下一轮", 10,
          (158, 168, 182, int(240 * ab)), cjk=True)

    # 持仓
    ac = eo(seg(p, 0.56, 0.9))
    d.line([(x, y + 392 * s), (x + w, y + 392 * s)], (255, 255, 255, int(16 * ac)), 1)
    d.txt(x, y + 412 * s, "持仓 12.4 克 · 成本 ¥1,010", 10.5, (160, 170, 184, int(240 * ac)), cjk=True)
    d.txt(x + w, y + 412 * s, "+¥898", 13, alpha(RED, 0.95 * ac), weight="Medium",
          mono=True, anchor="rm")
    d.txt(x, y + 436 * s, "今日 +¥11.4 · 距成本线 7.1%", 9.5, (128, 138, 152, int(225 * ac)), cjk=True)


SEARCH_RESULTS = [("备忘录", "12 月账单", GOLD, "notes"),
                  ("剪切板", "¥1,082.45  11:04", BLUE, "clip"),
                  ("设置", "搜索 · 快捷键", GREEN, "gear"),
                  ("备忘录", "年度账单整理", GOLD, "notes"),
                  ("剪切板", "支付宝 · 12 月账单", BLUE, "clip"),
                  ("备忘录", "账单核对清单", GOLD, "notes")]


def content_search(d, t, x, y, w, h, p):
    s = PS
    a = eo(seg(p, 0.02, 0.3))
    card(d, x, y, w, 34 * s, a)
    d.ell(x + 18 * s, y + 15 * s, 5.2 * s, 5.2 * s, outline=(160, 170, 184, int(210 * a)), width=1.4)
    d.line([(x + 22.5 * s, y + 19.5 * s), (x + 27 * s, y + 24 * s)], (160, 170, 184, int(210 * a)), 1.6)
    q = "账单"
    typed = int(len(q) * clamp((p - 0.14) / 0.22))
    shown = q[:typed]
    if typed == 0:
        d.txt(x + 34 * s, y + 17 * s, "搜索备忘录、剪切板、设置…", 11,
              (128, 138, 152, int(230 * a)), cjk=True)
    else:
        d.txt(x + 34 * s, y + 17 * s, shown, 11.5, (232, 238, 245, int(250 * a)), cjk=True)
    if typed < len(q) or (t * 2.2) % 1.0 < 0.55:
        tx = x + 34 * s + (d.twidth(shown, 11.5, cjk=True) if shown else 0) + 1.5 * s
        d.rect(tx, y + 10 * s, 1.6 * s, 15 * s, alpha(GOLD, 0.9 * a))
    d.txt(x + w - 12 * s, y + 17 * s, "⌥⌘K", 9, (120, 130, 145, int(200 * a)), mono=True, anchor="rm")

    # 分类
    ac = eo(seg(p, 0.2, 0.5))
    cx = x
    for i, name in enumerate(("全部", "备忘录", "剪切板", "设置")):
        cwid = d.twidth(name, 9.5, "Medium", cjk=True) + 18 * s
        on = (i == 0)
        d.rr(cx, y + 44 * s, cwid, 22 * s, 11 * s,
             fill=(GOLD[0], GOLD[1], GOLD[2], int((34 if on else 10) * ac)))
        d.txt(cx + cwid / 2, y + 55 * s, name, 9.5,
              alpha(GOLD, ac) if on else (150, 160, 174, int(220 * ac)),
              cjk=True, anchor="mm")
        cx += cwid + 6 * s

    for i, (cat, text, col, kind) in enumerate(SEARCH_RESULTS):
        ab = eo(seg(p, 0.34 + i * 0.07, 0.7 + i * 0.07))
        yy = y + 78 * s + i * 40 * s
        xx = x + (1 - ab) * 14 * s
        card(d, xx, yy, w, 34 * s, ab, radius=9)
        d.rr(xx + 8 * s, yy + 7 * s, 20 * s, 20 * s, 6 * s, fill=alpha(col, 0.14 * ab))
        icon(d, kind, xx + 18 * s, yy + 17 * s, 10.5 * s, alpha(col, 0.95 * ab))
        d.txt(xx + 36 * s, yy + 17 * s, text, 10.5, (214, 222, 232, int(245 * ab)), cjk=True)
        d.txt(xx + w - 12 * s, yy + 17 * s, cat, 9.5, (136, 146, 160, int(225 * ab)), cjk=True, anchor="rm")

    ah = eo(seg(p, 0.72, 0.95))
    d.line([(x, y + h - 62 * s), (x + w, y + h - 62 * s)], (255, 255, 255, int(14 * ah)), 1)
    d.txt(x, y + h - 42 * s, "↑↓ 选择 · ↩ 打开 · esc 关闭", 9.5, (128, 138, 152, int(220 * ah)),
          cjk=True)
    d.txt(x, y + h - 22 * s, "备忘录 · 剪切板 · 笔记分组 · 设置项，一个框全搜", 9.5,
          (116, 126, 140, int(215 * ah)), cjk=True)


def bubble(d, x, y, w, h, a, accent=False, radius=13):
    s = PS
    if accent:
        d.rr(x, y, w, h, radius * s, fill=(GOLD[0], GOLD[1], GOLD[2], int(46 * a)))
        d.rr(x, y, w, h, radius * s, outline=(GOLD[0], GOLD[1], GOLD[2], int(70 * a)), width=1)
    else:
        d.rr(x, y, w, h, radius * s, fill=(255, 255, 255, int(28 * a)))
        d.rr(x, y, w, h, radius * s, outline=(255, 255, 255, int(46 * a)), width=1)


def content_ai(d, t, x, y, w, h, p):
    s = PS
    a0 = eo(seg(p, 0.02, 0.3))
    d.txt(x, y + 4 * s, "AI 助手", 12, (206, 214, 225, int(250 * a0)), weight="Semibold", cjk=True)
    d.txt(x + w, y + 4 * s, "接你自己的模型", 9.5, (132, 142, 156, int(220 * a0)), cjk=True, anchor="rm")

    a1 = eo(seg(p, 0.06, 0.34))
    bw = 172 * s
    bx = x + w - bw + (1 - a1) * 14 * s
    bubble(d, bx, y + 26 * s, bw, 44 * s, a1, accent=True)
    d.txt(bx + bw / 2, y + 48 * s, "这台 Mac 现在怎么样？", 10.5, (245, 235, 218, int(250 * a1)),
          cjk=True, anchor="mm")

    a2 = eo(seg(p, 0.20, 0.44))
    d.rr(x, y + 82 * s, 124 * s, 22 * s, 11 * s, fill=(255, 255, 255, int(20 * a2)))
    d.rr(x, y + 82 * s, 124 * s, 22 * s, 11 * s, outline=(255, 255, 255, int(34 * a2)), width=1)
    d.ell(x + 12 * s, y + 93 * s, 3 * s, 3 * s, fill=alpha(GREEN, a2))
    d.txt(x + 21 * s, y + 93 * s, "已读取系统状态", 9, (168, 178, 192, int(240 * a2)), cjk=True)

    a3 = eo(seg(p, 0.30, 0.56))
    bubble(d, x, y + 114 * s - (1 - a3) * 8 * s, w - 20 * s, 78 * s, a3)
    for i, ln in enumerate(["CPU 42%、内存 68%、温度 48°C，", "都在舒服的区间，不用管它。",
                            "顺带一句：金价刚涨 1.24%。"]):
        ab = eo(seg(p, 0.34 + i * 0.05, 0.56 + i * 0.05))
        d.txt(x + 14 * s, y + 134 * s + i * 20 * s - (1 - a3) * 8 * s, ln, 10.5,
              (210, 219, 230, int(245 * ab)), cjk=True)

    a4 = eo(seg(p, 0.48, 0.70))
    bw2 = 128 * s
    bx2 = x + w - bw2 + (1 - a4) * 12 * s
    bubble(d, bx2, y + 218 * s, bw2, 34 * s, a4, accent=True)
    d.txt(bx2 + bw2 / 2, y + 235 * s, "金价还会涨吗？", 10.5, (245, 235, 218, int(250 * a4)),
          cjk=True, anchor="mm")

    a5 = eo(seg(p, 0.58, 0.80))
    bubble(d, x, y + 256 * s, w - 34 * s, 56 * s, a5)
    for i, ln in enumerate(["技术指标给的方向是「观望」，", "我给不了投资建议，只能给数据。"]):
        ab = eo(seg(p, 0.60 + i * 0.05, 0.80 + i * 0.05))
        d.txt(x + 14 * s, y + 274 * s + i * 20 * s, ln, 10.5,
              (210, 219, 230, int(245 * ab)), cjk=True)
    d.txt(x + w - 14 * s, y + 330 * s, "工具调用 · 3 次已授权", 9,
          (128, 138, 152, int(215 * a5)), cjk=True, anchor="rm")

    a6 = eo(seg(p, 0.70, 0.92))
    d.rr(x, y + h - 42 * s, w, 34 * s, 10 * s, fill=(255, 255, 255, int(16 * a6)))
    d.rr(x, y + h - 42 * s, w, 34 * s, 10 * s, outline=(255, 255, 255, int(26 * a6)), width=1)
    d.txt(x + 14 * s, y + h - 25 * s, "继续问点什么…", 10.5, (132, 142, 156, int(230 * a6)), cjk=True)
    d.ell(x + w - 20 * s, y + h - 25 * s, 9 * s, 9 * s, fill=alpha(GOLD, 0.85 * a6))
    d.poly([(x + w - 23 * s, y + h - 25 * s), (x + w - 17 * s, y + h - 28 * s),
            (x + w - 17 * s, y + h - 22 * s)], (24, 20, 14, int(230 * a6)))


WALL = [("今天", "today"), ("监控", "monitor"), ("金价", "gold"),
        ("日历", "calendar"), ("背单词", "english"), ("备忘录", "notes"),
        ("剪切板", "clip"), ("诊断", "diag"), ("AI 助手", "ai")]


def content_wall(d, t, x, y, w, h, p):
    s = PS
    cw = (w - 2 * 9 * s) / 3
    ch = 108 * s
    for i, (name, kind) in enumerate(WALL):
        r, c = i // 3, i % 3
        dl = 0.04 + i * 0.05
        a = eo(seg(p, dl, dl + 0.34))
        if a <= 0.001:
            continue
        xx = x + c * (cw + 9 * s)
        yy = y + 22 * s + r * (ch + 9 * s) + (1 - a) * 14 * s
        card(d, xx, yy, cw, ch, a)
        icon(d, kind, xx + cw / 2, yy + 38 * s, 17 * s, (198, 208, 222, int(230 * a)))
        d.txt(xx + cw / 2, yy + 80 * s, name, 10.5, (182, 192, 206, int(240 * a)),
              cjk=True, anchor="mm")
    af = eo(seg(p, 0.62, 0.92))
    d.txt(x + w / 2, y + 418 * s, "九个模块都能单独关掉，只留你要的", 9.5,
          (132, 142, 156, int(225 * af)), cjk=True, anchor="mm")


# ---------------------------------------------------------------- 面板外壳

CONTENT = {"monitor": content_monitor, "gold": content_gold, "search": content_search,
           "ai": content_ai, "wall": content_wall}


NOFF = 14.0     # 图层顶部预留，给 popover 的小箭头


def draw_panel(canvas, t, mode, p, camv, open_p):
    """面板画在独立的 RGB 图层上（RGB 才能正确做 alpha 混合），
    再按「圆角 + 箭头」的遮罩贴回画布。"""
    global SHADOW
    if SHADOW is None:
        SHADOW = make_shadow()
    shadow_img, sm = SHADOW

    k = SS
    lw, lh = int(PW * k) + 2, int((PH + NOFF) * k) + 2
    layer = Image.new("RGB", (lw, lh), GLASS)
    pd = D(layer, k, cam=None)

    def py(y0):
        return y0 + NOFF

    pd.rr(0, py(0), PW, PH, RADIUS, fill=GLASS)
    pd.rr(0, py(0), PW, PH, RADIUS, outline=(255, 255, 255, 24), width=1)

    s = PS
    inner_x = 8 * s
    inner_w = PW - 16 * s
    content_y = py(51 * s)
    content_h = PH - 51 * s - 8 * s
    active = None if mode in ("search", "ai") else mode
    tab_bar(pd, t, active)
    CONTENT[mode](pd, t, inner_x, content_y, inner_w, content_h, p)

    notch_cx = PW * 0.72
    pd.poly([(notch_cx - 9 * s, py(1)), (notch_cx + 9 * s, py(1)),
             (notch_cx, py(1) - 12 * s)], GLASS)

    # 遮罩：圆角矩形 + 箭头
    mask = Image.new("L", layer.size, 0)
    md = ImageDraw.Draw(mask)
    md.rounded_rectangle([0, NOFF * k, lw - 1, lh - 1], radius=RADIUS * k, fill=255)
    md.polygon([((notch_cx - 9 * s) * k, NOFF * k + 1), ((notch_cx + 9 * s) * k, NOFF * k + 1),
                (notch_cx * k, (NOFF - 12 * s) * k)], fill=255)

    z, ox, oy = camv
    sx = ((PX - 960) * z + 960 + ox) * k
    sy = ((PY - NOFF - 540) * z + 540 + oy) * k

    sw, sh_ = int(shadow_img.width * z * open_p), int(shadow_img.height * z * open_p)
    sh_s = shadow_img.resize((max(2, sw), max(2, sh_)), Image.LANCZOS)
    canvas.paste(sh_s, (int(sx - sm * k * z * open_p),
                        int(sy + NOFF * k * z * open_p - sm * k * z * open_p)), sh_s)

    if open_p < 0.999:
        vis = max(2, int(lh * open_p))
        layer = layer.crop((0, 0, lw, vis))
        mask = mask.crop((0, 0, lw, vis))

    tw, th = max(2, int(layer.width * z)), max(2, int(layer.height * z))
    lay = layer.resize((tw, th), Image.LANCZOS)
    msk = mask.resize((tw, th), Image.LANCZOS)
    if open_p < 0.999:
        msk = msk.point(lambda v: int(v * open_p))
    canvas.paste(lay, (int(sx), int(sy)), msk)


# ---------------------------------------------------------------- 文案层

CAPS = [(2.55, 6.05, "01 · 常驻", "九件事，", "塞进那一条",
         "菜单栏常驻 · 不占 Dock · 点开即看"),
        (6.20, 10.45, "02 · 面板", "九个模块，", "默认只开四个",
         "CPU、内存、温度、进程排行，都在一张卡里"),
        (10.60, 14.75, "03 · 金价", "实时价格，", "配一句人话",
         "浙商积存金 · 技术指标 · 持仓盈亏"),
        (14.90, 19.05, "04 · 搜索", "一个框，", "翻遍所有模块",
         "⌥⌘K 唤起，结果按模块归类"),
        (19.20, 23.45, "05 · 助手", "问它一句，", "它去看本机",
         "接你自己的模型，工具调用逐次授权"),
        (23.60, 27.65, "06 · 还有", "农历、背单词、", "剪贴板、诊断",
         "都在同一个窗口里")]

HOOK = ("一天里，你会瞄", "多少次右上角？")


def draw_hook(d, t):
    if t > 2.75:
        return
    fade = 1.0 - seg(t, 2.15, 2.55)
    a0 = eo(seg(t, 0.15, 0.55))
    a1 = eo(seg(t, 0.72, 1.12))
    a2 = eo(seg(t, 1.30, 1.75))
    ln = eo(seg(t, 0.05, 0.6))
    d.line([(132, 372), (132 + 44 * ln, 372)], alpha(GOLD, 0.9 * fade), 2)
    d.tracked(186, 372, "MACOS 菜单栏", 12, alpha((150, 160, 174), fade), track=3.4)
    y1, y2 = 424 + (1 - a0) * 26, 512 + (1 - a1) * 26
    d.txt(132, y1, HOOK[0], 62, alpha(TEXT, fade * min(1, a0 * 1.4)), weight="Semibold", cjk=True)
    d.txt(132, y2, HOOK[1], 62, alpha(TEXT, fade * min(1, a1 * 1.4)), weight="Semibold", cjk=True)
    up = eo(seg(t, 1.55, 2.1))
    if up > 0:
        ux = 132 + d.twidth(HOOK[1][:4], 62, "Semibold", cjk=True)
        uw = d.twidth(HOOK[1][4:], 62, "Semibold", cjk=True)
        d.rr(ux, y2 + 34, uw * up, 3, 1.5, fill=alpha(GOLD, 0.85 * fade))
    if a2 > 0:
        d.txt(132, y2 + 84, "CoolRun 想把它们收进一个地方。", 22, alpha(DIM, fade * a2), cjk=True)


def draw_captions(d, t):
    for (t0, t1, eyebrow, l1, l2, note) in CAPS:
        if not (t0 - 0.05 <= t <= t1 + 0.35):
            continue
        a_in = eo(seg(t, t0, t0 + 0.42))
        a = min(a_in, 1.0 - seg(t, t1, t1 + 0.32))
        if a <= 0.004:
            continue
        dy = (1 - a_in) * 18
        d.line([(132, 300), (132, 300 + 720 * a)], (255, 255, 255, int(26 * a)), 1)
        d.tracked(158, 336 + dy, eyebrow, 12.5, alpha(GOLD, 0.92 * a), track=3.2)
        d.txt(158, 398 + dy, l1, 54, alpha(TEXT, a), weight="Semibold", cjk=True)
        d.txt(158, 470 + dy, l2, 54, alpha(TEXT, a), weight="Semibold", cjk=True)
        d.mtext(158, 542 + dy, note, 17, alpha(DIM, a * 0.95))


def draw_end(d, t):
    if t < 27.9:
        return
    a = eo(seg(t, 28.35, 29.15))
    if a > 0.004:
        wm = d.twidth("CoolRun", 96, "Semibold")
        x0 = 960 - (wm + 22) / 2
        d.txt(x0, 468 - (1 - a) * 16, "CoolRun", 96, alpha(TEXT, a), weight="Semibold")
        d.ell(x0 + wm + 14, 492, 7, 7, fill=alpha(GOLD, a))
    b = eo(seg(t, 28.75, 29.6))
    if b > 0.004:
        d.txt(960, 556 - (1 - b) * 12, "轻，但什么都有。", 30, alpha(DIM, b), cjk=True, anchor="mm")
    c = eo(seg(t, 29.1, 30.0))
    if c > 0.004:
        d.line([(960 - 26 * c, 606), (960 + 26 * c, 606)], (255, 255, 255, int(40 * c)), 1)
        d.tracked(960 - 116, 640, "MACOS 15+ · 9 个模块 · 不占 DOCK", 11.5,
                  alpha((120, 130, 145), c), track=2.6)


# ---------------------------------------------------------------- 一帧


def render(t):
    global BG
    if BG is None:
        BG = make_bg()
    canvas = BG.copy()
    camv = cam(t)
    d = D(canvas, SS, None)

    open_p = spring(seg(t, 6.25, 7.30)) * (1 - eo(seg(t, 27.55, 28.45)))

    if t < 10.55:
        mode, p = "monitor", seg(t, 6.9, 10.6)
    elif t < 14.85:
        mode, p = "gold", seg(t, 10.6, 14.85)
    elif t < 19.15:
        mode, p = "search", seg(t, 14.95, 19.15)
    elif t < 23.55:
        mode, p = "ai", seg(t, 19.25, 23.5)
    else:
        mode, p = "wall", seg(t, 23.65, 27.6)

    apply_glow(canvas, t)
    draw_menu_bar(d, t, 1082.45 * eo(seg(t, 3.55, 4.55)), eo(seg(t, 3.5, 4.1)),
                  eo(seg(t, 3.3, 3.9)))
    if open_p > 0.004:
        draw_panel(canvas, t, mode, p, camv, open_p)
    draw_hook(d, t)
    draw_captions(d, t)
    draw_end(d, t)
    return canvas.resize((W, H), Image.LANCZOS)


# ---------------------------------------------------------------- 输出


def main():
    args = sys.argv[1:]
    here = os.path.dirname(os.path.abspath(__file__))
    if "--probe" in args:
        out_dir = os.path.join(here, "probes")
        os.makedirs(out_dir, exist_ok=True)
        for s_ in args[args.index("--probe") + 1].split(","):
            t = float(s_)
            path = os.path.join(out_dir, "t%05.2f.png" % t)
            render(t).save(path)
            print("wrote", path)
        return

    frames = int(args[args.index("--frames") + 1]) if "--frames" in args else int(DUR * FPS)
    mp4 = os.path.join(here, "coolrun_intro_v2.mp4")
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24",
           "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-", "-an",
           "-c:v", "libx264", "-preset", "slow", "-crf", "17",
           "-pix_fmt", "yuv420p", "-movflags", "+faststart", mp4]
    proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    for i in range(frames):
        proc.stdin.write(render(i / float(FPS)).tobytes())
        if i % 60 == 0:
            sys.stderr.write("\r%4d / %d" % (i, frames))
            sys.stderr.flush()
    proc.stdin.close()
    proc.wait()
    sys.stderr.write("\nwrote %s\n" % mp4)


if __name__ == "__main__":
    main()
