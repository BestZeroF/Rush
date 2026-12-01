#!/usr/bin/env python3
"""Generador determinista de assets .wav para Rush (Fase 7).

Usa únicamente la biblioteca estándar de Python (math, wave, struct, os).
Genera PCM 16-bit mono a 44100 Hz con amplitud normalizada sin clipping (<= 0.85):
- 10 stems musicales en bucle exacto de 4 compases en assets/audio/music/
- 4 camas ambientales en bucle continuo de 4.0 s con crossfade en assets/audio/sfx/
- 29 SFX funcionales (pisadas, movimiento/precisión, interactivos/peligros, UI) en assets/audio/sfx/
"""

import math
import os
import struct
import wave

SAMPLE_RATE = 44100
TWO_PI = 2.0 * math.pi
MAX_PEAK = 0.85


class DetRng:
    """Generador pseudoaleatorio determinista (LCG 32-bit)."""

    def __init__(self, seed: int) -> None:
        self.state = seed & 0xFFFFFFFF

    def next_float(self) -> float:
        self.state = (1664525 * self.state + 1013904223) & 0xFFFFFFFF
        return (self.state / 2147483648.0) - 1.0


def midi_to_hz(midi_note: float) -> float:
    return 440.0 * (2.0 ** ((midi_note - 69.0) / 12.0))


def write_wav_mono(path: str, samples: list, target_peak: float = 0.80) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    peak = 0.0
    for s in samples:
        a = abs(s)
        if a > peak:
            peak = a
    safe_peak = min(target_peak, MAX_PEAK)
    scale = (safe_peak / peak) if peak > 1e-6 else 1.0
    if scale > 1.0 and peak <= safe_peak:
        # Si ya está por debajo del pico y no requiere subida extrema, normaliza de forma controlada
        scale = min(scale, 3.0)

    int_samples = []
    for s in samples:
        v = s * scale
        if v > MAX_PEAK:
            v = MAX_PEAK
        elif v < -MAX_PEAK:
            v = -MAX_PEAK
        int_samples.append(int(round(v * 32767.0)))

    raw = struct.pack("<" + "h" * len(int_samples), *int_samples)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(raw)


def add_looped(buf: list, start_idx: int, voice: list) -> None:
    n = len(buf)
    for i, val in enumerate(voice):
        buf[(start_idx + i) % n] += val


def synth_kick(dur: float = 0.24, f_start: float = 155.0, f_end: float = 44.0, drive: float = 1.6, amp: float = 0.90) -> list:
    count = int(dur * SAMPLE_RATE)
    out = [0.0] * count
    phase = 0.0
    for i in range(count):
        t = i / SAMPLE_RATE
        freq = f_end + (f_start - f_end) * math.exp(-t * 32.0)
        phase += TWO_PI * freq / SAMPLE_RATE
        env = math.exp(-t * 14.0) * (1.0 - math.exp(-t * 420.0))
        click = math.sin(TWO_PI * 1600.0 * t) * math.exp(-t * 210.0) * 0.22
        out[i] = math.tanh((math.sin(phase) * env + click) * drive) * amp
    return out


def synth_snare(dur: float = 0.20, tone_hz: float = 190.0, metallic: float = 0.0, amp: float = 0.72, seed: int = 101) -> list:
    rng = DetRng(seed)
    count = int(dur * SAMPLE_RATE)
    out = [0.0] * count
    lp = 0.0
    for i in range(count):
        t = i / SAMPLE_RATE
        n = rng.next_float()
        lp = lp + 0.42 * (n - lp)
        hp = n - lp
        body = math.sin(TWO_PI * (tone_hz * (1.0 + 0.25 * math.exp(-t * 50.0))) * t) * math.exp(-t * 24.0)
        ring = (math.sin(TWO_PI * 640.0 * t) + 0.6 * math.sin(TWO_PI * 980.0 * t)) * math.exp(-t * 30.0) * metallic
        snap = hp * math.exp(-t * 19.0) * 0.78
        out[i] = (body * 0.55 + snap + ring * 0.45) * amp
    return out


def synth_hat(dur: float = 0.07, open_hat: bool = False, amp: float = 0.34, seed: int = 202) -> list:
    rng = DetRng(seed)
    count = int(dur * SAMPLE_RATE)
    out = [0.0] * count
    decay = 14.0 if open_hat else 62.0
    prev = 0.0
    for i in range(count):
        t = i / SAMPLE_RATE
        n = rng.next_float()
        hp = n - prev * 0.85
        prev = n
        shimmer = (
            math.sin(TWO_PI * 3420.0 * t)
            + 0.7 * math.sin(TWO_PI * 5180.0 * t)
            + 0.5 * math.sin(TWO_PI * 7340.0 * t)
        ) * 0.16
        out[i] = (hp * 0.72 + shimmer) * math.exp(-t * decay) * amp
    return out


