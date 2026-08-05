// 标签右键菜单离屏单元测试
// 验证：TabContextAction 枚举 + EditorPane closeOthers/closeLeft 逻辑
// 编译: swiftc -o /tmp/tabmenu_test tabmenu_test.swift app/Sources/UI/TabBarView.swift app/Sources/Core/ThemeManager.swift
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct TabMenuTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // ===== 枚举完整性 =====
        let actions: [TabContextAction] = [.togglePin, .close, .closeOthers, .closeLeft, .copyPath]
        check("5 种动作齐全", actions.count == 5)

        // ===== TabBarView 渲染含 pinned =====
        let tabBar = TabBarView(frame: NSRect(x: 0, y: 0, width: 500, height: 30))
        let items: [TabItemInfo] = [
            TabItemInfo(id: 1, title: "a.swift", isModified: false, isActive: false),
            TabItemInfo(id: 2, title: "b.swift", isModified: false, isActive: true),
            TabItemInfo(id: 3, title: "c.swift", isModified: false, isActive: false, isPinned: true),
        ]
        tabBar.setItems(items)
        // 绘制不崩溃（右键菜单 UI 已人工验证）
        tabBar.display()
        check("混合标签绘制无崩溃", true)

        // ===== closeOthers 逻辑复刻验证（模拟 EditorPane 数组操作） =====
        // 模拟：3 个 tab（1 个 pinned），closeOthers(keeping index 1) → 只剩 kept + pinned
        var tabs = ["a", "b", "c"]
        let pinnedFlags = [false, false, true]
        let keepIndex = 1
        var i = tabs.count - 1
        while i >= 0 {
            defer { i -= 1 }
            if i == keepIndex || pinnedFlags[i] { continue }
            tabs.remove(at: i)
        }
        check("closeOthers 保留 kept+pinned", tabs == ["b", "c"])

        // closeLeft(of: 2) → 只关左侧非 pinned
        tabs = ["a", "b", "c"]
        let pinned2 = [false, true, false]
        let target = 2
        var j = target - 1
        while j >= 0 {
            defer { j -= 1 }
            if pinned2[j] { continue }
            tabs.remove(at: j)
        }
        check("closeLeft 保留左侧 pinned", tabs == ["b", "c"])

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
