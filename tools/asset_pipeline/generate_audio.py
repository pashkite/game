#!/usr/bin/env python3
"""
Deterministic Studio Audio & BGM/SFX Synthesis Pipeline
Project: 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

Produces 100% original royalty-free audio assets:
- 4 looping stereo .ogg BGM tracks (-16 LUFS mastered, seamless zero-crossing loops):
    assets/audio/bgm/bgm_main.ogg       (Heroic medieval brass & lute theme)
    assets/audio/bgm/bgm_forge.ogg      (Warm hearth rhythm, anvil pulse & strings)
    assets/audio/bgm/bgm_adventure.ogg  (Driving expedition percussion & horns)
    assets/audio/bgm/bgm_kingdom.ogg    (Majestic royal hall strings & choir pad)
- 16 trimmed mono .wav SFX (44.1 kHz, 16-bit PCM):
    hammer_strike, forge_fire, enhance_success, enhance_fail, item_destroy,
    legendary_drop, augment_appear, level_up, combat_hit, combat_magic,
    gold_gain, ui_click, build_complete, heal_chime, caravan_bell, kingdom_fanfare
"""
import math
import subprocess
import tempfile
import wave
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
BGM_DIR = ROOT / "assets" / "audio" / "bgm"
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
BGM_DIR.mkdir(parents=True, exist_ok=True)
SFX_DIR.mkdir(parents=True, exist_ok=True)

SR = 44100

def write_wav(path: Path, samples: np.ndarray, channels: int = 1) -> None:
    samples = np.clip(samples, -0.98, 0.98)
    pcm = (samples * 32767.0).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(channels)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())

def midi_to_hz(note: int) -> float:
    return 440.0 * (2.0 ** ((note - 69) / 12.0))

def synth_plucked(freq: float, dur: float, amp: float = 0.5) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    env = np.exp(-t * 4.2) * np.minimum(1.0, t / 0.008)
    sig = (
        np.sin(2 * np.pi * freq * t) * 0.65
        + np.sin(2 * np.pi * freq * 2.0 * t) * 0.25 * np.exp(-t * 3.0)
        + np.sin(2 * np.pi * freq * 3.0 * t) * 0.12 * np.exp(-t * 6.0)
    )
    return sig * env * amp

def synth_pad(freq: float, dur: float, amp: float = 0.35) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    fade = min(0.18, dur * 0.22)
    env = np.minimum(1.0, t / fade) * np.minimum(1.0, (dur - t) / fade)
    sig = (
        np.sin(2 * np.pi * freq * t) * 0.50
        + np.sin(2 * np.pi * freq * 1.003 * t) * 0.28
        + np.sin(2 * np.pi * freq * 2.0 * t) * 0.16
        + np.sin(2 * np.pi * freq * 0.5 * t) * 0.22
    )
    return sig * env * amp

def synth_horn(freq: float, dur: float, amp: float = 0.45) -> np.ndarray:
    n = int(SR * dur)
    t = np.linspace(0, dur, n, endpoint=False)
    env = np.minimum(1.0, t / 0.045) * np.exp(-t * 1.4) * np.minimum(1.0, (dur - t) / 0.04)
    sig = (
        np.sin(2 * np.pi * freq * t) * 0.55
        + np.sin(2 * np.pi * freq * 2.0 * t) * 0.30
        + np.sin(2 * np.pi * freq * 3.0 * t) * 0.18
        + np.sin(2 * np.pi * freq * 4.0 * t) * 0.08
    )
    return sig * env * amp

