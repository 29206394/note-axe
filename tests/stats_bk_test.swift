// 文本统计 + 书签列表离屏单元测试
// 验证：textStats 字符/单词/行数、bookmarkLines 收集、lineText
// 编译: swiftc -o /tmp/stats_bk_test stats_bk_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift -import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa -framework QuartzCore
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct StatsBkTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== 文本统计 =====
        editor.text = "hello world\nfoo bar baz\nthird line\n"
        let s = editor.textStats()
        check("字符数", s.characters == 35)
        check("不含空白", s.charactersNoSpaces == 28) // 35 - 4空格 - 3换行
        check("单词数", s.words == 7)
        check("行数", s.lines == 4) // 末尾换行 → 4 行

        // 空文档
        editor.text = ""
        let s2 = editor.textStats()
        check("空文档", s2.characters == 0 && s2.words == 0 && s2.lines == 1)

        // ===== 书签列表 =====
        editor.text = "a\nb\nc\nd\ne\n"
        // 第 1、3、5 行加书签（0 基：0、2、4）
        _ = editor.view.message(UInt32(SCI.MARKERADD), wParam: 0, lParam: EditorView.bookmarkMarker)
        _ = editor.view.message(UInt32(SCI.MARKERADD), wParam: 2, lParam: EditorView.bookmarkMarker)
        _ = editor.view.message(UInt32(SCI.MARKERADD), wParam: 4, lParam: EditorView.bookmarkMarker)
        let bks = editor.bookmarkLines()
        check("书签 3 个", bks == [0, 2, 4])
        check("lineText 行 2", editor.lineText(at: 2) == "c")

        // 删除一个书签
        _ = editor.view.message(UInt32(SCI.MARKERDELETE), wParam: 2, lParam: EditorView.bookmarkMarker)
        check("删除后 2 个", editor.bookmarkLines() == [0, 4])

        // 无书签
        editor.text = "x\n"
        check("无书签空列表", editor.bookmarkLines().isEmpty)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
