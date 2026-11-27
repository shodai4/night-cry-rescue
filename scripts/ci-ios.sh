#!/usr/bin/env bash
# よるレスキュー: 手元やCIで走らせる点検（Xcode が無くても動く）。
set -euo pipefail

cd "$(dirname "$0")/.."

echo "== 計算の写しと同梱物"
python3 scripts/verify-logic.py

echo "== Swift の構文"
if python3 -c "import tree_sitter, tree_sitter_swift" >/dev/null 2>&1; then
  python3 scripts/check-syntax.py
else
  echo "（tree-sitter 未導入のため省略: python3 -m pip install tree-sitter tree-sitter-swift）"
fi

echo "== できあがった"
