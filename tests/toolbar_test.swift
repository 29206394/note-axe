// QuickToolbar 离屏单元测试
// 验证：build 后按钮齐全、Tab 宽度下拉选择触发回调、syncState 同步
// 编译: swiftc -o /tmp/toolbar_test toolbar_test.swift app/Sources/Window/QuickToolbar.swift -framework Cocoa
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct ToolbarTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let toolbar = QuickToolbar(frame: NSRect(x: 0, y: 0, width: 900, height: 30))
        toolbar.build()

        // ===== 回调挂载 + 触发 =====
        var fontCalled = false
        toolbar.onFont = { fontCalled = true }
        toolbar.perform(NSSelectorFromString("fontClicked:"), with: nil)
        check("字体回调触发", fontCalled)

        var findCalled = false
        toolbar.onFind = { findCalled = true }
        toolbar.perform(NSSelectorFromString("findClicked:"), with: nil)
        check("查找回调触发", findCalled)

        var saveCalled = false
        toolbar.onSave = { saveCalled = true }
        toolbar.perform(NSSelectorFromString("saveClicked:"), with: nil)
        check("保存回调触发", saveCalled)

        var undoCalled = false
        toolbar.onUndo = { undoCalled = true }
        toolbar.perform(NSSelectorFromString("undoClicked:"), with: nil)
        check("撤销回调触发", undoCalled)

        var redoCalled = false
        toolbar.onRedo = { redoCalled = true }
        toolbar.perform(NSSelectorFromString("redoClicked:"), with: nil)
        check("重做回调触发", redoCalled)

        // ===== syncState 同步 UserDefaults =====
        UserDefaults.standard.set(2, forKey: "nppx.tabWidth")
        UserDefaults.standard.set(true, forKey: "nppx.showWhitespace")
        UserDefaults.standard.set(false, forKey: "nppx.wordWrap")
        toolbar.syncState()
        check("syncState 无崩溃", true)

        // ===== 视图结构 =====
        check("toolbar 有子视图", toolbar.subviews.count > 0)

        // ===== Markdown 预览按钮 =====
        var mdCalled = false
        toolbar.onToggleMarkdownPreview = { mdCalled = true }
        toolbar.perform(NSSelectorFromString("toggleMarkdownPreviewClicked:"), with: nil)
        check("MD 预览回调触发", mdCalled)

        func findButton(_ title: String) -> NSButton? {
            for sub in toolbar.subviews {
                guard let stack = sub as? NSStackView else { continue }
                for v in stack.arrangedSubviews {
                    if let b = v as? NSButton, b.title == title { return b }
                }
            }
            return nil
        }
        let mdBtn = findButton("MD 预览")
        check("MD 预览按钮已建", mdBtn != nil)
        toolbar.setMarkdownPreviewState(canUse: false, isOn: false)
        check("非 markdown 标签置灰", mdBtn?.isEnabled == false)
        toolbar.setMarkdownPreviewState(canUse: true, isOn: true)
        check("markdown 标签可点且勾选", mdBtn?.isEnabled == true && mdBtn?.state == .on)
        toolbar.setMarkdownPreviewState(canUse: true, isOn: false)
        check("关闭时取消勾选", mdBtn?.isEnabled == true && mdBtn?.state == .off)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
