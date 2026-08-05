// TabBarView 溢出滚动离屏单元测试
// 验证：溢出检测、滚动钳制、箭头滚动、新标签位置（tabFrames 偏移）
// 编译: swiftc -o /tmp/tabbar_overflow_test tabbar_overflow_test.swift app/Sources/UI/TabBarView.swift app/Sources/Core/ThemeManager.swift
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct TabBarOverflowTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        // 窄标签栏（350pt，模拟溢出）
        let tabBar = TabBarView(frame: NSRect(x: 0, y: 0, width: 350, height: 30))

        // 造 10 个长标题标签（必然溢出）
        var items: [TabItemInfo] = []
        for i in 1...10 {
            items.append(TabItemInfo(id: i, title: "very-long-filename-\(i).swift", isModified: i == 2, isActive: i == 1))
        }
        tabBar.setItems(items)

        // 1. 溢出检测
        check("10 标签在 350pt 溢出", tabBar.isOverflowing)

        // 2. 初始 offset 为 0
        let frames0 = tabBar.tabFrames()
        check("初始首标签 x=4", frames0[0].minX == 4)

        // 3. 右箭头滚动一步 → offset 增加 → 首标签左移
        tabBar.scrollByStep(1)
        let frames1 = tabBar.tabFrames()
        check("滚动后首标签左移", frames1[0].minX < frames0[0].minX)

        // 4. 左箭头滚动 → 回到 0
        tabBar.scrollByStep(-1)
        let frames2 = tabBar.tabFrames()
        check("回滚后首标签 x=4", frames2[0].minX == 4)

        // 5. 连续右滚到底 → clamp 不越界
        for _ in 0...50 { tabBar.scrollByStep(1) }
        let framesEnd = tabBar.tabFrames()
        // 末标签（+按钮）右缘不应超出可视区太多（允许箭头区 44pt 遮挡）
        check("滚到底末元素被遮挡(右移)", framesEnd[10].maxX > 350 || framesEnd[10].minX > 0)

        // 6. 不溢出时不显示箭头（窄内容）
        let small = TabBarView(frame: NSRect(x: 0, y: 0, width: 350, height: 30))
        small.setItems([TabItemInfo(id: 1, title: "a.swift", isModified: false, isActive: true)])
        check("1 标签不溢出", !small.isOverflowing)

        // 7. 空标签
        small.setItems([])
        check("空标签不溢出", !small.isOverflowing)

        // 8. setItems 后 clamp（曾滚到很远 → 新数据少时回 0）
        tabBar.scrollByStep(1) // 先滚一步
        tabBar.setItems([TabItemInfo(id: 99, title: "only.swift", isModified: false, isActive: true)])
        check("数据变少后 clamp 回 0", tabBar.tabFrames()[0].minX == 4)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
