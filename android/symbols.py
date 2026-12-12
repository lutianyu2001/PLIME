#!/usr/bin/env python3
"""Write PLIME's symbol picker categories (PlimeSymbols.kt) from the 仿搜狗 skin's symbols page.

usage: python3 -I android/symbols.py <SKIN.cskin>

The skin keeps its categories in <name>/dark/symbolic_portrait.yaml (JSON text): "category" lists their names in
order, and each name keys its list of symbols. The first, 常用, becomes the default content of the picker's recent
page; the others become categories, named through string resources (plime_symbols_<id>). In 常用, 中文, 英文 and 数学
the full-width symbols (full-width forms, CJK punctuation, “”‘’…—) are marked with 全, the same symbols as on PLIME's
iOS keyboard.
"""
import json
import sys
import zipfile
from pathlib import Path

IDS = {
    "中文": "chinese", "英文": "english", "网络": "web", "数学": "math", "角标": "scripts", "序号": "numbered",
    "音标": "phonetic", "平假": "hiragana", "片假": "katakana", "箭头": "arrows", "特殊": "special", "拼音": "pinyin",
    "竖标": "vertical", "部首": "radicals", "希腊": "greek", "拉丁": "latin", "制表": "box", "表情": "kaomoji",
}
FREQUENT = "常用"
MARKED = ["中文", "英文", "数学"]
OUT = Path(__file__).resolve().parent / \
    "overlay/app/src/main/java/org/fcitx/fcitx5/android/input/picker/PlimeSymbols.kt"


def kt(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("$", "\\$") + '"'


def is_full(s: str) -> bool:
    return all(
        0xFF01 <= ord(c) <= 0xFF60 or 0xFFE0 <= ord(c) <= 0xFFE6 or 0x3000 <= ord(c) <= 0x303F or c in "“”‘’…—"
        for c in s
    )


def symbol(s) -> str:
    return s if isinstance(s, str) else s["action"]["symbol"]


def main() -> None:
    with zipfile.ZipFile(sys.argv[1]) as z:
        name = next(n for n in z.namelist() if n.endswith("/dark/symbolic_portrait.yaml"))
        page = json.loads(z.read(name))
    cats = page["category"]
    assert cats[0] == FREQUENT and set(cats[1:]) == set(IDS), cats
    full = sorted({symbol(s) for c in [FREQUENT] + MARKED for s in page[c] if is_full(symbol(s))})
    lines = [
        "/*",
        " * SPDX-License-Identifier: LGPL-2.1-or-later",
        " * SPDX-FileCopyrightText: Copyright 2026 PLIME Contributors",
        " */",
        "package org.fcitx.fcitx5.android.input.picker",
        "",
        "import org.fcitx.fcitx5.android.R",
        "import org.fcitx.fcitx5.android.utils.appContext",
        "",
        "// Written by android/symbols.py from the 仿搜狗 skin's symbols page; run it again rather than editing here.",
        "",
        "/** PLIME: the symbol picker's categories and symbols, as the 仿搜狗 skin has them */",
        "object PlimeSymbols {",
        "",
        f"    /** {FREQUENT}: shown after the recently used symbols */",
        "    val Frequent: List<String> = listOf(" + ", ".join(kt(s) for s in page[FREQUENT]) + ")",
        "",
        f"    /** The symbols marked 全 in {FREQUENT}, {', '.join(MARKED)} */",
        "    val Full: Set<String> = setOf(" + ", ".join(kt(s) for s in full) + ")",
        "",
        "    /** The categories whose symbols in [Full] are marked */",
        "    val Marked: Set<PickerData.Category> by lazy { setOf("
        + ", ".join(f"Categories[{cats.index(c) - 1}].first" for c in MARKED) + ") }",
        "",
        "    val Categories: List<Pair<PickerData.Category, Array<String>>> by lazy {",
        "        listOf(",
    ]
    for c in cats[1:]:
        items = [symbol(s) for s in page[c]]
        body = ", ".join(kt(s) for s in items)
        lines.append(f"            PickerData.Category(appContext.getString(R.string.plime_symbols_{IDS[c]})) to arrayOf(")
        lines.append(f"                {body}")
        lines.append("            ),")
    lines[-1] = "            )"
    lines += ["        )", "    }", "}", ""]
    OUT.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {OUT} ({len(cats) - 1} categories)")


if __name__ == "__main__":
    main()