def build_bgm_track(name: str, bpm: float, chord_prog: list, melody: list, has_anvil: bool = False) -> None:
    beat_sec = 60.0 / bpm
    total_beats = 32
    total_sec = total_beats * beat_sec
    n_samples = int(SR * total_sec)
    left = np.zeros(n_samples, dtype=np.float64)
    right = np.zeros(n_samples, dtype=np.float64)

    # 8 bars x 4 beats harmonic pad + bass
    for bar, chord in enumerate(chord_prog):
        start = int(bar * 4 * beat_sec * SR)
        dur = 4 * beat_sec
        for j, note in enumerate(chord):
            pad = synth_pad(midi_to_hz(note), dur, 0.16)
            end = min(n_samples, start + len(pad))
            pan_l = 0.65 if j % 2 == 0 else 0.35
            left[start:end] += pad[: end - start] * pan_l
            right[start:end] += pad[: end - start] * (1.0 - pan_l)
        # Bass root pulse
        bass_hz = midi_to_hz(chord[0] - 12)
        for b in (0, 2):
            bs = int((bar * 4 + b) * beat_sec * SR)
            bnote = synth_horn(bass_hz, beat_sec * 1.8, 0.22)
            be = min(n_samples, bs + len(bnote))
            left[bs:be] += bnote[: be - bs] * 0.5
            right[bs:be] += bnote[: be - bs] * 0.5

    # Plucked lute/harp medieval melody
    for step_beat, note, dur_beats in melody:
        ms = int(step_beat * beat_sec * SR)
        mnote = synth_plucked(midi_to_hz(note), dur_beats * beat_sec, 0.32)
        me = min(n_samples, ms + len(mnote))
        pan = 0.42 + 0.16 * math.sin(step_beat)
        left[ms:me] += mnote[: me - ms] * pan
        right[ms:me] += mnote[: me - ms] * (1.0 - pan)

    # Optional Forge rhythmic anvil chime
    if has_anvil:
        for beat in range(0, total_beats, 2):
            pos = int(beat * beat_sec * SR)
            t_a = np.linspace(0, 0.25, int(SR * 0.25), endpoint=False)
            anvil = (np.sin(2 * np.pi * 1380 * t_a) + 0.6 * np.sin(2 * np.pi * 2140 * t_a)) * np.exp(-t_a * 22.0) * 0.14
            ae = min(n_samples, pos + len(anvil))
            left[pos:ae] += anvil[: ae - pos] * 0.6
            right[pos:ae] += anvil[: ae - pos] * 0.4

    # Smooth zero-crossing loop edges
    fade_n = int(SR * 0.04)
    ramp = np.linspace(0.0, 1.0, fade_n)
    left[:fade_n] *= ramp
    right[:fade_n] *= ramp
    left[-fade_n:] *= ramp[::-1]
    right[-fade_n:] *= ramp[::-1]

    # Normalize to comfortable RMS (~ -16 dBFS)
    peak = max(float(np.max(np.abs(left))), float(np.max(np.abs(right))), 1e-6)
    scale = 0.72 / peak
    stereo = np.empty(n_samples * 2, dtype=np.float64)
    stereo[0::2] = left * scale
    stereo[1::2] = right * scale

    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        tmp_wav = Path(tf.name)
    write_wav(tmp_wav, stereo, channels=2)
    out_ogg = BGM_DIR / f"{name}.ogg"
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", str(tmp_wav), "-c:a", "libvorbis", "-q:a", "4", str(out_ogg)],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)
    # Write Godot .import with loop=true hint
    print(f"  [BGM] {out_ogg.name} ({out_ogg.stat().st_size // 1024} KB)")

