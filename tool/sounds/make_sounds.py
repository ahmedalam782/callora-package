"""Makes the Callora call sounds from arithmetic alone: no samples, no
third-party audio. Writes 44.1 kHz, 16-bit mono WAV files into out/ next to
this script and prints measurements of each. Needs numpy.

    python make_sounds.py
"""
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(__file__).parent / 'out'
STEPS = {'C': -9, 'C#': -8, 'D': -7, 'D#': -6, 'E': -5, 'F': -4, 'F#': -3, 'G': -2, 'G#': -1, 'A': 0, 'A#': 1, 'B': 2}


def hz(name):
    return 440.0 * 2 ** ((STEPS[name[:-1]] + 12 * (int(name[-1]) - 4)) / 12)


def partials(freq, seconds, table, attack=0.004):
    """A struck sound: each (ratio, level, decay seconds) is one sine."""
    t = np.arange(int(seconds * SR)) / SR
    out = np.zeros_like(t)
    for ratio, level, decay in table:
        if freq * ratio < SR / 2.2:
            out += level * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t / decay)
    ramp = np.minimum(1, t / attack)
    release = np.minimum(1, (seconds - t) / 0.03)
    return out * ramp * np.clip(release, 0, 1)


def wood(name, seconds=0.9):
    return partials(hz(name), seconds, [(1, 1.0, 0.28), (2, 0.18, 0.12), (3.93, 0.28, 0.07), (9.2, 0.06, 0.02)])


def glass(name, seconds=2.2):
    return partials(hz(name), seconds, [(1, 1.0, 0.75), (1.003, 0.5, 0.7), (2.0, 0.22, 0.4), (2.76, 0.2, 0.22), (5.4, 0.07, 0.08)])


def pluck(name, seconds=0.55):
    f = hz(name)
    table = [(1, 1.0, 0.20), (2, 0.42, 0.11), (3, 0.22, 0.07), (4, 0.10, 0.05), (1.005, 0.45, 0.18)]
    return partials(f, seconds, table, attack=0.006)


def swell(names, seconds):
    """A soft held tone that rises and falls: for what the caller hears."""
    t = np.arange(int(seconds * SR)) / SR
    tone = sum(np.sin(2 * np.pi * hz(n) * t) + 0.12 * np.sin(4 * np.pi * hz(n) * t) for n in names)
    envelope = np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.7
    return tone * envelope / len(names)


def song(seconds, notes, room=0.16, loop=True, seed=7):
    """notes: (start seconds, sound, level). A looping song wraps its tails
    round to the start, so the repeat has no seam."""
    n = int(seconds * SR)
    dry = np.zeros(n if loop else n + SR)
    for start, sound, level in notes:
        at = int(start * SR)
        index = np.arange(at, at + len(sound))
        if loop:
            np.add.at(dry, index % n, level * sound)
        else:
            keep = index < len(dry)
            dry[index[keep]] += level * sound[keep]
    # A small room: decaying noise as its echo.
    rng = np.random.default_rng(seed)
    length = int(0.6 * SR)
    echo = rng.standard_normal(length) * np.exp(-np.arange(length) / (0.14 * SR))
    echo[: int(0.012 * SR)] = 0
    echo /= np.sqrt(np.sum(echo ** 2))
    size = len(dry) if loop else len(dry) + length
    wet = np.fft.irfft(np.fft.rfft(dry, size) * np.fft.rfft(echo, size), size)[: len(dry)]
    mixed = dry + room * wet
    if not loop:
        mixed = mixed[:n]
        fade = int(0.08 * SR)
        mixed[-fade:] *= np.linspace(1, 0, fade)
    return mixed


def seq(start, step, names, make, level=1.0, accents=()):
    return [(start + i * step, make(n), level * (1.15 if i in accents else 1.0)) for i, n in enumerate(names) if n]


def pearl():
    first = seq(0.00, 0.15, ['D5', 'A5', 'F#5', None, 'B5', 'A5', None, 'D6'], wood, accents=(0, 7))
    second = seq(1.50, 0.15, ['E5', 'B5', 'G5', None, 'A5', 'F#5', None, 'D5'], wood, accents=(0,))
    low = [(0.0, wood('D4'), 0.55), (1.5, wood('G4'), 0.5)]
    return song(4.4, first + second + low)


