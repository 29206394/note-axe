// P4-C 书签 + 多光标离屏单元测试
// 验证：书签增删/跳转、选中所有匹配（多光标）、清除附加光标
// 编译: swiftc -o /tmp/bookmark_test bookmark_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift \
//       app/Sources/Core/ZoomableScintillaView.swift \
//       -import-objc-header app/Bridging/NppX-Bridging-Header.h \
//       -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib \
//       build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a \
//       -lc++ -framework Cocoa -framework QuartzCore
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct BookmarkTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        editor.text = "line one\nline two\nline three\nline four\nline five\n"

        // ===== 书签 =====
        // 在第 1、3 行打书签
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 0, lParam: 0) // line 0
        editor.toggleBookmark()
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 22, lParam: 22) // line 2 (22 = "line one\nline two\n".count)
        editor.toggleBookmark()
        let m0 = Int(editor.view.message(UInt32(SCI.MARKERGET), wParam: 0, lParam: 0))
        let m2 = Int(editor.view.message(UInt32(SCI.MARKERGET), wParam: 2, lParam: 0))
        check("第0行有书签", m0 & 1 != 0)
        check("第2行有书签", m2 & 1 != 0)

        // 再 toggle 第 0 行 → 移除
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 0, lParam: 0)
        editor.toggleBookmark()
        let m0b = Int(editor.view.message(UInt32(SCI.MARKERGET), wParam: 0, lParam: 0))
        check("再 toggle 移除书签", m0b & 1 == 0)

        // 跳转：从第 0 行 → 下一个书签（第 2 行）
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 0, lParam: 0)
        editor.gotoNextBookmark()
        check("跳到下一个书签(第2行)", editor.currentLine == 2)
        // 再下一个 → 循环回第 2 行（只有 1 个书签，MARKERNEXT 从 3 起找不到 → wrap 0 起也找不到 → 停在原地）
        editor.gotoNextBookmark()
        check("仅1书签循环不越界", editor.currentLine == 2)

        // ===== 多光标 =====
        editor.text = "foo bar foo baz foo\n"
        let count = editor.selectAllMatches("foo")
        check("选中 3 个匹配", count == 3)
        let selCount = Int(editor.view.message(UInt32(SCI.GETSELECTIONS), wParam: 0, lParam: 0))
        check("3 个光标/选区", selCount == 3)
        // 主选区内容
        let selStart = Int(editor.view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0))
        let selEnd = Int(editor.view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0))
        let selected = String(Array(editor.text)[selStart..<selEnd])
        check("主选区为 foo", selected == "foo")

        // 无匹配
        let zero = editor.selectAllMatches("zzz")
        check("无匹配返回 0", zero == 0)

        // 清除附加选区
        editor.selectAllMatches("foo")
        editor.clearAdditionalSelections()
        let selAfter = Int(editor.view.message(UInt32(SCI.GETSELECTIONS), wParam: 0, lParam: 0))
        check("清除后仅 1 选区", selAfter == 1)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
