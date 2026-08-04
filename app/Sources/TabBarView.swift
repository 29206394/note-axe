//
//  TabBarView.swift
//  自绘标签栏（浏览器式）：紧凑标签卡 + 关闭按钮 + 拖拽排序 + 中键关闭 + 新建
//  替代 NSTabView 的 Preferences 平铺样式
//
import Cocoa

/// 标签数据（由 EditorPane 驱动）
struct TabItemInfo {
    let id: Int
    var title: String
    var isModified: Bool
    var isActive: Bool
}

/// 自绘标签栏
final class TabBarView: NSView {

    // MARK: - 回调

    var onSelect: ((Int) -> Void)?          // 点击标签（id）
    var onClose: ((Int) -> Void)?           // 关闭标签（×/中键）
    var onNewTab: (() -> Void)?             // 点 + 新建
    var onReorder: ((Int, Int) -> Void)?    // 拖拽排序（from, to）

    // MARK: - 状态

    private(set) var items: [TabItemInfo] = []
    private var nextID = 0
    private var hoverCloseID: Int?          // 当前 hover 的 ×
    private var dragStartLocation: NSPoint?
    private var dragFromIndex: Int?
    private var dragTargetIndex: Int?

    // 布局常量
    private let tabHeight: CGFloat = 26
    private let minTabWidth: CGFloat = 60
    private let maxTabWidth: CGFloat = 180
    private let closeButtonSize: CGFloat = 14
    private let padding: CGFloat = 8

    // MARK: - 生命周期

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        // 主题切换广播 → 自动换肤
        NotificationCenter.default.addObserver(
            self, selector: #selector(themeChanged),
            name: ThemeManager.themeChangedNotification, object: nil
        )
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func themeChanged() {
        needsDisplay = true
    }

    /// 当前主题
    private var theme: NppTheme { ThemeManager.shared.current }

    override var intrinsicContentSize: NSSize {
        NSSize(width: NSView.noIntrinsicMetric, height: tabHeight + 6)
    }

    // MARK: - 数据驱动

    /// 设置标签列表（EditorPane 每次状态变化调用）
    func setItems(_ newItems: [TabItemInfo]) {
        items = newItems
        if hoverCloseID != nil { hoverCloseID = nil }
        needsDisplay = true
    }

    func makeID() -> Int {
        nextID += 1
        return nextID
    }

    // MARK: - 布局计算

