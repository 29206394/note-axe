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
    var isPinned: Bool = false
}

/// 标签右键菜单动作
enum TabContextAction {
    case togglePin
    case close
    case closeOthers
    case closeLeft
    case copyPath
}

/// 自绘标签栏
final class TabBarView: NSView {

    // MARK: - 回调

    var onSelect: ((Int) -> Void)?          // 点击标签（id）
    var onClose: ((Int) -> Void)?           // 关闭标签（×/中键）
    var onNewTab: (() -> Void)?             // 点 + 新建
    var onReorder: ((Int, Int) -> Void)?    // 拖拽排序（from, to）
    var onDetachTab: ((Int) -> Void)?       // 拖出窗口（id）→ 独立窗口
    var onTogglePin: ((Int) -> Void)?       // 右键切换固定
    var onContextAction: ((Int, TabContextAction) -> Void)? // 右键菜单动作

    // MARK: - 状态

    private(set) var items: [TabItemInfo] = []
    private var nextID = 0
    private var hoverCloseID: Int?          // 当前 hover 的 ×
    private var dragStartLocation: NSPoint?
    private var dragFromIndex: Int?
    private var draggedOut = false   // 拖出窗口边界标记（mouseUp 判定 detach）
    private var dragTargetIndex: Int?

    // 布局常量
    private let tabHeight: CGFloat = 26
    private let minTabWidth: CGFloat = 60
    private let maxTabWidth: CGFloat = 180
    private let closeButtonSize: CGFloat = 14
    private let padding: CGFloat = 8

