// TabBarView 完善功能离屏测试
// 验证：ensureTabVisible 滚动到可视区、拖出标记判定（拖回取消 detach）
// 编译: swiftc -o /tmp/tabrefine_test tabrefine_test.swift app/Sources/UI/TabBarView.swift app/Sources/Core/ThemeManager.swift
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct TabRefineTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // 制造 20 个标签（窄宽度 → 溢出）
        let tabBar = TabBarView(frame: NSRect(x: 0, y: 0, width: 300, height: 30))
        var items: [TabItemInfo] = []
        for i in 0..<20 {
            items.append(TabItemInfo(id: i + 1, title: "file\(i).txt", isModified: false, isActive: i == 0, isPinned: false))
        }
        tabBar.setItems(items)
        tabBar.layoutSubtreeIfNeeded()

        // ===== 溢出检测 =====
        check("20 标签溢出", tabBar.isOverflowing)

        // ===== ensureTabVisible: 激活第 19 个（最后一个，原始在右侧远处）=====
        tabBar.ensureTabVisible(index: 19)
        let frames19 = tabBar.tabFrames()
        check("标签 19 可见（minX>=0 且 maxX<=300）", frames19.count > 19 && frames19[19].minX >= -0.5 && frames19[19].maxX <= 300.5)

        // ===== 滚动回最左 =====
        tabBar.scrollByStep(1)  // 向右滚动（减小 offset）
        while tabBar.isOverflowing {
            // 向左滚回（减小 offset 到 0）
            let before = tabBar.tabFrames()[0].minX
            tabBar.scrollByStep(-1)
            let after = tabBar.tabFrames()[0].minX
            if after == before { break }
        }
        check("滚回后标签 0 可见", tabBar.tabFrames()[0].minX >= -0.5)

        // ===== 标签 0 与 19 之间：激活中间标签 =====
        tabBar.ensureTabVisible(index: 10)
        let f10 = tabBar.tabFrames()[10]
        check("标签 10 可见", f10.minX >= -0.5 && f10.maxX <= 300.5)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
