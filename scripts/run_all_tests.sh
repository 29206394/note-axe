#!/bin/bash
# note-axe 全量回归测试（40 套件）
# 用法: bash scripts/run_all_tests.sh（在仓库根目录执行，需先 ./build_app.sh Release 生成静态库）
cd "$(dirname "$0")/.." || exit 1

SRC="app/Sources"
T="tests"
BRIDGE="-import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa -framework QuartzCore"
EDITOR="$SRC/Editor/EditorView.swift $SRC/Core/ScintillaConstants.swift $SRC/Core/ThemeManager.swift $SRC/Core/ZoomableScintillaView.swift $SRC/Core/FontManager.swift $SRC/Core/AutoCompleteManager.swift"

PASS=0; FAIL=0; FAILED_LIST=()

run() {
    local name=$1; shift
    rm -f /tmp/${name}
    if swiftc -o /tmp/${name} "$@" 2>/tmp/compile_${name}.log; then
        if /tmp/${name} >/tmp/run_${name}.log 2>&1; then
            if grep -q "全部通过" /tmp/run_${name}.log; then
                echo "✅ ${name}"; PASS=$((PASS+1))
            else
                echo "⚠️  ${name} 无通过标记"; tail -3 /tmp/run_${name}.log
                FAIL=$((FAIL+1)); FAILED_LIST+=($name)
            fi
        else
            echo "❌ ${name} 运行失败"; tail -5 /tmp/run_${name}.log
            FAIL=$((FAIL+1)); FAILED_LIST+=($name)
        fi
    else
        echo "❌ ${name} 编译失败"; head -5 /tmp/compile_${name}.log
        FAIL=$((FAIL+1)); FAILED_LIST+=($name)
    fi
}

# smoke (C++)
rm -f /tmp/smoke_test
if clang++ -std=c++17 $T/smoke_test.cpp -Iscintilla/include -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/libLexilla.a -lc++ -o /tmp/smoke_test 2>/tmp/compile_smoke.log && /tmp/smoke_test >/tmp/run_smoke.log 2>&1 && grep -q "0 失败" /tmp/run_smoke.log; then
    echo "✅ smoke_test"; PASS=$((PASS+1))
else
    echo "❌ smoke_test"; FAIL=$((FAIL+1)); FAILED_LIST+=(smoke_test)
fi

# TabBar 类
for t in tabbar_test tabbar_overflow_test pin_test tabmenu_test detach_test plus_test; do
    run $t $T/${t}.swift $SRC/UI/TabBarView.swift $SRC/Core/ThemeManager.swift
done

# 纯逻辑类
run window_test $T/window_test.swift
run filesearch_test $T/filesearch_test.swift $SRC/Tools/FileSearcher.swift
run freplace_test $T/freplace_test.swift $SRC/Tools/FileSearcher.swift
run reopen_test $T/reopen_test.swift
run outline_test $T/outline_test.swift $SRC/Editor/OutlineParser.swift
run gbk_test $T/gbk_test.swift $SRC/Core/NppDocument.swift $SRC/Core/LanguageManager.swift
run diff_test $T/diff_test.swift $SRC/Editor/DiffEngine.swift
run panel_test $T/panel_test.swift -framework Cocoa -parse-as-library

# 会话 / 崩溃恢复 / 语言 / 内容识别（此前只在 tests/ 未进脚本）
run session_test $T/session_test.swift $SRC/Core/SessionStore.swift
run crash_test $T/crash_test.swift $SRC/Core/CrashSnapshot.swift
run language_test $T/language_test.swift $SRC/Core/LanguageManager.swift $SRC/Core/SessionStore.swift
run detect_test $T/detect_test.swift $SRC/Core/LanguageManager.swift
run tabrefine_test $T/tabrefine_test.swift $SRC/UI/TabBarView.swift $SRC/Core/ThemeManager.swift -framework Cocoa

# Markdown 预览（渲染 + 本地图片内联 + 真实 WKWebView 离屏 smoke）
run markdown_test $T/markdown_test.swift $SRC/Editor/MarkdownRenderer.swift $SRC/Editor/MarkdownAssetInliner.swift
run preview_smoke $T/preview_smoke.swift $SRC/Editor/MarkdownRenderer.swift $SRC/Editor/MarkdownAssetInliner.swift -framework Cocoa -framework WebKit

# 编辑核心类（Scintilla）
for t in edit_test bookmark_test find_test indent_test ws_test sort_test column_test wrap_comment_test stats_bk_test integration_test sort_ext_test font_theme_test; do
    run $t $T/${t}.swift $EDITOR $SRC/Core/LanguageManager.swift $BRIDGE
done

# 特殊
run autoc_test $T/autoc_test.swift $EDITOR $BRIDGE
run font_test $T/font_test.swift $SRC/Core/FontManager.swift $BRIDGE
run theme_test $T/theme_test.swift $SRC/Core/ThemeManager.swift -framework Cocoa
run toolbar_test $T/toolbar_test.swift $SRC/Window/QuickToolbar.swift -framework Cocoa
run sortdlg_test $T/sortdlg_test.swift $SRC/Window/SortSettingsWindowController.swift -framework Cocoa
run dedupe_test $T/dedupe_test.swift $SRC/Editor/EditorPane.swift $SRC/UI/TabBarView.swift $SRC/Core/NppDocument.swift $SRC/Core/LanguageManager.swift $SRC/Editor/EditorTabViewController.swift $EDITOR $SRC/Core/FileWatcher.swift $SRC/Editor/OutlineParser.swift $SRC/Core/MacroManager.swift $SRC/Editor/MarkdownRenderer.swift $SRC/Editor/MarkdownAssetInliner.swift $SRC/Editor/MarkdownPreviewView.swift $BRIDGE -framework WebKit

echo ""
echo "=========================================="
echo "回归结果: $PASS 通过 / $FAIL 失败 / 共 $((PASS+FAIL))"
if [ $FAIL -gt 0 ]; then echo "失败列表: ${FAILED_LIST[@]}"; exit 1; fi
echo "全部通过 🎉"
