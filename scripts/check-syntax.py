#!/usr/bin/env python3
"""Swift 全ファイルの構文点検（tree-sitter）。

Xcode のない環境でも、括弧・文の切れ・打ち間違いによる構文の破綻を見つける。
意味の検査ではないので、型や API は GitHub Actions のビルドで確かめる。
"""

import sys
from pathlib import Path

from tree_sitter import Language, Parser
import tree_sitter_swift

ROOT = Path(__file__).resolve().parent.parent
TARGETS = [ROOT / "Sources", ROOT / "Tests"]


def walk(node):
    yield node
    for child in node.children:
        yield from walk(child)


def main() -> int:
    parser = Parser(Language(tree_sitter_swift.language()))
    files = []
    for target in TARGETS:
        if target.exists():
            files.extend(sorted(target.rglob("*.swift")))
    if not files:
        print("Swift ファイルが見つかりません")
        return 1

    failures = 0
    total_lines = 0
    for path in files:
        text = path.read_text(encoding="utf-8")
        total_lines += text.count("\n") + 1
        tree = parser.parse(text.encode("utf-8"))
        problems = []
        for node in walk(tree.root_node):
            if node.type == "ERROR" or node.is_missing:
                line = text[: node.start_byte].count("\n") + 1
                lines = text.splitlines()
                snippet = lines[line - 1].strip()[:70] if line - 1 < len(lines) else ""
                problems.append(f"  {line}行目: {node.type} {snippet}")
        if problems:
            failures += 1
            print(f"FAIL  {path.relative_to(ROOT)}")
            for problem in problems[:6]:
                print(problem)
        else:
            print(f"ok    {path.relative_to(ROOT)}")

    print(f"\n{len(files)} ファイル / {total_lines} 行")
    if failures:
        print(f"構文の破綻 {failures} ファイル")
        return 1
    print("構文の破綻なし")
    return 0


if __name__ == "__main__":
    sys.exit(main())
