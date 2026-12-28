"""Membuat suara di assets/suara dari nol (numpy + ffmpeg), jadi tanpa lisensi pihak lain."""
import pathlib, subprocess
import numpy as np

SR = 22050
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets/suara"
rng = np.random.default_rng(7)


def bising(n, lo, hi):
    """Derau pita lo-hi Hz; melingkar mulus karena dibuat di domain frekuensi."""
    f = np.fft.rfftfreq(n, 1 / SR)
    bentuk = 1 / (1 + (lo / np.maximum(f, 1)) ** 4) / (1 + (f / hi) ** 4)
    x = np.fft.irfft(np.fft.rfft(rng.standard_normal(n)) * bentuk, n)
    return x / np.abs(x).max()


def tempel(x, di, y):
    """Tambahkan y mulai detik `di`, melingkar ke awal bila lewat ujung."""
    i = (int(di * SR) + np.arange(len(y))) % len(x)
    np.add.at(x, i, y)


def nada(f, dur, serang=0.004, luruh=5.0):
    t = np.arange(int(dur * SR)) / SR
    f = f(t) if callable(f) else np.full_like(t, f)
    akhir = np.minimum(1, (dur - t) / 0.01)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.minimum(1, t / serang) * np.exp(-luruh * t) * akhir


def hujan():
    n = 9 * SR
    x = 0.5 * bising(n, 500, 5500) + 0.35 * bising(n, 120, 700)
    for _ in range(260):
        tempel(x, rng.uniform(0, 9), rng.uniform(0.02, 0.12) * nada(rng.uniform(900, 3200), 0.03, 0.001, 140))
    return x


def malam():
    x = 0.05 * bising(10 * SR, 80, 500)
    for f, mulai, jeda, kuat in ((4100, 0.2, 1.25, 0.30), (3650, 0.75, 2.0, 0.18)):
        for d in np.arange(mulai, 10, jeda):
            for k in range(4):
                tempel(x, d + k * 0.055, kuat * nada(f, 0.045, 0.012, 12))
    return x


def pagi():
    x = 0.05 * bising(12 * SR, 100, 900)
    for d in (0.8, 3.1, 4.0, 7.2, 9.6):
        dasar = rng.uniform(2400, 3300)
        for k in range(rng.integers(2, 5)):
            naik = rng.uniform(-3500, 4500)
            tempel(x, d + k * 0.16, rng.uniform(0.12, 0.3) * nada(lambda t: dasar + naik * t, 0.11, 0.02, 14))
    return x


def lonceng(*nada2):
    x = np.zeros(int(1.4 * SR))
    for i, f in enumerate(nada2):
        for kali, kuat in ((1, 1), (2, 0.25), (3, 0.08)):
            y = kuat * nada(f * kali, 1.4 - i * 0.13, 0.006, 4 + 2 * kali)
            x[int(i * 0.13 * SR):][: len(y)] += y[: len(x) - int(i * 0.13 * SR)]
    return x


OUT.mkdir(parents=True, exist_ok=True)
for nama, x, puncak in (("hujan", hujan(), 0.5), ("malam", malam(), 0.35), ("pagi", pagi(), 0.35),
                        ("waktu", lonceng(587.33, 880), 0.5), ("progres", lonceng(659.25, 783.99, 1046.5), 0.45)):
    x = (x / np.abs(x).max() * puncak * 32767).astype("<i2")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "2", "-map_metadata", "-1", str(OUT / f"{nama}.ogg")],
                   input=x.tobytes(), check=True)
