#!/usr/bin/env python3
"""よるレスキュー: 計算の写しと、同梱物の点検。

Xcode の無い環境でも、まちがいを見つけられるようにする。

- Swift のソースから、決まった値（並び・音・オフタイマー・商品ID）を読み取る
- 同じ計算を Python に写し、境界の値で確かめる
- 音源・アイコン・Info.plist の中身を確かめる

Swift のユニットテスト（Tests/）と同じ期待値を置いているので、
どちらか一方を直したときの食い違いも見つかる。
"""

from __future__ import annotations

import plistlib
import re
import struct
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCES = ROOT / "Sources"
TESTS = ROOT / "Tests"
RESOURCES = ROOT / "Resources"

failures: list[str] = []
checks = 0


def check(condition: bool, label: str) -> None:
    global checks
    checks += 1
    if not condition:
        failures.append(label)


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


# --- Swift から値を読む -----------------------------------------------------


def flow_titles() -> list[str]:
    text = read(SOURCES / "Models" / "CheckStep.swift")
    block = text.split("static let steps: [CheckStep] = [", 1)[1].split("]", 1)[0]
    return re.findall(r'title: "([^"]+)"', block)


def flow_uuids() -> list[str]:
    text = read(SOURCES / "Models" / "CheckStep.swift")
    block = text.split("static let steps: [CheckStep] = [", 1)[1].split("]", 1)[0]
    return re.findall(r"id: (\w+)", block)


def sounds() -> list[dict]:
    text = read(SOURCES / "Models" / "SoundCatalog.swift")
    block = text.split("static let all: [RescueSound] = [", 1)[1].split("\n    ]", 1)[0]
    found = []
    for line in block.splitlines():
        line = line.strip()
        if not line.startswith("RescueSound("):
            continue
        item = {
            "id": re.search(r"id: \.(\w+)", line).group(1),
            "title": re.search(r'title: "([^"]+)"', line).group(1),
            "caption": re.search(r'caption: "([^"]+)"', line).group(1),
            "isPro": "isPro: true" in line,
            "gain": float(re.search(r"gain: ([0-9.]+)", line).group(1)),
        }
        found.append(item)
    return found


def sound_raw_values() -> dict[str, str]:
    text = read(SOURCES / "Models" / "SoundCatalog.swift")
    block = text.split("enum SoundID: String, CaseIterable, Codable {", 1)[1].split("}", 1)[0]
    values = {}
    for match in re.finditer(r'case (\w+)(?: = "([^"]+)")?', block):
        values[match.group(1)] = match.group(2) or match.group(1)
    return values


def free_ids() -> set[str]:
    text = read(SOURCES / "Models" / "SoundCatalog.swift")
    block = text.split("static let freeIDs: Set<SoundID> = [", 1)[1].split("]", 1)[0]
    return set(re.findall(r"\.(\w+)", block))


def sound_symbols() -> list[str]:
    text = read(SOURCES / "Models" / "SoundCatalog.swift")
    block = text.split("static let all: [RescueSound] = [", 1)[1].split("\n    ]", 1)[0]
    return re.findall(r'symbol: "([^"]*)"', block)


def off_timer_values() -> tuple[list[int | None], float]:
    text = read(SOURCES / "Models" / "OffTimer.swift")
    raw = re.search(r"static let options: \[Int\?\] = \[([^\]]+)\]", text).group(1)
    options: list[int | None] = []
    for token in raw.split(","):
        token = token.strip()
        options.append(None if token == "nil" else int(token))
    fade = float(re.search(r"static let fadeDuration: TimeInterval = ([0-9.]+)", text).group(1))
    return options, fade


def flow_rules_values() -> tuple[int, int]:
    text = read(SOURCES / "Models" / "FlowRules.swift")
    limit = int(re.search(r"static let maxCustomSteps = (\d+)", text).group(1))
    length = int(re.search(r"static let maxTitleLength = (\d+)", text).group(1))
    return limit, length


def product_id() -> tuple[str, str]:
    text = read(SOURCES / "Store" / "ProStore.swift")
    return (
        re.search(r'static let productID = "([^"]+)"', text).group(1),
        re.search(r'static let priceNote = "([^"]+)"', text).group(1),
    )


def flow_state_names() -> list[str]:
    text = read(SOURCES / "Models" / "FlowMap.swift")
    block = text.split("enum FlowNodeState: String, Equatable {", 1)[1].split("}", 1)[0]
    return re.findall(r"case (\w+)", block)