def synth_bass_note(freq: float, dur: float, amp: float = 0.48, drive: float = 1.4, cutoff: float = 0.24) -> list:
    count = int(dur * SAMPLE_RATE)
    out = [0.0] * count
    phase = 0.0
    lp = 0.0
    inv_sr = 1.0 / SAMPLE_RATE
    for i in range(count):
        t = i * inv_sr
        phase = (phase + freq * inv_sr) % 1.0
        saw = 2.0 * phase - 1.0
        sub = math.sin(TWO_PI * freq * t)
        raw = 0.55 * sub + 0.45 * saw
        env_c = min(0.95, cutoff + 0.45 * math.exp(-t * 18.0))
        lp = lp + env_c * (raw - lp)
        atk = min(1.0, t / 0.008)
        rel = min(1.0, max(0.0, (dur - t) / 0.025))
        out[i] = math.tanh(lp * drive) * atk * rel * amp
    return out


def synth_chord(freqs: list, dur: float, amp: float = 0.26, bright: float = 0.32, attack: float = 0.02) -> list:
    count = int(dur * SAMPLE_RATE)
    out = [0.0] * count
    n_notes = max(len(freqs), 1)
    phases = [0.0] * n_notes
    lp = 0.0
    inv_sr = 1.0 / SAMPLE_RATE
    for i in range(count):
        t = i * inv_sr
        s = 0.0
        for idx, f in enumerate(freqs):
            p = (phases[idx] + f * inv_sr) % 1.0
            phases[idx] = p
            saw = 2.0 * p - 1.0
            tri = 1.0 - 4.0 * abs(p - 0.5)
            s += 0.55 * saw + 0.45 * tri
        s /= n_notes
        lp = lp + bright * (s - lp)
        atk = min(1.0, t / max(attack, 0.003))
        rel = min(1.0, max(0.0, (dur - t) / min(0.08, dur * 0.4)))
        out[i] = lp * atk * rel * amp
    return out


def synth_arp_note(freq: float, dur: float, amp: float = 0.28, waveform: str = "square") -> list:
    count = int(dur * SAMPLE_RATE)
    out = [0.0] * count
    inv_sr = 1.0 / SAMPLE_RATE
    phase = 0.0
    for i in range(count):
        t = i * inv_sr
        phase = (phase + freq * inv_sr) % 1.0
        if waveform == "square":
            osc = (1.0 if phase < 0.38 else -1.0) * 0.65 + math.sin(TWO_PI * freq * t) * 0.35
        else:
            osc = (2.0 * phase - 1.0) * 0.65 + math.sin(TWO_PI * freq * 2.0 * t) * 0.35
        atk = min(1.0, t / 0.005)
        env = math.exp(-t * (6.5 / max(dur, 0.05)))
        rel = min(1.0, max(0.0, (dur - t) / 0.015))
        out[i] = osc * atk * env * rel * amp
    return out


# --- Generadores de música adaptativa (4 compases exactos por stem) ---

