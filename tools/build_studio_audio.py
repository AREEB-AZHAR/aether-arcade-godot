"""
Aether Arcade — Indie Studio Audio Synthesizer (Offline Asset Generator)
Produces 26 physical 16-bit PCM WAV files inside res://assets/audio/:
  - 21 multi-layered SFX (res://assets/audio/sfx/*.wav)
  -  5 seamless looping musical soundtracks (res://assets/audio/music/*.wav)

Uses numpy + scipy for resonant filtering, modal metallic resonance,
Schroeder comb/allpass reverb tails, soft-clip tube saturation, and
equal-power seamless loop crossfading.
"""

import os
import wave
import numpy as np
from scipy.signal import butter, sosfilt, lfilter

SR = 22050
OUT_ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
SFX_DIR = os.path.join(OUT_ROOT, "sfx")
MUS_DIR = os.path.join(OUT_ROOT, "music")

os.makedirs(SFX_DIR, exist_ok=True)
os.makedirs(MUS_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# Core DSP utilities
# ---------------------------------------------------------------------------

def save_wav(path: str, audio: np.ndarray, peak: float = 0.88) -> None:
    arr = np.asarray(audio, dtype=np.float64)
    arr = np.nan_to_num(arr, nan=0.0, posinf=0.0, neginf=0.0)
    # Remove DC offset
    arr = arr - np.mean(arr)
    max_abs = float(np.max(np.abs(arr)))
    if max_abs > 1e-6:
        arr = arr * (peak / max_abs)
    arr = np.clip(arr, -0.98, 0.98)
    pcm = np.round(arr * 32767.0).astype(np.int16)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())


def t_vec(dur: float) -> np.ndarray:
    return np.linspace(0.0, dur, max(64, int(round(dur * SR))), endpoint=False)


def sweep_phase(f0: float, f1: float, n: int, curve: float = 1.0) -> np.ndarray:
    u = np.linspace(0.0, 1.0, n, endpoint=False) ** curve
    freqs = f0 * (f1 / max(f0, 1.0)) ** u if (f0 > 0 and f1 > 0) else (f0 + (f1 - f0) * u)
    return 2.0 * np.pi * np.cumsum(freqs) / SR


def soft_clip(x: np.ndarray, drive: float = 1.4) -> np.ndarray:
    return np.tanh(x * drive) / np.tanh(drive)


def lowpass(x: np.ndarray, cutoff: float, order: int = 4) -> np.ndarray:
    c = float(np.clip(cutoff / (SR * 0.5), 0.002, 0.96))
    return sosfilt(butter(order, c, btype="low", output="sos"), x)


def highpass(x: np.ndarray, cutoff: float, order: int = 3) -> np.ndarray:
    c = float(np.clip(cutoff / (SR * 0.5), 0.002, 0.96))
    return sosfilt(butter(order, c, btype="high", output="sos"), x)


def bandpass(x: np.ndarray, lo: float, hi: float, order: int = 3) -> np.ndarray:
    l = float(np.clip(lo / (SR * 0.5), 0.002, 0.90))
    h = float(np.clip(hi / (SR * 0.5), l + 0.01, 0.96))
    return sosfilt(butter(order, [l, h], btype="band", output="sos"), x)


