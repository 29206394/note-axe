// 标签固定（pin）离屏单元测试
// 验证：TabItemInfo.isPinned 传递、pinned 标签宽度（无 ×）、帧计算
// 编译: swiftc -o /tmp/pin_test pin_test.swift app/Sources/UI/TabBarView.swift app/Sources/Core/ThemeManager.swift
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct PinTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app
        let tabBar = TabBarView(frame: NSRect(x: 0, y: 0, width: 500, height: 30))

        // 1. pinned 标签更窄（无 × 按钮）
        let items: [TabItemInfo] = [
            TabItemInfo(id: 1, title: "normal-file.swift", isModified: false, isActive: true),
            TabItemInfo(id: 2, title: "pinned-file.swift", isModified: false, isActive: false, isPinned: true),
        ]
        tabBar.setItems(items)
        let frames = tabBar.tabFrames()
        check("pinned 标签更窄", frames[1].width < frames[0].width)

        // 2. pinned 标签 closeButtonFrame 仍在但 UI 层跳过（宽度计算已体现）
        let closeFrame = tabBar.closeButtonFrame(in: frames[1])
        check("close 按钮 frame 存在（绘制层跳过）", closeFrame.width > 0)

        // 3. 全部非 pinned → 宽度一致（用相同字符保证字形宽度一致）
        let items2: [TabItemInfo] = [
            TabItemInfo(id: 1, title: "aaa.swift", isModified: false, isActive: true),
            TabItemInfo(id: 2, title: "aaa.swift", isModified: false, isActive: false),
        ]
        tabBar.setItems(items2)
        let frames2 = tabBar.tabFrames()
        check("同标题非 pinned 宽度一致", frames2[0].width == frames2[1].width)

        // 4. isPinned 默认 false
        let plain = TabItemInfo(id: 9, title: "x", isModified: false, isActive: false)
        check("默认未固定", plain.isPinned == false)

        // 5. 标题绘制路径：pinned 无 × 不会崩溃（draw 全量跑一遍）
        tabBar.setItems(items)
        tabBar.display()
        check("pinned 标签绘制无崩溃", true)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