def follow_up_delay() -> float:
    text = read(SOURCES / "Store" / "NotificationScheduler.swift")
    raw = re.search(r"static let followUpDelay: TimeInterval = ([0-9]+) \* ([0-9]+)", text)
    if raw:
        return float(raw.group(1)) * float(raw.group(2))
    return float(re.search(r"static let followUpDelay: TimeInterval = ([0-9.]+)", text).group(1))


# --- 計算の写し -------------------------------------------------------------


def elapsed(seconds: float) -> str:
    if seconds < 45:
        return "いま"
    minutes = int(seconds / 60)
    if minutes < 60:
        return f"{max(minutes, 1)}分前"
    hours = minutes // 60
    rest = minutes % 60
    if hours < 24:
        return f"{hours}時間前" if rest == 0 else f"{hours}時間{rest}分前"
    return f"{hours // 24}日前"


def clock(hour: int, minute: int) -> str:
    return f"{hour:02d}:{minute:02d}"


def duration_text(seconds: float) -> str:
    total = max(seconds, 0)
    minutes = max(int(total / 60), 1)
    if minutes < 60:
        return f"{minutes}分"
    hours = minutes // 60
    rest = minutes % 60
    return f"{hours}時間" if rest == 0 else f"{hours}時間{rest}分"


def remaining_text(seconds: float) -> str:
    if seconds <= 0:
        return "まもなく"
    if seconds < 60:
        return f"{int(-(-seconds // 1))}秒"
    minutes = int(seconds / 60)
    if minutes < 60:
        return f"{minutes}分"
    hours = minutes // 60
    rest = minutes % 60
    return f"{hours}時間" if rest == 0 else f"{hours}時間{rest}分"


def flow_states(done: set[int], skipped: set[int], count: int) -> tuple[list[str], int | None]:
    """FlowMap.progress の写し。項目は番号で扱う。"""
    states: list[str] = []
    current: int | None = None
    for index in range(count):
        if index in done:
            states.append("done")
        elif index in skipped:
            states.append("skipped")
        elif current is None:
            states.append("current")
            current = index
        else:
            states.append("pending")
    return states, current


def normalized_title(raw: str) -> str:
    squashed = " ".join(raw.split())
    return squashed[:8]


def move(items: list[str], offsets: list[int], destination: int) -> list[str]:
    if not offsets:
        return items
    offsets = sorted(offsets)
    moving = [items[i] for i in offsets if 0 <= i < len(items)]
    rest = [item for i, item in enumerate(items) if i not in set(offsets)]
    target = destination
    for offset in offsets:
        if offset < destination:
            target -= 1
    target = min(max(target, 0), len(rest))
    return rest[:target] + moving + rest[target:]


def sos_message(partner: str, started_at: tuple[int, int] | None, entries: list[tuple[int, int, str]], now: tuple[int, int]) -> str:
    lines: list[str] = []
    name = partner.strip()
    opening = "いま限界なので、交代をお願いしたいです。"
    lines.append(f"{name}さん、{opening}" if name else opening)
    lines.append("")
    if started_at is not None:
        start_seconds = started_at[0] * 3600 + started_at[1] * 60
        now_seconds = now[0] * 3600 + now[1] * 60
        lines.append(f"{clock(*started_at)} から {duration_text(now_seconds - start_seconds)}。")
    else:
        lines.append("泣き止まなくて、ひとりでは難しくなりました。")
    if entries:
        for hour, minute, title in sorted(entries):
            lines.append(f"・{clock(hour, minute)} {title}")
        lines.append("")
        lines.append("まだ泣き止みません。")
    return "\n".join(lines)


# --- 点検 -------------------------------------------------------------------


def check_flow() -> None:
    titles = flow_titles()
    check(titles == ["おむつ", "ミルク・授乳", "ゲップ", "室温・服装", "抱っこ", "見守り待機"], f"既定の並びが違います: {titles}")
    check(len(set(flow_uuids())) == len(flow_uuids()), "既定の項目のIDが重複しています")
    check(len(titles) == 6, "既定の項目が6つではありません")
    for title in titles:
        check(1 <= len(title) <= 8, f"項目名が長すぎます（孤立改行の恐れ）: {title}")


