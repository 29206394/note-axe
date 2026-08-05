// SortSettingsWindowController 离屏单元测试
// 验证：init 构建 UI（非空白）、排序依据下拉、回调参数
// 编译: swiftc -o /tmp/sortdlg_test sortdlg_test.swift app/Sources/Window/SortSettingsWindowController.swift -framework Cocoa
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct SortDlgTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        let controller = SortSettingsWindowController()
        controller.loadWindow()

        // ===== UI 非空白 =====
        let content = controller.window?.contentView
        check("窗口存在", controller.window != nil)
        check("contentView 有子视图", (content?.subviews.count ?? 0) > 0)
        check("窗口尺寸合理", (controller.window?.frame.height ?? 0) > 200)

        // ===== 排序依据下拉存在 =====
        // 通过 NSWindow 层级找 NSPopUpButton
        func findPopUp(in view: NSView) -> NSPopUpButton? {
            if let pop = view as? NSPopUpButton { return pop }
            for sub in view.subviews {
                if let found = findPopUp(in: sub) { return found }
            }
            return nil
        }
        let pop = findPopUp(in: content ?? NSView())
        check("排序依据下拉存在", pop != nil)
        check("下拉 3 项", pop?.itemTitles == ["整行", "首字母", "按列"])

        // ===== 回调触发（模拟点排序）=====
        var confirmed = false
        controller.onConfirm = { _, _, _, _, _, _ in confirmed = true }
        controller.perform(NSSelectorFromString("okClicked:"), with: nil)
        check("排序回调触发", confirmed)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