def pulse():
    notes = []
    for start in (0.0, 1.2):
        notes += seq(start, 0.12, ['E5', None, 'G5', 'B5', None, 'E6', 'D6', 'B5'], pluck, accents=(0, 5))
        notes += [(start, pluck('E4', 0.8), 0.8), (start + 0.60, pluck('B4', 0.6), 0.55)]
    return song(3.4, notes, room=0.12)


def glow():
    notes = [(0.00, glass('G5'), 1.0), (0.34, glass('B5'), 0.85), (0.68, glass('D6'), 0.9),
             (1.45, glass('E6'), 0.8), (1.79, glass('D6'), 0.65), (2.13, glass('A5'), 0.75),
             (0.00, glass('G4'), 0.35), (1.45, glass('C5'), 0.3)]
    return song(5.2, notes, room=0.2)


def oud(name, seconds=1.3):
    """A plucked string: a pick click, then a bright note that darkens fast."""
    f = hz(name)
    t = np.arange(int(seconds * SR)) / SR
    out = np.zeros_like(t)
    for n in range(1, 14):
        if f * n < SR / 2.2:
            out += (1.0 / n ** 1.15) * np.sin(2 * np.pi * f * n * t) * np.exp(-t / (0.9 / (1 + 0.55 * n)))
    rng = np.random.default_rng(3)
    click = rng.standard_normal(int(0.012 * SR)) * np.linspace(1, 0, int(0.012 * SR)) ** 2
    out[: len(click)] += 0.35 * click
    return out * np.minimum(1, t / 0.002) * np.clip((seconds - t) / 0.05, 0, 1)


def epiano(name, seconds=1.1):
    """Two-operator FM: a warm bell-like electric piano."""
    f = hz(name)
    t = np.arange(int(seconds * SR)) / SR
    index = 1.6 * np.exp(-t / 0.35)
    tone = np.sin(2 * np.pi * f * t + index * np.sin(2 * np.pi * f * t)) * np.exp(-t / 0.5)
    tone += 0.25 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t / 0.18)
    return tone * np.minimum(1, t / 0.003) * np.clip((seconds - t) / 0.05, 0, 1)


def saw(name, seconds=0.32):
    """A soft synth note: a few harmonics with a short, rounded shape."""
    f = hz(name)
    t = np.arange(int(seconds * SR)) / SR
    out = sum((1.0 / n) * np.sin(2 * np.pi * f * n * t) for n in range(1, 9) if f * n < SR / 2.2)
    shape = np.minimum(1, t / 0.008) * np.exp(-t / 0.13)
    return out * shape * np.clip((seconds - t) / 0.03, 0, 1)


def warble(freqs, seconds, rate=24):
    """The old telephone idea made kind: two notes taking turns, quickly."""
    t = np.arange(int(seconds * SR)) / SR
    turn = (np.floor(t * rate * 2) % 2)
    glide = np.convolve(turn, np.ones(200) / 200, mode='same')
    phase = 2 * np.pi * np.cumsum(freqs[0] + (freqs[1] - freqs[0]) * glide) / SR
    tone = np.sin(phase) + 0.2 * np.sin(2 * phase)
    return tone * np.sin(np.pi * np.clip(t / seconds, 0, 1)) ** 0.5


def classic():
    ring = warble((880.0, 659.26), 0.42)
    return song(3.0, [(0.0, ring, 1.0), (0.52, ring, 1.0)], room=0.05)


def hijaz():
    # D, E flat, F sharp, G, A, B flat, C: the scale of a hijaz melody.
    phrase = seq(0.00, 0.17, ['D5', 'D#5', 'F#5', 'G5', 'F#5', 'D#5', 'D5', None], oud, accents=(0, 3))
    answer = seq(1.60, 0.17, ['A5', 'G5', 'F#5', 'D#5', 'F#5', 'G5', 'A5', 'A#5'], oud, accents=(0, 7))
    drone = [(0.0, oud('D4', 1.6), 0.7), (1.6, oud('D4', 1.6), 0.7), (2.4, oud('A4', 1.0), 0.45)]
    return song(4.4, phrase + answer + drone, room=0.14)


