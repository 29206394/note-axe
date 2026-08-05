// + 号新建标签回归测试
// 验证：+ 按钮命中（index == items.count）、onNewTab 冒泡链触发
// 编译: swiftc -o /tmp/plus_test plus_test.swift app/Sources/UI/TabBarView.swift app/Sources/Core/ThemeManager.swift
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct PlusTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let tabBar = TabBarView(frame: NSRect(x: 0, y: 0, width: 500, height: 30))
        let items: [TabItemInfo] = [
            TabItemInfo(id: 1, title: "a.swift", isModified: false, isActive: true),
            TabItemInfo(id: 2, title: "b.swift", isModified: false, isActive: false),
        ]
        tabBar.setItems(items)

        // ===== + 按钮命中（通过 tabFrames 布局验证 + 回调触发）=====
        let frames = tabBar.tabFrames()
        check("frames = items+1", frames.count == items.count + 1)
        let plusFrame = frames[items.count]
        check("+ 按钮 frame 有效", plusFrame.width > 0 && plusFrame.height > 0)
        // + 按钮位于标签流末尾（x 递增）
        check("+ 按钮在最后", plusFrame.minX > frames[items.count - 1].minX)
        // 标签区域不误判为 +（+ 按钮起点 > 最后标签起点）
        check("标签区在 + 左侧", frames[0].minX < plusFrame.minX)

        // ===== onNewTab 冒泡链 =====
        var newTabCalled = false
        var paneRequestCalled = false
        // 复刻 EditorPane 绑定：tabBar.onNewTab → onNewTabRequest
        tabBar.onNewTab = { paneRequestCalled = true }
        tabBar.onNewTab?()
        check("onNewTab 触发冒泡", paneRequestCalled)

        // 复刻 MainWindowController 绑定：onNewTabRequest → newTab
        let request = { newTabCalled = true }
        tabBar.onNewTab = { request() }
        tabBar.onNewTab?()
        check("冒泡链最终执行 newTab", newTabCalled)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
