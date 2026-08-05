// TabBarView 交互逻辑单元测试（离屏，无 UI）
// 验证：标签布局、命中测试、× 区域判定、回调触发
// 编译: swiftc -o /tmp/tabbar_test tabbar_test.swift app/Sources/UI/TabBarView.swift
import Cocoa

// 建一个无窗口的测试环境
let app = NSApplication.shared

final class Harness: NSObject {
    let tabBar = TabBarView(frame: NSRect(x: 0, y: 0, width: 600, height: 30))
    var selectedID: Int?
    var closedID: Int?
    var newTabFired = false
    var reorderFrom: Int?
    var reorderTo: Int?

    override init() {
        super.init()
        tabBar.onSelect = { [weak self] id in self?.selectedID = id }
        tabBar.onClose = { [weak self] id in self?.closedID = id }
        tabBar.onNewTab = { [weak self] in self?.newTabFired = true }
        tabBar.onReorder = { [weak self] f, t in self?.reorderFrom = f; self?.reorderTo = t }
    }

    func setup(titles: [(String, Bool)], active: Int) {
        var items: [TabItemInfo] = []
        for (i, (t, m)) in titles.enumerated() {
            items.append(TabItemInfo(id: i + 1, title: t, isModified: m, isActive: i == active))
        }
        tabBar.setItems(items)
    }
}

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct TabBarTestMain {
    static func main() {
        let h = Harness()
        h.setup(titles: [("file1.py", false), ("file2.txt", true), ("new 1", false)], active: 0)

        // 1. 布局：3 标签 + 1 新建按钮
        check("3 标签渲染", h.tabBar.items.count == 3)

        // 2. 命中测试（通过 mouseDown 模拟）
        // 第一个标签中心点（x≈30 应在第一个标签内）
        h.tabBar.mouseDown(with: NSEvent.mouseEvent(with: .leftMouseDown, location: NSPoint(x: 30, y: 15),
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 1, clickCount: 1, pressure: 1)!)
        check("点击第1标签(已激活)不触发 select", h.selectedID == nil)

        // 点第二个标签（激活它是第一个，id=1；第二个 id=2, 中心 x≈30+宽度）
        // 先拿第二个标签的 frame
        let frames2 = h.tabBar.tabFrames()
        let f2 = frames2[1]
        let p2 = NSPoint(x: f2.midX, y: 15)
        h.tabBar.mouseDown(with: NSEvent.mouseEvent(with: .leftMouseDown, location: p2,
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 2, clickCount: 1, pressure: 1)!)
        check("点击第2标签触发 select id=2", h.selectedID == 2)

        // 3. × 关闭：点第二个标签的 × 区域
        let closeF = h.tabBar.closeButtonFrame(in: f2)
        h.tabBar.mouseDown(with: NSEvent.mouseEvent(with: .leftMouseDown, location: NSPoint(x: closeF.midX, y: closeF.midY),
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 3, clickCount: 1, pressure: 1)!)
        check("点×触发 close id=2", h.closedID == 2)

        // 4. + 按钮
        let plusF = frames2[3] // 第4个 frame 是 + 按钮
        h.tabBar.mouseDown(with: NSEvent.mouseEvent(with: .leftMouseDown, location: NSPoint(x: plusF.midX, y: plusF.midY),
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 4, clickCount: 1, pressure: 1)!)
        check("点+触发 onNewTab", h.newTabFired)

        // 5. 拖拽排序（mouseDragged 模拟）
        h.reorderFrom = nil; h.reorderTo = nil
        // 从标签1按下并拖到标签3位置
        h.tabBar.mouseDown(with: NSEvent.mouseEvent(with: .leftMouseDown, location: NSPoint(x: 30, y: 15),
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 5, clickCount: 1, pressure: 1)!)
        let frames5 = h.tabBar.tabFrames()
        let f3 = frames5[2] // 标签3
        h.tabBar.mouseDragged(with: NSEvent.mouseEvent(with: .leftMouseDragged, location: NSPoint(x: f3.midX, y: 15),
            modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 6, clickCount: 1, pressure: 1)!)
        check("拖拽到标签3触发 reorder(0→2)", h.reorderFrom == 0 && h.reorderTo == 2)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
