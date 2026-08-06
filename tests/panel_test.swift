// 搜索面板布局离屏单元测试
// 验证：searchBox/fileSearchPanel 高度约束 required + 压缩阻力，防止 NSStackView 拉伸
// 编译: swiftc -o /tmp/panel_test panel_test.swift
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct PanelTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // 复刻 MainWindowController 的约束配置
        let searchBox = NSBox()
        let fileSearchPanel = NSScrollView()
        searchBox.translatesAutoresizingMaskIntoConstraints = false
        fileSearchPanel.translatesAutoresizingMaskIntoConstraints = false

        // searchBox 固定 44 required
        let sbH = searchBox.heightAnchor.constraint(equalToConstant: 44)
        sbH.priority = .required
        sbH.isActive = true
        searchBox.setContentCompressionResistancePriority(.required, for: .vertical)
        check("searchBox 高度约束 required", sbH.priority == .required)
        check("searchBox 压缩阻力 required", searchBox.contentCompressionResistancePriority(for: .vertical) == .required)

        // fileSearchPanel 固定 160 required
        let ph = fileSearchPanel.heightAnchor.constraint(equalToConstant: 160)
        ph.priority = .required
        ph.isActive = true
        fileSearchPanel.setContentCompressionResistancePriority(.required, for: .vertical)
        check("fileSearchPanel 高度约束 required", ph.priority == .required)
        check("fileSearchPanel 压缩阻力 required", fileSearchPanel.contentCompressionResistancePriority(for: .vertical) == .required)

        // 完整 vStack 布局验证：窗口 800 高，约束是否可满足
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 1000, height: 800))
        let outerSplitView = NSSplitView()
        let statusBar = NSStackView()
        let inWindowMenuBar = NSView()
        outerSplitView.translatesAutoresizingMaskIntoConstraints = false
        statusBar.translatesAutoresizingMaskIntoConstraints = false
        inWindowMenuBar.translatesAutoresizingMaskIntoConstraints = false
        inWindowMenuBar.heightAnchor.constraint(equalToConstant: 26).isActive = true
        statusBar.heightAnchor.constraint(equalToConstant: 30).isActive = true
        outerSplitView.heightAnchor.constraint(greaterThanOrEqualToConstant: 200).isActive = true

        let vStack = NSStackView(views: [inWindowMenuBar, searchBox, fileSearchPanel, outerSplitView, statusBar])
        vStack.orientation = .vertical
        vStack.spacing = 0
        vStack.distribution = .fill
        vStack.detachesHiddenViews = true
        vStack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(vStack)
        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: container.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        container.layoutSubtreeIfNeeded()

        // 布局后验证高度
        let sbFrame = searchBox.frame
        let pfFrame = fileSearchPanel.frame
        let osFrame = outerSplitView.frame
        check("searchBox 布局高 ≈44", abs(sbFrame.height - 44) < 1)
        check("fileSearchPanel 布局高 ≈160", abs(pfFrame.height - 160) < 1)
        check("outerSplitView 未被压扁", osFrame.height >= 200)

        print("布局: menu=\(inWindowMenuBar.frame.height) search=\(sbFrame.height) panel=\(pfFrame.height) split=\(osFrame.height) status=\(statusBar.frame.height)")

        // 隐藏 searchBox 后 panel 保持 160
        searchBox.isHidden = true
        container.layoutSubtreeIfNeeded()
        check("隐藏 searchBox 后 panel 仍 160", abs(fileSearchPanel.frame.height - 160) < 1)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
