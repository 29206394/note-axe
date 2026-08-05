// Tab 去重离屏单元测试
// 验证：findTab/activateTab 逻辑（同 URL 不重复开 tab）
// 编译: swiftc -o /tmp/dedupe_test dedupe_test.swift app/Sources/EditorPane.swift app/Sources/TabBarView.swift app/Sources/ThemeManager.swift app/Sources/NppDocument.swift app/Sources/LanguageManager.swift app/Sources/EditorTabViewController.swift app/Sources/EditorView.swift app/Sources/ScintillaConstants.swift app/Sources/ZoomableScintillaView.swift app/Sources/FontManager.swift app/Sources/AutoCompleteManager.swift app/Sources/FileWatcher.swift app/Sources/OutlineParser.swift -import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct DedupeTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // 临时文件
        let dir = FileManager.default.temporaryDirectory
        let url = dir.appendingPathComponent("dedupe_test_\(UUID().uuidString).txt")
        try! "hello".write(to: url, atomically: true, encoding: .utf8)

        let pane = EditorPane()
        let vc1 = pane.addTab(url: url, titleOverride: nil, onStatusChange: { _ in })
        check("首次打开创建 tab", vc1.document.url == url)

        // ===== findTab =====
        let found = pane.findTab(url: url)
        check("findTab 找到", found === vc1)

        // ===== activateTab（已打开 → 返回 true 不新建）=====
        let activated = pane.activateTab(url: url)
        check("activateTab 命中", activated)
        check("当前 tab 是原 tab", pane.currentTab === vc1)

        // ===== 未打开 URL → activateTab false =====
        let other = dir.appendingPathComponent("dedupe_other_\(UUID().uuidString).txt")
        try! "other".write(to: other, atomically: true, encoding: .utf8)
        check("未打开 URL activateTab false", !pane.activateTab(url: other))

        // ===== 打开第二个 → 两个 tab =====
        let vc2 = pane.addTab(url: other, titleOverride: nil, onStatusChange: { _ in })
        check("不同 URL 各自 tab", vc1 !== vc2)
        check("两 tab 共存", pane.findTab(url: url) === vc1 && pane.findTab(url: other) === vc2)

        // ===== 同 URL 再次 addTab 前先 activate（模拟 newTab 去重路径）=====
        let reactivated = pane.activateTab(url: url)
        check("重复打开 → 激活既有", reactivated && pane.currentTab === vc1)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
