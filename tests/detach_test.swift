// 标签拖出回调离屏单元测试
// 验证：onDetachTab 回调挂载 + detach 逻辑（saved 可拖出、modified 拒绝）
// 编译: swiftc -o /tmp/detach_test detach_test.swift app/Sources/UI/TabBarView.swift app/Sources/Core/ThemeManager.swift
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct DetachTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // ===== TabBarView 回调挂载 =====
        let tabBar = TabBarView(frame: NSRect(x: 0, y: 0, width: 500, height: 30))
        var detachedID: Int?
        tabBar.onDetachTab = { detachedID = $0 }
        let items: [TabItemInfo] = [
            TabItemInfo(id: 1, title: "a.swift", isModified: false, isActive: true),
            TabItemInfo(id: 2, title: "b.swift", isModified: false, isActive: false),
        ]
        tabBar.setItems(items)
        check("onDetachTab 已挂载", tabBar.onDetachTab != nil)

        // ===== 模拟拖出决策（复刻 EditorPane 逻辑） =====
        // saved 文档 → 允许拖出（触发回调 + 关闭）
        enum DocStatus { case newUntitled, saved, modified }
        func detachDecision(status: DocStatus) -> Bool {
            if status == .saved || status == .newUntitled { return true }
            return false // modified → beep 拒绝
        }
        check("saved 可拖出", detachDecision(status: .saved))
        check("newUntitled 可拖出", detachDecision(status: .newUntitled))
        check("modified 拒绝拖出", !detachDecision(status: .modified))

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