def env_ad(n: int, attack_s: float = 0.004, decay_pow: float = 2.8) -> np.ndarray:
    a = max(4, int(attack_s * SR))
    a = min(a, n // 2)
    env = np.ones(n, dtype=np.float64)
    env[:a] = np.linspace(0.0, 1.0, a)
    rem = n - a
    env[a:] = np.linspace(1.0, 0.0, rem) ** decay_pow
    return env


def schroeder_reverb(x: np.ndarray, mix: float = 0.28, decay: float = 0.45, tail_s: float = 0.25) -> np.ndarray:
    """Compact lush Schroeder-style reverb (4 parallel combs + 1 allpass)."""
    pad = int(tail_s * SR)
    inp = np.concatenate([x, np.zeros(pad, dtype=np.float64)]) if pad > 0 else x.copy()
    delays_ms = [29.7, 37.1, 41.1, 43.7]
    wet = np.zeros_like(inp)
    for dms in delays_ms:
        d = max(16, int(dms * 0.001 * SR))
        b = np.zeros(d + 1, dtype=np.float64)
        b[d] = 1.0
        a = np.zeros(d + 1, dtype=np.float64)
        a[0] = 1.0
        a[d] = -decay
        wet += lfilter(b, a, inp) * 0.25
    # One gentle allpass diffuser
    da = int(5.0 * 0.001 * SR)
    g = 0.52
    b2 = np.zeros(da + 1, dtype=np.float64)
    b2[0] = -g
    b2[da] = 1.0
    a2 = np.zeros(da + 1, dtype=np.float64)
    a2[0] = 1.0
    a2[da] = -g
    wet = lfilter(b2, a2, wet)
    wet = lowpass(wet, 5200.0, 2)
    return inp * (1.0 - mix) + wet * mix


def saw_wave(ph: np.ndarray) -> np.ndarray:
    return (np.mod(ph / (2.0 * np.pi), 1.0) * 2.0 - 1.0)


def tri_wave(ph: np.ndarray) -> np.ndarray:
    return np.abs(np.mod(ph / (2.0 * np.pi), 1.0) * 4.0 - 2.0) - 1.0


def sq_wave(ph: np.ndarray, duty: float = 0.5) -> np.ndarray:
    return np.where(np.mod(ph / (2.0 * np.pi), 1.0) < duty, 1.0, -1.0)


def noise(n: int, seed: int = 42) -> np.ndarray:
    return np.random.default_rng(seed).uniform(-1.0, 1.0, n)


def midi_hz(note: float) -> float:
    return 440.0 * (2.0 ** ((note - 69.0) / 12.0))


# ---------------------------------------------------------------------------
# 21 Multi-Layered Studio SFX
# ---------------------------------------------------------------------------

def build_sfx() -> int:
    count = 0

    def emit(name: str, sig: np.ndarray, peak: float = 0.88) -> None:
        nonlocal count
        save_wav(os.path.join(SFX_DIR, f"{name}.wav"), sig, peak=peak)
        count += 1

    # 1. Autocannon / brass blaster
    t = t_vec(0.14); n = len(t)
    ph = sweep_phase(640, 95, n, 0.72)
    body = (np.sin(ph) * 0.65 + saw_wave(ph * 1.01) * 0.35) * env_ad(n, 0.002, 3.0)
    click = highpass(noise(n, 1), 1900) * env_ad(n, 0.001, 12.0) * 0.75
    puff = bandpass(noise(n, 2), 450, 2200) * env_ad(n, 0.003, 4.8) * 0.42
    emit("shoot_cannon", schroeder_reverb(soft_clip(body + click + puff, 1.8), 0.14, 0.25, 0.05))

    # 2. Hydraulic Plasma Harpoon (underwater pneumatic snap)
    t = t_vec(0.19); n = len(t)
    ph = sweep_phase(520, 78, n, 0.85)
    twang = (np.sin(ph) + 0.35 * np.sin(ph * 2.02)) * env_ad(n, 0.003, 2.5)
    bubble = bandpass(noise(n, 3), 260, 1400) * (np.sin(2 * np.pi * 24 * t) * 0.35 + 0.65) * env_ad(n, 0.006, 3.4) * 0.55
    emit("shoot_harpoon", schroeder_reverb(soft_clip(twang * 0.8 + bubble, 1.5), 0.26, 0.40, 0.09))

    # 3. Heavy Slag Scatter-Cannon (sub kick + blast + shell clink)
    t = t_vec(0.24); n = len(t)
    sub = np.sin(sweep_phase(195, 42, n, 0.7)) * env_ad(n, 0.002, 2.4) * 0.95
    roar = lowpass(noise(n, 4), 2400) * env_ad(n, 0.002, 3.2) * 0.85
    crunch = highpass(noise(n, 5), 2500) * env_ad(n, 0.001, 9.0) * 0.65
    clink = np.sin(2 * np.pi * 2850 * t) * np.exp(-np.maximum(0, t - 0.045) * 45) * (t >= 0.045) * 0.18
    emit("shoot_scatter", schroeder_reverb(soft_clip(sub + roar + crunch + clink, 2.2), 0.20, 0.36, 0.10))

    # 4. Katana Slash Swing (air-rip sweep + steel ring)
    t = t_vec(0.18); n = len(t)
    nz = noise(n, 6)
    whoosh_hi = bandpass(nz, 1400, 4800) * np.exp(-((t - 0.055) / 0.042) ** 2) * 0.95
    whoosh_lo = bandpass(nz, 380, 1200) * np.exp(-((t - 0.04) / 0.048) ** 2) * 0.55
    steel = (np.sin(sweep_phase(2850, 2100, n)) * 0.18 + np.sin(sweep_phase(4120, 3300, n)) * 0.10) * env_ad(n, 0.004, 4.0)
    emit("slash_swing", schroeder_reverb(soft_clip(whoosh_hi + whoosh_lo + steel, 1.5), 0.18, 0.30, 0.06))

    # 5. Dash / Jet Whoosh
    t = t_vec(0.24); n = len(t)
    nz = noise(n, 7)
    wind = bandpass(nz, 300, 1800) * np.exp(-((t - 0.07) / 0.075) ** 2) * 0.72
    jet = np.sin(sweep_phase(130, 460, n, 1.15)) * env_ad(n, 0.02, 2.4) * 0.36
    emit("dash_whoosh", schroeder_reverb(soft_clip(wind + jet, 1.4), 0.20, 0.34, 0.08))

    # 6. Meaty Hit Thud (armor impact + sub knock)
    t = t_vec(0.12); n = len(t)
    sub = np.sin(sweep_phase(215, 58, n, 0.65)) * env_ad(n, 0.001, 3.6) * 0.95
    snap = bandpass(noise(n, 8), 700, 3400) * env_ad(n, 0.001, 10.5) * 0.75
    emit("hit_thud", soft_clip(sub + snap, 1.9))

    # 7. Critical Shatter (crystalline burst + punch)
    t = t_vec(0.32); n = len(t)
    punch = np.sin(sweep_phase(290, 62, n, 0.6)) * env_ad(n, 0.001, 4.2) * 0.65
    glass = np.zeros(n)
    for f, amp, dec in [(1320, 0.34, 9.0), (1975, 0.28, 11.0), (2637, 0.22, 13.0), (3520, 0.16, 15.0)]:
        glass += np.sin(2 * np.pi * f * t + np.sin(2 * np.pi * 12 * t) * 0.15) * np.exp(-t * dec) * amp
    shimmer = highpass(noise(n, 9), 3800) * env_ad(n, 0.002, 6.2) * 0.32
    emit("crit_shatter", schroeder_reverb(soft_clip(punch + glass + shimmer, 1.5), 0.28, 0.44, 0.14))

    # 8. Katana Parry Clang (modal steel bell + electric spark)
    t = t_vec(0.46); n = len(t)
    bell = np.zeros(n)
    for ratio, amp, dec in [(1.0, 0.42, 4.5), (1.414, 0.32, 6.0), (2.756, 0.24, 8.2), (3.89, 0.14, 11.0), (5.12, 0.08, 15.0)]:
        bell += np.sin(2 * np.pi * 1120 * ratio * t) * np.exp(-t * dec) * amp
    spark = highpass(noise(n, 10), 2800) * env_ad(n, 0.001, 14.0) * 0.68
    thwack = np.sin(sweep_phase(420, 95, n)) * env_ad(n, 0.001, 7.0) * 0.45
    emit("parry_clang", schroeder_reverb(soft_clip(bell + spark + thwack, 1.6), 0.32, 0.48, 0.18))

    # 9. Graze Spark (clean electric arc ping)
    t = t_vec(0.16); n = len(t)
    ping = (np.sin(sweep_phase(1046, 1568, n)) * 0.45 + np.sin(2 * np.pi * 2093 * t) * 0.25) * env_ad(n, 0.002, 4.2)
    zap = bandpass(noise(n, 11), 2400, 6800) * env_ad(n, 0.001, 11.0) * 0.32
    emit("graze_spark", schroeder_reverb(ping + zap, 0.18, 0.30, 0.06))

    # 10. Barrel / Mine Explosion (layered sub boom + roaring debris + tail)
    t = t_vec(0.68); n = len(t)
    sub = np.sin(sweep_phase(140, 29, n, 0.72)) * env_ad(n, 0.003, 1.8) * 1.05
    boom = lowpass(noise(n, 12), 1100) * env_ad(n, 0.005, 2.2) * 0.92
    crackle = highpass(noise(n, 13), 2100) * (noise(n, 14) > 0.75).astype(float) * env_ad(n, 0.004, 3.0) * 0.85
    mid = bandpass(noise(n, 15), 250, 900) * env_ad(n, 0.008, 2.8) * 0.65
    emit("barrel_boom", schroeder_reverb(soft_clip(sub + boom + crackle + mid, 2.3), 0.34, 0.50, 0.24))

    # 11. Player Hurt (shield fracture + low warning thump)
    t = t_vec(0.24); n = len(t)
    thump = (sq_wave(sweep_phase(185, 48, n), 0.4) * 0.42 + np.sin(sweep_phase(140, 38, n)) * 0.75) * env_ad(n, 0.002, 2.6)
    crack = bandpass(noise(n, 16), 900, 4200) * env_ad(n, 0.001, 8.0) * 0.55
    emit("player_hurt", schroeder_reverb(soft_clip(thump + crack, 1.9), 0.16, 0.32, 0.08))

    # 12. XP Chime (warm celesta/marimba note — pitched by AudioFX pentatonic!)
    t = t_vec(0.22); n = len(t)
    sig = (np.sin(2 * np.pi * 523.25 * t) * 0.65 + np.sin(2 * np.pi * 1046.5 * t) * 0.24 + np.sin(2 * np.pi * 2093.0 * t) * 0.10) * env_ad(n, 0.003, 3.6)
    emit("xp_chime", schroeder_reverb(sig, 0.28, 0.40, 0.12))

    # 13. Level-Up Arpeggio (maj9 heroic ascending chime!)
    t = t_vec(0.72); n = len(t)
    sig = np.zeros(n)
    for idx, note in enumerate([60, 64, 67, 71, 74]):  # C4 E4 G4 B4 D5
        start = int(idx * 0.065 * SR)
        seg_n = n - start
        if seg_n <= 0:
            continue
        ts = np.arange(seg_n) / SR
        f = midi_hz(note)
        sig[start:] += (np.sin(2 * np.pi * f * ts) * 0.55 + tri_wave(2 * np.pi * f * 2 * ts) * 0.16) * env_ad(seg_n, 0.006, 2.6)
    emit("level_up", schroeder_reverb(soft_clip(sig, 1.3), 0.36, 0.50, 0.24))

    # 14. Overdrive Combo Milestone (heroic brass-bell stab)
    t = t_vec(0.45); n = len(t)
    sig = np.zeros(n)
    for note in [62, 69, 74]:  # D4 A4 D5
        f = midi_hz(note)
        sig += (lowpass(saw_wave(2 * np.pi * f * t), 2200) * 0.30 + np.sin(2 * np.pi * f * 2 * t) * 0.18) * env_ad(n, 0.008, 2.4)
    emit("overdrive_pop", schroeder_reverb(soft_clip(sig, 1.4), 0.34, 0.46, 0.16))

    # 15. Shrine Complete / Solar Judgment (sacred harmonic choir-bell swell)
    t = t_vec(0.88); n = len(t)
    sig = np.zeros(n)
    for note in [57, 64, 69, 76, 81]:  # A3 E4 A4 E5 A5
        f = midi_hz(note)
        vib = np.sin(2 * np.pi * 4.5 * t) * 0.003
        sig += (np.sin(2 * np.pi * f * (1 + vib) * t) * 0.32 + tri_wave(2 * np.pi * f * t) * 0.14) * env_ad(n, 0.06, 2.0)
    emit("shrine_done", schroeder_reverb(soft_clip(sig, 1.25), 0.44, 0.58, 0.30))

    # 16. Boss Warning Horn (subterranean brass foghorn!)
    t = t_vec(0.95); n = len(t)
    horn = np.zeros(n)
    for f0, f1, amp in [(73.4, 65.4, 0.55), (146.8, 130.8, 0.36), (110.0, 98.0, 0.28)]:
        ph = sweep_phase(f0, f1, n, 1.0)
        horn += lowpass(saw_wave(ph) + 0.35 * saw_wave(ph * 1.008), 880) * amp
    horn *= env_ad(n, 0.08, 1.55)
    rumble = lowpass(noise(n, 17), 220) * env_ad(n, 0.05, 1.8) * 0.25
    emit("boss_warn", schroeder_reverb(soft_clip(horn + rumble, 1.8), 0.38, 0.54, 0.28))

    # 17. Rift Portal Open (swirling shimmer chord)
    t = t_vec(0.82); n = len(t)
    sig = np.zeros(n)
    for note, mult in [(55, 1.0), (62, 1.5), (67, 2.0), (74, 2.5)]:
        ph = sweep_phase(midi_hz(note) * 0.9, midi_hz(note) * 1.02, n, 0.8)
        sig += (np.sin(ph) * 0.35 + np.sin(ph * mult) * 0.14) * env_ad(n, 0.12, 2.1)
    air = bandpass(noise(n, 18), 1000, 4200) * env_ad(n, 0.10, 2.2) * 0.25
    emit("portal_open", schroeder_reverb(sig + air, 0.45, 0.56, 0.30))

    # 18. Victory Fanfare (lush indie triumph chord)
    t = t_vec(1.35); n = len(t)
    sig = np.zeros(n)
    prog = [(0.00, 60), (0.09, 64), (0.18, 67), (0.28, 72), (0.28, 76), (0.28, 79)]
    for st_s, note in prog:
        s0 = int(st_s * SR)
        sn = n - s0
        if sn <= 0:
            continue
        ts = np.arange(sn) / SR
        f = midi_hz(note)
        voice = lowpass(saw_wave(2 * np.pi * f * ts), 2400) * 0.24 + np.sin(2 * np.pi * f * ts) * 0.36
        sig[s0:] += voice * env_ad(sn, 0.015, 1.75)
    emit("victory_fanfare", schroeder_reverb(soft_clip(sig, 1.3), 0.42, 0.56, 0.36))

    # 19. UI Click (crisp wooden/glass detent)
    t = t_vec(0.055); n = len(t)
    sig = (np.sin(sweep_phase(780, 380, n)) * 0.72 + highpass(noise(n, 19), 2600) * 0.18) * env_ad(n, 0.001, 4.5)
    emit("ui_click", sig, peak=0.72)

    # 20. UI Hover (ultra-soft tactile tick)
    t = t_vec(0.032); n = len(t)
    sig = np.sin(sweep_phase(1100, 820, n)) * env_ad(n, 0.001, 5.2)
    emit("ui_hover", sig, peak=0.42)

    # 21. Story Radio / Telegraph Chirp (incoming chronicle beat!)
    t = t_vec(0.28); n = len(t)
    sig = np.zeros(n)
    for st_s, hz in [(0.0, 880.0), (0.075, 1318.5)]:
        s0 = int(st_s * SR)
        sn = min(int(0.065 * SR), n - s0)
        ts = np.arange(sn) / SR
        sig[s0:s0 + sn] += (np.sin(2 * np.pi * hz * ts) * 0.65 + np.sin(2 * np.pi * hz * 2.0 * ts) * 0.18) * env_ad(sn, 0.004, 2.8)
    emit("story_radio", schroeder_reverb(sig, 0.24, 0.35, 0.10), peak=0.65)

    return count


# ---------------------------------------------------------------------------
# 5 Seamless Looping Soundtrack Beds (Indie Studio Atmosphere)
# ---------------------------------------------------------------------------

def make_loop(sig: np.ndarray, xf_s: float = 1.2) -> np.ndarray:
    """Equal-power overlap crossfade tail back onto head for click-free Forward looping."""
    xf = min(int(xf_s * SR), len(sig) // 4)
    body = sig[:-xf].copy()
    tail = sig[-xf:]
    u = np.linspace(0.0, np.pi * 0.5, xf)
    body[:xf] = body[:xf] * np.sin(u) + tail * np.cos(u)
    return body


def synth_music_bed(
    bpm: float,
    bars: int,
    chords: list,
    arp_pattern: list,
    pad_cutoff: float,
    bass_wave: str = "tri",
    lead_wave: str = "sine",
    kick_amp: float = 0.0,
    hat_amp: float = 0.0,
    reverb_mix: float = 0.38,
    seed: int = 100,
) -> np.ndarray:
    bar_s = 4.0 * 60.0 / bpm
    total_s = bars * bar_s + 1.4  # extra tail to fold back cleanly
    n = int(round(total_s * SR))
    t = np.arange(n) / SR
    mix = np.zeros(n, dtype=np.float64)
    rng = np.random.default_rng(seed)

    # Lush detuned chord pad across bars
    for b in range(bars + 1):
        ch = chords[b % len(chords)]
        s0 = int(b * bar_s * SR)
        sn = int((bar_s + 0.45) * SR)
        if s0 >= n:
            break
        sn = min(sn, n - s0)
        ts = np.arange(sn) / SR
        pad_env = np.minimum(1.0, ts / 0.32) * np.minimum(1.0, (sn / SR - ts) / 0.45)
        pad = np.zeros(sn)
        for note in ch:
            f = midi_hz(note)
            pad += saw_wave(2 * np.pi * f * 0.996 * ts) * 0.14
            pad += saw_wave(2 * np.pi * f * 1.004 * ts) * 0.14
            pad += np.sin(2 * np.pi * f * ts) * 0.18
        mix[s0:s0 + sn] += lowpass(pad, pad_cutoff, 2) * pad_env * 0.55

        # Deep supportive bass on bar roots
        f_bass = midi_hz(ch[0] - 12)
        if bass_wave == "saw":
            b_sig = lowpass(saw_wave(2 * np.pi * f_bass * ts), 340, 2)
        else:
            b_sig = tri_wave(2 * np.pi * f_bass * ts) * 0.7 + np.sin(2 * np.pi * f_bass * ts) * 0.5
        mix[s0:s0 + sn] += b_sig * pad_env * 0.32

    # Melodic 8th-note arpeggio plucks
    step_s = bar_s / 8.0
    total_steps = int(bars * 8) + 4
    for st in range(total_steps):
        bar_idx = (st // 8) % len(chords)
        ch = chords[bar_idx]
        idx = arp_pattern[st % len(arp_pattern)]
        if idx < 0:
            continue
        note = ch[idx % len(ch)] + (12 if idx >= len(ch) else 0)
        f = midi_hz(note)
        s0 = int(st * step_s * SR)
        sn = min(int(step_s * 1.8 * SR), n - s0)
        if sn <= 16:
            continue
        ts = np.arange(sn) / SR
        if lead_wave == "tri":
            plk = tri_wave(2 * np.pi * f * ts) * 0.55 + np.sin(2 * np.pi * f * 2 * ts) * 0.16
        elif lead_wave == "saw":
            plk = lowpass(saw_wave(2 * np.pi * f * ts), 1850, 2) * 0.45
        else:
            plk = np.sin(2 * np.pi * f * ts) * 0.65 + np.sin(2 * np.pi * f * 2 * ts) * 0.14
        mix[s0:s0 + sn] += plk * env_ad(sn, 0.008, 3.0) * 0.24

    # Soft rhythmic pulse (optional)
    beat_s = 60.0 / bpm
    for bt in range(bars * 4 + 2):
        s0 = int(bt * beat_s * SR)
        if kick_amp > 0.0 and (bt % 2 == 0 or kick_amp > 0.32):
            kn = min(int(0.20 * SR), n - s0)
            if kn > 16:
                k = np.sin(sweep_phase(115, 38, kn, 0.65)) * env_ad(kn, 0.002, 3.2)
                mix[s0:s0 + kn] += k * kick_amp
        if hat_amp > 0.0:
            h0 = int((bt + 0.5) * beat_s * SR)
            hn = min(int(0.055 * SR), n - h0)
            if hn > 16:
                h = highpass(rng.uniform(-1, 1, hn), 4500) * env_ad(hn, 0.001, 5.5)
                mix[h0:h0 + hn] += h * hat_amp

    # Apply reverb tail and fold tail back to head for seamless looping
    rev = schroeder_reverb(mix, mix=reverb_mix, decay=0.46, tail_s=0.0)
    return make_loop(soft_clip(rev, 1.2), xf_s=1.4)


def build_music() -> int:
    tracks = [
        # Hub: dreamy celestial Dorian wonder (no drums)
        ("bgm_hub", synth_music_bed(
            bpm=78, bars=4,
            chords=[[50, 57, 62, 65], [48, 55, 60, 64], [46, 53, 58, 62], [45, 52, 57, 60]],
            arp_pattern=[0, 2, 3, 4, 2, 3, 1, -1],
            pad_cutoff=920, bass_wave="tri", lead_wave="sine",
            kick_amp=0.0, hat_amp=0.0, reverb_mix=0.48, seed=101,
        )),
        # Arcane (Runeslinger / Astral Survivor): luminous mystic pulse
        ("bgm_arcane", synth_music_bed(
            bpm=108, bars=4,
            chords=[[52, 59, 64, 67], [48, 55, 60, 64], [50, 57, 62, 66], [47, 54, 59, 62]],
            arp_pattern=[0, 2, 1, 3, 2, 4, 3, 2],
            pad_cutoff=1250, bass_wave="tri", lead_wave="tri",
            kick_amp=0.22, hat_amp=0.08, reverb_mix=0.40, seed=102,
        )),
        # Clockwork / Foundry (Aether-Clock / Sky-Forge / Cinder-Rail): driving heroic brass pulse
        ("bgm_clockwork", synth_music_bed(
            bpm=122, bars=4,
            chords=[[45, 52, 57, 60], [43, 50, 55, 59], [41, 48, 53, 57], [40, 47, 52, 56]],
            arp_pattern=[0, 1, 2, 3, 2, 1, 4, 3],
            pad_cutoff=1420, bass_wave="saw", lead_wave="saw",
            kick_amp=0.36, hat_amp=0.14, reverb_mix=0.30, seed=103,
        )),
        # Abyss / Valley (Chrono-Siege / Abyssal Vault): tense deep-sea ambient swell
        ("bgm_abyss", synth_music_bed(
            bpm=88, bars=4,
            chords=[[43, 50, 55, 58], [41, 48, 53, 56], [39, 46, 51, 55], [40, 47, 52, 55]],
            arp_pattern=[0, -1, 2, 3, -1, 1, 3, -1],
            pad_cutoff=680, bass_wave="tri", lead_wave="sine",
            kick_amp=0.16, hat_amp=0.05, reverb_mix=0.52, seed=104,
        )),
        # Neon Ronin (Rift-Blade): taut pentatonic cyber-samurai beat
        ("bgm_neon_ronin", synth_music_bed(
            bpm=126, bars=4,
            chords=[[47, 54, 59, 62], [45, 52, 57, 61], [43, 50, 55, 59], [42, 49, 54, 58]],
            arp_pattern=[0, 3, 2, 4, 1, 3, 4, 2],
            pad_cutoff=1680, bass_wave="saw", lead_wave="tri",
            kick_amp=0.40, hat_amp=0.17, reverb_mix=0.28, seed=105,
        )),
    ]
    for name, sig in tracks:
        save_wav(os.path.join(MUS_DIR, f"{name}.wav"), sig, peak=0.72)
    return len(tracks)


if __name__ == "__main__":
    n_sfx = build_sfx()
    n_mus = build_music()
    total_kb = 0.0
    for d in (SFX_DIR, MUS_DIR):
        for f in os.listdir(d):
            if f.endswith(".wav"):
                total_kb += os.path.getsize(os.path.join(d, f)) / 1024.0
    print(f"GENERATED: {n_sfx} SFX + {n_mus} Music tracks ({total_kb:.1f} KB raw PCM)")
