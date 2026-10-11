#!/bin/bash
# CI 纯逻辑测试（Linux runner：无 Cocoa/Scintilla 依赖的 Foundation 套件）
# 用法: bash scripts/ci_pure_tests.sh（CI 中调用，仓库根执行）
set -e
cd "$(dirname "$0")/.."

echo "=== runner platform: $(uname -s) ==="
swift --version || { echo "❌ 无 Swift 工具链"; exit 1; }

PASS=0; FAIL=0
run_test() {
    local name=$1; shift
    echo "--- $name ---"
    rm -f /tmp/$name
    if swiftc -o /tmp/$name "$@" 2>/tmp/compile.log; then
        if /tmp/$name >/tmp/run.log 2>&1 && grep -q "全部通过" /tmp/run.log; then
            echo "✅ $name"; PASS=$((PASS+1))
        else
            echo "❌ $name 运行失败"; tail -5 /tmp/run.log; FAIL=$((FAIL+1))
        fi
    else
        echo "❌ $name 编译失败"; head -8 /tmp/compile.log; FAIL=$((FAIL+1))
    fi
}

run_test diff_test      tests/diff_test.swift      app/Sources/Editor/DiffEngine.swift
run_test outline_test   tests/outline_test.swift   app/Sources/Editor/OutlineParser.swift
run_test gbk_test       tests/gbk_test.swift       app/Sources/Core/NppDocument.swift app/Sources/Core/LanguageManager.swift
run_test filesearch_test tests/filesearch_test.swift app/Sources/Tools/FileSearcher.swift
run_test freplace_test  tests/freplace_test.swift  app/Sources/Tools/FileSearcher.swift
run_test reopen_test    tests/reopen_test.swift
run_test language_test  tests/language_test.swift  app/Sources/Core/LanguageManager.swift app/Sources/Core/SessionStore.swift
run_test detect_test    tests/detect_test.swift    app/Sources/Core/LanguageManager.swift
run_test markdown_test  tests/markdown_test.swift  app/Sources/Editor/MarkdownRenderer.swift app/Sources/Editor/MarkdownAssetInliner.swift

echo ""
echo "回归结果: $PASS 通过 / $FAIL 失败"
[ $FAIL -eq 0 ]