def check_sounds() -> None:
    items = sounds()
    check(len(items) == 13, f"サウンドが13つではありません: {len(items)}")
    check(
        [item["id"] for item in items]
        == [
            "whiteNoise", "rain", "plasticBag",
            "dryer", "vacuum", "ventilation",
            "waves", "stream",
            "train", "car", "bonfire",
            "heartbeat", "shushing",
        ],
        "サウンドの並びが違います",
    )

    free = free_ids()
    check(free == {"whiteNoise", "rain", "dryer", "heartbeat"}, f"無料のサウンドが違います: {free}")
    check(len([item for item in items if item["isPro"]]) == 9, "Proのサウンドが9つではありません")
    for item in items:
        check(item["isPro"] == (item["id"] not in free), f"無料/Proの印が食い違っています: {item['id']}")
        check(0 < item["gain"] <= 2, f"音量の調整値が範囲外です: {item['id']}")
        check(1 <= len(item["title"]) <= 8, f"名前が長すぎます: {item['title']}")
        check(1 <= len(item["caption"]) <= 8, f"説明が長すぎます: {item['caption']}")

    symbols = sound_symbols()
    check(len(symbols) == len(items), f"アイコンがすべての音にありません: {len(symbols)}")
    check(len(set(symbols)) == len(symbols), f"同じアイコンが二つあります: {symbols}")
    for symbol in symbols:
        check(symbol and " " not in symbol, f"SF Symbols の名前が不自然です: {symbol!r}")

    raw = sound_raw_values()
    for item in items:
        check(raw.get(item["id"]) is not None, f"SoundID に {item['id']} がありません")

    for item in items:
        path = RESOURCES / "Sounds" / f"{raw[item['id']]}.wav"
        check(path.exists(), f"音源がありません: {path.name}")


