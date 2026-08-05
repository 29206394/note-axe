// P4-A 编辑增强离屏单元测试
// 验证：括号匹配、行操作（删除/复制/移动）、大小写、EOL 转换
// 编译: swiftc -o /tmp/edit_test edit_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift \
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
struct EditTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== 括号匹配 =====
        editor.text = "func foo() {\n    return (1 + 2);\n}\n"
        // { 在位置 11，} 在位置 33（用 BRACEMATCH 直接验证，不依赖光标）
        let bracePos = 11
        let m1 = Int(editor.view.message(UInt32(SCI.BRACEMATCH), wParam: UInt(bracePos), lParam: 0))
        check("{ 匹配到 }", m1 > bracePos)
        // 位置 10 是空格，不应有匹配
        let m2 = Int(editor.view.message(UInt32(SCI.BRACEMATCH), wParam: 10, lParam: 0))
        check("空格处无匹配", m2 < 0)
        // 未闭合括号
        editor.text = "func x() { return 1;"
        let m3 = Int(editor.view.message(UInt32(SCI.BRACEMATCH), wParam: 9, lParam: 0))
        check("未闭合 { 无匹配", m3 < 0)

        // ===== 行操作 =====
        editor.text = "line1\nline2\nline3\nline4\n"
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 6, lParam: 6) // line2 开头
        editor.deleteLine()
        check("删除行: line2 消失", editor.text.contains("line1\nline3\n"))
        check("删除行: 4→3 行", editor.lineCount == 4)

        editor.text = "a\nb\nc\n"
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 2, lParam: 2) // b 行
        editor.duplicateLine()
        check("复制行: b 变两个", editor.text.contains("a\nb\nb\nc\n"))

        editor.text = "a\nb\nc\n"
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 2, lParam: 2) // b 行
        editor.moveLine(-1)
        check("上移行: b 到 a 前", editor.text == "b\na\nc\n")
        editor.text = "a\nb\nc\n"
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 2, lParam: 2) // b 行
        editor.moveLine(1)
        check("下移行: b 到 c 后", editor.text == "a\nc\nb\n")

        // ===== 大小写 =====
        editor.text = "Hello World\n"
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 0, lParam: 11) // 全选 "Hello World"
        editor.uppercase()
        check("转大写", editor.text == "HELLO WORLD\n")
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 0, lParam: 11)
        editor.lowercase()
        check("转小写", editor.text == "hello world\n")

        // ===== EOL 转换 =====
        editor.text = "a\nb\nc\n"
        editor.convertEOL(to: 0) // CRLF
        let eol0 = Int(editor.view.message(UInt32(SCI.GETEOLMODE), wParam: 0, lParam: 0))
        check("EOL 转 CRLF", eol0 == 0)
        editor.convertEOL(to: 2) // LF
        let eol2 = Int(editor.view.message(UInt32(SCI.GETEOLMODE), wParam: 0, lParam: 0))
        check("EOL 转 LF", eol2 == 2)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
