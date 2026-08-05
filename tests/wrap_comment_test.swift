// 自动换行 + 注释切换离屏单元测试
// 验证：wrap mode 切换、注释前缀映射、toggleComment 注释/取消
// 编译: swiftc -o /tmp/wrap_comment_test wrap_comment_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift app/Sources/Core/LanguageManager.swift -import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa -framework QuartzCore
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct WrapCommentTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== 自动换行 =====
        editor.setWordWrap(true)
        let w = Int(editor.view.message(UInt32(SCI.GETWRAPMODE), wParam: 0, lParam: 0))
        check("换行开启", w == 1)
        editor.setWordWrap(false)
        let w2 = Int(editor.view.message(UInt32(SCI.GETWRAPMODE), wParam: 0, lParam: 0))
        check("换行关闭", w2 == 0)

        // ===== 注释前缀映射 =====
        check("cpp → //", LanguageManager.lineCommentPrefix(forLexer: "cpp") == "//")
        check("python → #", LanguageManager.lineCommentPrefix(forLexer: "python") == "#")
        check("sql → --", LanguageManager.lineCommentPrefix(forLexer: "sql") == "--")
        check("html 无行注释", LanguageManager.lineCommentPrefix(forLexer: "hypertext") == nil)
        check("未知语言 nil", LanguageManager.lineCommentPrefix(forLexer: "zzz") == nil)

        // ===== 注释切换 =====
        // 无选区 → 只注释当前行（光标所在行）
        editor.text = "func a() {\n    return 1\n}\n"
        editor.toggleComment(prefix: "//")
        check("无选区注释当前行", editor.text == "//func a() {\n    return 1\n}\n")
        // 再切取消（光标仍在第 1 行）
        editor.toggleComment(prefix: "//")
        check("取消注释", editor.text == "func a() {\n    return 1\n}\n")

        // 全选 3 行 → 全部注释
        editor.text = "func a() {\n    return 1\n}\n"
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 0, lParam: 26)
        editor.toggleComment(prefix: "//")
        check("全选多行注释", editor.text == "//func a() {\n//    return 1\n//}\n")

        // 选区注释（第 2 行）
        editor.text = "keep\ncode here\nkeep2\n"
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 5, lParam: 14)
        editor.toggleComment(prefix: "#")
        check("选区注释", editor.text == "keep\n#code here\nkeep2\n")

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
