#!/usr/bin/env python3
"""よるレスキュー: 同梱する WAV を一本ずつ点検する。

generate_sounds.py が作った音が、アプリに入れてよい状態かを確かめる。

- 形式（44.1kHz / 16bit / モノラル、5秒以上）
- 音が割れていない（クリッピング、上限に張りついたサンプル）
- 0.5秒以上の無音がない（「止まった」と思われない）
- ループの継ぎ目に段差がない（末尾→先頭のつなぎ目で耳鳴りしない）
- 直流成分・音量のばらつきが小さい（音ごとの大きさが揃っている）
- 高域が強すぎない（赤ちゃんの耳に刺さらない）

numpy だけで動く。Xcode は要らない。
"""

from __future__ import annotations

import struct
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100
ROOT = Path(__file__).resolve().parent.parent
SOUNDS = ROOT / "Resources" / "Sounds"

# 点検する音。SoundCatalog.swift と同じ並び。
EXPECTED = [
    "white_noise",
    "rain",
    "dryer",
    "heartbeat",
    "plastic_bag",
    "vacuum",
    "ventilation",
    "waves",
    "stream",
    "train",
    "car",
    "bonfire",
    "shushing",
]

failures: list[str] = []
checks = 0


def check(condition: bool, label: str) -> None:
    global checks
    checks += 1
    if not condition:
        failures.append(label)


def load(path: Path) -> tuple[np.ndarray, dict]:
    with wave.open(str(path), "rb") as handle:
        info = {
            "channels": handle.getnchannels(),
            "rate": handle.getframerate(),
            "width": handle.getsampwidth(),
            "frames": handle.getnframes(),
        }
        payload = handle.readframes(info["frames"])
    samples = np.frombuffer(payload, dtype="<i2").astype(np.float64) / 32768.0
    return samples, info


def spectral_centroid(x: np.ndarray) -> float:
    """重心の周波数。高いほど、耳に刺さる音。"""
    window = np.hanning(len(x))
    spectrum = np.abs(np.fft.rfft(x * window))
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    total = float(spectrum.sum())
    if total <= 0:
        return 0.0
    return float((spectrum * freqs).sum() / total)


def high_band_ratio(x: np.ndarray, cutoff: float = 8000.0) -> float:
    """8kHz より上のエネルギー比。空気感は残しつつ、刺さる帯域は抑えたい。"""
    window = np.hanning(len(x))
    spectrum = np.abs(np.fft.rfft(x * window)) ** 2
    freqs = np.fft.rfftfreq(len(x), 1 / SR)
    total = float(spectrum.sum())
    if total <= 0:
        return 0.0
    return float(spectrum[freqs >= cutoff].sum() / total)


def loudness(x: np.ndarray, frame: float = 0.05) -> float:
    """短い区間の大きさの 95%値。まばらな音（心音・はぜる音）でも測れる。"""
    n = int(frame * SR)
    count = len(x) // n
    if count <= 0:
        return 0.0
    frames = x[: count * n].reshape(count, n)
    rms = np.sqrt(np.mean(frames ** 2, axis=1))
    return float(np.percentile(rms, 95))


def longest_silence(x: np.ndarray) -> float:
    quiet = np.abs(x) < (80 / 32768.0)
    longest = 0
    run = 0
    for value in quiet:
        if value:
            run += 1
            longest = max(longest, run)
        else:
            run = 0
    return longest / SR


def seam_step(x: np.ndarray) -> tuple[float, float]:
    """ループの継ぎ目（末尾→先頭）の段差と、ふだんの隣り合うサンプルの差。

    段差がふだんの差と同じくらいなら、環にしても鳴らない。
    """
    step = abs(float(x[0]) - float(x[-1]))
    typical = float(np.median(np.abs(np.diff(x))))
    return step, typical


def main() -> int:
    files = sorted(path.stem for path in SOUNDS.glob("*.wav"))
    check(files == sorted(EXPECTED), f"音源の並びが違います: {files}")

    rows = []
    peaks = []
    rms_values = []
    loudness_values = []
    for name in EXPECTED:
        path = SOUNDS / f"{name}.wav"
        check(path.exists(), f"音源がありません: {name}.wav")
        if not path.exists():
            continue

        x, info = load(path)
        seconds = info["frames"] / info["rate"]
        peak = float(np.max(np.abs(x)))
        rms = float(np.sqrt(np.mean(x ** 2)))
        dc = float(np.mean(x))
        step, typical = seam_step(x)
        centroid = spectral_centroid(x)
        highs = high_band_ratio(x)
        silence = longest_silence(x)
        level = loudness(x)
        clipped = int(np.sum(np.abs(x) >= 0.999))

        check(info["channels"] == 1, f"モノラルではありません: {name}")
        check(info["rate"] == 44100, f"サンプルレートが44.1kHzではありません: {name}")
        check(info["width"] == 2, f"16bitではありません: {name}")
        check(seconds >= 5.0, f"短すぎます（ループが耳につきます）: {name} {seconds:.1f}s")
        check(peak <= 0.99, f"音が割れています: {name} peak={peak:.3f}")
        check(clipped == 0, f"上限に張りついたサンプルがあります: {name} {clipped}個")
        check(peak >= 0.2, f"音が小さすぎます: {name} peak={peak:.3f}")
        check(0.03 <= rms <= 0.20, f"大きさが不自然です: {name} rms={rms:.3f}")
        check(0.05 <= level <= 0.30, f"耳に届く大きさが不自然です: {name} 95%={level:.3f}")
        check(abs(dc) < 0.002, f"直流成分が残っています: {name} dc={dc:.4f}")
        check(silence < 0.5, f"0.5秒以上の無音があります: {name} {silence:.2f}s")
        # 継ぎ目の段差は、ふだんの隣り合う差の 4 倍まで（クリックノイズの目安）
        check(
            step <= max(4.0 * typical, 0.01),
            f"ループの継ぎ目に段差があります: {name} step={step:.4f} typical={typical:.4f}",
        )
        check(centroid < 4500, f"高域が強すぎます: {name} 重心={centroid:.0f}Hz")
        check(highs < 0.02, f"8kHz超が多すぎます: {name} {highs * 100:.2f}%")

        peaks.append(peak)
        rms_values.append(rms)
        loudness_values.append(level)
        rows.append((name, seconds, peak, rms, level, centroid, highs, step, typical, silence))

    if rows:
        # 音ごとの大きさが揃っているか（短い区間の大きさで見る。音を切り替えて音量をいじらずに済む範囲）
        spread = max(loudness_values) / max(min(loudness_values), 1e-9)
        check(spread <= 4.0, f"音ごとの大きさが揃っていません: 比={spread:.2f}")
        print(f"{'name':<14}{'sec':>6}{'peak':>7}{'rms':>7}{'大きさ':>7}{'重心Hz':>8}{'8k超%':>7}{'継ぎ目':>9}{'無音s':>7}")
        for name, seconds, peak, rms, level, centroid, highs, step, typical, silence in rows:
            print(
                f"{name:<14}{seconds:>6.2f}{peak:>7.2f}{rms:>7.3f}{level:>7.3f}"
                f"{centroid:>8.0f}{highs * 100:>7.2f}{step:>9.4f}{silence:>7.2f}"
            )

    if failures:
        print(f"NG {len(failures)} / {checks}")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print(f"OK {checks} 項目（{len(rows)} 本）")
    return 0


if __name__ == "__main__":
    sys.exit(main())
