//
//  EditorPane.swift
//  分屏 pane：自绘 TabBar + 内容区（对应 Notepad++ 的视图概念）
//  每个 pane 有自己独立的标签组，可同时查看不同文件
//
import Cocoa

final class EditorPane: NSView {

    // 自绘标签栏 + 内容容器
    let tabBar = TabBarView()
    private let contentView = NSView()

    private var tabs: [EditorTabViewController] = []
    private var activeIndex: Int = -1
    private var nextTabID: Int = 0

    // 状态变化回调（窗口层监听：标题/状态栏刷新）
    var onTabChange: ((EditorPane) -> Void)?
    /// 请求新建标签（+ 按钮点击 → 冒泡到窗口层执行 newTab）
    var onNewTabRequest: (() -> Void)?
    // 标签关闭后回调（用于检查是否全部 pane 为空）
    var onTabsEmptied: ((EditorPane) -> Void)?

    var currentTab: EditorTabViewController? {
        guard activeIndex >= 0, activeIndex < tabs.count else { return nil }
        return tabs[activeIndex]
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setupUI()
        setupTabBarCallbacks()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    private func setupUI() {
        tabBar.translatesAutoresizingMaskIntoConstraints = false
        contentView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tabBar)
        addSubview(contentView)
        NSLayoutConstraint.activate([
            tabBar.topAnchor.constraint(equalTo: topAnchor),
            tabBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            tabBar.heightAnchor.constraint(equalToConstant: 30),
            contentView.topAnchor.constraint(equalTo: tabBar.bottomAnchor),
            contentView.leadingAnchor.constraint(equalTo: leadingAnchor),
            contentView.trailingAnchor.constraint(equalTo: trailingAnchor),
            contentView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    private func setupTabBarCallbacks() {
        tabBar.onSelect = { [weak self] id in
            self?.selectTab(id: id)
        }
        tabBar.onClose = { [weak self] id in
            self?.closeTab(id: id)
        }
        tabBar.onNewTab = { [weak self] in
            // 冒泡到窗口层执行真正的 newTab（含未命名标题/状态栏刷新）
            self?.onNewTabRequest?()
        }
        tabBar.onReorder = { [weak self] from, to in
            self?.reorderTabs(from: from, to: to)
        }
        tabBar.onDetachTab = { [weak self] id in
            guard let self = self, let idx = self.indexOf(id: id), idx < self.tabs.count else { return }
            let url = self.tabs[idx].document.url
            // 从当前 pane 移除（不提示保存——文件本身未变，仅视图移动）
            if self.tabs[idx].document.status == .saved || self.tabs[idx].document.status == .newUntitled {
                self.onTabDetach?(url)
                _ = self.closeTab(at: idx)
            } else {
                NSSound.beep() // 有未保存修改：先保存再拖出
            }
        }
        tabBar.onTogglePin = { [weak self] id in
            self?.togglePin(id: id)
        }
        tabBar.onContextAction = { [weak self] id, action in
            self?.handleContextAction(id: id, action: action)
        }
    }

    /// 处理标签右键菜单动作
    private func handleContextAction(id: Int, action: TabContextAction) {
        guard let idx = indexOf(id: id) else { return }
        switch action {
        case .togglePin:
            togglePin(id: id)
        case .close:
            _ = closeTab(at: idx)
        case .closeOthers:
            closeOthers(keeping: idx)
        case .closeLeft:
            closeLeft(of: idx)
        case .copyPath:
            if let url = tabs[idx].document.url {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.path, forType: .string)
            }
        }
    }

    /// 标签关闭回调（URL 传给窗口层，供「重开已关闭标签」）
    var onTabClosed: ((URL?) -> Void)?
    /// 标签拖出回调（URL 传给窗口层，供「独立窗口」）
    var onTabDetach: ((URL?) -> Void)?

    /// 切换标签固定状态（右键触发）
    private func togglePin(id: Int) {
        guard let idx = indexOf(id: id) else { return }
        tabs[idx].document.isPinned.toggle()
        refreshTabBar()
    }

    /// 关闭除指定索引外的所有标签（保留 pinned 的）
    private func closeOthers(keeping keepIndex: Int) {
        var i = tabs.count - 1
        while i >= 0 {
            defer { i -= 1 }
            if i == keepIndex || tabs[i].document.isPinned { continue }
            _ = closeTab(at: i)
        }
    }

    /// 关闭指定索引左侧所有标签（保留 pinned 的）
    private func closeLeft(of index: Int) {
        var i = index - 1
        while i >= 0 {
            defer { i -= 1 }
            if tabs[i].document.isPinned { continue }
            _ = closeTab(at: i)
        }
    }

    // MARK: - 标签管理

    @discardableResult
    func addTab(url: URL?, titleOverride: String? = nil, onStatusChange: @escaping (String) -> Void, onCaretMove: (() -> Void)? = nil, onZoomChange: (() -> Void)? = nil) -> EditorTabViewController {
        let doc = NppDocument(url: url)
        doc.displayTitleOverride = titleOverride
        let vc = EditorTabViewController(document: doc)
        vc.onStatusChange = { [weak self] _ in
            onStatusChange("")
            self?.refreshTabBar()
        }
        vc.onCaretMove = onCaretMove
        vc.onZoomChange = onZoomChange
        // 新标签插到当前激活标签之后（Notepad++ 行为）；无激活则追加末尾
        let insertIndex = (activeIndex >= 0 && activeIndex < tabs.count) ? activeIndex + 1 : tabs.count
        tabs.insert(vc, at: insertIndex)
        activeIndex = insertIndex
        attachActiveView()
        refreshTabBar()
        return vc
    }

    /// 查找已打开指定 URL 的标签（fileURL 比较）
    func findTab(url: URL) -> EditorTabViewController? {
        tabs.first { $0.document.url?.resolvingSymlinksInPath() == url.resolvingSymlinksInPath() }
    }

    /// 激活指定 URL 的标签（已打开则选中），返回是否找到
    @discardableResult
    func activateTab(url: URL) -> Bool {
        guard let idx = tabs.firstIndex(where: { $0.document.url?.resolvingSymlinksInPath() == url.resolvingSymlinksInPath() }) else {
            return false
        }
        activeIndex = idx
        attachActiveView()
        refreshTabBar()
        tabBar.ensureTabVisible(index: idx)   // 激活标签滚动到可视区
        return true
    }

    /// 切换到指定 id 的标签（id = 索引 + 1，由 refreshTabBar 生成）
    private func selectTab(id: Int) {
        let idx = id - 1
        guard idx >= 0, idx < tabs.count else { return }
        activeIndex = idx
        attachActiveView()
        refreshTabBar()
        tabBar.ensureTabVisible(index: idx)   // 激活标签滚动到可视区
        onTabChange?(self)
    }

    /// 按 id 找索引（id = 索引 + 1）
    private func indexOf(id: Int) -> Int? {
        let idx = id - 1
        return idx >= 0 && idx < tabs.count ? idx : nil
    }

    func closeCurrentTab() -> Bool {
        guard activeIndex >= 0, activeIndex < tabs.count else { return false }
        return closeTab(at: activeIndex)
    }

    /// 激活下一个非固定标签（关闭全部时跳过 pinned 用）
    func activateNextNonPinnedTab() {
        guard !tabs.isEmpty else { return }
        let start = activeIndex
        for offset in 1...tabs.count {
            let idx = (start + offset) % tabs.count
            if !tabs[idx].document.isPinned {
                activeIndex = idx
                attachActiveView()
                refreshTabBar()
                onTabChange?(self)
                return
            }
        }
    }

    /// 关闭指定 id 的标签
    private func closeTab(id: Int) {
        if let idx = indexOf(id: id) {
            _ = closeTab(at: idx)
        }
    }

    private func closeTab(at index: Int) -> Bool {
        let vc = tabs[index]
        // 固定标签：拒绝关闭（右键取消固定后才能关）
        if vc.document.isPinned {
            NSSound.beep()
            return false
        }
        // 未保存则确认
        if vc.editor.isModified {
            let alert = NSAlert()
            alert.messageText = "\(vc.document.displayTitle) 有未保存的修改"
            alert.informativeText = "要保存更改吗？"
            alert.addButton(withTitle: "保存")
            alert.addButton(withTitle: "不保存")
            alert.addButton(withTitle: "取消")
            let resp = alert.runModal()
            if resp == .alertFirstButtonReturn {
                do { try vc.save() }
                catch { return false }
            } else if resp == .alertThirdButtonReturn {
                return false
            }
        }
        tabs.remove(at: index)
        onTabClosed?(vc.document.url)
        if activeIndex >= tabs.count { activeIndex = tabs.count - 1 }
        if tabs.isEmpty {
            activeIndex = -1
            onTabsEmptied?(self)
        } else {
            attachActiveView()
        }
        refreshTabBar()
        onTabChange?(self)
        return true
    }

    /// 拖拽排序
    private func reorderTabs(from: Int, to: Int) {
        guard from >= 0, from < tabs.count, to >= 0, to < tabs.count, from != to else { return }
        let vc = tabs.remove(at: from)
        tabs.insert(vc, at: to)
        if activeIndex == from { activeIndex = to }
        else if from < activeIndex && to >= activeIndex { activeIndex -= 1 }
        else if from > activeIndex && to <= activeIndex { activeIndex += 1 }
        refreshTabBar()
        onTabChange?(self)
    }

    /// 保持至少一个空标签
    func ensurePlaceholderTab(titleOverride: String, onStatusChange: @escaping (String) -> Void, onCaretMove: (() -> Void)? = nil, onZoomChange: (() -> Void)? = nil) {
        if tabs.isEmpty {
            addTab(url: nil, titleOverride: titleOverride, onStatusChange: onStatusChange, onCaretMove: onCaretMove, onZoomChange: onZoomChange)
        }
    }

    /// 所有标签的文档（用于会话保存）
    func allTabDocuments() -> [NppDocument] {
        tabs.map { $0.document }
    }

    /// 所有标签控制器（用于保存全部）
    func allTabViewControllers() -> [EditorTabViewController] {
        tabs
    }

    // MARK: - 视图挂载

    private func attachActiveView() {
        contentView.subviews.forEach { $0.removeFromSuperview() }
        guard let vc = currentTab else { return }
        let v = vc.view
        v.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(v)
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: contentView.topAnchor),
            v.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            v.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            v.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),
        ])
    }

    // MARK: - 标签栏刷新

    func refreshTabBar() {
        var items: [TabItemInfo] = []
        for (i, vc) in tabs.enumerated() {
            items.append(TabItemInfo(
                id: i + 1,
                title: vc.document.displayTitle,
                isModified: vc.editor.isModified,
                isActive: i == activeIndex,
                isPinned: vc.document.isPinned
            ))
        }
        tabBar.setItems(items)
    }
}
