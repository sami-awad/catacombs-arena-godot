"""Generates every sound effect in-repo (no downloaded audio). 22.05 kHz mono."""
import math, os, sys, wave
import numpy as np

SR = 22050
rng = np.random.default_rng(7)


def lowpass(x, a):
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, a):
    return x - lowpass(x, a)


def env(n, attack=0.004, decay=0.25, power=2.0):
    a = max(1, int(attack * SR))
    t = np.linspace(0, 1, n)
    e = np.exp(-t / max(decay, 1e-4) * power)
    e[:a] *= np.linspace(0, 1, a)
    return e


def norm(x, peak=0.92):
    m = np.max(np.abs(x)) or 1.0
    return x / m * peak


def noise(n):
    return rng.standard_normal(n)


def sweep(n, f0, f1, kind="sine"):
    t = np.linspace(0, n / SR, n)
    f = np.linspace(f0, f1, n)
    ph = 2 * math.pi * np.cumsum(f) / SR
    if kind == "sine":
        return np.sin(ph)
    if kind == "saw":
        return 2 * ((ph / (2 * math.pi)) % 1.0) - 1.0
    return np.sign(np.sin(ph))


def write(name, data):
    data = np.clip(data, -1.0, 1.0)
    pcm = (data * 32767).astype("<i2")
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print(f"{name:14s} {len(data)/SR:.2f}s  peak {np.max(np.abs(data)):.2f}")


OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/audio"
os.makedirs(OUT, exist_ok=True)

# pistol: tight crack + body
n = int(0.16 * SR)
x = norm(highpass(noise(n), 0.55)) * env(n, 0.001, 0.045, 2.2)
x += 0.7 * sweep(n, 420, 150) * env(n, 0.001, 0.06, 2.0)
write("pistol", norm(x, 0.85))

# smg: shorter and brighter
n = int(0.10 * SR)
x = norm(highpass(noise(n), 0.72)) * env(n, 0.001, 0.03, 2.4)
x += 0.45 * sweep(n, 520, 220) * env(n, 0.001, 0.035, 2.2)
write("smg", norm(x, 0.72))

# shotgun: big low blast
n = int(0.32 * SR)
x = norm(lowpass(noise(n), 0.42)) * env(n, 0.002, 0.10, 1.7)
x += 0.55 * sweep(n, 180, 60) * env(n, 0.002, 0.12, 1.6)
x += 0.3 * norm(highpass(noise(n), 0.8)) * env(n, 0.001, 0.02, 2.6)
write("shotgun", norm(x, 0.9))

# rocket launch: whoosh up
n = int(0.40 * SR)
whoosh = lowpass(noise(n), 0.25)
mod = np.linspace(0.3, 1.0, n) ** 2
x = whoosh * mod * env(n, 0.02, 0.22, 1.4)
x += 0.4 * sweep(n, 120, 380) * env(n, 0.02, 0.18, 1.6)
write("rocket", norm(x, 0.85))

# explosion: rumble with a crack
n = int(0.85 * SR)
x = norm(lowpass(noise(n), 0.12)) * env(n, 0.003, 0.30, 1.3)
x += 0.5 * norm(lowpass(noise(n), 0.5)) * env(n, 0.001, 0.05, 2.4)
x += 0.25 * sweep(n, 90, 35) * env(n, 0.004, 0.35, 1.2)
write("explosion", norm(x, 0.95))

# blade swing: airy swish
n = int(0.20 * SR)
sw = lowpass(noise(n), 0.6)
x = sw * np.sin(np.linspace(0, math.pi, n)) ** 2
x = x * np.linspace(0.2, 1.0, n)
write("blade", norm(x, 0.7))

# hit marker
n = int(0.09 * SR)
x = sweep(n, 1500, 900) * env(n, 0.001, 0.03, 2.2)
x += 0.4 * highpass(noise(n), 0.7) * env(n, 0.001, 0.015, 2.6)
write("hit", norm(x, 0.6))

# hurt
n = int(0.20 * SR)
x = sweep(n, 420, 180, "saw") * env(n, 0.002, 0.09, 1.8)
x += 0.3 * lowpass(noise(n), 0.4) * env(n, 0.001, 0.06, 2.0)
write("hurt", norm(x, 0.7))

# death
n = int(0.60 * SR)
x = sweep(n, 300, 70, "saw") * env(n, 0.004, 0.30, 1.4)
x += 0.35 * lowpass(noise(n), 0.3) * env(n, 0.002, 0.20, 1.6)
write("death", norm(x, 0.8))

# pickup: two-tone blip
n = int(0.20 * SR)
half = n // 2
x = np.concatenate([sweep(half, 660, 660) * env(half, 0.002, 0.08, 1.6),
                    sweep(n - half, 990, 990) * env(n - half, 0.002, 0.10, 1.6)])
write("pickup", norm(x, 0.6))

# jetpack loop: seamless filtered noise bed
n = int(0.60 * SR)
base = lowpass(noise(n), 0.35)
base = np.concatenate([base, base[::-1]])[:n]
fade = int(0.02 * SR)
base[:fade] *= np.linspace(0, 1, fade)
base[-fade:] *= np.linspace(1, 0, fade)
write("jetpack", norm(base, 0.5))

# reload: magazine out, magazine in, bolt
n = int(0.55 * SR)
x = np.zeros(n)
def click(at, amp, bright=0.6):
    m = int(0.05 * SR)
    seg = norm(highpass(noise(m), bright)) * env(m, 0.001, 0.012, 2.4) * amp
    i = int(at * SR)
    x[i:i + len(seg)] += seg[:max(0, n - i)]
click(0.02, 0.9, 0.55)
click(0.22, 0.7, 0.7)
click(0.40, 1.0, 0.45)
x += 0.25 * sweep(n, 220, 120) * env(n, 0.01, 0.10, 1.8)
write("reload", norm(x, 0.8))

# ui click
n = int(0.07 * SR)
x = sweep(n, 880, 660) * env(n, 0.001, 0.025, 2.0)
write("click", norm(x, 0.45))

# round end
n = int(0.75 * SR)
a = int(n * 0.5)
x = np.concatenate([sweep(a, 523, 523) * env(a, 0.004, 0.20, 1.4),
                    sweep(n - a, 784, 784) * env(n - a, 0.004, 0.28, 1.2)])
write("round_end", norm(x, 0.55))

# spawn
n = int(0.30 * SR)
x = sweep(n, 260, 900) * env(n, 0.01, 0.12, 1.6)
write("spawn", norm(x, 0.5))
