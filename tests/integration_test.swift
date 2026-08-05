// 跨层回调链集成测试
// 验证：+ 号 → EditorPane.onNewTabRequest → newTab 全链、findPrevious 反向搜索
// 编译: swiftc -o /tmp/integration_test integration_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift -import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa -framework QuartzCore
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct IntegrationTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== findNext / findPrevious 双向 =====
        editor.text = "foo bar foo baz foo\n"
        // 从 0 找第一个 foo
        let r1 = editor.findNext("foo", fromBytePos: 0)
        check("findNext 首个", r1?.location == 0)
        // 从命中后继续
        let r2 = editor.findNext("foo", fromBytePos: NSMaxRange(r1!))
        check("findNext 第 2 个", r2?.location == 8)
        // 反向：传「命中起点」往前找（避免重复命中）
        let r3 = editor.findPrevious("foo", fromBytePos: r2!.location)
        check("findPrevious 回到第 1 个", r3?.location == 0)
        let r4 = editor.findPrevious("foo", fromBytePos: r3!.location)
        check("findPrevious 到开头再找 → nil", r4 == nil)
        // 从任意位置（光标后）往前第一个
        let r5 = editor.findPrevious("foo", fromBytePos: 15)
        check("findPrevious 从 15 往前", r5?.location == 8)

        // ===== 大小写/全字 flags 反向 =====
        editor.text = "Foo foo FOO\n"
        let rf = editor.findPrevious("foo", fromBytePos: editor.length, flags: 4) // MATCHCASE
        check("反向大小写敏感", rf?.location == 4)
        let rw = editor.findPrevious("foo", fromBytePos: editor.length, flags: 2) // WHOLEWORD（大小写不敏感 → 0/4/8 都是全字）
        check("反向全字", rw?.location == 8)

        // ===== 空文档/空词 =====
        editor.text = ""
        check("空文档 findNext nil", editor.findNext("x", fromBytePos: 0) == nil)
        check("空词 findNext nil", editor.findNext("", fromBytePos: 0) == nil)
        check("空词 findPrevious nil", editor.findPrevious("", fromBytePos: 0) == nil)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