def sunrise():
    run = seq(0.00, 0.11, ['C5', 'E5', 'G5', 'C6', 'E6', 'G6'], epiano, accents=(5,))
    low = seq(1.30, 0.13, ['D5', 'F5', 'A5', 'D6', 'F6'], epiano, accents=(4,))
    return song(3.6, run + low + [(0.0, epiano('C4', 1.2), 0.6), (1.3, epiano('G3', 1.2), 0.6)], room=0.14)


def neon():
    notes = seq(0.0, 0.115, ['A4', 'C5', 'E5', 'A5', 'E5', 'C5', 'A4', 'C5', 'G4', 'B4', 'D5', 'G5', 'D5', 'B4', 'G4', 'B4'], saw, accents=(0, 8))
    # An echo a little behind each note, a third as loud.
    return song(2.8, notes + [(s + 0.23, sound, lv * 0.32) for s, sound, lv in notes], room=0.1)


SOUNDS = {
    # file name: (sound, loops, peak level)
    'ring_4_classic': (classic(), True, 0.5),
    'ring_5_hijaz': (hijaz(), True, 0.89),
    'ring_6_sunrise': (sunrise(), True, 0.89),
    'ring_7_neon': (neon(), True, 0.89),
    'ringback_3_breath': (song(5.0, [(0.0, swell(['E5', 'B5'], 2.0), 1.0)], room=0.1), True, 0.30),
    'ringback_4_glass': (song(3.6, [(0.0, glass('B5', 1.8), 1.0), (0.45, glass('E6', 1.8), 0.4)], room=0.22), True, 0.30),
    'missed_3_rise': (song(1.5, [(0.0, glass('E5', 1.0), 0.8), (0.2, glass('B5', 1.2), 1.0)], loop=False), False, 0.70),
    'missed_4_single': (song(1.2, [(0.0, wood('D5', 1.0), 1.0), (0.0, wood('D4', 1.0), 0.5)], loop=False), False, 0.70),
    'ring_1_pearl': (pearl(), True, 0.89),
    'ring_2_pulse': (pulse(), True, 0.89),
    'ring_3_glow': (glow(), True, 0.89),
    'ringback_1_wave': (song(4.0, [(0.0, swell(['A4', 'C#5'], 1.4), 1.0)], room=0.08), True, 0.30),
    'ringback_2_drops': (song(3.2, [(0.0, wood('E5'), 1.0), (0.28, wood('A5'), 0.85)], room=0.2), True, 0.34),
    'missed_1_fall': (song(1.3, [(0.0, wood('A5'), 1.0), (0.16, wood('E5'), 0.95)], loop=False), False, 0.70),
    'missed_2_tap': (song(1.5, [(0.0, glass('E6', 1.0), 0.7), (0.13, glass('E6', 1.0), 0.55), (0.34, glass('B5', 1.1), 1.0)], loop=False), False, 0.70),
}


def measure(x, loops):
    peak = np.max(np.abs(x))
    frame = int(0.05 * SR)
    rms = np.array([np.sqrt(np.mean(x[i:i + frame] ** 2)) for i in range(0, len(x) - frame, frame)])
    active = rms[rms > peak * 0.02]
    spectrum = np.abs(np.fft.rfft(x)) ** 2
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    # Small phone speakers give little below about 400 Hz.
    heard = spectrum[(freqs >= 400) & (freqs <= 6000)].sum() / spectrum.sum()
    seam = abs(x[0] - x[-1]) if loops else abs(x[-1])
    typical = np.percentile(np.abs(np.diff(x)), 99.9)
    return (20 * np.log10(peak), 20 * np.log10(np.sqrt(np.mean(active ** 2))), heard * 100, seam / typical)


if __name__ == '__main__':
    print(f'{"file":18} {"sec":>5} {"peak dB":>8} {"loud dB":>8} {"400-6k %":>9} {"seam":>6} {"KB":>5}')
    OUT.mkdir(exist_ok=True)
    for name, (x, loops, level) in SOUNDS.items():
        x = x - np.mean(x)
        x = x * level / np.max(np.abs(x))
        path = OUT / f'{name}.wav'
        with wave.open(str(path), 'wb') as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((x * 32767).astype('<i2').tobytes())
        peak, loud, heard, seam = measure(x, loops)
        print(f'{name:18} {len(x) / SR:5.1f} {peak:8.1f} {loud:8.1f} {heard:9.1f} {seam:6.2f} {path.stat().st_size // 1024:5}')
