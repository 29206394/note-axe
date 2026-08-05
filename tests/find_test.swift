// P4-B 查找升级离屏单元测试
// 验证：大小写/全字/正则 flags、标记所有匹配（indicator）
// 编译: swiftc -o /tmp/find_test find_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift \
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
struct FindTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // ===== 大小写 =====
        editor.text = "Foo foo FOO foo\n"
        // 默认（忽略大小写）→ 4 个
        let all = editor.selectAllMatches("foo")
        check("忽略大小写 4 个", all == 4)
        // MATCHCASE=4 → 2 个
        let cs = editor.selectAllMatches("foo", flags: 4)
        check("区分大小写 2 个", cs == 2)

        // ===== 全字 =====
        editor.text = "cat category cat concat\n"
        // 默认 → 4（子串也算）
        let all2 = editor.selectAllMatches("cat")
        check("子串匹配 4 个", all2 == 4)
        // WHOLEWORD=2 → 2（cat 独立词）
        let ww = editor.selectAllMatches("cat", flags: 2)
        check("全字匹配 2 个", ww == 2)

        // ===== 正则 =====
        editor.text = "abc123 def456 abc789\n"
        // REGEXP=0x200000 + 正则模式
        let re = editor.selectAllMatches("abc\\d+", flags: 0x00200000)
        check("正则 abc\\d+ 匹配 2 个", re == 2)

        // ===== findNext 带 flags =====
        editor.text = "test TEST test\n"
        // 大小写敏感从头找 "TEST"
        let r = editor.findNext("TEST", fromBytePos: 0, flags: 4)
        check("findNext 大小写敏感命中", r != nil && r!.location == 5)
        let r2 = editor.findNext("test", fromBytePos: 0, flags: 4)
        check("findNext 敏感匹配小写", r2 != nil && r2!.location == 0)

        // ===== 标记所有匹配 =====
        editor.text = "apple banana apple cherry apple\n"
        let marked = editor.markAllMatches("apple")
        check("标记 3 个", marked == 3)
        // 用 INDICATORVALUEAT 验证位置 0 的 indicator
        _ = editor.view.message(UInt32(SCI.SETINDICATORCURRENT), wParam: 0, lParam: 0)
        let v = Int(editor.view.message(UInt32(SCI.INDICATORVALUEAT), wParam: UInt(0), lParam: 0))
        check("位置0有 indicator", v == 1)
        editor.clearMarkedMatches()
        let v2 = Int(editor.view.message(UInt32(SCI.INDICATORVALUEAT), wParam: UInt(0), lParam: 0))
        check("清除后位置0 indicator 为 0", v2 == 0)

        // 空串安全
        let empty = editor.markAllMatches("")
        check("空串标记返回 0", empty == 0)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
