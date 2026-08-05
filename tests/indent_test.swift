// 自动缩进 + 括号配对离屏单元测试
// 验证：autoIndent 复制上一行缩进、括号配对插入、Tab 设置应用
// 编译: swiftc -o /tmp/indent_test indent_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift \
//       app/Sources/Core/ZoomableScintillaView.swift app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift \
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
struct IndentTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== 自动缩进 =====
        editor.text = "    aaa\nbbb\n"
        // 光标移到第 2 行（bbb）开头，模拟回车后 autoIndent
        let line1Start = Int(editor.view.message(UInt32(SCI.POSITIONFROMLINE), wParam: 1, lParam: 0))
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: UInt(line1Start), lParam: line1Start)
        editor.autoIndent()
        check("缩进复制 4 空格", editor.text == "    aaa\n    bbb\n")

        // 首行无缩进 → 不插入
        editor.text = "plain\nnext\n"
        let line1Start2 = Int(editor.view.message(UInt32(SCI.POSITIONFROMLINE), wParam: 1, lParam: 0))
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: UInt(line1Start2), lParam: line1Start2)
        editor.autoIndent()
        check("无缩进行不插入", editor.text == "plain\nnext\n")

        // 第 0 行 autoIndent 安全（无上一行）
        editor.text = "    first\n"
        editor.autoIndent()
        check("首行 autoIndent 安全", editor.text == "    first\n")

        // ===== 括号配对 =====
        // GUI 中用户输入 ( 由 Scintilla 插入，CHARADDED 触发我们补 )
        editor.text = ""
        let obBytes = Array("(".utf8)
        obBytes.withUnsafeBufferPointer { buf in
            _ = editor.view.message(UInt32(SCI.INSERTTEXT), wParam: 0, lParam: Int(bitPattern: buf.baseAddress!))
        }
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 1, lParam: 1) // 光标在 ( 后
        editor.handleCharAdded(40)
        check("输入 ( 自动补 )", editor.text == "()")
        // 光标在中间
        let pos = Int(editor.view.message(UInt32(SCI.GETCURRENTPOS), wParam: 0, lParam: 0))
        check("光标在括号中间", pos == 1)

        editor.text = ""
        let sbBytes = Array("[".utf8)
        sbBytes.withUnsafeBufferPointer { buf in
            _ = editor.view.message(UInt32(SCI.INSERTTEXT), wParam: 0, lParam: Int(bitPattern: buf.baseAddress!))
        }
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 1, lParam: 1)
        editor.handleCharAdded(91)
        check("输入 [ 自动补 ]", editor.text == "[]")

        // 普通字符不配对
        editor.text = "a"
        editor.handleCharAdded(97) // 'a'
        check("字母不触发配对", editor.text == "a")

        // ===== Tab 设置 =====
        editor.applyIndentSettings()
        let tabW = Int(editor.view.message(UInt32(SCI.GETTABWIDTH), wParam: 0, lParam: 0))
        check("Tab 宽度生效", tabW >= 2)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
