"""Génère la bibliothèque audio SKY DODGE (synthèse 100 % originale, aucune source tierce).
Sortie : assets/audio/{sfx,ambience,music}/*.wav (mono, 22,05 kHz, 16 bits). Reproductible (graine fixe).
Usage : python art_work/audio_synth.py"""
import numpy as np, wave, os
SR = 22050
rng = np.random.default_rng(42)
ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")

def t(d): return np.arange(int(d * SR)) / SR
def lp(x, a):  # passe-bas 1 pôle (a proche de 1 = plus sombre)
    y = np.zeros_like(x); v = 0.0
    for i, s in enumerate(x): v = a * v + (1 - a) * s; y[i] = v
    return y
def noise(d): return rng.uniform(-1, 1, int(d * SR))
def env_ad(n, a, rel): 
    e = np.ones(n); na = max(1, int(a * n)); e[:na] = np.linspace(0, 1, na)
    nr = max(1, int(rel * n)); e[-nr:] *= np.linspace(1, 0, nr); return e
def norm(x, peak=0.8): return x / (np.max(np.abs(x)) + 1e-9) * peak
def loopable(x, fade=0.15):  # fondu enchaîné fin->début pour boucle sans clic
    n = int(fade * SR); y = x.copy()
    y[:n] = x[:n] * np.linspace(0, 1, n) + x[-n:] * np.linspace(1, 0, n)
    return y[:-n]
def save(path, x):
    p = os.path.join(ROOT, path); os.makedirs(os.path.dirname(p), exist_ok=True)
    with wave.open(p, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())

def tone(f, d, shape="sin"):
    x = t(d); ph = 2 * np.pi * f * x
    return np.sin(ph) if shape == "sin" else np.sign(np.sin(ph)) * 0.6

# --- Boucles -----------------------------------------------------------------
d = 2.0; x = t(d)
eng = lp(noise(d), 0.93) * 1.5 + 0.5 * np.sin(2 * np.pi * 90 * x) + 0.3 * np.sin(2 * np.pi * 180 * x) + 0.15 * np.sin(2 * np.pi * 270 * x)
save("sfx/engine_loop.wav", norm(loopable(eng + 0.0), 0.6))
d = 6.0; x = t(d)
sea = lp(noise(d), 0.97) * (0.6 + 0.4 * np.sin(2 * np.pi * x / 6.0 * 1)) + 0.4 * lp(noise(d), 0.9) * (0.5 + 0.5 * np.sin(2 * np.pi * x / 3.0 + 1))
save("ambience/ocean_wind_loop.wav", norm(loopable(sea, 0.5), 0.5))
# Musique : nappe à 4 accords, 16 s (menu = calme, jeu = tendue)
def pad(chords, beat_d, detune=0.5, tens=0.0):
    out = np.zeros(int(beat_d * len(chords) * SR))
    for i, ch in enumerate(chords):
        n = int(beat_d * SR); seg = np.zeros(n); xx = np.arange(n) / SR
        for f in ch:
            for dt in (-detune, 0, detune):
                seg += np.sin(2 * np.pi * (f + dt) * xx) + 0.3 * np.sin(2 * np.pi * 2 * (f + dt) * xx)
        seg *= env_ad(n, 0.35, 0.35)
        out[i * n:(i + 1) * n] += seg
    return out
A = lambda n: 440 * 2 ** ((n - 69) / 12)
menu = pad([[A(57), A(64), A(69)], [A(53), A(60), A(65)], [A(48), A(55), A(60)], [A(55), A(62), A(67)]], 4.0)
save("music/menu_loop.wav", norm(loopable(menu, 0.4), 0.5))
game = pad([[A(45), A(52), A(57)], [A(45), A(51), A(57)], [A(43), A(50), A(55)], [A(44), A(51), A(56)]], 3.0, 0.8)
pulse = (np.sin(2 * np.pi * 55 * t(12.0)) * (np.sin(2 * np.pi * 2.0 * t(12.0)) > 0.3))[:len(game)]
save("music/gameplay_loop.wav", norm(loopable(game[:len(pulse)] * 0.8 + pulse * 0.5, 0.4), 0.4))

# --- Effets ------------------------------------------------------------------
def whoosh(d, up=True, dark=0.85):
    n = int(d * SR); e = np.sin(np.pi * np.linspace(0, 1, n)) ** (1.0 if up else 2.0)
    return lp(noise(d), dark) * e
save("sfx/boost.wav", norm(whoosh(0.9, True, 0.7) + 0.4 * np.sin(2 * np.pi * np.linspace(120, 380, int(0.9 * SR)).cumsum() / SR) * env_ad(int(0.9 * SR), 0.5, 0.4), 0.7))
save("sfx/flare.wav", norm(lp(noise(0.35), 0.5) * env_ad(int(0.35 * SR), 0.02, 0.9), 0.6))
save("sfx/dodge.wav", norm(whoosh(0.45, True, 0.55), 0.6))
x = t(0.12); save("sfx/refused.wav", norm(np.sin(2 * np.pi * 170 * x) * env_ad(len(x), 0.05, 0.8), 0.5))
# Alerte missile : double bip aigu (prioritaire)
b = np.sin(2 * np.pi * 1250 * t(0.11)) * env_ad(int(0.11 * SR), 0.05, 0.3); g = np.zeros(int(0.07 * SR))
save("sfx/missile_alert.wav", norm(np.concatenate([b, g, b, g, b]), 0.85))
x = t(0.9); boom = lp(noise(0.9), 0.93) * np.exp(-x * 5) + 0.8 * np.sin(2 * np.pi * (70 - 40 * x / 0.9) * x) * np.exp(-x * 4)
save("sfx/explosion.wav", norm(boom, 0.9))
x = t(0.3); save("sfx/impact.wav", norm((lp(noise(0.3), 0.7) + np.sin(2 * np.pi * 110 * x)) * np.exp(-x * 14), 0.8))
x = t(1.8); save("sfx/destroyed.wav", norm((lp(noise(1.8), 0.95) * np.exp(-x * 2.2) + np.sin(2 * np.pi * (60 - 25 * x / 1.8) * x) * np.exp(-x * 1.8) * 1.1), 0.95))
x = t(0.35); save("sfx/collect.wav", norm((np.sin(2 * np.pi * 880 * x) * (x < 0.12) + np.sin(2 * np.pi * 1320 * x) * (x >= 0.12)) * env_ad(len(x), 0.03, 0.5), 0.55))
x = t(0.7); save("sfx/reward.wav", norm(sum(np.sin(2 * np.pi * f * x) * (x >= s) * np.exp(-(x - s).clip(0) * 5) for f, s in ((523, 0), (659, 0.1), (784, 0.2), (1046, 0.3))), 0.6))
x = t(0.06); save("sfx/ui_click.wav", norm(np.sin(2 * np.pi * 660 * x) * np.exp(-x * 60), 0.5))
x = t(0.5); save("sfx/ui_back.wav", norm(np.sin(2 * np.pi * 440 * x) * np.exp(-x * 25) * (t(0.5) < 0.1), 0.4)[: int(0.1 * SR)])
print("OK", sum(len(f) for _, _, f in os.walk(ROOT)), "fichiers")