def generate_menu_loop(out_dir: str) -> None:
    bpm = 110.0
    beat = 60.0 / bpm
    total = int(round(16.0 * beat * SAMPLE_RATE))
    buf = [0.0] * total

    # Pad atmosférico oscuro (Cm9 -> Abmaj7 -> Fm9 -> G7sus4)
    chords = [
        [48, 55, 58, 62, 63],
        [44, 51, 55, 60, 63],
        [41, 48, 51, 55, 60],
        [43, 50, 53, 55, 62],
    ]
    for bar_i, notes in enumerate(chords):
        freqs = [midi_to_hz(n) for n in notes]
        pad = synth_chord(freqs, 4.0 * beat, amp=0.34, bright=0.14, attack=0.22)
        add_looped(buf, int(round(bar_i * 4.0 * beat * SAMPLE_RATE)), pad)

    # Pulso rítmico sutil + arpegio cristalino
    kick = synth_kick(0.24, 115.0, 40.0, drive=1.1, amp=0.45)
    hat = synth_hat(0.05, False, amp=0.14, seed=11)
    arp_notes = [60, 67, 70, 74, 67, 70, 75, 74]
    for step in range(32):
        pos = int(round(step * 0.5 * beat * SAMPLE_RATE))
        if step % 8 == 0 or step % 8 == 6:
            add_looped(buf, pos, kick)
        if step % 2 == 1:
            add_looped(buf, pos, hat)
        if step % 2 == 0:
            note = arp_notes[(step // 2) % len(arp_notes)]
            voice = synth_arp_note(midi_to_hz(note), 0.45 * beat, amp=0.16, waveform="saw")
            add_looped(buf, pos, voice)

    write_wav_mono(os.path.join(out_dir, "menu_loop.wav"), buf, 0.78)


def generate_level_01_stems(out_dir: str) -> None:
    """Nivel 1: 128 BPM · Breakbeat / Synth-Funk."""
    bpm = 128.0
    beat = 60.0 / bpm
    step_s = beat * 0.25  # semicorchea (64 pasos en 4 compases)
    total = int(round(16.0 * beat * SAMPLE_RATE))

    b1 = [0.0] * total
    b2 = [0.0] * total
    b3 = [0.0] * total

    kick = synth_kick(0.22, 155.0, 46.0, drive=1.55, amp=0.82)
    snare = synth_snare(0.18, 200.0, 0.12, amp=0.68, seed=101)
    ch_hat = synth_hat(0.055, False, amp=0.30, seed=102)
    op_hat = synth_hat(0.16, True, amp=0.32, seed=103)
    ride = synth_hat(0.22, True, amp=0.26, seed=104)

    # Layer 1: Bombo/caja breakbeat + bajo synth-funk con groove (Em -> C -> G -> D)
    kick_steps = {0, 6, 10}
    snare_steps = {4, 12}
    bass_prog = [
        (40, [0, 3, 6, 10, 14]),
        (36, [0, 3, 6, 10, 12]),
        (43, [0, 3, 6, 10, 14]),
        (38, [0, 2, 6, 10, 14]),
    ]
    for bar in range(4):
        root, hits = bass_prog[bar]
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            if s in kick_steps:
                add_looped(b1, idx, kick)
            if s in snare_steps:
                add_looped(b1, idx, snare)
            if s in hits:
                n_midi = root + (12 if s == 14 else 0)
                add_looped(b1, idx, synth_bass_note(midi_to_hz(n_midi), step_s * 1.8, amp=0.52, drive=1.45, cutoff=0.30))

    # Layer 2: Acordes synth-funk y hi-hats en contratiempo
    chords = [
        [52, 55, 59, 62],
        [48, 52, 55, 59],
        [55, 59, 62, 66],
        [50, 54, 57, 62],
    ]
    stab_steps = {0, 3, 6, 10, 12}
    for bar in range(4):
        freqs = [midi_to_hz(n) for n in chords[bar]]
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            if s % 2 == 1:
                add_looped(b2, idx, ch_hat)
            if s in {2, 10}:
                add_looped(b2, idx, op_hat)
            if s in stab_steps:
                add_looped(b2, idx, synth_chord(freqs, step_s * 1.9, amp=0.36, bright=0.40, attack=0.012))

    # Layer 3: Arpegio rápido brillante + platillos intensos en agudos
    arp_scales = [
        [64, 67, 71, 74, 76, 74, 71, 67],
        [60, 64, 67, 71, 72, 71, 67, 64],
        [67, 71, 74, 78, 79, 78, 74, 71],
        [62, 66, 69, 74, 76, 74, 69, 66],
    ]
    for bar in range(4):
        scale = arp_scales[bar]
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            note = scale[s % len(scale)]
            add_looped(b3, idx, synth_arp_note(midi_to_hz(note), step_s * 0.92, amp=0.36, waveform="square"))
            if s % 2 == 0:
                add_looped(b3, idx, ride)

    write_wav_mono(os.path.join(out_dir, "level_01_layer1_base.wav"), b1, 0.80)
    write_wav_mono(os.path.join(out_dir, "level_01_layer2_flow.wav"), b2, 0.78)
    write_wav_mono(os.path.join(out_dir, "level_01_layer3_rush.wav"), b3, 0.78)


def generate_level_02_stems(out_dir: str) -> None:
    """Nivel 2: 158 BPM · Drum & Bass melódico nocturno."""
    bpm = 158.0
    beat = 60.0 / bpm
    step_s = beat * 0.25
    total = int(round(16.0 * beat * SAMPLE_RATE))

    b1 = [0.0] * total
    b2 = [0.0] * total
    b3 = [0.0] * total

    kick = synth_kick(0.19, 175.0, 48.0, drive=1.7, amp=0.84)
    snare = synth_snare(0.16, 235.0, 0.18, amp=0.72, seed=201)
    ghost = synth_snare(0.10, 220.0, 0.10, amp=0.30, seed=202)
    hat = synth_hat(0.045, False, amp=0.28, seed=203)
    shaker = synth_hat(0.09, True, amp=0.30, seed=204)

    # Layer 1: DnB two-step sincopado + sub-bajo pulsante (Fm -> Db -> Eb -> Cm)
    sub_roots = [41, 37, 39, 36]
    for bar in range(4):
        root = sub_roots[bar]
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            if s in {0, 10}:
                add_looped(b1, idx, kick)
            if s in {4, 12}:
                add_looped(b1, idx, snare)
            if s in {7, 9, 15}:
                add_looped(b1, idx, ghost)
            if s in {0, 6, 10}:
                add_looped(b1, idx, synth_bass_note(midi_to_hz(root), step_s * 4.5, amp=0.56, drive=1.35, cutoff=0.18))

    # Layer 2: Sintetizadores oscuros cyberpunk y leads medios
    pads = [
        [53, 56, 60, 63],
        [49, 53, 56, 60],
        [51, 55, 58, 63],
        [48, 51, 55, 60],
    ]
    lead_seq = [65, 68, 72, 70, 68, 67, 65, 63]
    for bar in range(4):
        bar_idx = int(round(bar * 16 * step_s * SAMPLE_RATE))
        add_looped(b2, bar_idx, synth_chord([midi_to_hz(n) for n in pads[bar]], 15.5 * step_s, amp=0.34, bright=0.28, attack=0.04))
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            if s % 2 == 0:
                add_looped(b2, idx, hat)
            if s % 4 == 2:
                note = lead_seq[(bar * 2 + s // 4) % len(lead_seq)]
                add_looped(b2, idx, synth_arp_note(midi_to_hz(note), step_s * 2.4, amp=0.30, waveform="saw"))

    # Layer 3: Arpegio frenético cian y percusión aguda en estado Rush
    rush_arps = [
        [65, 68, 72, 75, 77, 75, 72, 68],
        [61, 65, 68, 72, 73, 72, 68, 65],
        [63, 67, 70, 75, 77, 75, 70, 67],
        [60, 63, 67, 72, 75, 72, 67, 63],
    ]
    for bar in range(4):
        seq = rush_arps[bar]
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            add_looped(b3, idx, synth_arp_note(midi_to_hz(seq[s % len(seq)]), step_s * 0.90, amp=0.35, waveform="square"))
            if s % 2 == 1:
                add_looped(b3, idx, shaker)

    write_wav_mono(os.path.join(out_dir, "level_02_layer1_base.wav"), b1, 0.80)
    write_wav_mono(os.path.join(out_dir, "level_02_layer2_flow.wav"), b2, 0.78)
    write_wav_mono(os.path.join(out_dir, "level_02_layer3_rush.wav"), b3, 0.78)


def generate_level_03_stems(out_dir: str) -> None:
    """Nivel 3: 172 BPM · Neurofunk industrial de gran altitud."""
    bpm = 172.0
    beat = 60.0 / bpm
    step_s = beat * 0.25
    total = int(round(16.0 * beat * SAMPLE_RATE))

    b1 = [0.0] * total
    b2 = [0.0] * total
    b3 = [0.0] * total

    kick = synth_kick(0.18, 190.0, 45.0, drive=2.2, amp=0.84)
    metal_snare = synth_snare(0.16, 260.0, 0.55, amp=0.74, seed=301)
    clang = synth_snare(0.12, 420.0, 0.85, amp=0.38, seed=302)
    hat = synth_hat(0.04, False, amp=0.30, seed=303)
    crash = synth_hat(0.24, True, amp=0.32, seed=304)

    # Layer 1: Percusión metálica afilada + bajo neurofunk distorsionado (Dm -> Bb -> Gm -> A7)
    neuro_roots = [38, 34, 43, 33]
    for bar in range(4):
        root = neuro_roots[bar]
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            if s in {0, 6, 10}:
                add_looped(b1, idx, kick)
            if s in {4, 12}:
                add_looped(b1, idx, metal_snare)
            if s in {14}:
                add_looped(b1, idx, clang)
            if s in {0, 3, 6, 8, 10, 14}:
                f_note = midi_to_hz(root + (1 if (bar == 3 and s >= 12) else 0))
                add_looped(b1, idx, synth_bass_note(f_note, step_s * 1.9, amp=0.56, drive=2.6, cutoff=0.38))

    # Layer 2: Cuerdas sintéticas tensas y pulsos industriales
    strings = [
        [50, 57, 62, 65],
        [46, 53, 58, 62],
        [43, 50, 55, 58],
        [45, 52, 57, 61],
    ]
    for bar in range(4):
        bar_idx = int(round(bar * 16 * step_s * SAMPLE_RATE))
        add_looped(b2, bar_idx, synth_chord([midi_to_hz(n) for n in strings[bar]], 15.5 * step_s, amp=0.34, bright=0.45, attack=0.02))
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            if s % 2 == 0:
                add_looped(b2, idx, hat)
            if s in {2, 6, 10, 14}:
                add_looped(b2, idx, synth_arp_note(midi_to_hz(strings[bar][2]), step_s * 1.2, amp=0.28, waveform="saw"))

    # Layer 3: Clímax expansivo de alta intensidad y arpegios rápidos
    climax_arps = [
        [62, 65, 69, 74, 77, 74, 69, 65],
        [58, 62, 65, 70, 74, 70, 65, 62],
        [55, 58, 62, 67, 70, 67, 62, 58],
        [57, 61, 64, 69, 73, 76, 73, 69],
    ]
    for bar in range(4):
        seq = climax_arps[bar]
        add_looped(b3, int(round(bar * 16 * step_s * SAMPLE_RATE)), crash)
        for s in range(16):
            idx = int(round((bar * 16 + s) * step_s * SAMPLE_RATE))
            add_looped(b3, idx, synth_arp_note(midi_to_hz(seq[s % len(seq)]), step_s * 0.88, amp=0.38, waveform="square"))
            if s % 2 == 1:
                add_looped(b3, idx, hat)

    write_wav_mono(os.path.join(out_dir, "level_03_layer1_base.wav"), b1, 0.80)
    write_wav_mono(os.path.join(out_dir, "level_03_layer2_flow.wav"), b2, 0.78)
    write_wav_mono(os.path.join(out_dir, "level_03_layer3_rush.wav"), b3, 0.78)


# --- Generadores de camas ambientales en bucle continuo (4.0 s con crossfade) ---

def make_seamless_loop(raw: list, loop_samples: int) -> list:
    extra = len(raw) - loop_samples
    out = raw[:loop_samples]
    if extra > 0:
        for i in range(extra):
            u = i / float(extra)
            fade_in = math.sin(u * math.pi * 0.5)
            fade_out = math.cos(u * math.pi * 0.5)
            out[i] = out[i] * fade_in + raw[loop_samples + i] * fade_out
    return out


def generate_ambient_beds(sfx_dir: str) -> None:
    loop_n = int(4.0 * SAMPLE_RATE)
    total_n = int(4.5 * SAMPLE_RATE)

    # 1) ambient_level_01: brisa matutina suave
    rng1 = DetRng(401)
    raw1 = [0.0] * total_n
    lp1 = 0.0
    lp2 = 0.0
    for i in range(total_n):
        t = i / SAMPLE_RATE
        n = rng1.next_float()
        lp1 += 0.045 * (n - lp1)
        lp2 += 0.015 * (lp1 - lp2)
        mod = 0.65 + 0.35 * math.sin(TWO_PI * 0.25 * t)
        hum = math.sin(TWO_PI * 110.0 * t) * 0.04
        raw1[i] = (lp2 * 1.8 * mod + hum)
    write_wav_mono(os.path.join(sfx_dir, "ambient_level_01.wav"), make_seamless_loop(raw1, loop_n), 0.45)

    # 2) ambient_level_02: lluvia constante nocturna
    rng2 = DetRng(402)
    raw2 = [0.0] * total_n
    lp = 0.0
    prev = 0.0
    for i in range(total_n):
        t = i / SAMPLE_RATE
        n = rng2.next_float()
        lp += 0.24 * (n - lp)
        hiss = n - prev * 0.70
        prev = n
        droplet = 0.0
        if (i % 4127) < 80:
            dt = (i % 4127) / SAMPLE_RATE
            droplet = math.sin(TWO_PI * 1950.0 * dt) * math.exp(-dt * 95.0) * 0.14
        raw2[i] = lp * 0.55 + hiss * 0.28 + droplet + math.sin(TWO_PI * 75.0 * t) * 0.05
    write_wav_mono(os.path.join(sfx_dir, "ambient_level_02.wav"), make_seamless_loop(raw2, loop_n), 0.55)

    # 3) ambient_level_03: aullido de viento de gran altitud
    rng3 = DetRng(403)
    raw3 = [0.0] * total_n
    bp_y1 = 0.0
    bp_y2 = 0.0
    lp = 0.0
    for i in range(total_n):
        t = i / SAMPLE_RATE
        n = rng3.next_float()
        lp += 0.08 * (n - lp)
        # Resonador variable suave para aullido de viento
        f_howl = 340.0 + 135.0 * math.sin(TWO_PI * 0.25 * t) + 55.0 * math.sin(TWO_PI * 0.5 * t)
        w = TWO_PI * f_howl / SAMPLE_RATE
        r = 0.992
        y = n * 0.025 + 2.0 * r * math.cos(w) * bp_y1 - (r * r) * bp_y2
        bp_y2 = bp_y1
        bp_y1 = y
        raw3[i] = lp * 0.75 + y * 0.55
    write_wav_mono(os.path.join(sfx_dir, "ambient_level_03.wav"), make_seamless_loop(raw3, loop_n), 0.58)

    # 4) wind_speed_loop: silbido aerodinámico continuo modulado por velocidad
    rng4 = DetRng(404)
    raw4 = [0.0] * total_n
    lp_a = 0.0
    lp_b = 0.0
    for i in range(total_n):
        t = i / SAMPLE_RATE
        n = rng4.next_float()
        lp_a += 0.26 * (n - lp_a)
        lp_b += 0.07 * (n - lp_b)
        band = lp_a - lp_b
        whistle = math.sin(TWO_PI * (520.0 + 35.0 * math.sin(TWO_PI * 0.5 * t)) * t) * 0.14
        raw4[i] = band * 1.25 + whistle
    write_wav_mono(os.path.join(sfx_dir, "wind_speed_loop.wav"), make_seamless_loop(raw4, loop_n), 0.65)


# --- Generadores de SFX funcionales ---

def synth_sfx_footstep(material: str, seed: int) -> list:
    rng = DetRng(seed)
    dur = 0.12 if material != "water" else 0.18
    count = int(dur * SAMPLE_RATE)
    out = [0.0] * count
    lp = 0.0
    for i in range(count):
        t = i / SAMPLE_RATE
        n = rng.next_float()
        if material == "concrete":
            lp += 0.30 * (n - lp)
            thud = math.sin(TWO_PI * (120.0 * math.exp(-t * 25.0) + 55.0) * t) * math.exp(-t * 38.0)
            grit = lp * math.exp(-t * 52.0) * 0.65
            out[i] = thud * 0.72 + grit
        elif material == "metal":
            lp += 0.48 * (n - lp)
            ring = (math.sin(TWO_PI * 720.0 * t) + 0.6 * math.sin(TWO_PI * 1340.0 * t)) * math.exp(-t * 30.0)
            thud = math.sin(TWO_PI * 185.0 * t) * math.exp(-t * 42.0)
            out[i] = thud * 0.5 + ring * 0.52 + (n - lp) * math.exp(-t * 55.0) * 0.28
        elif material == "glass":
            ping = (math.sin(TWO_PI * 2240.0 * t) + 0.7 * math.sin(TWO_PI * 3680.0 * t)) * math.exp(-t * 44.0)
            tap = n * math.exp(-t * 95.0) * 0.35
            out[i] = ping * 0.68 + tap
        elif material == "water":
            lp += 0.35 * (n - lp)
            splash = (n - lp * 0.5) * math.exp(-t * 17.0) * (1.0 - math.exp(-t * 140.0))
            bubble = math.sin(TWO_PI * (420.0 + 700.0 * t) * t) * math.exp(-t * 28.0) * 0.24
            out[i] = splash * 0.85 + bubble
        else:  # steel
            ring = (math.sin(TWO_PI * 520.0 * t) + 0.75 * math.sin(TWO_PI * 1190.0 * t) + 0.4 * math.sin(TWO_PI * 2180.0 * t)) * math.exp(-t * 24.0)
            impact = math.sin(TWO_PI * 150.0 * t) * math.exp(-t * 40.0)
            out[i] = impact * 0.55 + ring * 0.55
    return out


def synth_sfx_sweep(dur: float, f0: float, f1: float, amp: float = 0.75, noise_amt: float = 0.0, metallic: float = 0.0, seed: int = 500) -> list:
    rng = DetRng(seed)
    count = int(dur * SAMPLE_RATE)
    out = [0.0] * count
    phase = 0.0
    lp = 0.0
    for i in range(count):
        t = i / SAMPLE_RATE
        u = t / max(dur, 0.001)
        freq = f0 * ((f1 / max(f0, 1.0)) ** u)
        phase += TWO_PI * freq / SAMPLE_RATE
        atk = min(1.0, t / 0.006)
        env = math.exp(-u * 4.2) * atk * min(1.0, max(0.0, (dur - t) / 0.015))
        n = rng.next_float()
        lp += 0.32 * (n - lp)
        ring = math.sin(phase * 2.71) * metallic
        out[i] = (math.sin(phase) + ring * 0.45 + (n - lp * 0.4) * noise_amt) * env * amp
    return out


def generate_all_sfx(sfx_dir: str) -> None:
    # 1. Pisadas por material
    for idx, mat in enumerate(["concrete", "metal", "glass", "water", "steel"]):
        write_wav_mono(os.path.join(sfx_dir, f"footstep_{mat}.wav"), synth_sfx_footstep(mat, 510 + idx), 0.72)

    # 2. Movimiento y precisión
    write_wav_mono(os.path.join(sfx_dir, "jump.wav"), synth_sfx_sweep(0.16, 190.0, 560.0, 0.78, noise_amt=0.14, seed=520), 0.76)
    write_wav_mono(os.path.join(sfx_dir, "vault_normal.wav"), synth_sfx_sweep(0.18, 280.0, 680.0, 0.75, noise_amt=0.22, metallic=0.20, seed=521), 0.76)

    # vault_perfect: chasquido metálico limpio + brillo armónico
    vp_n = int(0.24 * SAMPLE_RATE)
    vp = [0.0] * vp_n
    for i in range(vp_n):
        t = i / SAMPLE_RATE
        snap = (math.sin(TWO_PI * 1480.0 * t) + 0.75 * math.sin(TWO_PI * 2220.0 * t) + 0.55 * math.sin(TWO_PI * 3340.0 * t)) * math.exp(-t * 18.0)
        chime = math.sin(TWO_PI * 987.77 * t) * math.exp(-t * 11.0) * 0.45
        vp[i] = (snap * 0.65 + chime) * min(1.0, t / 0.002)
    write_wav_mono(os.path.join(sfx_dir, "vault_perfect.wav"), vp, 0.80)

    # roll_perfect: chasquido + impacto seco
    rp_n = int(0.24 * SAMPLE_RATE)
    rp = [0.0] * rp_n
    rng_rp = DetRng(522)
    for i in range(rp_n):
        t = i / SAMPLE_RATE
        thud = math.sin(TWO_PI * (145.0 * math.exp(-t * 28.0) + 52.0) * t) * math.exp(-t * 22.0)
        snap = (math.sin(TWO_PI * 1680.0 * t) + 0.6 * math.sin(TWO_PI * 2520.0 * t)) * math.exp(-t * 34.0)
        brush = rng_rp.next_float() * math.exp(-t * 20.0) * 0.25
        rp[i] = thud * 0.65 + snap * 0.52 + brush
    write_wav_mono(os.path.join(sfx_dir, "roll_perfect.wav"), rp, 0.80)

    # hard_landing: golpe pesado grave
    hl_n = int(0.32 * SAMPLE_RATE)
    hl = [0.0] * hl_n
    rng_hl = DetRng(523)
    lp = 0.0
    for i in range(hl_n):
        t = i / SAMPLE_RATE
        n = rng_hl.next_float()
        lp += 0.14 * (n - lp)
        boom = math.sin(TWO_PI * (115.0 * math.exp(-t * 18.0) + 34.0) * t) * math.exp(-t * 11.0)
        hl[i] = math.tanh((boom * 0.95 + lp * math.exp(-t * 14.0) * 0.75) * 1.5)
    write_wav_mono(os.path.join(sfx_dir, "hard_landing.wav"), hl, 0.82)

    write_wav_mono(os.path.join(sfx_dir, "slide_start.wav"), synth_sfx_sweep(0.26, 480.0, 180.0, 0.75, noise_amt=0.65, seed=524), 0.74)
    write_wav_mono(os.path.join(sfx_dir, "wall_jump.wav"), synth_sfx_sweep(0.17, 240.0, 740.0, 0.80, noise_amt=0.18, metallic=0.25, seed=525), 0.78)
    write_wav_mono(os.path.join(sfx_dir, "air_dash.wav"), synth_sfx_sweep(0.22, 880.0, 260.0, 0.85, noise_amt=0.55, metallic=0.15, seed=526), 0.82)
    write_wav_mono(os.path.join(sfx_dir, "ledge_grab.wav"), synth_sfx_sweep(0.13, 340.0, 140.0, 0.75, noise_amt=0.35, metallic=0.25, seed=527), 0.75)

    # trick_start: zumbido ascendente limpio
    write_wav_mono(os.path.join(sfx_dir, "trick_start.wav"), synth_sfx_sweep(0.26, 320.0, 1280.0, 0.78, noise_amt=0.08, metallic=0.25, seed=528), 0.76)

    # trick_complete: acorde triunfal rápido de 2 notas
    tc_n = int(0.30 * SAMPLE_RATE)
    tc = [0.0] * tc_n
    for i in range(tc_n):
        t = i / SAMPLE_RATE
        f_a = 880.0 if t < 0.08 else 1318.5
        s = (math.sin(TWO_PI * f_a * t) + 0.45 * math.sin(TWO_PI * f_a * 1.5 * t)) * math.exp(-t * 9.5)
        tc[i] = s * min(1.0, t / 0.004)
    write_wav_mono(os.path.join(sfx_dir, "trick_complete.wav"), tc, 0.78)

    # trick_stumble: descenso áspero
    write_wav_mono(os.path.join(sfx_dir, "trick_stumble.wav"), synth_sfx_sweep(0.26, 360.0, 95.0, 0.82, noise_amt=0.45, metallic=0.30, seed=529), 0.80)

    # 3. Interactivos y peligros
    # glass_shatter: estallido cristalino seco multi-fragmento
    gs_n = int(0.42 * SAMPLE_RATE)
    gs = [0.0] * gs_n
    rng_gs = DetRng(530)
    shard_freqs = [2180.0, 2940.0, 3720.0, 4610.0, 5890.0]
    for i in range(gs_n):
        t = i / SAMPLE_RATE
        burst = rng_gs.next_float() * math.exp(-t * 22.0) * 0.65
        shards = 0.0
        for k, sf in enumerate(shard_freqs):
            delay = k * 0.018
            if t >= delay:
                dt = t - delay
                shards += math.sin(TWO_PI * sf * dt) * math.exp(-dt * (16.0 + k * 3.0)) * 0.28
        gs[i] = math.tanh((burst + shards) * 1.35)
    write_wav_mono(os.path.join(sfx_dir, "glass_shatter.wav"), gs, 0.83)

    # glass_rebound: golpe duro vítreo sin rotura
    write_wav_mono(os.path.join(sfx_dir, "glass_rebound.wav"), synth_sfx_sweep(0.20, 420.0, 120.0, 0.82, noise_amt=0.18, metallic=0.65, seed=531), 0.80)

    # scaffold_creak: crujido de madera/metal 0.5 s antes de ceder
    sc_n = int(0.45 * SAMPLE_RATE)
    sc = [0.0] * sc_n
    rng_sc = DetRng(532)
    phase_sc = 0.0
    for i in range(sc_n):
        t = i / SAMPLE_RATE
        creak_f = 220.0 + 180.0 * math.sin(TWO_PI * 7.5 * t) + 120.0 * (t / 0.45)
        phase_sc += TWO_PI * creak_f / SAMPLE_RATE
        saw = 2.0 * ((phase_sc / TWO_PI) % 1.0) - 1.0
        rattle = rng_sc.next_float() * (0.25 + 0.25 * math.sin(TWO_PI * 24.0 * t))
        env = min(1.0, t / 0.02) * min(1.0, max(0.0, (0.45 - t) / 0.05))
        sc[i] = (saw * 0.58 + rattle * 0.35) * env
    write_wav_mono(os.path.join(sfx_dir, "scaffold_creak.wav"), sc, 0.78)

    # neon_warning: zumbido eléctrico de advertencia de 0.4 s
    nw_n = int(0.38 * SAMPLE_RATE)
    nw = [0.0] * nw_n
    rng_nw = DetRng(533)
    for i in range(nw_n):
        t = i / SAMPLE_RATE
        buzz = (math.sin(TWO_PI * 120.0 * t) + 0.6 * math.sin(TWO_PI * 360.0 * t) + 0.4 * math.sin(TWO_PI * 960.0 * t))
        pulse = 0.55 + 0.45 * math.sin(TWO_PI * 18.0 * t)
        crackle = rng_nw.next_float() * 0.22
        env = min(1.0, t / 0.015) * min(1.0, max(0.0, (0.38 - t) / 0.04))
        nw[i] = (buzz * 0.42 * pulse + crackle) * env
    write_wav_mono(os.path.join(sfx_dir, "neon_warning.wav"), nw, 0.76)

    write_wav_mono(os.path.join(sfx_dir, "zipline_attach.wav"), synth_sfx_sweep(0.24, 920.0, 2100.0, 0.78, noise_amt=0.25, metallic=0.60, seed=534), 0.78)
    write_wav_mono(os.path.join(sfx_dir, "awning_bounce.wav"), synth_sfx_sweep(0.26, 130.0, 480.0, 0.84, noise_amt=0.10, metallic=0.10, seed=535), 0.80)
    write_wav_mono(os.path.join(sfx_dir, "steam_vent.wav"), synth_sfx_sweep(0.40, 1200.0, 420.0, 0.72, noise_amt=0.92, seed=536), 0.76)

    # checkpoint: arpegio ascendente cian brillante
    cp_n = int(0.42 * SAMPLE_RATE)
    cp = [0.0] * cp_n
    cp_notes = [587.33, 880.0, 1174.66]
    for k, freq in enumerate(cp_notes):
        start = int(k * 0.075 * SAMPLE_RATE)
        voice = synth_arp_note(freq, 0.26, amp=0.48, waveform="saw")
        for j, v in enumerate(voice):
            if start + j < cp_n:
                cp[start + j] += v
    write_wav_mono(os.path.join(sfx_dir, "checkpoint.wav"), cp, 0.80)

    # finish_beacon: fanfarria electrónica expansiva
    fb_n = int(0.75 * SAMPLE_RATE)
    fb = [0.0] * fb_n
    fb_notes = [523.25, 659.25, 783.99, 1046.5]
    for k, freq in enumerate(fb_notes):
        start = int(k * 0.08 * SAMPLE_RATE)
        voice = synth_chord([freq, freq * 1.5], 0.48, amp=0.38, bright=0.55, attack=0.01)
        for j, v in enumerate(voice):
            if start + j < fb_n:
                fb[start + j] += v
    write_wav_mono(os.path.join(sfx_dir, "finish_beacon.wav"), fb, 0.82)

    # player_death: impacto seco con caída sub-grave
    write_wav_mono(os.path.join(sfx_dir, "player_death.wav"), synth_sfx_sweep(0.38, 220.0, 42.0, 0.85, noise_amt=0.52, metallic=0.20, seed=537), 0.82)

    # 4. Interfaz
    write_wav_mono(os.path.join(sfx_dir, "ui_hover.wav"), synth_sfx_sweep(0.055, 680.0, 960.0, 0.50, seed=538), 0.55)
    write_wav_mono(os.path.join(sfx_dir, "ui_click.wav"), synth_sfx_sweep(0.085, 860.0, 1480.0, 0.72, metallic=0.28, seed=539), 0.72)


def main() -> None:
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    music_dir = os.path.join(repo_root, "assets", "audio", "music")
    sfx_dir = os.path.join(repo_root, "assets", "audio", "sfx")
    os.makedirs(music_dir, exist_ok=True)
    os.makedirs(sfx_dir, exist_ok=True)

    print("Generando stems musicales adaptativos (10 WAVs)...")
    generate_menu_loop(music_dir)
    generate_level_01_stems(music_dir)
    generate_level_02_stems(music_dir)
    generate_level_03_stems(music_dir)

    print("Generando camas ambientales en bucle continuo (4 WAVs)...")
    generate_ambient_beds(sfx_dir)

    print("Generando efectos de sonido funcionales (29 WAVs)...")
    generate_all_sfx(sfx_dir)

    music_files = sorted(f for f in os.listdir(music_dir) if f.endswith(".wav"))
    sfx_files = sorted(f for f in os.listdir(sfx_dir) if f.endswith(".wav"))
    print(f"Completado: {len(music_files)} archivos en assets/audio/music/ y {len(sfx_files)} archivos en assets/audio/sfx/.")


if __name__ == "__main__":
    main()
