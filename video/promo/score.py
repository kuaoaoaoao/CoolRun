"""Synthesize a 34-second modern ambient-electronic score + crisp UI SFX at 48 kHz."""
import sys
import wave
from pathlib import Path

import numpy as np

SAMPLE_RATE = 48_000
DURATION = 34.0
TAU = 2 * np.pi
N_SAMPLES = round(DURATION * SAMPLE_RATE)
TIME = np.arange(N_SAMPLES) / SAMPLE_RATE
TRACK = np.zeros((N_SAMPLES, 2))


def midi(note: float) -> float:
    return 440.0 * 2 ** ((note - 69.0) / 12.0)


def stereo(signal: np.ndarray, pan: float, gain: float) -> np.ndarray:
    angle = (pan + 1.0) * np.pi / 4.0
    return gain * np.column_stack((signal * np.cos(angle), signal * np.sin(angle)))


def mix(start: float, signal: np.ndarray, pan: float = 0.0, gain: float = 1.0) -> None:
    idx = round(start * SAMPLE_RATE)
    if idx < 0 or idx >= N_SAMPLES:
        return
    length = min(len(signal), N_SAMPLES - idx)
    if length > 0:
        TRACK[idx:idx + length] += stereo(signal[:length], pan, gain)


def warm_pad(note: float, length: float, attack: float = 0.45, decay: float = 4.8) -> np.ndarray:
    t = np.arange(round(length * SAMPLE_RATE)) / SAMPLE_RATE
    f = midi(note)
    sig = (
        np.sin(TAU * f * t)
        + 0.22 * np.sin(TAU * f * 2.001 * t + 0.3)
        + 0.08 * np.sin(TAU * f * 3.0 * t) * np.exp(-t * 2.2)
    )
    env = np.minimum(t / attack, 1.0) * np.exp(-t / decay)
    env *= np.minimum((length - t) * 8.0, 1.0)
    return sig * env


def pluck(note: float, length: float = 0.9) -> np.ndarray:
    t = np.arange(round(length * SAMPLE_RATE)) / SAMPLE_RATE
    f = midi(note)
    sig = (
        np.sin(TAU * f * t)
        + 0.32 * np.sin(TAU * f * 2.0 * t) * np.exp(-t * 9.0)
        + 0.14 * np.sin(TAU * f * 3.0 * t) * np.exp(-t * 15.0)
    )
    env = np.minimum(t / 0.008, 1.0) * np.exp(-t / 0.22)
    return sig * env


def soft_kick(length: float = 0.24) -> np.ndarray:
    t = np.arange(round(length * SAMPLE_RATE)) / SAMPLE_RATE
    freq = 108.0 * np.exp(-t * 16.0) + 42.0
    phase = TAU * np.cumsum(freq) / SAMPLE_RATE
    return np.sin(phase) * np.minimum(t / 0.004, 1.0) * np.exp(-t * 14.0)


def transition_whoosh(length: float = 0.48) -> np.ndarray:
    t = np.arange(round(length * SAMPLE_RATE)) / SAMPLE_RATE
    # Low sub drop + subtle glass chime
    sub_phase = TAU * (86.0 * t - 30.0 * t ** 2)
    sub = np.sin(sub_phase) * np.minimum(t * 28.0, 1.0) * np.exp(-t * 7.5)
    shimmer = np.sin(TAU * midi(81) * t) * np.exp(-t * 10.0) * 0.14
    return sub + shimmer


def ui_click(note: float = 88.0) -> np.ndarray:
    t = np.arange(round(0.14 * SAMPLE_RATE)) / SAMPLE_RATE
    f = midi(note)
    sig = np.sin(TAU * f * t) + 0.35 * np.sin(TAU * f * 1.5 * t)
    return sig * np.minimum(t / 0.003, 1.0) * np.exp(-t * 32.0)


# Lush modern progression (Dmaj9 -> Bm9 -> Gmaj9 -> A6/9 -> Dmaj9 -> Gmaj9 -> Dmaj9)
chords = [
    (0.0,  [50, 57, 62, 66, 69, 73]),  # Opening (0 - 4.0)
    (4.0,  [47, 54, 59, 62, 66, 73]),  # Monitor (4.0 - 9.5)
    (9.5,  [43, 50, 55, 59, 66, 69]),  # Gold (9.5 - 15.0)
    (15.0, [45, 52, 57, 61, 66, 71]),  # Clipboard & Notes (15.0 - 21.0)
    (21.0, [47, 54, 59, 64, 66, 73]),  # Search & AI (21.0 - 27.5)
    (27.5, [43, 50, 55, 62, 66, 69]),  # Bento (27.5 - 30.57)
    (30.57, [50, 57, 62, 66, 69, 74]), # Closing (30.57 - 34.0)
]

for idx, (start, chord) in enumerate(chords):
    end = chords[idx + 1][0] if idx + 1 < len(chords) else DURATION
    sustain = end - start + 0.85

    # Warm pad bed
    for pos, note in enumerate(chord):
        pan = (pos - 2.5) * 0.22
        gain = 0.082 if pos == 0 else 0.042
        mix(start, warm_pad(note, sustain), pan=pan, gain=gain)

    # Gentle arpeggio pluck every 0.25s (skip final calm closing)
    if start < 30.5:
        step = 0.25
        pattern = [1, 3, 2, 4, 5, 3, 2, 4]
        for b, moment in enumerate(np.arange(start + 0.12, end - 0.1, step)):
            note = chord[pattern[b % len(pattern)]] + (12 if b % 8 == 6 else 0)
            pan = 0.42 if b % 2 else -0.42
            gain = 0.092 if idx > 0 else 0.068
            mix(moment, pluck(note), pan=pan, gain=gain)

        # Subtle pulse kick on every 0.5s beat during core feature showcase (4.0 - 30.5)
        if start >= 4.0:
            kick = soft_kick()
            for moment in np.arange(start, end - 0.1, 0.5):
                mix(moment, kick, pan=0.0, gain=0.13)

# Scene transition markers
for mark in (4.00, 9.50, 15.00, 21.00, 27.50, 30.57):
    mix(mark, transition_whoosh(), pan=0.0, gain=0.22)

# Crisp UI interaction SFX synced to cursor clicks / card pops
for mark, note in (
    (1.00, 86),  # Opening menu bar click
    (6.27, 88),  # Monitor expand memory
    (11.23, 91), # Gold insight card pop
    (16.47, 90), # Clipboard copy toast
    (19.40, 93), # Notes added
    (23.87, 88), # Search -> AI switch
    (25.53, 95), # Whale pet pop
):
    mix(mark, ui_click(note), pan=0.18, gain=0.14)

# Smooth master fade in/out & headroom normalization
fade = np.minimum(TIME / 0.25, 1.0) * np.clip((DURATION - TIME) / 1.8, 0.0, 1.0)
TRACK *= fade[:, None]
peak = np.max(np.abs(TRACK))
if peak > 0:
    TRACK *= 0.68 / peak

destination = Path(sys.argv[1])
with wave.open(str(destination), "wb") as output:
    output.setnchannels(2)
    output.setsampwidth(2)
    output.setframerate(SAMPLE_RATE)
    output.writeframes((TRACK * 32_767).astype("<i2").tobytes())
