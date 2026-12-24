"""Sons de la V2 : synthèse 100 % originale, aucune source tierce, graine fixe.
Usage : python art_work/audio_v2.py. Sortie : assets/audio/{sfx,music}/*.wav (mono, 22,05 kHz, 16 bits)."""
import os, wave
import numpy as np
SR = 22050
rng = np.random.default_rng(2026)
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
T = lambda d: np.arange(int(d * SR)) / SR
A = lambda n: 440 * 2 ** ((n - 69) / 12)

def band(x, lo, hi):
    """Filtre passe-bande par FFT (bords doux)."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 1 / (1 + (f / hi) ** 6) * (1 - 1 / (1 + (f / max(lo, 1)) ** 6))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))
def noise(d): return rng.uniform(-1, 1, int(d * SR))
def save(path, x, peak):
    x = x / (np.abs(x).max() + 1e-9) * peak
    with wave.open(os.path.join(ROOT, path), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
def edges(x, a=.004, r=.02):
    n, m = int(a * SR), int(r * SR); x = x.copy()
    x[:n] *= np.linspace(0, 1, n); x[-m:] *= np.linspace(1, 0, m); return x
def add(buf, x, at):
    """Ajoute avec retour au début : la boucle reste continue."""
    i = (int(at * SR) + np.arange(len(x))) % len(buf); np.add.at(buf, i, x)

# Radio : souffle bref et deux tonalités.
x = T(.2); save("sfx/radio.wav", edges(band(noise(.2), 900, 3200) * .5 + np.sin(2*np.pi*1180*x) * (x < .05) + np.sin(2*np.pi*1560*x) * (x > .08) * (x < .13)), .4)
# Signal intercepté : cloche claire. La hauteur monte en jeu avec la série.
x = T(.5); save("sfx/signal.wav", edges(sum(np.sin(2*np.pi*f*x) * a * np.exp(-x*k) for f, a, k in ((988, 1, 9), (1976, .5, 13), (2960, .22, 18)))), .6)
# Déclencheur photo.
x = T(.24); c = band(noise(.24), 1200, 7000); save("sfx/shutter.wav", edges(c * (np.exp(-x*75) + .8*np.exp(-np.abs(x-.11)*85))), .8)
# Frôlement : souffle grave qui passe.
x = T(.8); e = np.exp(-((x-.28)/.13)**2); save("sfx/near_miss.wav", edges(band(noise(.8), 120, 900) * e * 1.6 + np.sin(2*np.pi*np.cumsum(190 - 120*x/.8)/SR) * e), .85)
# Exposition : deux notes descendantes. Repéré : alarme grave.
x = T(.32); save("sfx/exposed.wav", edges(np.sin(2*np.pi*np.where(x < .15, 740, 587)*x) * np.exp(-((x % .16))*9)), .5)
x = T(1.1); s = np.sin(2*np.pi*np.cumsum(np.where((x % .37) < .18, 466, 349))/SR); save("sfx/detected.wav", edges(np.tanh(s*2.2) * .7 + .5*np.sin(2*np.pi*58*x)*np.exp(-x*3)), .75)
# Verrouillage du cadre, médaille, tonnerre, onde de choc.
x = T(.16); save("sfx/lock.wav", edges(np.sin(2*np.pi*1760*x) * ((x < .05) | (x > .08))), .4)
x = T(1.3); save("sfx/medal.wav", edges(sum(np.sin(2*np.pi*A(n)*(x-t0).clip(0)) * (x >= t0) * np.exp(-(x-t0).clip(0)*3.4) for n, t0 in ((69, 0), (73, .07), (76, .14), (81, .21)))), .7)
x = T(2.6); save("sfx/thunder.wav", edges(band(noise(2.6), 25, 190) * (np.exp(-x*1.6) + .8*np.exp(-((x-.5)/.3)**2)), .01, .4), .85)
x = T(.9); save("sfx/sonic.wav", edges(band(noise(.9), 40, 420)*np.exp(-x*7) + np.sin(2*np.pi*np.cumsum(95*np.exp(-x*3)+32)/SR)*np.exp(-x*5)), .9)

# Musiques à 96 bpm, huit mesures, même grille : la bascule garde le tempo.
BEAT = 60 / 96; BARS = 8; L = BARS * 4 * BEAT
ROOTS = [45, 45, 41, 41, 48, 48, 40, 40]
def kick(): x = T(.28); return np.sin(2*np.pi*np.cumsum(48 + 90*np.exp(-x*32))/SR) * np.exp(-x*11)
def hat(k=70): x = T(.06); return band(noise(.06), 5000, 10000) * np.exp(-x*k)
def snare(): x = T(.2); return band(noise(.2), 700, 5200)*np.exp(-x*19) + .4*np.sin(2*np.pi*185*x)*np.exp(-x*24)
def bass(n, d, bright): x = T(d); f = A(n); return edges(sum(np.sin(2*np.pi*f*h*x)/h**bright for h in range(1, 7)) * np.exp(-x*3.2))
def pluck(n, d=.42): x = T(d); f = A(n); return edges((np.sin(2*np.pi*f*x + 1.6*np.sin(2*np.pi*f*2*x)*np.exp(-x*14))) * np.exp(-x*8))
def pad(notes, d):
    x = T(d); e = np.sin(np.pi * np.clip(x/d, 0, 1)) ** .55
    return e * sum(np.sin(2*np.pi*A(n)*(1+dt)*x + p) * .5 for n in notes for dt, p in ((-.0021, 0), (.0021, 1.7)))
def echo(buf, delay, gain):
    out = buf.copy()
    for k in range(1, 5): out += np.roll(buf, int(delay*k*SR)) * gain**k
    return out
def track(kind):
    n = int(L * SR); low, mel, drums = np.zeros(n), np.zeros(n), np.zeros(n)
    for b, r in enumerate(ROOTS):
        t0 = b * 4 * BEAT; minor = r in (45, 40); third = 3 if minor else 4
        add(mel, pad([r+12, r+12+third, r+19, r+24], 4*BEAT) * (.16 if kind != "danger" else .13), t0)
        steps = 16
        for i in range(steps):
            t = t0 + i * BEAT / 4
            if kind == "danger":
                add(low, bass(r - (0 if i % 4 else 12) + (12 if i in (7, 15) else 0), .19, 1.1) * .34, t)
                add(drums, hat(60) * (.2 if i % 2 else .32), t)
                if i in (0, 4, 8, 12): add(drums, kick() * .95, t)
                if i in (4, 12): add(drums, snare() * .5, t)
                if i in (0, 3, 6, 10, 13): add(mel, pluck(r + 24 + [0, third, 7, 10, 7][(0, 3, 6, 10, 13).index(i)], .3) * .22, t)
            elif kind == "stealth":
                if i in (0, 6, 11): add(low, bass(r - 12 if i == 0 else r, .5, 1.7) * .42, t)
                if i in (4, 12): add(drums, hat(48) * .16, t)
                if i == 0 or (i == 10 and b % 2): add(drums, kick() * .5, t)
                if i in (2, 5, 9, 14): add(mel, pluck(r + 24 + [7, 10, 12, third][(2, 5, 9, 14).index(i)] + (12 if b % 4 == 3 and i == 9 else 0)) * .17, t)
            else:
                if i == 0: add(low, bass(r - 12, 1.6, 1.9) * .32, t)
                if i in (0, 4, 7, 12): add(mel, pluck(r + 24 + [0, 7, 12, third + 12][(0, 4, 7, 12).index(i)], .8) * .15, t)
    return np.tanh((low + echo(mel, BEAT * .75, .42) + drums) * 1.15)
save("music/menu_v2.wav", track("menu"), .5)
save("music/stealth_loop.wav", track("stealth"), .52)
save("music/danger_loop.wav", track("danger"), .52)
print("OK")
