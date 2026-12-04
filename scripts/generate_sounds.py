#!/usr/bin/env python3
"""よるレスキュー: アプリに入れる環境音を合成する。

外部から音源を持ち込まず、すべてこのスクリプトで作る。
出力は Resources/Sounds/*.wav（44.1kHz / 16bit / モノラル）。
ループの境目が鳴らないよう、先頭を末尾へ短くクロスフェードする（環の継ぎ目が、
元の音で隣り合っていた2つのサンプルになる）。どの音も最後に 7.8kHz でゆるく
高いところを落とし、赤ちゃんの耳に刺さらないようにする。
"""

from __future__ import annotations

import wave
from pathlib import Path

import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "Resources" / "Sounds"


def rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


# --- フィルタ（窓関数つきの FIR。scipy を使わない） -------------------------


def _lowpass_kernel(cutoff: float, taps: int) -> np.ndarray:
    taps = taps if taps % 2 == 1 else taps + 1
    k = np.arange(taps) - (taps - 1) / 2
    h = 2 * cutoff / SR * np.sinc(2 * cutoff / SR * k) * np.hamming(taps)
    return h / h.sum()


def lowpass(x: np.ndarray, cutoff: float, taps: int = 511) -> np.ndarray:
    h = _lowpass_kernel(cutoff, taps)
    pad = len(h) // 2
    padded = np.pad(x, pad, mode="reflect")
    return np.convolve(padded, h, mode="same")[pad:pad + len(x)]


def highpass(x: np.ndarray, cutoff: float, taps: int = 511) -> np.ndarray:
    h = _lowpass_kernel(cutoff, taps)
    h = -h
    h[len(h) // 2] += 1.0
    pad = len(h) // 2
    padded = np.pad(x, pad, mode="reflect")
    return np.convolve(padded, h, mode="same")[pad:pad + len(x)]


def bandpass(x: np.ndarray, low: float, high: float, taps: int = 511) -> np.ndarray:
    return highpass(lowpass(x, high, taps), low, taps)


# --- 仕上げ -----------------------------------------------------------------


def loopify(x: np.ndarray, crossfade: float) -> np.ndarray:
    """末尾を先頭に重ねて、環になったとき継ぎ目が鳴らないようにする。

    先頭の n サンプルを、末尾の n サンプルへ少しずつ渡す。
    こうすると、環の継ぎ目（末尾→先頭）は「元の音で隣り合っていた2つ」の
    つながりになるので、値も傾きも跳ばない。
    """
    n = int(crossfade * SR)
    if n <= 0 or n * 2 >= len(x):
        return x
    head = x[:n]
    tail = x[-n:]
    weight = np.linspace(0.0, 1.0, n, endpoint=False)
    joined = x[:-n].copy()
    joined[:n] = tail * (1 - weight) + head * weight
    return joined


def soften(x: np.ndarray, cutoff: float = 7800) -> np.ndarray:
    """赤ちゃんの耳に刺さらないよう、高いところをゆるく落とす。

    どの音にも同じだけかけるので、音の性格は変えずに「空気の角」だけを丸める。
    """
    return lowpass(x, cutoff, taps=255)


def normalize(x: np.ndarray, peak: float = 0.86) -> np.ndarray:
    top = float(np.max(np.abs(x)))
    if top <= 0:
        return x
    return x / top * peak


def loudness(x: np.ndarray, target_rms: float, peak_cap: float = 0.95) -> np.ndarray:
    """耳に届く大きさをそろえる。山が高すぎるときは、丸めて抑える。"""
    rms = float(np.sqrt(np.mean(x ** 2)))
    if rms <= 0:
        return x
    y = x * (target_rms / rms)
    top = float(np.max(np.abs(y)))
    if top > peak_cap:
        y = np.tanh(y * (peak_cap / max(top, 1e-9)) * 1.15) / 1.15
    return y


def remove_dc(x: np.ndarray) -> np.ndarray:
    return x - float(np.mean(x))


def write_wav(path: Path, x: np.ndarray) -> None:
    data = np.clip(x, -1.0, 1.0)
    pcm = (data * 32767.0).astype("<i2")
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes(pcm.tobytes())


# --- 十三の音 ---------------------------------------------------------------


def make_white_noise() -> np.ndarray:
    """一定のざらつき。夜に耳を刺さないよう、上のほうを丸める。"""
    r = rng(11)
    n = int(10.0 * SR)
    t = np.arange(n) / SR
    x = r.normal(0, 1, n)
    x = highpass(x, 90)
    x = lowpass(x, 6800)
    # 息づかいのような、ごくゆるい揺れ
    mod = 1 + 0.06 * np.sin(2 * np.pi * 0.17 * t + 0.7) + 0.03 * np.sin(2 * np.pi * 0.07 * t)
    return x * mod


def make_rain() -> np.ndarray:
    """細かい雨。下地のざわめきと、粒の音を重ねる。"""
    r = rng(23)
    dur = 13.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    body = lowpass(r.normal(0, 1, n), 2400) * 0.50
    hiss = lowpass(r.normal(0, 1, n), 9500) * 0.32
    mod = 0.86 + 0.14 * np.sin(2 * np.pi * 0.05 * t + 0.4)
    x = (body + hiss) * mod

    # 雨だれ。減衰の速い短い音を、不ぞろいに散らす。
    for _ in range(170):
        start = int(r.uniform(0.0, dur - 0.08) * SR)
        length = int(r.uniform(0.006, 0.030) * SR)
        if start + length >= n:
            continue
        freq = r.uniform(900, 5200)
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.003, 0.010))
        ping = np.sin(2 * np.pi * freq * tt) * env * r.uniform(0.04, 0.20)
        x[start:start + length] += ping

    # 遠くの低い響き
    x += 0.04 * np.sin(2 * np.pi * 68 * t + 1.1) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.03 * t))
    return x


