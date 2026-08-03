#!/usr/bin/env python3
"""从 Scintilla.h 自动提取 SCI_ 消息常量，生成 Swift 常量文件（单一真源）。

用法: python3 gen_scintilla_constants.py [输出路径]
"""
import re
import sys

HEADER = "scintilla/include/Scintilla.h"
OUTPUT = "app/Sources/ScintillaConstants.swift"
if len(sys.argv) > 1:
    OUTPUT = sys.argv[1]

with open(HEADER, "r", encoding="utf-8") as f:
    content = f.read()

# 提取 #define SCI_XXX <数字>（忽略带表达式/函数的）
pattern = re.compile(r"^#define\s+(SCI_[A-Z0-9_]+)\s+(\d+)\s*$", re.MULTILINE)
defs = pattern.findall(content)
defs.sort(key=lambda x: int(x[1]))

lines = [
    "//",
    "//  ScintillaConstants.swift",
    "//  自动生成：从 scintilla/include/Scintilla.h 提取（gen_scintilla_constants.py）",
    "//  DO NOT EDIT — 修改请改 Scintilla.h 或重新生成",
    "//",
    "",
    "enum SCI {",
]
for name, value in defs:
    lines.append(f"    static let {name.removeprefix('SCI_')} = {value}")
lines.append("}")

with open(OUTPUT, "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")

print(f"提取 {len(defs)} 个 SCI_ 常量 → {OUTPUT}")