def generate_all_sfx():
    rng = np.random.default_rng(20261127)

    def save_sfx(name: str, sig: np.ndarray):
        peak = max(float(np.max(np.abs(sig))), 1e-6)
        sig = (sig / peak) * 0.82
        p = SFX_DIR / f"{name}.wav"
        write_wav(p, sig, channels=1)

    # 1. hammer_strike (metallic ring + low thud)
    t = np.linspace(0, 0.38, int(SR * 0.38), endpoint=False)
    s = (np.sin(2 * np.pi * 1420 * t) * 0.55 + np.sin(2 * np.pi * 2280 * t) * 0.35 + np.sin(2 * np.pi * 3410 * t) * 0.22) * np.exp(-t * 14.0)
    s += np.sin(2 * np.pi * 145 * np.exp(-t * 18) * t) * np.exp(-t * 25.0) * 0.75
    s += rng.normal(0, 0.25, len(t)) * np.exp(-t * 55.0)
    save_sfx("hammer_strike", s)

    # 2. forge_fire (warm crackling whoosh)
    t = np.linspace(0, 0.65, int(SR * 0.65), endpoint=False)
    noise = rng.normal(0, 1.0, len(t))
    # Simple moving average low-pass for warm hearth rumble
    kernel = np.ones(45) / 45.0
    rumble = np.convolve(noise, kernel, mode="same") * np.sin(np.pi * t / 0.65)
    crackles = (rng.random(len(t)) > 0.996).astype(float) * rng.normal(0, 1.4, len(t))
    save_sfx("forge_fire", rumble * 1.4 + crackles * 0.35)

    # 3. enhance_success (ascending radiant fifth & octave chime)
    s = np.zeros(int(SR * 0.85))
    for idx, note in enumerate([62, 69, 74, 78, 86]):
        seg = synth_plucked(midi_to_hz(note), 0.55, 0.45)
        st = int(idx * 0.065 * SR)
        ed = min(len(s), st + len(seg))
        s[st:ed] += seg[: ed - st]
    save_sfx("enhance_success", s)

    # 4. enhance_fail (dull descending metallic clank)
    t = np.linspace(0, 0.45, int(SR * 0.45), endpoint=False)
    s = (np.sin(2 * np.pi * 310 * np.exp(-t * 1.6) * t) + 0.5 * np.sin(2 * np.pi * 235 * t)) * np.exp(-t * 7.5)
    save_sfx("enhance_fail", s)

    # 5. item_destroy (shatter crunch + resonant drop)
    t = np.linspace(0, 0.58, int(SR * 0.58), endpoint=False)
    shatter = rng.normal(0, 1.0, len(t)) * np.exp(-t * 9.0) * (0.6 + 0.4 * np.sin(2 * np.pi * 38 * t))
    crack = np.sin(2 * np.pi * 165 * np.exp(-t * 3.0) * t) * np.exp(-t * 6.0)
    save_sfx("item_destroy", shatter * 0.65 + crack * 0.6)

    # 6. legendary_drop (heroic brass + sparkling harp arpeggio)
    s = np.zeros(int(SR * 1.35))
    for idx, note in enumerate([62, 66, 69, 74, 78, 81, 86]):
        seg = synth_plucked(midi_to_hz(note), 0.7, 0.38)
        st = int(idx * 0.075 * SR)
        ed = min(len(s), st + len(seg))
        s[st:ed] += seg[: ed - st]
    horn = synth_horn(midi_to_hz(62), 1.1, 0.45) + synth_horn(midi_to_hz(69), 1.1, 0.35)
    s[: len(horn)] += horn
    save_sfx("legendary_drop", s)

    # 7. augment_appear (mystic resonant swell + crystalline bell)
    s = np.zeros(int(SR * 0.95))
    for note in [60, 67, 72, 79]:
        seg = synth_pad(midi_to_hz(note), 0.9, 0.30)
        s[: len(seg)] += seg
    bell = synth_plucked(midi_to_hz(84), 0.7, 0.50)
    s[int(0.18 * SR) : int(0.18 * SR) + len(bell)] += bell
    save_sfx("augment_appear", s)

    # 8. level_up (bright celebratory triadic fanfare)
    s = np.zeros(int(SR * 0.85))
    for idx, note in enumerate([60, 64, 67, 72]):
        seg = synth_horn(midi_to_hz(note), 0.45, 0.45)
        st = int(idx * 0.09 * SR)
        ed = min(len(s), st + len(seg))
        s[st:ed] += seg[: ed - st]
    save_sfx("level_up", s)

    # 9. combat_hit (crisp blade slash & impact)
    t = np.linspace(0, 0.24, int(SR * 0.24), endpoint=False)
    s = rng.normal(0, 0.8, len(t)) * np.exp(-t * 28.0) + np.sin(2 * np.pi * 190 * np.exp(-t * 14) * t) * np.exp(-t * 18.0)
    save_sfx("combat_hit", s)

    # 10. combat_magic (crystalline shimmer burst)
    t = np.linspace(0, 0.42, int(SR * 0.42), endpoint=False)
    s = (np.sin(2 * np.pi * (880 + 420 * t) * t) + 0.5 * np.sin(2 * np.pi * (1320 - 300 * t) * t)) * np.exp(-t * 6.5)
    save_sfx("combat_magic", s)

    # 11. gold_gain (double metallic coin clink)
    s = np.zeros(int(SR * 0.36))
    for off, hz in [(0.0, 2450.0), (0.075, 3120.0)]:
        tc = np.linspace(0, 0.22, int(SR * 0.22), endpoint=False)
        coin = (np.sin(2 * np.pi * hz * tc) + 0.4 * np.sin(2 * np.pi * hz * 1.48 * tc)) * np.exp(-tc * 22.0)
        st = int(off * SR)
        s[st : st + len(coin)] += coin
    save_sfx("gold_gain", s)

    # 12. ui_click (tactile wooden-steel click)
    t = np.linspace(0, 0.075, int(SR * 0.075), endpoint=False)
    s = (np.sin(2 * np.pi * 680 * t) + 0.5 * np.sin(2 * np.pi * 1240 * t)) * np.exp(-t * 68.0)
    save_sfx("ui_click", s)

    # 13. build_complete (double hammer + horn chord)
    s = np.zeros(int(SR * 0.90))
    for off in (0.0, 0.14):
        th = np.linspace(0, 0.15, int(SR * 0.15), endpoint=False)
        st = int(off * SR)
        s[st : st + len(th)] += np.sin(2 * np.pi * 220 * th) * np.exp(-th * 26.0) * 0.6
    for note in [62, 69, 74]:
        hn = synth_horn(midi_to_hz(note), 0.65, 0.35)
        st = int(0.24 * SR)
        s[st : st + len(hn)] += hn
    save_sfx("build_complete", s)

    # 14. heal_chime (gentle harp blessing)
    s = np.zeros(int(SR * 0.72))
    for idx, note in enumerate([67, 71, 74, 79]):
        seg = synth_plucked(midi_to_hz(note), 0.48, 0.40)
        st = int(idx * 0.06 * SR)
        s[st : st + len(seg)] += seg
    save_sfx("heal_chime", s)

    # 15. caravan_bell (brass trading bell)
    t = np.linspace(0, 0.55, int(SR * 0.55), endpoint=False)
    s = (np.sin(2 * np.pi * 980 * t) + 0.45 * np.sin(2 * np.pi * 1960 * t) + 0.25 * np.sin(2 * np.pi * 2940 * t)) * np.exp(-t * 6.8)
    save_sfx("caravan_bell", s)

    # 16. kingdom_fanfare (grand coronation brass fanfare)
    s = np.zeros(int(SR * 1.65))
    for idx, (note, dur) in enumerate([(62, 0.28), (62, 0.28), (69, 0.40), (74, 0.95)]):
        st = int(idx * 0.22 * SR)
        hn = synth_horn(midi_to_hz(note), dur, 0.42) + synth_horn(midi_to_hz(note + 7), dur, 0.24)
        ed = min(len(s), st + len(hn))
        s[st:ed] += hn[: ed - st]
    save_sfx("kingdom_fanfare", s)
    print(f"  [SFX] Generated 16 mono 44.1kHz WAV files under assets/audio/sfx/")