def make_dryer() -> np.ndarray:
    """ドライヤー。太い風の音に、羽根の細かいゆれを重ねる。"""
    r = rng(37)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    air = highpass(lowpass(r.normal(0, 1, n), 4300), 180)
    body = lowpass(r.normal(0, 1, n), 320) * 1.05
    motor = bandpass(r.normal(0, 1, n), 1900, 2600) * 0.50
    whine = 0.05 * np.sin(2 * np.pi * 2250 * t)
    flutter = 1 + 0.035 * np.sin(2 * np.pi * 21.5 * t)
    return (air + body + motor + whine) * flutter


def make_heartbeat() -> np.ndarray:
    """心音。こもった、ゆっくりした鼓動。"""
    r = rng(41)
    period = 0.95
    lead = 0.12
    beats = 6
    total = lead + period * beats + 0.10
    n = int(total * SR)
    x = np.zeros(n)

    def thump(at: float, freq: float, amp: float, decay: float) -> None:
        start = max(0, int(at * SR))
        length = int(0.55 * SR)
        end = min(n, start + length)
        if end <= start:
            return
        tt = np.arange(end - start) / SR
        env = (1 - np.exp(-tt / 0.006)) * np.exp(-tt / decay)
        tone = np.sin(2 * np.pi * freq * tt) + 0.45 * np.sin(2 * np.pi * freq * 2.1 * tt)
        x[start:end] += tone * env * amp

    for b in range(beats):
        t0 = lead + b * period + r.uniform(-0.012, 0.012)
        thump(t0, 54, 0.9, 0.16)
        thump(t0 + 0.30, 66, 0.55, 0.13)

    # 体内のざわめきと、こもり
    x += lowpass(r.normal(0, 1, n), 500) * 0.045
    return lowpass(x, 1000)


def make_plastic_bag() -> np.ndarray:
    """ビニール袋。まとまって、かさつく。"""
    r = rng(53)
    dur = 10.0
    n = int(dur * SR)
    x = np.zeros(n)

    at = 0.30
    while at < dur - 0.45:
        move = r.uniform(0.05, 0.32)
        gap = r.uniform(0.18, 0.75)
        for _ in range(int(r.integers(5, 18))):
            start = int((at + r.uniform(0, move)) * SR)
            length = int(r.uniform(0.004, 0.020) * SR)
            if start + length >= n:
                continue
            tt = np.arange(length) / SR
            env = np.exp(-tt / r.uniform(0.002, 0.008))
            noise = r.normal(0, 1, length)
            noise = bandpass(noise, r.uniform(1500, 2700), r.uniform(4200, 7200), taps=63)
            x[start:start + length] += noise * env * r.uniform(0.10, 0.50)
        at += move + gap

    x += lowpass(r.normal(0, 1, n), 900) * 0.05
    return x


