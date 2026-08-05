// 空白显示 + 行尾修剪离屏单元测试
// 验证：trimTrailingWhitespace 各行修剪/末尾换行保留、setWhitespaceVisible 生效
// 编译: swiftc -o /tmp/ws_test ws_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift -import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa -framework QuartzCore
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct WsTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== 行尾修剪 =====
        editor.text = "abc   \nline2\t\n  keep  \nlast\n"
        let trimmed = editor.trimTrailingWhitespace()
        check("修剪发生", trimmed == true)
        check("第 1 行修剪", editor.text == "abc\nline2\n  keep\nlast\n")
        // 注意 "  keep  " 前导空格保留、行尾修剪

        // 末尾换行保留
        editor.text = "x  \ny\t\n"
        editor.trimTrailingWhitespace()
        check("末尾换行保留", editor.text == "x\ny\n")

        // 无行尾空白 → 不修改
        editor.text = "clean\nlines\n"
        let changed = editor.trimTrailingWhitespace()
        check("无空白不修改", changed == false && editor.text == "clean\nlines\n")

        // CRLF 保留
        editor.text = "a  \r\nb\t\r\n"
        editor.trimTrailingWhitespace()
        check("CRLF 保留", editor.text == "a\r\nb\r\n")

        // ===== 空白显示 =====
        editor.setWhitespaceVisible(true)
        let ws = Int(editor.view.message(UInt32(SCI.GETVIEWWS), wParam: 0, lParam: 0))
        check("空白显示开启", ws == 1)
        editor.setWhitespaceVisible(false)
        let ws2 = Int(editor.view.message(UInt32(SCI.GETVIEWWS), wParam: 0, lParam: 0))
        check("空白显示关闭", ws2 == 0)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
