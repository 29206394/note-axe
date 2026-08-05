// 行排序离屏单元测试
// 验证：升序/降序/去重、选区排序
// 编译: swiftc -o /tmp/sort_test sort_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift -import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa -framework QuartzCore
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct SortTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== 升序 =====
        editor.text = "banana\napple\ncherry\n"
        _ = editor.sortLines(ascending: true)
        check("升序", editor.text == "apple\nbanana\ncherry\n")

        // ===== 降序 =====
        editor.text = "banana\napple\ncherry\n"
        _ = editor.sortLines(ascending: false)
        check("降序", editor.text == "cherry\nbanana\napple\n")

        // ===== 去重 =====
        editor.text = "b\na\nb\nc\na\n"
        _ = editor.sortLines(ascending: true, removeDuplicates: true)
        check("升序去重", editor.text == "a\nb\nc\n")

        // ===== 选区排序 =====
        editor.text = "keep\nc\nb\na\nkeep2\n"
        // 选中第 2-4 行（c\nb\na）
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 6, lParam: 12)
        _ = editor.sortLines(ascending: true)
        check("选区升序", editor.text == "keep\na\nb\nc\nkeep2\n")

        // ===== 已排序不修改 =====
        editor.text = "a\nb\nc\n"
        let changed = editor.sortLines(ascending: true)
        check("已排序无变化", changed == false && editor.text == "a\nb\nc\n")

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
