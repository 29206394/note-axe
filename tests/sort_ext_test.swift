// 扩展排序离屏单元测试
// 验证：区分大小写、数字自然排序、按列排序、按列去重
// 编译: swiftc -o /tmp/sort_ext_test sort_ext_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift -import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct SortExtTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== 数字自然排序（1,2,10 而非 1,10,2）=====
        editor.text = "item10\nitem2\nitem1\n"
        _ = editor.sortLines(ascending: true)
        check("自然排序", editor.text == "item1\nitem2\nitem10\n")

        // ===== 区分大小写（ASCII 大写在前）=====
        editor.text = "banana\nApple\ncherry\n"
        _ = editor.sortLines(ascending: true, caseInsensitive: false)
        check("区分大小写: Apple 在前", editor.text == "Apple\nbanana\ncherry\n")
        // 忽略大小写：banana 在前（a < b 不分大小写）
        editor.text = "banana\nApple\ncherry\n"
        _ = editor.sortLines(ascending: true, caseInsensitive: true)
        check("忽略大小写: banana 在前", editor.text == "Apple\nbanana\ncherry\n")

        // ===== 按列排序（逗号分隔，第 2 列）=====
        editor.text = "a,30\nb,10\nc,20\n"
        _ = editor.sortLines(ascending: true, basis: 2, column: 2, separator: ",")
        check("按第 2 列升序", editor.text == "b,10\nc,20\na,30\n")

        // ===== 按列降序 =====
        editor.text = "a,30\nb,10\nc,20\n"
        _ = editor.sortLines(ascending: false, basis: 2, column: 2, separator: ",")
        check("按第 2 列降序", editor.text == "a,30\nc,20\nb,10\n")

        // ===== 按列去重（第 1 列相同保留首个）=====
        editor.text = "x,1\ny,2\nx,3\nz,4\n"
        _ = editor.sortLines(ascending: true, removeDuplicates: true, basis: 2, column: 1, separator: ",")
        check("按列去重", editor.text == "x,1\ny,2\nz,4\n")

        // ===== 列号超界 → 整行排序 =====
        editor.text = "b\nc\na\n"
        _ = editor.sortLines(ascending: true, basis: 2, column: 5, separator: ",")
        check("列号超界整行排序", editor.text == "a\nb\nc\n")

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