def make_vacuum() -> np.ndarray:
    """掃除機。低いごう音と、吸い込む風。"""
    r = rng(61)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    rumble = lowpass(r.normal(0, 1, n), 150) * 1.35
    body = lowpass(r.normal(0, 1, n), 900) * 0.85
    suction = bandpass(r.normal(0, 1, n), 1600, 5200) * 0.16
    motor = 0.06 * np.sin(2 * np.pi * 98 * t) + 0.03 * np.sin(2 * np.pi * 196 * t + 0.4)
    # 回転の、ごく浅いうねり
    flutter = 1 + 0.05 * np.sin(2 * np.pi * 7.3 * t) + 0.02 * np.sin(2 * np.pi * 12.7 * t + 1.2)
    x = (rumble + body + suction + motor) * flutter
    return lowpass(x, 3600)


def make_ventilation() -> np.ndarray:
    """換気扇。細かな風切りが、ずっと同じ調子で続く。"""
    r = rng(67)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    air = bandpass(r.normal(0, 1, n), 180, 3400) * 0.95
    breath = lowpass(r.normal(0, 1, n), 500) * 0.55
    hum = 0.035 * np.sin(2 * np.pi * 100 * t) + 0.018 * np.sin(2 * np.pi * 200 * t + 0.9)
    # 羽根が空気を切る、細かい脈
    blades = 1 + 0.03 * np.sin(2 * np.pi * 23.5 * t)
    x = (air + breath + hum) * blades
    return lowpass(x, 5000)


def make_waves() -> np.ndarray:
    """波の音。寄せては返す、ゆっくりした満ち引き。"""
    r = rng(71)
    dur = 15.0
    period = 5.0  # ちょうど3回ぶん。環にしても満ち引きが途切れない
    n = int(dur * SR)
    t = np.arange(n) / SR

    phase = 2 * np.pi * t / period
    swell = (0.5 + 0.5 * np.cos(phase + np.pi)) ** 1.7
    foam = swell ** 2.4

    body = lowpass(r.normal(0, 1, n), 1300) * 0.75
    deep = lowpass(r.normal(0, 1, n), 240) * 0.80
    hiss = bandpass(r.normal(0, 1, n), 2200, 7000) * 0.55
    # 寄せる水と、引くときの細かい泡
    x = (body + deep) * (0.55 + 0.75 * swell) + hiss * (0.12 + 0.85 * foam)
    pull = 0.03 * np.sin(phase * 2 + 0.6)
    return x * (1 + pull)


def make_stream() -> np.ndarray:
    """小川。さらさら流れながら、ところどころ泡がはじける。"""
    r = rng(73)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    flow = bandpass(r.normal(0, 1, n), 300, 4600) * 0.75
    low = lowpass(r.normal(0, 1, n), 700) * 0.55
    mod = 1 + 0.06 * np.sin(2 * np.pi * 0.23 * t + 0.3) + 0.04 * np.sin(2 * np.pi * 0.61 * t)
    x = (flow + low) * mod

    # 水の粒。短く、やわらかく弾ける。
    for _ in range(220):
        start = int(r.uniform(0.0, dur - 0.10) * SR)
        length = int(r.uniform(0.015, 0.055) * SR)
        if start + length >= n:
            continue
        freq = r.uniform(420, 1700)
        tt = np.arange(length) / SR
        env = (1 - np.exp(-tt / 0.004)) * np.exp(-tt / r.uniform(0.012, 0.035))
        blip = np.sin(2 * np.pi * freq * tt) * env * r.uniform(0.02, 0.075)
        x[start:start + length] += blip
    return lowpass(x, 6000)


def make_train() -> np.ndarray:
    """電車。遠くを走る、低い響きと継ぎ目の音。"""
    r = rng(79)
    dur = 12.0
    period = 1.2  # 10回ぶん。レールの継ぎ目
    n = int(dur * SR)
    t = np.arange(n) / SR

    rumble = lowpass(r.normal(0, 1, n), 280) * 1.15
    air = bandpass(r.normal(0, 1, n), 300, 2300) * 0.55
    sway = 1 + 0.04 * np.sin(2 * np.pi * 0.45 * t) + 0.02 * np.sin(2 * np.pi * 0.9 * t + 0.8)
    x = (rumble + air) * sway

    # ガタン、という柔らかい継ぎ目。強くしない。
    for b in range(int(dur / period)):
        at = b * period + 0.15
        start = int(at * SR)
        length = int(0.28 * SR)
        if start + length >= n:
            continue
        tt = np.arange(length) / SR
        env = np.exp(-tt / 0.055)
        knock = (
            np.sin(2 * np.pi * 62 * tt) * 0.7
            + np.sin(2 * np.pi * 124 * tt + 0.4) * 0.25
            + lowpass(r.normal(0, 1, length), 900) * 0.5
        )
        x[start:start + length] += knock * env * 0.28
    return lowpass(x, 3200)


