"""Make the product film's original score at 48 kHz with no sample library."""
import sys
import wave
from pathlib import Path

import numpy as np

SAMPLE_RATE = 48_000
DURATION = 30
TAU = 2 * np.pi
TIME = np.arange(round(DURATION * SAMPLE_RATE)) / SAMPLE_RATE
TRACK = np.zeros((len(TIME), 2))


def midi(note):
    return 440 * 2 ** ((note - 69) / 12)


def stereo(signal, position, gain):
    angle = (position + 1) * np.pi / 4
    return gain * np.column_stack((signal * np.cos(angle), signal * np.sin(angle)))


def mix(start, signal, balance=0, gain=1):
    index = round(start * SAMPLE_RATE)
    length = min(len(signal), len(TRACK) - index)
    if length > 0:
        TRACK[index:index + length] += stereo(signal[:length], balance, gain)


def tone(note, length, attack, decay, soft=False):
    time = TIME[:round(length * SAMPLE_RATE)]
    phase = TAU * midi(note) * time
    body = np.sin(phase) + 0.18 * np.sin(phase * 2 + 0.15)
    body += (0.06 if soft else 0.13) * np.sin(phase * 3.002) * np.exp(-time * 6)
    envelope = np.minimum(time / attack, 1) * np.exp(-time / decay)
    envelope *= np.minimum((length - time) * 12, 1)
    return body * envelope


chords = [
    (0,  [50, 57, 62, 66, 69]),
    (4,  [55, 59, 62, 66, 69]),
    (7,  [47, 57, 62, 66, 69]),
    (10, [45, 57, 61, 64, 71]),
    (15, [50, 57, 62, 66, 69]),
    (20, [55, 59, 62, 66, 69]),
    (25, [50, 57, 62, 66, 71]),
]

for index, (start, chord) in enumerate(chords):
    end = chords[index + 1][0] if index + 1 < len(chords) else 30
    sustain = end - start + 0.65
    for position, note in enumerate(chord):
        mix(start, tone(note, sustain, 0.55, 5.6, soft=True),
            balance=(position - 2) * 0.25, gain=0.075 if position == 0 else 0.046)

    for beat, moment in enumerate(np.arange(start + 0.1, end - 0.15, 0.5)):
        sequence = [1, 3, 2, 4, 1, 2, 4, 3]
        note = chord[sequence[beat % len(sequence)]] + (12 if beat % 4 == 3 else 0)
        balance = 0.38 if beat % 2 else -0.38
        mix(moment, tone(note, 1.15, 0.012, 0.24), balance, 0.108 if index else 0.083)
        mix(moment + 0.23, tone(note, 0.77, 0.03, 0.18), -balance, 0.021)

for mark in (4.00, 10.00, 15.00, 20.00, 25.00):
    length = 0.38
    time = TIME[:round(length * SAMPLE_RATE)]
    phase = TAU * (92 * time - 36 * time ** 2)
    pulse = np.sin(phase) * np.minimum(time * 38, 1) * np.exp(-time * 9)
    mix(mark, pulse, gain=0.19)

for mark in (2.70, 6.40, 17.60, 22.67):
    mix(mark, tone(90, 0.17, 0.005, 0.04), balance=0.2, gain=0.116)

fade = np.minimum(TIME / 0.33, 1) * np.clip((DURATION - TIME) / 1.65, 0, 1)
TRACK *= fade[:, None]
TRACK *= 0.60 / np.max(np.abs(TRACK))
destination = Path(sys.argv[1])
with wave.open(str(destination), "wb") as output:
    output.setnchannels(2)
    output.setsampwidth(2)
    output.setframerate(SAMPLE_RATE)
    output.writeframes((TRACK * 32_767).astype("<i2").tobytes())