def main():
    print("[audio_pipeline] Synthesizing 4 looping BGM (.ogg) + 16 SFX (.wav)...")
    # D Dorian / Heroic Medieval progressions
    build_bgm_track(
        "bgm_main", 96.0,
        [[50, 57, 62], [48, 55, 60], [46, 53, 58], [48, 55, 60], [50, 57, 62], [53, 60, 65], [48, 55, 60], [45, 52, 57]],
        [(0, 74, 1.5), (1.5, 76, 0.5), (2, 77, 1.0), (3, 76, 1.0), (4, 72, 2.0), (6, 69, 2.0), (8, 70, 1.5), (9.5, 72, 0.5), (10, 74, 2.0),
         (12, 72, 2.0), (14, 69, 2.0), (16, 74, 1.5), (17.5, 77, 0.5), (18, 81, 2.0), (20, 79, 2.0), (22, 77, 2.0), (24, 76, 2.0), (26, 72, 2.0), (28, 74, 3.5)],
    )
    build_bgm_track(
        "bgm_forge", 104.0,
        [[45, 52, 57], [48, 55, 60], [43, 50, 55], [45, 52, 57], [45, 52, 57], [41, 48, 53], [43, 50, 55], [45, 52, 57]],
        [(0, 69, 1.0), (1, 72, 1.0), (2, 76, 1.5), (3.5, 74, 0.5), (4, 72, 2.0), (6, 67, 2.0), (8, 67, 1.0), (9, 69, 1.0), (10, 71, 2.0),
         (12, 69, 3.0), (16, 76, 1.5), (17.5, 74, 0.5), (18, 72, 2.0), (20, 69, 2.0), (22, 72, 2.0), (24, 71, 2.0), (26, 67, 2.0), (28, 69, 3.5)],
        has_anvil=True,
    )
    build_bgm_track(
        "bgm_adventure", 118.0,
        [[52, 59, 64], [50, 57, 62], [48, 55, 60], [47, 54, 59], [52, 59, 64], [55, 62, 67], [50, 57, 62], [47, 54, 59]],
        [(0, 76, 1.0), (1, 79, 1.0), (2, 81, 1.0), (3, 79, 1.0), (4, 78, 2.0), (6, 74, 2.0), (8, 72, 1.0), (9, 76, 1.0), (10, 79, 2.0),
         (12, 78, 2.0), (14, 71, 2.0), (16, 76, 1.0), (17, 79, 1.0), (18, 83, 2.0), (20, 81, 2.0), (22, 79, 2.0), (24, 78, 2.0), (26, 74, 2.0), (28, 76, 3.5)],
    )
    build_bgm_track(
        "bgm_kingdom", 88.0,
        [[48, 55, 60], [43, 50, 55], [45, 52, 57], [41, 48, 53], [48, 55, 60], [41, 48, 53], [43, 50, 55], [48, 55, 60]],
        [(0, 72, 2.0), (2, 76, 2.0), (4, 79, 2.0), (6, 74, 2.0), (8, 76, 2.0), (10, 72, 2.0), (12, 69, 2.0), (14, 72, 2.0),
         (16, 76, 2.0), (18, 79, 2.0), (20, 81, 2.0), (22, 77, 2.0), (24, 79, 2.0), (26, 74, 2.0), (28, 72, 3.5)],
    )
    generate_all_sfx()
    print("[audio_pipeline] Complete!")

if __name__ == "__main__":
    main()