    /// 各标签的 frame（横向排布）
    func tabFrames() -> [CGRect] {
        var x: CGFloat = 4
        var frames: [CGRect] = []
        for item in items {
            let titleWidth = (item.title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12)]).width
            let width = max(minTabWidth, min(maxTabWidth, titleWidth + padding * 2 + closeButtonSize + 6))
            frames.append(CGRect(x: x, y: 2, width: width, height: tabHeight))
            x += width + 2
        }
        // + 按钮
        frames.append(CGRect(x: x + 2, y: 2, width: 24, height: tabHeight))
        return frames
    }

    func closeButtonFrame(in tabFrame: CGRect) -> CGRect {
        CGRect(x: tabFrame.maxX - closeButtonSize - 6, y: tabFrame.midY - closeButtonSize / 2,
               width: closeButtonSize, height: closeButtonSize)
    }

    /// 定位点击（返回标签索引 + 是否点中 ×）
    private func hitTestTab(at point: NSPoint) -> (index: Int, close: Bool)? {
        let frames = tabFrames()
        for (i, frame) in frames.enumerated() {
            if frame.contains(point) {
                // 最后一个 frame 是 + 按钮
                if i == items.count {
                    return (i, false) // + 按钮用 index == count 表示
                }
                let close = closeButtonFrame(in: frame).contains(point)
                return (i, close)
            }
        }
        return nil
    }

    // MARK: - 绘制

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)

        // 背景
        theme.tabBarBG.setFill()
        dirtyRect.fill()

        // 底部线（激活标签的基准线）
        theme.tabSeparator.setFill()
        NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()

        let frames = tabFrames()
        guard items.count == frames.count - 1 else { return } // -1 是 + 按钮

        for (i, item) in items.enumerated() {
            let frame = frames[i]
            // 激活标签背景
            if item.isActive {
                theme.tabActiveBG.setFill()
                NSBezierPath(roundedRect: NSRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height - 1),
                             xRadius: 4, yRadius: 4).fill()
            }
            // 标题
            let textX = frame.minX + padding
            let attr: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12),
                .foregroundColor: item.isActive ? theme.tabActiveFG : theme.tabInactiveFG,
            ]
            var title = item.title
            if item.isModified { title += " ●" }
            (title as NSString).draw(at: NSPoint(x: textX, y: frame.midY - 8), withAttributes: attr)

            // × 按钮
            let closeFrame = closeButtonFrame(in: frame)
            if hoverCloseID == item.id || item.isActive {
                let color: NSColor = hoverCloseID == item.id ? theme.tabInactiveFG : theme.tabSeparator
                color.setStroke()
                let path = NSBezierPath()
                let s: CGFloat = 5
                let c = NSPoint(x: closeFrame.midX, y: closeFrame.midY)
                path.move(to: NSPoint(x: c.x - s, y: c.y - s))
                path.line(to: NSPoint(x: c.x + s, y: c.y + s))
                path.move(to: NSPoint(x: c.x + s, y: c.y - s))
                path.line(to: NSPoint(x: c.x - s, y: c.y + s))
                path.lineWidth = 1.2
                path.stroke()
            }
        }

        // + 按钮
        let plusFrame = frames[items.count]
        theme.tabInactiveFG.setStroke()
        let path = NSBezierPath()
        let cx = plusFrame.midX, cy = plusFrame.midY
        path.move(to: NSPoint(x: cx - 4, y: cy))
        path.line(to: NSPoint(x: cx + 4, y: cy))
        path.move(to: NSPoint(x: cx, y: cy - 4))
        path.line(to: NSPoint(x: cx, y: cy + 4))
        path.lineWidth = 1.5
        path.stroke()
    }

    // MARK: - 鼠标交互

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let hit = hitTestTab(at: point) else { return }

        // 中键关闭
        if event.buttonNumber == 1 {
            if hit.index < items.count {
                onClose?(items[hit.index].id)
            }
            return
        }

        // + 按钮
        if hit.index == items.count {
            onNewTab?()
            return
        }

        // × 关闭
        if hit.close {
            onClose?(items[hit.index].id)
            return
        }

        // 选中
        if !items[hit.index].isActive {
            onSelect?(items[hit.index].id)
        }
        // 开始拖拽
        dragStartLocation = point
        dragFromIndex = hit.index
        dragTargetIndex = hit.index
    }

    override func mouseDragged(with event: NSEvent) {
        guard let from = dragFromIndex, from < items.count else { return }
        let point = convert(event.locationInWindow, from: nil)
        let frames = tabFrames()
        // 找距离拖拽点最近的标签（稳健：避免中点相等/边界不命中）
        var target = from
        var bestDist = CGFloat.greatestFiniteMagnitude
        for (i, frame) in frames.enumerated() where i < items.count {
            let dist = abs(frame.midX - point.x)
            if dist < bestDist {
                bestDist = dist
                target = i
            }
        }
        if target != dragTargetIndex, target < items.count {
            dragTargetIndex = target
            onReorder?(from, target)
        }
        _ = dragStartLocation
    }

    override func mouseUp(with event: NSEvent) {
        dragFromIndex = nil
        dragTargetIndex = nil
        dragStartLocation = nil
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        var newHover: Int?
        if let hit = hitTestTab(at: point), hit.close, hit.index < items.count {
            newHover = items[hit.index].id
        }
        if newHover != hoverCloseID {
            hoverCloseID = newHover
            needsDisplay = true
        }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        let area = NSTrackingArea(rect: bounds,
                                  options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
    }
}