def check_sound_files() -> None:
    raw = sound_raw_values()
    for case_name, file_name in raw.items():
        path = RESOURCES / "Sounds" / f"{file_name}.wav"
        if not path.exists():
            continue
        with wave.open(str(path), "rb") as handle:
            channels = handle.getnchannels()
            rate = handle.getframerate()
            width = handle.getsampwidth()
            frames = handle.getnframes()
            payload = handle.readframes(frames)
        seconds = frames / rate
        check(channels == 1, f"モノラルではありません: {path.name}")
        check(rate == 44100, f"サンプルレートが44.1kHzではありません: {path.name}")
        check(width == 2, f"16bitではありません: {path.name}")
        check(seconds >= 5.0, f"短すぎます（ループが耳につきます）: {path.name} {seconds:.1f}s")

        samples = struct.unpack("<" + "h" * frames, payload)
        peak = max(abs(value) for value in samples) / 32768
        check(peak <= 0.99, f"音が割れています: {path.name}")
        check(peak >= 0.2, f"音が小さすぎます: {path.name}")
        clipped = sum(1 for value in samples if abs(value) >= 32767)
        check(clipped == 0, f"音が上限に張りついています: {path.name}（{clipped}サンプル）")

        # 環の継ぎ目（末尾→先頭）の段差が、ふだんの隣り合う差より大きくないか
        diffs = sorted(
            abs(samples[i + 1] - samples[i]) for i in range(min(4000, len(samples) - 1))
        )
        typical = diffs[len(diffs) // 2] / 32768
        step = abs(samples[0] - samples[-1]) / 32768
        check(
            step <= max(4 * typical, 0.01),
            f"ループの継ぎ目に段差があります: {path.name}（段差 {step:.4f} / ふだん {typical:.4f}）",
        )

        window = int(0.05 * rate)
        head = sum(value * value for value in samples[:window]) / window
        tail = sum(value * value for value in samples[-window:]) / window
        if head > 0 and tail > 0:
            ratio = max(head, tail) / min(head, tail)
            check(ratio < 3.0, f"ループの継ぎ目で音量が跳ねます: {path.name}（比 {ratio:.2f}）")

        # 長時間の無音が混ざると「止まった」と思われる
        silent = 0
        longest = 0
        for value in samples:
            if abs(value) < 80:
                silent += 1
                longest = max(longest, silent)
            else:
                silent = 0
        check(longest / rate < 0.5, f"0.5秒以上の無音があります: {path.name}")


def check_icon() -> None:
    path = RESOURCES / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    check(path.exists(), "アイコンがありません")
    if not path.exists():
        return
    data = path.read_bytes()
    check(data[:8] == b"\x89PNG\r\n\x1a\n", "PNGではありません")
    width, height = struct.unpack(">II", data[16:24])
    bit_depth = data[24]
    color_type = data[25]
    check((width, height) == (1024, 1024), f"アイコンの大きさが違います: {width}x{height}")
    check(bit_depth == 8, f"ビット深度が違います: {bit_depth}")
    check(color_type == 2, f"RGBではありません（透過あり）: color_type={color_type}")

    contents = RESOURCES / "Assets.xcassets" / "AppIcon.appiconset" / "Contents.json"
    check("AppIcon.png" in read(contents), "Contents.json が AppIcon.png を指していません")


def check_plists() -> None:
    with (RESOURCES / "Info.plist").open("rb") as handle:
        info = plistlib.load(handle)
    check(info.get("CFBundleDisplayName") == "よるレスキュー", "表示名が違います")
    check(info.get("UIBackgroundModes") == ["audio"], "バックグラウンド再生の申告がありません")
    check(info.get("UIUserInterfaceStyle") == "Dark", "ダーク固定になっていません")
    check(info.get("ITSAppUsesNonExemptEncryption") is False, "暗号化の申告がありません")
    check(info.get("UISupportedInterfaceOrientations") == ["UIInterfaceOrientationPortrait"], "縦固定になっていません")

    with (RESOURCES / "PrivacyInfo.xcprivacy").open("rb") as handle:
        privacy = plistlib.load(handle)
    check(privacy.get("NSPrivacyTracking") is False, "トラッキングの申告がありません")
    check(privacy.get("NSPrivacyCollectedDataTypes") == [], "収集データの申告が違います")
    reasons = [
        item.get("NSPrivacyAccessedAPITypeReasons")
        for item in privacy.get("NSPrivacyAccessedAPITypes", [])
        if item.get("NSPrivacyAccessedAPIType") == "NSPrivacyAccessedAPICategoryUserDefaults"
    ]
    check(reasons == [["CA92.1"]], "UserDefaults の理由コードがありません")


def check_project() -> None:
    project = read(ROOT / "project.yml")
    check("com.shodai4.nightcryrescue" in project, "Bundle ID が違うか、ありません")
    check("NightCryRescueTests" in project, "テストのターゲットがありません")
    check("iOS: \"17.0\"" in project, "対応OSが違います")

    pid, price_note = product_id()
    check(pid == "com.shodai4.nightcryrescue.pro", f"商品IDが違います: {pid}")
    check(price_note == "買い切り", "買い切りの表記が違います")

    storekit = read(ROOT / "NightCryRescue.storekit")
    check(pid in storekit, "StoreKit の設定に商品IDがありません")


def check_flow_map() -> None:
    names = flow_state_names()
    check(names == ["done", "current", "skipped", "pending"], f"フローチャートの状態が違います: {names}")

    cases = [
        (set(), set(), 3, (["current", "pending", "pending"], 0)),
        ({0}, set(), 3, (["done", "current", "pending"], 1)),
        (set(), {0}, 3, (["skipped", "current", "pending"], 1)),
        ({2}, {0}, 3, (["skipped", "current", "done"], 1)),
        ({0}, {0}, 3, (["done", "current", "pending"], 1)),
        ({0, 1}, {2}, 3, (["done", "done", "skipped"], None)),
        (set(), {0, 1, 2}, 3, (["skipped", "skipped", "skipped"], None)),
        (set(), set(), 0, ([], None)),
    ]
    for done, skipped, count, expected in cases:
        got = flow_states(done, skipped, count)
        check(
            got == expected,
            f"フローチャートの現在地: done={sorted(done)} skipped={sorted(skipped)} → {got}（期待 {expected}）",
        )

    session = read(SOURCES / "Models" / "CheckRecord.swift")
    check("skippedStepIDs" in session, "あとで（いいえ）の記録がありません")


def check_numbers() -> None:
    options, fade = off_timer_values()
    check(options == [None, 15, 30, 60], f"オフタイマーの選択肢が違います: {options}")
    check(fade == 12, f"フェードの長さが違います: {fade}")
    check(fade < 15 * 60, "フェードが最短のタイマーより長い")

    limit, length = flow_rules_values()
    check(limit == 4, f"追加できる項目の数が違います: {limit}")
    check(length == 8, f"項目名の上限が違います: {length}")

    delay = follow_up_delay()
    check(delay == 600, f"SOSの追い通知が10分ではありません: {delay}")


def check_logic() -> None:
    # 経過
    cases = [
        (0, "いま"),
        (44, "いま"),
        (45, "1分前"),
        (23 * 60, "23分前"),
        (60 * 60, "1時間前"),
        (72 * 60, "1時間12分前"),
        (2 * 60 * 60 + 45 * 60, "2時間45分前"),
        (48 * 60 * 60, "2日前"),
    ]
    for seconds, expected in cases:
        check(elapsed(seconds) == expected, f"経過の表示: {seconds}s → {elapsed(seconds)}（期待 {expected}）")

    check(clock(2, 45) == "02:45", "時計の表示が違います")
    check(clock(0, 5) == "00:05", "時計の表示が違います")

    for seconds, expected in [(0, "1分"), (59, "1分"), (24 * 60, "24分"), (72 * 60, "1時間12分"), (120 * 60, "2時間")]:
        check(duration_text(seconds) == expected, f"長さの表示: {seconds}s → {duration_text(seconds)}")

    for seconds, expected in [(0, "まもなく"), (-3, "まもなく"), (30, "30秒"), (90, "1分"), (28 * 60, "28分"), (7200, "2時間")]:
        check(remaining_text(seconds) == expected, f"のこりの表示: {seconds}s → {remaining_text(seconds)}")

    # 並び替え
    check(move(["A", "B", "C", "D"], [3], 0) == ["D", "A", "B", "C"], "並び替え（先頭へ）")
    check(move(["A", "B", "C", "D"], [0], 4) == ["B", "C", "D", "A"], "並び替え（末尾へ）")
    check(move(["A", "B", "C", "D"], [1, 2], 0) == ["B", "C", "A", "D"], "並び替え（複数）")
    check(move(["A", "B", "C", "D"], [0, 1], 4) == ["C", "D", "A", "B"], "並び替え（複数を末尾へ）")
    check(move(["A", "B", "C"], [], 1) == ["A", "B", "C"], "並び替え（なし）")
    check(move(["A", "B", "C"], [1], 2) == ["A", "B", "C"], "並び替え（動かない）")

    check(normalized_title("  寝かしつけ  ") == "寝かしつけ", "項目名の整形")
    check(normalized_title("おむつ  交換") == "おむつ 交換", "項目名の空白")
    check(normalized_title("あ" * 20) == "あ" * 8, "項目名の長さ")

    # 文面
    message = sos_message("", (2, 41), [(2, 52, "ミルク・授乳"), (2, 45, "おむつ")], (3, 5))
    check(
        message
        == "いま限界なので、交代をお願いしたいです。\n\n02:41 から 24分。\n・02:45 おむつ\n・02:52 ミルク・授乳\n\nまだ泣き止みません。",
        f"SOSの文面が違います:\n{message}",
    )
    no_session = sos_message("", None, [], (3, 5))
    check(no_session == "いま限界なので、交代をお願いしたいです。\n\n泣き止まなくて、ひとりでは難しくなりました。", "SOSの文面（記録なし）")
    named = sos_message("みか", None, [], (3, 5))
    check(named.startswith("みかさん、いま限界なので"), "SOSの文面（呼び名）")

    # 音の解錠
    items = sounds()
    free = free_ids()
    for item in items:
        unlocked = item["id"] in free
        check(unlocked == (not item["isPro"]), f"解錠の判定: {item['id']}")


def check_tests_exist() -> None:
    files = sorted(path.name for path in TESTS.glob("*.swift"))
    for needed in [
        "RelativeTimeTests.swift",
        "FlowRulesTests.swift",
        "RescueTextTests.swift",
        "SoundCatalogTests.swift",
        "OffTimerTests.swift",
        "RescueStoreTests.swift",
        "FlowMapTests.swift",
    ]:
        check(needed in files, f"テストがありません: {needed}")
    text = "\n".join(read(path) for path in TESTS.glob("*.swift"))
    check("@testable import NightCryRescue" in text, "アプリのモジュールを読み込んでいません")


def main() -> int:
    check_flow()
    check_sounds()
    check_sound_files()
    check_icon()
    check_plists()
    check_flow_map()
    check_project()
    check_numbers()
    check_logic()
    check_tests_exist()

    if failures:
        print(f"NG {len(failures)} / {checks}")
        for failure in failures:
            print(f"  - {failure}")
        return 1
    print(f"OK {checks} 項目")
    return 0


if __name__ == "__main__":
    sys.exit(main())