    // 溢出滚动
    private var contentOffsetX: CGFloat = 0
    private let scrollStep: CGFloat = 80
    private let arrowWidth: CGFloat = 22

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
        clampScrollOffset()
        needsDisplay = true
    }

    func makeID() -> Int {
        nextID += 1
        return nextID
    }

    // MARK: - 溢出滚动

    /// 内容总宽（所有标签 + 新建按钮，不含滚动偏移）
    private var totalContentWidth: CGFloat {
        var x: CGFloat = 4
        for item in items {
            let titleWidth = (item.title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12)]).width
            let width = max(minTabWidth, min(maxTabWidth, titleWidth + padding * 2 + closeButtonSize + 6))
            x += width + 2
        }
        return x + 26 // + 按钮
    }

    /// 可滚动范围
    private var maxScrollX: CGFloat {
        max(0, totalContentWidth - bounds.width + 8)
    }

    /// 是否溢出（标签超出可视宽度）
    var isOverflowing: Bool {
        maxScrollX > 0
    }

    private func clampScrollOffset() {
        contentOffsetX = min(max(0, contentOffsetX), maxScrollX)
    }

    /// 按步长滚动（direction: -1 左 / 1 右）
    func scrollByStep(_ direction: Int) {
        contentOffsetX += CGFloat(direction) * scrollStep
        clampScrollOffset()
        needsDisplay = true
    }

    /// 滚动使指定标签可见（激活/切换时调用，避免标签藏在可视区外）
    /// 注：tabFrames() 的 x 已含 -contentOffsetX 偏移，修正量需换算回原始坐标
    func ensureTabVisible(index: Int) {
        guard isOverflowing, index >= 0, index < items.count else { return }
        let frames = tabFrames()
        guard index < frames.count else { return }
        let frame = frames[index]
        let visibleWidth = bounds.width
        if frame.minX < 0 {
            // 标签在左侧可视区外 → 增大 offset（frame.minX + offset = 原始 x ≥ 0）
            contentOffsetX = max(0, contentOffsetX + frame.minX)
        } else if frame.maxX > visibleWidth {
            // 标签在右侧可视区外 → 增大 offset 使 maxX 落回可视区
            contentOffsetX = min(maxScrollX, contentOffsetX + (frame.maxX - visibleWidth))
        }
        clampScrollOffset()
        needsDisplay = true
    }

    /// 当前可视滚动条位置比例（0–1，供绘制滚动条）
    private var scrollRatio: CGFloat {
        guard maxScrollX > 0 else { return 0 }
        return contentOffsetX / maxScrollX
    }

    override func scrollWheel(with event: NSEvent) {
        guard isOverflowing else {
            super.scrollWheel(with: event)
            return
        }
        var delta = event.scrollingDeltaX
        if delta == 0 {
            // 纵向滚轮在标签栏里转横向滚动
            delta = event.scrollingDeltaY
        }
        contentOffsetX -= delta
        clampScrollOffset()
        needsDisplay = true
        // 到达边界且还有滚动输入 → 交还滚动（避免事件吞掉）
        if (contentOffsetX <= 0 && delta < 0) || (contentOffsetX >= maxScrollX && delta > 0) {
            super.scrollWheel(with: event)
        }
    }

    /// 左右箭头 frame（溢出时绘制在右侧）
    private func arrowFrames() -> (left: CGRect, right: CGRect)? {
        guard isOverflowing else { return nil }
        let y: CGFloat = 2
        let height = tabHeight
        let right = CGRect(x: bounds.width - arrowWidth, y: y, width: arrowWidth, height: height)
        let left = CGRect(x: bounds.width - arrowWidth * 2, y: y, width: arrowWidth, height: height)
        return (left, right)
    }

    // MARK: - 布局计算

    /// 各标签的 frame（横向排布，应用滚动偏移）
    func tabFrames() -> [CGRect] {
        var x: CGFloat = 4 - contentOffsetX
        var frames: [CGRect] = []
        for item in items {
            let titleWidth = (item.title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 12)]).width
            // pinned 标签无 × 按钮，更窄
            let width = item.isPinned
                ? max(50, min(maxTabWidth, titleWidth + padding * 2 + 6))
                : max(minTabWidth, min(maxTabWidth, titleWidth + padding * 2 + closeButtonSize + 6))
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
            // 标题（pinned 标签标题前加小圆点）
            var textX = frame.minX + padding
            if item.isPinned {
                let dot = NSBezierPath(ovalIn: NSRect(x: textX, y: frame.midY - 3, width: 6, height: 6))
                theme.tabActiveFG.withAlphaComponent(0.8).setFill()
                dot.fill()
                textX += 10
            }
            let attr: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 12),
                .foregroundColor: item.isActive ? theme.tabActiveFG : theme.tabInactiveFG,
            ]
            var title = item.title
            if item.isModified { title += " ●" }
            (title as NSString).draw(at: NSPoint(x: textX, y: frame.midY - 8), withAttributes: attr)

            // × 按钮（pinned 标签不显示）
            if item.isPinned { continue }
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

        // 溢出箭头 + 滚动条
        if let arrows = arrowFrames() {
            drawArrow(in: arrows.left, pointingLeft: true, color: theme.tabInactiveFG)
            drawArrow(in: arrows.right, pointingLeft: false, color: theme.tabInactiveFG)
            // 底部滚动条（表示可视位置）
            let track = NSRect(x: arrows.right.maxX + 2, y: bounds.height - 3, width: bounds.width - arrows.right.maxX - 4, height: 2)
            theme.tabSeparator.withAlphaComponent(0.5).setFill()
            NSBezierPath(roundedRect: track, xRadius: 1, yRadius: 1).fill()
        }
    }

    /// 绘制三角箭头（◀ / ▶）
    private func drawArrow(in frame: CGRect, pointingLeft: Bool, color: NSColor) {
        color.setFill()
        let path = NSBezierPath()
        let cy = frame.midY
        let s: CGFloat = 5
        if pointingLeft {
            path.move(to: NSPoint(x: frame.midX + s, y: cy - s))
            path.line(to: NSPoint(x: frame.midX + s, y: cy + s))
            path.line(to: NSPoint(x: frame.midX - s, y: cy))
        } else {
            path.move(to: NSPoint(x: frame.midX - s, y: cy - s))
            path.line(to: NSPoint(x: frame.midX - s, y: cy + s))
            path.line(to: NSPoint(x: frame.midX + s, y: cy))
        }
        path.close()
        path.fill()
    }

    // MARK: - 鼠标交互

    override func rightMouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let hit = hitTestTab(at: point), hit.index < items.count else { return }
        let id = items[hit.index].id
        let isPinned = items[hit.index].isPinned

        // 弹出标签右键菜单
        let menu = NSMenu()
        let pinItem = NSMenuItem(title: isPinned ? "取消固定" : "固定标签", action: #selector(contextMenuAction(_:)), keyEquivalent: "")
        pinItem.target = self
        pinItem.representedObject = TabContextAction.togglePin
        menu.addItem(pinItem)
        menu.addItem(.separator())
        let closeItem = NSMenuItem(title: "关闭标签", action: #selector(contextMenuAction(_:)), keyEquivalent: "")
        closeItem.target = self
        closeItem.representedObject = TabContextAction.close
        menu.addItem(closeItem)
        let closeOthers = NSMenuItem(title: "关闭其他标签", action: #selector(contextMenuAction(_:)), keyEquivalent: "")
        closeOthers.target = self
        closeOthers.representedObject = TabContextAction.closeOthers
        menu.addItem(closeOthers)
        let closeLeft = NSMenuItem(title: "关闭左侧标签", action: #selector(contextMenuAction(_:)), keyEquivalent: "")
        closeLeft.target = self
        closeLeft.representedObject = TabContextAction.closeLeft
        menu.addItem(closeLeft)
        menu.addItem(.separator())
        let copyPath = NSMenuItem(title: "复制文件路径", action: #selector(contextMenuAction(_:)), keyEquivalent: "")
        copyPath.target = self
        copyPath.representedObject = TabContextAction.copyPath
        menu.addItem(copyPath)

        contextMenuID = id
        menu.popUp(positioning: nil, at: point, in: self)
        contextMenuID = nil
    }

    private var contextMenuID: Int?

    @objc private func contextMenuAction(_ sender: NSMenuItem) {
        guard let action = sender.representedObject as? TabContextAction, let id = contextMenuID else { return }
        onContextAction?(id, action)
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)

        // 溢出箭头：◀ 向左滚动 / ▶ 向右滚动
        if let arrows = arrowFrames() {
            if arrows.left.contains(point) {
                scrollByStep(-1)
                return
            }
            if arrows.right.contains(point) {
                scrollByStep(1)
                return
            }
        }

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

        // 拖出窗口边界 → 标记拖出（不立即 detach，等 mouseUp 判定）
        if let w = window, !w.frame.contains(event.locationInWindow) {
            draggedOut = true
            return
        }
        // 回到窗口内 → 取消拖出标记（拖回合并）
        draggedOut = false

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
        // 拖出判定：标记拖出且松开时仍在窗口外 → 触发独立窗口
        if draggedOut, let from = dragFromIndex, from < items.count {
            onDetachTab?(from)
        }
        draggedOut = false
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