def make_car() -> np.ndarray:
    """車。低いエンジンと、タイヤのこもった走行音。"""
    r = rng(83)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    engine = lowpass(r.normal(0, 1, n), 220) * 1.10
    hum = 0.05 * np.sin(2 * np.pi * 46 * t) + 0.025 * np.sin(2 * np.pi * 92 * t + 0.7)
    road = bandpass(r.normal(0, 1, n), 380, 2400) * 0.45
    sway = 1 + 0.05 * np.sin(2 * np.pi * 0.33 * t + 0.2) + 0.02 * np.sin(2 * np.pi * 0.71 * t)
    x = (engine + hum + road) * sway
    return lowpass(x, 4200)


def make_bonfire() -> np.ndarray:
    """焚き火。静かな火のざわめきと、はぜる音。"""
    r = rng(89)
    dur = 10.0
    n = int(dur * SR)
    t = np.arange(n) / SR

    base = lowpass(r.normal(0, 1, n), 1400) * 0.70
    deep = lowpass(r.normal(0, 1, n), 220) * 0.55
    glow = 1 + 0.07 * np.sin(2 * np.pi * 0.21 * t + 0.5)
    x = (base + deep) * glow

    # はぜる音。短く、角を丸めて。
    for _ in range(60):
        start = int(r.uniform(0.1, dur - 0.10) * SR)
        length = int(r.uniform(0.006, 0.028) * SR)
        if start + length >= n:
            continue
        tt = np.arange(length) / SR
        env = np.exp(-tt / r.uniform(0.003, 0.011))
        spark = bandpass(r.normal(0, 1, length), 1100, r.uniform(3500, 6200), taps=63)
        x[start:start + length] += spark * env * r.uniform(0.05, 0.22)
    return lowpass(x, 6500)


def make_shushing() -> np.ndarray:
    """シーシー音。ゆっくり寄せて引く「シー」を、静かに重ねる。"""
    r = rng(97)
    dur = 9.6
    period = 2.4  # ちょうど4回ぶん
    n = int(dur * SR)
    t = np.arange(n) / SR

    phase = 2 * np.pi * t / period
    envelope = (0.5 + 0.5 * np.cos(phase + np.pi)) ** 1.3

    breath = bandpass(r.normal(0, 1, n), 550, 5200) * 0.85
    formant = bandpass(r.normal(0, 1, n), 1400, 4200) * 0.35
    # 引くときも完全には消さない（無音を作らない）
    x = (breath + formant) * (0.28 + 0.85 * envelope)
    return lowpass(x, 6200)


SOUNDS = [
    ("white_noise", make_white_noise, 0.9, 0.120),
    ("rain", make_rain, 0.9, 0.120),
    ("dryer", make_dryer, 0.9, 0.135),
    ("heartbeat", make_heartbeat, 0.04, 0.120),
    ("plastic_bag", make_plastic_bag, 0.9, 0.085),
    ("vacuum", make_vacuum, 0.9, 0.115),
    ("ventilation", make_ventilation, 0.9, 0.115),
    ("waves", make_waves, 1.2, 0.110),
    ("stream", make_stream, 0.9, 0.110),
    ("train", make_train, 1.2, 0.115),
    ("car", make_car, 0.9, 0.115),
    ("bonfire", make_bonfire, 0.9, 0.100),
    ("shushing", make_shushing, 1.2, 0.110),
]


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, build, crossfade, target in SOUNDS:
        x = build()
        x = soften(x)
        x = loopify(x, crossfade)
        x = remove_dc(x)
        x = normalize(x)
        x = loudness(x, target)
        path = OUT / f"{name}.wav"
        write_wav(path, x)
        seconds = len(x) / SR
        rms = float(np.sqrt(np.mean(x ** 2)))
        print(
            f"{path.name}: {seconds:5.2f}s  peak {np.max(np.abs(x)):.2f}  rms {rms:.3f}  {path.stat().st_size // 1024}KB"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
