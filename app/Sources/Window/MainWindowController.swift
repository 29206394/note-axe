//
//  MainWindowController.swift
//  主窗口：多标签分屏 + 查找替换面板 + 状态栏 + 文件菜单动作
//
import Cocoa

final class MainWindowController: NSWindowController {

    // 分屏容器：每个 pane 是独立标签组
    private let splitView = NSSplitView()
    private var panes: [EditorPane] = []

    // 文件树侧栏（外层 splitView：侧栏 | 编辑区分屏区）
    private let outerSplitView = NSSplitView()
    private let fileTreeVC = FileTreeViewController()
    private let outlineVC = OutlineViewController()
    private let bookmarkVC = BookmarkViewController()
    // 对比窗口持有（防释放）
    private var compareController: CompareWindowController?
    private let sidebarSegmented = NSSegmentedControl(labels: ["文件", "大纲", "书签"], trackingMode: .selectOne, target: nil, action: nil)
    private let sidebarContainer = NSView()

    // 示例插件（验证协议）
    private let lineCounter = LineCounterPlugin()
    private let fileInfo = FileInfoPlugin()
    // 窗口内菜单栏（Windows 风格）
    private let inWindowMenuBar = InWindowMenuBar()
    private let quickToolbar = QuickToolbar()
    /// 语言菜单（勾选当前语言）
    private var languageMenu: NSMenu?
    /// Markdown 预览开关菜单项（勾选状态随当前标签同步）
    private var markdownPreviewItem: NSMenuItem?

    private let statusBarLeft = NSTextField(labelWithString: "")   // 行/列/选中
    private let statusBarRight = NSTextField(labelWithString: "")  // 大小/换行/编码/语言
    private let statusBar = NSStackView()
    private let searchBar = NSSearchField()
    private let replaceBar = NSSearchField()
    private let replaceButton = NSButton()
    private let searchBox = NSBox()
    // 查找选项
    private let caseButton = NSButton(checkboxWithTitle: "Aa", target: nil, action: nil)
    private let wordButton = NSButton(checkboxWithTitle: "全字", target: nil, action: nil)
    private let regexButton = NSButton(checkboxWithTitle: ".*", target: nil, action: nil)
    private let markButton = NSButton(title: "标记", target: nil, action: nil)
    private let fileSearchButton = NSButton(title: "在文件中查找", target: nil, action: nil)
    private let fileReplaceButton = NSButton(title: "在文件中替换", target: nil, action: nil)
    // 文件搜索：结果面板 + 数据
    private let fileSearchPanel = NSScrollView()
    private let fileSearchTable = NSTableView()
    private var fileSearchResults: [SearchResult] = []

    /// 当前查找 flags（SCFIND_MATCHCASE=4 SCFIND_WHOLEWORD=2 SCFIND_REGEXP=0x200000）
    private var currentSearchFlags: Int {
        var f = 0
        if caseButton.state == .on { f |= 4 }
        if wordButton.state == .on { f |= 2 }
        if regexButton.state == .on { f |= 0x00200000 }
        return f
    }

    /// 当前激活 pane（聚焦的）
    private var activePane: EditorPane? {
        panes.first(where: { $0.window?.firstResponder != nil }) ?? panes.first
    }

    private var currentTab: EditorTabViewController? {
        activePane?.currentTab
    }

    private var untitledCount = 0
    private var recentMenu: NSMenu?
    // 窗口内菜单栏复用的菜单（setupMenu 构建后存入；隐式解包便于直接使用）
    private var fileMenu: NSMenu!
    private var editMenu: NSMenu!
    private var viewMenu: NSMenu!
    private var pluginMenu: NSMenu!
    private var goMenu: NSMenu!
    private var toolMenu: NSMenu!

    // MARK: - 最近关闭标签

    private var closedTabURLs: [URL] = []

    /// 记录关闭的标签（供重开；仅记有路径的文件）
    private func recordClosedTab(_ url: URL?) {
        guard let u = url else { return }
        closedTabURLs.removeAll { $0 == u }
        closedTabURLs.insert(u, at: 0)
        if closedTabURLs.count > 10 { closedTabURLs.removeLast() }
    }

    /// 重开最近关闭的标签（⌃⇧T）
    @objc func reopenClosedTab(_ sender: Any?) {
        guard let url = closedTabURLs.first else {
            NSSound.beep()
            return
        }
        closedTabURLs.removeFirst()
        newTab(url: url)
    }

    // MARK: - 最近文件

    private let recentFilesKey = "nppx.recentFiles"
    private let maxRecentFiles = 10

    private var recentFiles: [String] {
        get { UserDefaults.standard.stringArray(forKey: recentFilesKey) ?? [] }
        set { UserDefaults.standard.set(Array(newValue.prefix(maxRecentFiles)), forKey: recentFilesKey) }
    }

    /// 记录打开过的文件（打开/新建标签时调用）
    private func recordRecentFile(_ url: URL) {
        var files = recentFiles.filter { $0 != url.path }
        files.insert(url.path, at: 0)
        recentFiles = files
    }

    /// 打开最近文件（不存在则从列表移除）
    @objc func openRecentFile(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        if FileManager.default.fileExists(atPath: path) {
            newTab(url: URL(fileURLWithPath: path))
        } else {
            recentFiles.removeAll { $0 == path }
            NSSound.beep()
        }
    }

    /// 刷新「打开最近」子菜单内容（每次显示/状态更新时调用）
    func refreshRecentMenu() {
        guard let menu = recentMenu else { return }
        menu.removeAllItems()
        let files = recentFiles
        if files.isEmpty {
            let empty = NSMenuItem(title: "（无最近文件）", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
            return
        }
        for path in files {
            let name = URL(fileURLWithPath: path).lastPathComponent
            let item = NSMenuItem(title: name, action: #selector(openRecentFile(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = path
            item.toolTip = path
            menu.addItem(item)
        }
    }

    // MARK: - 初始化

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false
        )
        window.title = "note-axe"
        // 不恢复 autosave 位置（曾恢复到屏幕外导致交互异常），启动固定居中主屏
        window.center()
        self.init(window: window)
        setupUI()
        setupMenu()
        // 状态栏跟随主题
        NotificationCenter.default.addObserver(
            self, selector: #selector(themeChanged),
            name: ThemeManager.themeChangedNotification, object: nil
        )
        // 注册插件
        PluginManager.shared.register(lineCounter)
        PluginManager.shared.register(fileInfo)
        if !restoreSession() {
            newTab()
        }
        // 崩溃恢复（在会话恢复之后：快照内容覆盖/补充）
        recoverFromCrash()
        // 快照定时器（30s 一次，内容快照用于崩溃恢复）
        snapshotTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.saveCrashSnapshot()
        }
    }

    /// 崩溃快照定时器
    private var snapshotTimer: Timer?

    /// 多窗口恢复进行中（后续窗口跳过 restoreSession，避免重复恢复）
    private static var isRestoringWindows = false

    /// 保存崩溃快照（所有 tab 的内容）
    private func saveCrashSnapshot() {
        var docs: [CrashDocSnapshot] = []
        for pane in panes {
            for vc in pane.allTabViewControllers() {
                let doc = CrashDocSnapshot(
                    urlPath: vc.document.url?.path,
                    title: vc.document.displayTitle,
                    content: vc.editor.text,
                    modified: vc.editor.isModified
                )
                docs.append(doc)
            }
        }
        CrashSnapshot.shared.save(docs: docs)
    }

    /// 崩溃恢复：快照存在（上次异常退出）→ 恢复未保存内容
    private func recoverFromCrash() {
        guard CrashSnapshot.shared.hasPendingRecovery else { return }
        let docs = CrashSnapshot.shared.loadPending()
        guard !docs.isEmpty else { return }

        // 按路径匹配：快照文档 vs 已打开 tab，内容不同则覆盖；未打开的文件 → 新 tab
        var covered = 0
        for snap in docs {
            // 找已打开的 tab
            var target: EditorTabViewController? = nil
            if let path = snap.urlPath {
                let url = URL(fileURLWithPath: path)
                target = panes.compactMap { $0.findTab(url: url) }.first
            }
            if let tab = target {
                // 有未保存修改 → 用快照内容（快照是最新）
                if tab.editor.isModified || tab.editor.text != snap.content {
                    tab.editor.text = snap.content  // setString 自动标记 modified
                    covered += 1
                }
            } else {
                // 未打开：恢复为新 tab（保留未命名内容）
                let url = snap.urlPath.map { URL(fileURLWithPath: $0) }
                let vc = newTab(url: url)
                vc.editor.text = snap.content  // setString 自动标记 modified
                covered += 1
            }
        }
        if covered > 0 {
            updateStatus()
            let alert = NSAlert()
            alert.messageText = "上次异常退出，已恢复 \(covered) 个文档"
            alert.informativeText = "未保存的修改已从快照恢复。请检查内容后保存。"
            alert.addButton(withTitle: "好的")
            alert.runModal()
        }
        // 恢复完成即清理快照（避免重复提示；下次退出正常清理）
        CrashSnapshot.shared.clear()
    }

    @objc private func themeChanged() {
        statusBarLeft.textColor = ThemeManager.shared.current.statusText
        statusBarRight.textColor = ThemeManager.shared.current.statusText
    }

    // MARK: - 会话恢复

    /// 启动时恢复上次会话；无会话则返回 false（调用方新建空标签）
    private func restoreSession() -> Bool {
        let windows = SessionStore.shared.restoredWindows()
        NSLog("NppX: restoreSession, windows=\(windows.count)")
        guard !windows.isEmpty else { return false }

        // 主窗口恢复第一个窗口的 panes
        let panes = windows[0]
        for files in panes {
            let pane = makePane()
            if files.isEmpty {
                pane.ensurePlaceholderTab(titleOverride: nextUntitledName(), onStatusChange: statusChangeHandler(), onCaretMove: caretMoveHandler(), onZoomChange: zoomChangeHandler())
            } else {
                for path in files {
                    let url = URL(fileURLWithPath: path)
                    // 文件已删除则跳过
                    guard FileManager.default.fileExists(atPath: path) else { continue }
                    let vc = pane.addTab(url: url, titleOverride: nil, onStatusChange: statusChangeHandler(), onCaretMove: caretMoveHandler(), onZoomChange: zoomChangeHandler())
                    applyLexerOverride(to: vc, path: path)
                }
                // pane 内文件全部失效则补空标签
                if pane.currentTab == nil {
                    pane.ensurePlaceholderTab(titleOverride: nextUntitledName(), onStatusChange: statusChangeHandler(), onCaretMove: caretMoveHandler(), onZoomChange: zoomChangeHandler())
                }
            }
            splitView.adjustSubviews()
        }
        // 额外窗口（第 2 个起）→ 新窗口恢复
        if windows.count > 1 {
            for extraPanes in windows.dropFirst() {
                if let delegate = NSApp.delegate as? AppDelegate {
                    let wc = delegate.newWindow()
                    for files in extraPanes {
                        wc.restoreFiles(files)
                    }
                }
            }
        }
        updateStatus()
        return true
    }

    /// 恢复窗口内文件（多窗口会话恢复：往第一个 pane 塞标签）
    /// 跨窗口调用（public-internal），避免直接访问 private panes
    func restoreFiles(_ files: [String]) {
        guard let pane = panes.first else { return }
        for path in files {
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: path) else { continue }
            let vc = pane.addTab(url: url, titleOverride: nil, onStatusChange: statusChangeHandler(), onCaretMove: caretMoveHandler(), onZoomChange: zoomChangeHandler())
            applyLexerOverride(to: vc, path: path)
        }
        updateStatus()
    }

    /// 应用手动语言覆盖（会话恢复时：优先于扩展名推导）
    private func applyLexerOverride(to vc: EditorTabViewController, path: String) {
        if let override = SessionStore.shared.lexerOverride(forPath: path) {
            vc.document.lexerName = override
            vc.editor.setLanguage(override)
        }
    }

    /// 保存当前会话（标签/分屏变化时调用）
    private func persistSession() {
        // 汇总所有窗口的 pane 文件路径
        var windowsData: [[[String]]] = []
        if let delegate = NSApp.delegate as? AppDelegate {
            for wc in delegate.windows {
                windowsData.append(wc.panes.map { pane in
                    pane.allTabDocuments().compactMap { $0.url?.path }
                })
            }
        } else {
            windowsData = [panes.map { pane in
                pane.allTabDocuments().compactMap { $0.url?.path }
            }]
        }
        SessionStore.shared.save(windows: windowsData, activeTab: 0)
    }

    private func setupUI() {
        guard let content = window?.contentView else { return }

        // 搜索框
        searchBar.placeholderString = "查找 (⌘F)"
        searchBar.sendsSearchStringImmediately = false
        searchBar.target = self
        searchBar.action = #selector(searchBarAction(_:))

        // 替换输入框
        replaceBar.placeholderString = "替换为"
        replaceBar.sendsSearchStringImmediately = false
        replaceBar.target = self
        replaceBar.action = #selector(replaceBarAction(_:))

        // 替换按钮
        replaceButton.title = "全部替换"
        replaceButton.bezelStyle = .rounded
        replaceButton.target = self
        replaceButton.action = #selector(replaceAllAction(_:))

        // 查找选项：大小写/全字/正则（checkbox）+ 标记按钮
        for b in [caseButton, wordButton, regexButton] {
            b.setButtonType(.switch)
            b.font = NSFont.systemFont(ofSize: 11)
            b.state = .off
        }
        markButton.bezelStyle = .rounded
        markButton.target = self
        markButton.action = #selector(markAllAction(_:))
        markButton.toolTip = "高亮所有匹配（再次点击清除）"

        fileSearchButton.bezelStyle = .rounded
        fileSearchButton.target = self
        fileSearchButton.action = #selector(fileSearchAction(_:))
        fileSearchButton.toolTip = "在当前文件夹中搜索（⌘⇧F）"

        fileReplaceButton.bezelStyle = .rounded
        fileReplaceButton.target = self
        fileReplaceButton.action = #selector(fileReplaceAction(_:))
        fileReplaceButton.toolTip = "在当前文件夹中批量替换（需先在替换框输入）"

        // 关闭搜索栏按钮（×）
        let closeSearchButton = NSButton(title: "✕", target: self, action: #selector(closeFindBarAction(_:)))
        closeSearchButton.bezelStyle = .rounded
        closeSearchButton.setButtonType(.momentaryPushIn)
        closeSearchButton.toolTip = "关闭搜索栏（Esc）"
        closeSearchButton.widthAnchor.constraint(equalToConstant: 28).isActive = true

        let searchRow = NSStackView(views: [searchBar, replaceBar, replaceButton, caseButton, wordButton, regexButton, markButton, fileSearchButton, fileReplaceButton, closeSearchButton])
        searchRow.orientation = .horizontal
        searchRow.spacing = 8
        searchRow.translatesAutoresizingMaskIntoConstraints = false

        searchBox.title = "查找/替换"
        searchBox.boxType = .custom
        searchBox.borderType = .bezelBorder
        searchBox.contentViewMargins = NSSize(width: 8, height: 6)
        searchBox.contentView = searchRow
        if let boxContentView = searchBox.contentView {
            NSLayoutConstraint.activate([
                searchRow.leadingAnchor.constraint(equalTo: boxContentView.leadingAnchor),
                searchRow.trailingAnchor.constraint(equalTo: boxContentView.trailingAnchor),
                searchRow.topAnchor.constraint(equalTo: boxContentView.topAnchor),
                searchRow.bottomAnchor.constraint(equalTo: boxContentView.bottomAnchor),
            ])
        }
        // 固定高度（防止 NSStackView .fill 拉伸占据大半个窗口）
        let searchBoxHeight = searchBox.heightAnchor.constraint(equalToConstant: 44)
        searchBoxHeight.priority = .required
        searchBoxHeight.isActive = true
        searchBox.setContentCompressionResistancePriority(.required, for: .vertical)

        // 分屏视图（编辑区）
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        splitView.translatesAutoresizingMaskIntoConstraints = false

        // 文件树侧栏（初始隐藏，⌘⇧E 或菜单打开目录）
        fileTreeVC.onFileOpen = { [weak self] url in
            self?.newTab(url: url)
        }
        let fileTreeView = fileTreeVC.view
        fileTreeView.translatesAutoresizingMaskIntoConstraints = false
        fileTreeView.isHidden = true

        // 大纲面板（与文件树共用侧栏，分段切换）
        outlineVC.onJump = { [weak self] line in
            guard let self = self, let tab = self.currentTab else { return }
            tab.editor.goToLine(line)
            tab.editor.view.window?.makeFirstResponder(tab.editor.view)
        }
        let outlineView = outlineVC.view
        outlineView.translatesAutoresizingMaskIntoConstraints = false
        outlineView.isHidden = true

        // 书签面板（侧栏「书签」段）
        bookmarkVC.onJump = { [weak self] line in
            guard let self = self, let tab = self.currentTab else { return }
            tab.editor.goToLine(line)
            tab.editor.view.window?.makeFirstResponder(tab.editor.view)
        }
        let bookmarkView = bookmarkVC.view
        bookmarkView.translatesAutoresizingMaskIntoConstraints = false
        bookmarkView.isHidden = true

        // 侧栏容器：分段控件 + 内容（初始隐藏，打开目录/大纲时显示）
        sidebarContainer.isHidden = true
        sidebarSegmented.selectedSegment = 0
        sidebarSegmented.target = self
        sidebarSegmented.action = #selector(sidebarSegmentChanged(_:))
        sidebarSegmented.translatesAutoresizingMaskIntoConstraints = false
        sidebarSegmented.heightAnchor.constraint(equalToConstant: 24).isActive = true

        sidebarContainer.translatesAutoresizingMaskIntoConstraints = false
        sidebarContainer.addSubview(sidebarSegmented)
        sidebarContainer.addSubview(fileTreeView)
        sidebarContainer.addSubview(outlineView)
        sidebarContainer.addSubview(bookmarkView)
        NSLayoutConstraint.activate([
            sidebarSegmented.leadingAnchor.constraint(equalTo: sidebarContainer.leadingAnchor, constant: 4),
            sidebarSegmented.trailingAnchor.constraint(equalTo: sidebarContainer.trailingAnchor, constant: -4),
            sidebarSegmented.topAnchor.constraint(equalTo: sidebarContainer.topAnchor, constant: 4),
            fileTreeView.leadingAnchor.constraint(equalTo: sidebarContainer.leadingAnchor),
            fileTreeView.trailingAnchor.constraint(equalTo: sidebarContainer.trailingAnchor),
            fileTreeView.topAnchor.constraint(equalTo: sidebarSegmented.bottomAnchor, constant: 4),
            fileTreeView.bottomAnchor.constraint(equalTo: sidebarContainer.bottomAnchor),
            outlineView.leadingAnchor.constraint(equalTo: sidebarContainer.leadingAnchor),
            outlineView.trailingAnchor.constraint(equalTo: sidebarContainer.trailingAnchor),
            outlineView.topAnchor.constraint(equalTo: sidebarSegmented.bottomAnchor, constant: 4),
            outlineView.bottomAnchor.constraint(equalTo: sidebarContainer.bottomAnchor),
            bookmarkView.leadingAnchor.constraint(equalTo: sidebarContainer.leadingAnchor),
            bookmarkView.trailingAnchor.constraint(equalTo: sidebarContainer.trailingAnchor),
            bookmarkView.topAnchor.constraint(equalTo: sidebarSegmented.bottomAnchor, constant: 4),
            bookmarkView.bottomAnchor.constraint(equalTo: sidebarContainer.bottomAnchor),
        ])
        sidebarContainer.widthAnchor.constraint(equalToConstant: 220).isActive = true

        // 外层分屏：侧栏 | 编辑区
        outerSplitView.isVertical = true
        outerSplitView.dividerStyle = .thin
        outerSplitView.translatesAutoresizingMaskIntoConstraints = false
        outerSplitView.addArrangedSubview(sidebarContainer)
        outerSplitView.addArrangedSubview(splitView)

        // 状态栏（分段：左=光标/选区，右=文档信息）
        let statusColor = ThemeManager.shared.current.statusText
        statusBarLeft.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        statusBarLeft.textColor = statusColor
        statusBarRight.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        statusBarRight.textColor = statusColor
        statusBar.orientation = .horizontal
        statusBar.spacing = 16
        statusBar.alignment = .centerY
        statusBar.addArrangedSubview(statusBarLeft)
        // 弹性占位：把右段推到最右
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        statusBar.addArrangedSubview(spacer)
        statusBar.addArrangedSubview(statusBarRight)
        statusBarLeft.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        statusBarRight.setContentHuggingPriority(.required, for: .horizontal)
        // 状态栏语言区可点击 → 弹出语言选择菜单（窗口内切换入口）
        statusBarRight.toolTip = "点击切换语言"
        statusBarRight.isSelectable = false
        let langClick = NSClickGestureRecognizer(target: self, action: #selector(statusBarLangClicked(_:)))
        statusBarRight.addGestureRecognizer(langClick)

        // 文件搜索结果面板（默认隐藏，搜索后显示）
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("result"))
        col.title = "搜索结果"
        col.width = 600
        fileSearchTable.addTableColumn(col)
        fileSearchTable.headerView = nil
        fileSearchTable.rowHeight = 18
        fileSearchTable.delegate = self
        fileSearchTable.dataSource = self
        fileSearchTable.target = self
        fileSearchTable.doubleAction = #selector(fileSearchOpenResult(_:))
        fileSearchPanel.documentView = fileSearchTable
        fileSearchPanel.hasVerticalScroller = true
        fileSearchPanel.translatesAutoresizingMaskIntoConstraints = false
        fileSearchPanel.isHidden = true
        // 固定高度 160（required 优先级 + 高压缩阻力，防止 NSStackView .fill 拉伸）
        let panelHeight = fileSearchPanel.heightAnchor.constraint(equalToConstant: 160)
        panelHeight.priority = .required
        panelHeight.isActive = true
        fileSearchPanel.setContentCompressionResistancePriority(.required, for: .vertical)
        fileSearchPanel.setContentHuggingPriority(.defaultLow, for: .vertical)

        // 快捷工具栏（常用设置入口）
        quickToolbar.build()
        quickToolbar.onFont = { [weak self] in self?.menuFont(nil) }
        quickToolbar.onFind = { [weak self] in self?.showFindBar() }
        quickToolbar.onSave = { [weak self] in
            try? self?.saveCurrentDocument()
            self?.updateStatus()
        }
        quickToolbar.onUndo = { [weak self] in
            self?.currentTab?.editor.undo()
            self?.updateStatus()
        }
        quickToolbar.onRedo = { [weak self] in
            self?.currentTab?.editor.redo()
            self?.updateStatus()
        }
        quickToolbar.onTabWidthChange = { [weak self] w in
            self?.setTabWidth(w)
        }
        quickToolbar.onToggleWhitespace = { [weak self] in
            // 与 menuToggleWhitespace 一致：翻转 + 应用到所有标签
            let on = !UserDefaults.standard.bool(forKey: "nppx.showWhitespace")
            UserDefaults.standard.set(on, forKey: "nppx.showWhitespace")
            self?.panes.forEach { pane in
                pane.allTabViewControllers().forEach { $0.editor.setWhitespaceVisible(on) }
            }
            self?.refreshStatusBar()
        }
        quickToolbar.onToggleWordWrap = { [weak self] in
            let on = !UserDefaults.standard.bool(forKey: "nppx.wordWrap")
            UserDefaults.standard.set(on, forKey: "nppx.wordWrap")
            self?.panes.forEach { pane in
                pane.allTabViewControllers().forEach { $0.editor.setWordWrap(on) }
            }
            self?.refreshStatusBar()
        }
        quickToolbar.onToggleMarkdownPreview = { [weak self] in
            self?.toggleMarkdownPreview()
        }
        quickToolbar.syncState()
        quickToolbar.translatesAutoresizingMaskIntoConstraints = false

        // 布局：窗口内菜单栏 → 快捷工具栏 → 搜索条 → 结果面板 → 分屏 → 状态栏
        let vStack = NSStackView(views: [inWindowMenuBar, quickToolbar, searchBox, fileSearchPanel, outerSplitView, statusBar])
        vStack.orientation = .vertical
        vStack.spacing = 0
        vStack.distribution = .fill
        vStack.detachesHiddenViews = true
        // 窗口内菜单栏高度
        inWindowMenuBar.translatesAutoresizingMaskIntoConstraints = false
        inWindowMenuBar.heightAnchor.constraint(equalToConstant: 26).isActive = true
        // 快捷工具栏高度
        quickToolbar.heightAnchor.constraint(equalToConstant: 30).isActive = true
        // 状态栏高度（30pt，与工具栏一致，显示更舒适）
        statusBar.translatesAutoresizingMaskIntoConstraints = false
        statusBar.heightAnchor.constraint(equalToConstant: 30).isActive = true

        content.addSubview(vStack)
        vStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: content.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            outerSplitView.heightAnchor.constraint(greaterThanOrEqualToConstant: 200),
            // 关键：vertical NSStackView 默认子视图水平居中取 intrinsic 宽度，
            // splitView 无 intrinsic 宽度会被压成窄条（77px）→ 必须显式撑满
            outerSplitView.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            outerSplitView.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            // 编辑区撑满剩余宽度（侧栏 220 固定）
            splitView.widthAnchor.constraint(greaterThanOrEqualToConstant: 400),
            fileTreeView.widthAnchor.constraint(equalToConstant: 220),
            searchBar.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
            replaceBar.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
            searchBar.heightAnchor.constraint(equalToConstant: 24),
            replaceBar.heightAnchor.constraint(equalToConstant: 24),
            replaceButton.heightAnchor.constraint(equalToConstant: 24),
        ])
        searchBox.isHidden = true
        // 注意：此处不能调 updateStatus()——它在 restoreSession 之前执行会
        // 把空会话覆盖进 UserDefaults，导致每次启动会话自毁（见 P2-1 修复）
    }

    // MARK: - 文件树侧栏

    @objc func menuOpenFolder(_ sender: Any?) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            self?.showSidebar(.file)
            self?.fileTreeVC.openDirectory(url)
            self?.outerSplitView.adjustSubviews()
        }
    }

    // MARK: - Pane 管理

    /// 创建新 pane（含一个空标签）
    @discardableResult
    private func makePane() -> EditorPane {
        let pane = EditorPane(frame: .zero)
        pane.translatesAutoresizingMaskIntoConstraints = false
        pane.onTabChange = { [weak self] _ in
            self?.updateStatus()
            self?.refreshOutline()
        }
        // + 按钮 → 新建标签
        pane.onNewTabRequest = { [weak self] in
            self?.newTab()
        }
        pane.onTabsEmptied = { [weak self] pane in
            self?.handlePaneEmptied(pane)
        }
        pane.onTabClosed = { [weak self] url in
            self?.recordClosedTab(url)
        }
        pane.onTabDetach = { [weak self] url in
            guard let url = url else {
                NSSound.beep()
                return
            }
            // 新窗口打开该文件
            (NSApp.delegate as? AppDelegate)?.newWindow()
            let windows = (NSApp.delegate as? AppDelegate)?.windows ?? []
            windows.last?.newTab(url: url)
        }
        splitView.addArrangedSubview(pane)
        // 显式约束：pane 撑满 splitView 宽度（addArrangedSubview 单 pane 时宽度会异常）
        NSLayoutConstraint.activate([
            pane.widthAnchor.constraint(equalTo: splitView.widthAnchor),
        ])
        panes.append(pane)
        return pane
    }

    /// pane 内标签全部关闭：若还有别的 pane 则移除该 pane；否则补空标签
    private func handlePaneEmptied(_ pane: EditorPane) {
        if panes.count > 1 {
            removePane(pane)
        } else {
            pane.ensurePlaceholderTab(titleOverride: nextUntitledName(), onStatusChange: { [weak self] _ in self?.updateStatus() }, onCaretMove: caretMoveHandler(), onZoomChange: zoomChangeHandler())
        }
        updateStatus()
    }

    /// 从 splitView 移除 pane
    private func removePane(_ pane: EditorPane) {
        pane.removeFromSuperview()
        panes.removeAll { $0 === pane }
        splitView.adjustSubviews()
    }

    private func nextUntitledName() -> String {
        untitledCount += 1
        return "new \(untitledCount)"
    }

    /// 标签状态回调（供 pane 绑定）
    private func statusChangeHandler() -> (String) -> Void {
        { [weak self] _ in self?.updateStatus() }
    }

    /// 光标移动回调（供 pane 绑定，仅刷新状态栏不持久化）
    private func caretMoveHandler() -> (() -> Void)? {
        { [weak self] in self?.refreshStatusBar() }
    }

    /// 缩放变化回调（供 pane 绑定，刷新状态栏缩放百分比）
    private func zoomChangeHandler() -> (() -> Void)? {
        { [weak self] in self?.refreshStatusBar() }
    }

    // MARK: - 标签管理

    @discardableResult
    func newTab(url: URL? = nil) -> EditorTabViewController {
        // 去重：文件已打开则激活既有标签（跨 pane 查找），不新建
        if let u = url {
            for pane in panes {
                if pane.activateTab(url: u) {
                    recordRecentFile(u)
                    updateStatus()
                    return pane.currentTab ?? pane.findTab(url: u)!
                }
            }
        }
        if let u = url { recordRecentFile(u) }
        let pane = activePane ?? panes.first ?? makePane()
        let vc = pane.addTab(url: url, titleOverride: nextUntitledName(), onStatusChange: statusChangeHandler(), onCaretMove: caretMoveHandler(), onZoomChange: zoomChangeHandler())
        updateStatus()
        return vc
    }

    func closeTab() {
        guard let pane = activePane else { return }
        _ = pane.closeCurrentTab()
        updateStatus()
    }

    /// 关闭全部标签（跨所有 pane；固定标签跳过）
    func closeAllTabs() {
        for pane in panes {
            var attempts = 0
            while pane.currentTab != nil && attempts < 100 {
                attempts += 1
                // 当前标签是固定标签则先选中下一个可关的
                if let vc = pane.currentTab, vc.document.isPinned {
                    pane.activateNextNonPinnedTab()
                    continue
                }
                if !pane.closeCurrentTab() { return } // 用户取消
            }
        }
        updateStatus()
    }

    /// 保存全部标签（无路径的未命名文档跳过）
    func saveAllTabs() {
        for pane in panes {
            for vc in pane.allTabViewControllers() where vc.document.hasFile {
                try? vc.save()
            }
        }
        updateStatus()
    }

    // MARK: - 分屏操作

    @objc func menuSplitVertical(_ sender: Any?) {
        let pane = makePane()
        pane.ensurePlaceholderTab(titleOverride: nextUntitledName(), onStatusChange: statusChangeHandler(), onCaretMove: caretMoveHandler(), onZoomChange: zoomChangeHandler())
        splitView.adjustSubviews()
        updateStatus()
    }

    @objc func menuUnsplit(_ sender: Any?) {
        guard panes.count > 1 else { return }
        // 关闭非激活 pane（保留激活的）
        let keep = activePane
        for pane in panes where pane !== keep {
            removePane(pane)
        }
        updateStatus()
    }

    // MARK: - 文档操作

    func openDocument() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            self?.recordRecentFile(url)
            self?.newTab(url: url)
        }
    }

    func saveCurrentDocument() throws {
        guard let tab = currentTab else { return }
        if tab.document.hasFile {
            try tab.save()
        } else {
            try saveAsCurrentDocument()
        }
        updateStatus()
    }

    func saveAsCurrentDocument() throws {
        guard let tab = currentTab else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = tab.document.displayTitle
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            do {
                try tab.saveAs(url: url)
            } catch {
                NSLog("NppX: saveAs failed %@", error.localizedDescription)
            }
            self?.updateStatus()
        }
    }

    // MARK: - 查找

    func showFindBar() {
        searchBox.isHidden = false
        window?.makeFirstResponder(searchBar)
    }

    /// 关闭搜索栏（× 按钮 / Esc）
    func closeFindBar() {
        searchBox.isHidden = true
        window?.makeFirstResponder(currentTab?.editor.view)
    }

    @objc private func closeFindBarAction(_ sender: Any?) {
        closeFindBar()
    }

    /// Esc 关闭搜索栏（NSResponder 标准 cancelOperation 链）
    override func cancelOperation(_ sender: Any?) {
        if !searchBox.isHidden {
            closeFindBar()
        } else {
            super.cancelOperation(sender)
        }
    }

    @objc private func searchBarAction(_ sender: NSSearchField) {
        findNext()
    }

    func findNext() {
        guard let tab = currentTab, !searchBar.stringValue.isEmpty else { return }
        let needle = searchBar.stringValue
        let flags = currentSearchFlags
        let selEnd = tab.editor.selectionEndByte
        if let range = tab.editor.findNext(needle, fromBytePos: selEnd, flags: flags) {
            updateStatus()
        } else {
            // 从头再找（wrap）
            if let range = tab.editor.findNext(needle, fromBytePos: 0, flags: flags) {
                updateStatus()
            } else {
                NSSound.beep()
            }
        }
    }

    func findPrevious() {
        guard let tab = currentTab, !searchBar.stringValue.isEmpty else { return }
        let needle = searchBar.stringValue
        let flags = currentSearchFlags
        let selStart = tab.editor.selectionStartByte
        if let range = tab.editor.findPrevious(needle, fromBytePos: selStart, flags: flags) {
            tab.editor.scrollToCaret()
            updateStatus()
        } else {
            // 从末尾往前找（wrap）
            if let range = tab.editor.findPrevious(needle, fromBytePos: tab.editor.length, flags: flags) {
                updateStatus()
            } else {
                NSSound.beep()
            }
        }
    }

    @objc private func replaceBarAction(_ sender: NSSearchField) {
        // 替换框回车：替换当前选中处并查找下一个
        guard let tab = currentTab, !searchBar.stringValue.isEmpty else { return }
        let needle = searchBar.stringValue
        let replacement = replaceBar.stringValue
        let flags = currentSearchFlags
        let selStart = tab.editor.selectionStartByte
        let selEnd = tab.editor.selectionEndByte
        let selectedLen = selEnd - selStart
        let needleLen = needle.utf8.count
        if selectedLen == needleLen {
            _ = tab.editor.replaceRange(NSRange(location: selStart, length: selectedLen), with: replacement)
        }
        findNext()
        updateStatus()
    }

    @objc private func replaceAllAction(_ sender: NSButton) {
        guard let tab = currentTab, !searchBar.stringValue.isEmpty else { return }
        let needle = searchBar.stringValue
        let replacement = replaceBar.stringValue
        let count = tab.editor.replaceAll(needle, with: replacement, flags: currentSearchFlags)
        updateStatus()
        let alert = NSAlert()
        alert.messageText = "替换完成"
        alert.informativeText = "共替换 \(count) 处"
        alert.runModal()
    }

    @objc private func markAllAction(_ sender: NSButton) {
        guard let tab = currentTab else { return }
        if !searchBar.stringValue.isEmpty {
            let count = tab.editor.markAllMatches(searchBar.stringValue, flags: currentSearchFlags)
            markButton.title = "清除标记"
            updateStatus()
            if count == 0 { NSSound.beep() }
        } else {
            tab.editor.clearMarkedMatches()
            markButton.title = "标记"
        }
    }

    // MARK: - 在文件中查找

    /// 文件搜索入口：确定目录（文件树已打开 → 用它；否则弹选择）
    @objc func fileSearchAction(_ sender: Any?) {
        guard !searchBar.stringValue.isEmpty else {
            NSSound.beep()
            return
        }
        if let root = fileTreeVC.rootURL {
            runFileSearch(root: root)
        } else {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.prompt = "选择搜索目录"
            panel.beginSheetModal(for: window!) { [weak self] resp in
                guard resp == .OK, let url = panel.url else { return }
                self?.fileTreeVC.openDirectory(url)
                self?.showSidebar(.file)
                self?.runFileSearch(root: url)
            }
        }
    }

    /// 执行文件搜索（后台线程，主线程刷新）
    private func runFileSearch(root: URL) {
        let needle = searchBar.stringValue
        let flags = currentSearchFlags
        fileSearchButton.isEnabled = false
        fileSearchButton.title = "搜索中…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let results = FileSearcher.search(root: root, needle: needle, flags: flags)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.fileSearchResults = results
                self.fileSearchTable.reloadData()
                self.fileSearchPanel.isHidden = false
                self.fileSearchButton.isEnabled = true
                self.fileSearchButton.title = "在文件中查找"
                self.statusBarRight.stringValue = "文件搜索: \(results.count) 处命中"
            }
        }
    }

    /// 双击结果 → 打开文件并跳转
    @objc func fileSearchOpenResult(_ sender: Any?) {
        let row = fileSearchTable.clickedRow
        guard row >= 0, row < fileSearchResults.count else { return }
        let result = fileSearchResults[row]
        let tab = newTab(url: result.fileURL)
        tab.editor.goToLine(result.line - 1)
        // 选中匹配（行内字节范围 → 用行偏移计算绝对位置）
        let lineStart = tab.editor.lineStartByte(result.line - 1)
        let s = lineStart + result.matchRange.location
        let e = s + result.matchRange.length
        tab.editor.selectRange(NSRange(location: s, length: e - s))
        updateStatus()
    }

    // MARK: - 在文件中替换

    @objc func fileReplaceAction(_ sender: Any?) {
        guard !searchBar.stringValue.isEmpty else {
            NSSound.beep()
            return
        }
        if let root = fileTreeVC.rootURL {
            confirmFileReplace(root: root)
        } else {
            let panel = NSOpenPanel()
            panel.canChooseDirectories = true
            panel.canChooseFiles = false
            panel.prompt = "选择替换目录"
            panel.beginSheetModal(for: window!) { [weak self] resp in
                guard resp == .OK, let url = panel.url else { return }
                self?.fileTreeVC.openDirectory(url)
                self?.showSidebar(.file)
                self?.confirmFileReplace(root: url)
            }
        }
    }

    /// 确认后执行批量替换（后台线程，主线程提示结果）
    private func confirmFileReplace(root: URL) {
        let needle = searchBar.stringValue
        let replacement = replaceBar.stringValue
        let flags = currentSearchFlags

        let alert = NSAlert()
        alert.messageText = "在文件中替换"
        alert.informativeText = "将「\(needle)」替换为「\(replacement)」\n目录：\(root.path)\n\n此操作会直接修改文件，无法撤销。确认继续？"
        alert.addButton(withTitle: "替换")
        alert.addButton(withTitle: "取消")
        alert.alertStyle = .warning
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        fileReplaceButton.isEnabled = false
        fileReplaceButton.title = "替换中…"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let (files, occurrences, failed) = FileSearcher.replaceAll(in: root, needle: needle, replacement: replacement, flags: flags)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.fileReplaceButton.isEnabled = true
                self.fileReplaceButton.title = "在文件中替换"
                let msg = "替换完成：\(files) 个文件，\(occurrences) 处" + (failed > 0 ? "，\(failed) 个文件失败" : "")
                self.statusBarRight.stringValue = msg
                // 刷新结果面板为替换后的重新搜索
                self.runFileSearch(root: root)
            }
        }
    }

    // MARK: - 侧栏（文件树 / 大纲 / 书签）

    private enum SidebarTab: Int {
        case file = 0
        case outline = 1
        case bookmarks = 2
    }

    /// 显示侧栏并切换到指定标签
    private func showSidebar(_ tab: SidebarTab) {
        sidebarContainer.isHidden = false
        sidebarSegmented.selectedSegment = tab.rawValue
        fileTreeVC.view.isHidden = tab != .file
        outlineVC.view.isHidden = tab != .outline
        bookmarkVC.view.isHidden = tab != .bookmarks
    }

    @objc private func sidebarSegmentChanged(_ sender: NSSegmentedControl) {
        let tab = SidebarTab(rawValue: sender.selectedSegment) ?? .file
        sidebarContainer.isHidden = false
        fileTreeVC.view.isHidden = tab != .file
        outlineVC.view.isHidden = tab != .outline
        bookmarkVC.view.isHidden = tab != .bookmarks
        if tab == .outline { refreshOutline() }
        if tab == .bookmarks { refreshBookmarks() }
    }

    /// 刷新当前文档的大纲（标签切换/光标移动时调用）
    func refreshOutline() {
        guard let tab = currentTab else {
            outlineVC.update(items: [])
            return
        }
        let items = OutlineParser.parse(tab.editor.text, lexer: tab.document.lexerName)
        outlineVC.update(items: items)
    }

    /// 刷新当前文档的书签列表
    func refreshBookmarks() {
        guard let tab = currentTab else {
            bookmarkVC.update(items: [])
            return
        }
        let lines = tab.editor.bookmarkLines()
        let items = lines.map { line -> (line: Int, text: String) in
            let text = tab.editor.lineText(at: line)
            return (line, text)
        }
        bookmarkVC.update(items: items)
    }

    // MARK: - 状态栏

    /// 完整状态刷新：会话持久化 + 状态栏 + 标题 + 插件上下文
    /// （标签/分屏/文档内容变更时调用；光标移动只走 refreshStatusBar，避免频繁写盘）
    func updateStatus() {
        persistSession()
        refreshStatusBar()
        refreshRecentMenu()
        guard let tab = currentTab else {
            window?.title = "note-axe"
            return
        }
        window?.title = tab.document.displayTitle + (tab.editor.isModified ? " ●" : "") + " — note-axe"
        // 更新插件上下文（当前编辑器 + 消息通道）
        PluginManager.shared.updateContexts(currentEditor: tab.editor, sender: { [weak self] msg, wp, lp in
            self?.handlePluginMessage(msg, wParam: wp, lParam: lp) ?? 0
        })
    }

    /// 仅刷新状态栏文本（SCN_UPDATEUI：光标/选区移动，不触发会话持久化）
    func refreshStatusBar() {
        guard let tab = currentTab else {
            statusBarLeft.stringValue = ""
            statusBarRight.stringValue = ""
            return
        }
        let line = tab.editor.currentLine + 1
        let col = tab.editor.currentColumn + 1
        let sel = tab.editor.selectionLength
        let len = tab.editor.length
        let lang = tab.document.lexerName ?? "plain text"
        let enc = tab.document.encoding.displayName
        let eol = tab.editor.eolModeName
        let mod = tab.editor.isModified ? "●" : ""
        // 磁盘文件大小（未保存文档显示 —）
        var sizeDesc = "—"
        if let u = tab.document.url,
           let attrs = try? FileManager.default.attributesOfItem(atPath: u.path),
           let size = attrs[.size] as? NSNumber {
            sizeDesc = ByteCountFormatter.string(fromByteCount: size.int64Value, countStyle: .file)
        }
        statusBarLeft.stringValue = "行 \(line) : 列 \(col)    选中 \(sel) 字符"
        statusBarRight.stringValue = "长度 \(len)    \(sizeDesc)    \(eol)    \(enc)    语言: \(lang)    \(tab.editor.zoomPercent)% \(mod)"
        syncLanguageMenuState()
        // Markdown 预览开关可用性/勾选随当前标签同步（菜单 + 工具栏两种入口）
        if let item = markdownPreviewItem {
            item.isEnabled = tab.canPreview
            item.state = tab.isPreviewEnabled ? .on : .off
        }
        quickToolbar.setMarkdownPreviewState(canUse: tab.canPreview, isOn: tab.isPreviewEnabled)
    }

    /// 主程序响应插件的 NPPM_ 风格消息
    private func handlePluginMessage(_ message: Int, wParam: UInt, lParam: Int) -> Int {
        guard let tab = currentTab else { return 0 }
        switch message {
        case NppxMsg.GETCURRENTLANGTYPE:
            return tab.document.lexerName?.hashValue ?? 0
        case NppxMsg.GETFILENAME:
            return tab.document.displayTitle.hashValue
        case NppxMsg.GETNBOPENFILES:
            return panes.reduce(0) { $0 + $1.allTabDocuments().count }
        case NppxMsg.SAVECURRENTFILE:
            try? tab.save()
            return 1
        case NppxMsg.GETCURRENTLINE:
            return tab.editor.currentLine + 1
        default:
            return 0
        }
    }

    // MARK: - 菜单

    /// 便捷：创建带 target 的菜单项（避免 responder chain 找不到 action）
    @discardableResult
    private func menuItem(_ menu: NSMenu, _ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
        return item
    }

    private func setupMenu() {
        let mainMenu = NSMenu()

        // App 菜单
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        appMenu.addItem(withTitle: "关于 NppX", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "退出 NppX", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // 文件菜单
        let fileItem = NSMenuItem()
        mainMenu.addItem(fileItem)
        fileMenu = NSMenu(title: "文件")
        fileItem.submenu = fileMenu
        menuItem(fileMenu, "新建", #selector(menuNewTab(_:)), "n")
        menuItem(fileMenu, "新窗口", #selector(menuNewWindow(_:)), "N")
        menuItem(fileMenu, "打开…", #selector(menuOpen(_:)), "o")
        menuItem(fileMenu, "打开文件夹…", #selector(menuOpenFolder(_:)), "O")
        // 最近文件子菜单（动态刷新）
        let recentItem = NSMenuItem(title: "打开最近", action: nil, keyEquivalent: "")
        recentMenu = NSMenu(title: "打开最近")
        recentItem.submenu = recentMenu
        fileMenu.addItem(recentItem)
        fileMenu.addItem(.separator())
        menuItem(fileMenu, "保存", #selector(menuSave(_:)), "s")
        menuItem(fileMenu, "另存为…", #selector(menuSaveAs(_:)), "S")
        menuItem(fileMenu, "保存全部", #selector(menuSaveAll(_:)), "")
        fileMenu.addItem(.separator())
        menuItem(fileMenu, "关闭标签", #selector(menuCloseTab(_:)), "w")
        menuItem(fileMenu, "关闭全部", #selector(menuCloseAll(_:)), "W")
        let reopenItem = NSMenuItem(title: "重开已关闭标签", action: #selector(reopenClosedTab(_:)), keyEquivalent: "t")
        reopenItem.target = self
        reopenItem.keyEquivalentModifierMask = [.control, .shift]
        fileMenu.addItem(reopenItem)
        fileMenu.addItem(.separator())
        menuItem(fileMenu, "打印…", #selector(menuPrint(_:)), "p")
        menuItem(fileMenu, "文件对比…", #selector(menuCompareFiles(_:)), "")

        // 编辑菜单
        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        editMenu = NSMenu(title: "编辑")
        editItem.submenu = editMenu
        menuItem(editMenu, "撤销", #selector(menuUndo(_:)), "z")
        menuItem(editMenu, "重做", #selector(menuRedo(_:)), "Z")
        editMenu.addItem(.separator())
        menuItem(editMenu, "剪切", #selector(menuCut(_:)), "x")
        menuItem(editMenu, "复制", #selector(menuCopy(_:)), "c")
        menuItem(editMenu, "粘贴", #selector(menuPaste(_:)), "v")
        menuItem(editMenu, "全选", #selector(menuSelectAll(_:)), "a")
        editMenu.addItem(.separator())
        menuItem(editMenu, "删除行", #selector(menuDeleteLine(_:)), "")
        menuItem(editMenu, "复制行", #selector(menuDuplicateLine(_:)), "")
        menuItem(editMenu, "上移行", #selector(menuMoveLineUp(_:)), "")
        menuItem(editMenu, "下移行", #selector(menuMoveLineDown(_:)), "")
        editMenu.addItem(.separator())
        menuItem(editMenu, "转大写", #selector(menuUppercase(_:)), "")
        menuItem(editMenu, "转小写", #selector(menuLowercase(_:)), "")
        // 行排序已移至「工具 → 行排序」（P5 用户要求）
        // 注释切换
        menuItem(editMenu, "注释/取消注释", #selector(menuToggleComment(_:)), "/")
        editMenu.addItem(.separator())
        // 编码子菜单
        let encItem = NSMenuItem(title: "编码转换", action: nil, keyEquivalent: "")
        let encMenu = NSMenu(title: "编码转换")
        encItem.submenu = encMenu
        let encodings: [(String, NppDocument.FileEncoding)] = [
            ("UTF-8", .utf8), ("UTF-8 with BOM", .utf8BOM),
            ("UTF-16 LE", .utf16LE), ("UTF-16 BE", .utf16BE),
            ("GBK", .gbk),
        ]
        for (title, enc) in encodings {
            let item = NSMenuItem(title: title, action: #selector(menuSetEncoding(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = enc
            encMenu.addItem(item)
        }
        editMenu.addItem(encItem)
        // 行结束符子菜单
        let eolItem = NSMenuItem(title: "行结束符", action: nil, keyEquivalent: "")
        let eolMenu = NSMenu(title: "行结束符")
        eolItem.submenu = eolMenu
        let eols: [(String, Int)] = [("Windows (CRLF)", 0), ("Unix (LF)", 2), ("旧 Mac (CR)", 1)]
        for (title, mode) in eols {
            let item = NSMenuItem(title: title, action: #selector(menuConvertEOL(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode
            eolMenu.addItem(item)
        }
        editMenu.addItem(eolItem)
        editMenu.addItem(.separator())
        menuItem(editMenu, "查找", #selector(menuFind(_:)), "f")
        menuItem(editMenu, "查找下一个", #selector(menuFindNext(_:)), "g")
        menuItem(editMenu, "查找上一个", #selector(menuFindPrevious(_:)), "G")
        editMenu.addItem(.separator())
        // 书签子菜单
        let bmItem = NSMenuItem(title: "书签", action: nil, keyEquivalent: "")
        let bmMenu = NSMenu(title: "书签")
        bmItem.submenu = bmMenu
        let bmActions: [(String, Selector)] = [
            ("切换书签", #selector(menuToggleBookmark(_:))),
            ("下一个书签", #selector(menuNextBookmark(_:))),
            ("上一个书签", #selector(menuPrevBookmark(_:))),
        ]
        for (title, action) in bmActions {
            menuItem(bmMenu, title, action, "")
        }
        editMenu.addItem(bmItem)
        menuItem(editMenu, "选中所有匹配", #selector(menuSelectAllMatches(_:)), "")
        editMenu.addItem(.separator())
        menuItem(editMenu, "开始录制宏", #selector(menuStartMacro(_:)), "")
        menuItem(editMenu, "停止录制宏", #selector(menuStopMacro(_:)), "")
        menuItem(editMenu, "回放宏", #selector(menuPlaybackMacro(_:)), "")

        // 视图菜单（分屏 + 主题 + 字体）
        let viewItem = NSMenuItem()
        mainMenu.addItem(viewItem)
        viewMenu = NSMenu(title: "视图")
        viewItem.submenu = viewMenu
        menuItem(viewMenu, "垂直分屏", #selector(menuSplitVertical(_:)), "")
        menuItem(viewMenu, "取消分屏", #selector(menuUnsplit(_:)), "")
        viewMenu.addItem(.separator())
        // Markdown 预览开关（仅 markdown 标签可用；Cmd+Option+P）
        let mdItem = NSMenuItem(title: "Markdown 预览", action: #selector(menuToggleMarkdownPreview(_:)), keyEquivalent: "p")
        mdItem.keyEquivalentModifierMask = [.command, .option]
        mdItem.target = self
        mdItem.isEnabled = false
        viewMenu.addItem(mdItem)
        markdownPreviewItem = mdItem
        viewMenu.addItem(.separator())
        // 主题子菜单（多主题选择，当前勾选）
        let themeItem = NSMenuItem(title: "主题", action: nil, keyEquivalent: "")
        let themeMenu = NSMenu(title: "主题")
        themeItem.submenu = themeMenu
        for theme in NppThemePreset.all {
            let item = NSMenuItem(title: theme.displayName, action: #selector(menuSelectTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = theme.name
            item.state = theme.name == ThemeManager.shared.current.name ? .on : .off
            themeMenu.addItem(item)
        }
        viewMenu.addItem(themeItem)
        menuItem(viewMenu, "字体…", #selector(menuFont(_:)), "")
        // Tab 宽度子菜单
        let tabItem = NSMenuItem(title: "Tab 宽度", action: nil, keyEquivalent: "")
        let tabMenu = NSMenu(title: "Tab 宽度")
        tabItem.submenu = tabMenu
        let tabWidths = [2, 4, 8]
        for w in tabWidths {
            let item = NSMenuItem(title: "\(w) 空格", action: #selector(menuSetTabWidth(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = w
            item.state = (UserDefaults.standard.object(forKey: "nppx.tabWidth") as? Int ?? 4) == w ? .on : .off
            tabMenu.addItem(item)
        }
        viewMenu.addItem(tabItem)
        // Tab 转空格勾选
        let spacesItem = NSMenuItem(title: "Tab 转空格", action: #selector(menuToggleTabToSpaces(_:)), keyEquivalent: "")
        spacesItem.target = self
        spacesItem.state = (UserDefaults.standard.object(forKey: "nppx.useSpaces") as? Bool ?? true) ? .on : .off
        viewMenu.addItem(spacesItem)
        // 显示空白字符勾选
        let wsItem = NSMenuItem(title: "显示空白字符", action: #selector(menuToggleWhitespace(_:)), keyEquivalent: "")
        wsItem.target = self
        wsItem.state = UserDefaults.standard.bool(forKey: "nppx.showWhitespace") ? .on : .off
        viewMenu.addItem(wsItem)
        // 自动换行勾选
        let wrapItem = NSMenuItem(title: "自动换行", action: #selector(menuToggleWordWrap(_:)), keyEquivalent: "")
        wrapItem.target = self
        wrapItem.state = UserDefaults.standard.bool(forKey: "nppx.wordWrap") ? .on : .off
        viewMenu.addItem(wrapItem)
        // 保存时修剪行尾空白勾选
        let trimItem = NSMenuItem(title: "保存时修剪行尾空白", action: #selector(menuToggleTrimTrailingWS(_:)), keyEquivalent: "")
        trimItem.target = self
        trimItem.state = UserDefaults.standard.bool(forKey: "nppx.trimTrailingWS") ? .on : .off
        viewMenu.addItem(trimItem)
        viewMenu.addItem(.separator())

        // 插件菜单
        let pluginItem = NSMenuItem()
        mainMenu.addItem(pluginItem)
        pluginMenu = NSMenu(title: "插件")
        pluginItem.submenu = pluginMenu
        let names = [("行数统计", #selector(menuRunLineCounter(_:))), ("文件信息", #selector(menuRunFileInfo(_:)))]
        for (title, action) in names {
            menuItem(pluginMenu, title, action, "")
        }

        // 转到菜单
        let goItem = NSMenuItem()
        mainMenu.addItem(goItem)
        goMenu = NSMenu(title: "转到")
        goItem.submenu = goMenu
        menuItem(goMenu, "转到行…", #selector(menuGoToLine(_:)), "l")

        // 工具菜单（文本统计等）
        let toolItem = NSMenuItem()
        mainMenu.addItem(toolItem)
        toolMenu = NSMenu(title: "工具")
        toolItem.submenu = toolMenu
        menuItem(toolMenu, "文本统计…", #selector(menuTextStats(_:)), "")
        // 行排序子菜单（工具）
        let sortItem = NSMenuItem(title: "行排序", action: nil, keyEquivalent: "")
        let sortMenu = NSMenu(title: "行排序")
        sortItem.submenu = sortMenu
        menuItem(sortMenu, "升序排列", #selector(menuSortAscending(_:)), "")
        menuItem(sortMenu, "降序排列", #selector(menuSortDescending(_:)), "")
        menuItem(sortMenu, "升序排列并去重", #selector(menuSortAscendingUnique(_:)), "")
        menuItem(sortMenu, "排序设置…", #selector(menuSortSettings(_:)), "")
        toolMenu.addItem(sortItem)

        // 语言菜单（手动选择文件类型，Notepad++ 风格：类别子菜单 + 勾选当前语言）
        let langItem = NSMenuItem(title: "语言", action: nil, keyEquivalent: "")
        let langMenu = NSMenu(title: "语言")
        langItem.submenu = langMenu
        languageMenu = langMenu
        for group in LanguageManager.languageMenu {
            let groupItem = NSMenuItem(title: group.category, action: nil, keyEquivalent: "")
            let groupMenu = NSMenu(title: group.category)
            groupItem.submenu = groupMenu
            for item in group.items {
                let mi = NSMenuItem(title: item.display, action: #selector(menuSelectLanguage(_:)), keyEquivalent: "")
                mi.representedObject = item.lexer
                mi.target = self
                groupMenu.addItem(mi)
            }
            langMenu.addItem(groupItem)
        }
        mainMenu.addItem(langItem)

        // 窗口菜单（必须，否则窗口关闭/最小化快捷键异常）
        let winItem = NSMenuItem()
        mainMenu.addItem(winItem)
        let winMenu = NSMenu(title: "窗口")
        winItem.submenu = winMenu
        winMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")

        NSApp.mainMenu = mainMenu

        // 填充窗口内菜单栏（与系统菜单共享实例）
        var inWindowMenus: [(String, NSMenu)] = []
        if let f = fileMenu { inWindowMenus.append(("文件", f)) }
        if let e = editMenu { inWindowMenus.append(("编辑", e)) }
        if let v = viewMenu { inWindowMenus.append(("视图", v)) }
        if let g = goMenu { inWindowMenus.append(("转到", g)) }
        if let t = toolMenu { inWindowMenus.append(("工具", t)) }
        if let l = languageMenu { inWindowMenus.append(("语言", l)) }
        if let p = pluginMenu { inWindowMenus.append(("插件", p)) }
        inWindowMenuBar.setMenus(inWindowMenus)
    }

    // MARK: - 菜单动作

    @objc func menuNewTab(_ sender: Any?) { newTab() }
    @objc func menuNewWindow(_ sender: Any?) {
        (NSApp.delegate as? AppDelegate)?.newWindow()
    }
    @objc func menuOpen(_ sender: Any?) { openDocument() }
    @objc func menuSave(_ sender: Any?) {
        try? saveCurrentDocument()
    }
    @objc func menuSaveAs(_ sender: Any?) {
        try? saveAsCurrentDocument()
    }
    @objc func menuCloseTab(_ sender: Any?) { closeTab() }
    @objc func menuCloseAll(_ sender: Any?) { closeAllTabs() }
    @objc func menuSaveAll(_ sender: Any?) { saveAllTabs() }
    @objc func menuUndo(_ sender: Any?) { currentTab?.editor.undo(); updateStatus() }
    @objc func menuRedo(_ sender: Any?) { currentTab?.editor.redo(); updateStatus() }
    @objc func menuCut(_ sender: Any?) { currentTab?.editor.cut() }
    @objc func menuCopy(_ sender: Any?) { currentTab?.editor.copy() }
    @objc func menuPaste(_ sender: Any?) { currentTab?.editor.paste(); updateStatus() }
    @objc func menuSelectAll(_ sender: Any?) { currentTab?.editor.selectAll() }
    @objc func menuFind(_ sender: Any?) { showFindBar() }
    @objc func menuFindNext(_ sender: Any?) { findNext() }
    @objc func menuFindPrevious(_ sender: Any?) { findPrevious() }

    // MARK: - 行操作 / 大小写 / 编码 / EOL 动作

    @objc func menuDeleteLine(_ sender: Any?) {
        currentTab?.editor.deleteLine()
        updateStatus()
    }
    @objc func menuDuplicateLine(_ sender: Any?) {
        currentTab?.editor.duplicateLine()
        updateStatus()
    }
    @objc func menuMoveLineUp(_ sender: Any?) {
        currentTab?.editor.moveLine(-1)
        updateStatus()
    }
    @objc func menuMoveLineDown(_ sender: Any?) {
        currentTab?.editor.moveLine(1)
        updateStatus()
    }
    @objc func menuUppercase(_ sender: Any?) {
        currentTab?.editor.uppercase()
        updateStatus()
    }
    @objc func menuLowercase(_ sender: Any?) {
        currentTab?.editor.lowercase()
        updateStatus()
    }

    // MARK: - 行排序动作

    @objc func menuSortAscending(_ sender: Any?) {
        guard let tab = currentTab else { return }
        _ = tab.editor.sortLines(ascending: true)
    }

    @objc func menuSortDescending(_ sender: Any?) {
        guard let tab = currentTab else { return }
        _ = tab.editor.sortLines(ascending: false)
    }

    @objc func menuSortAscendingUnique(_ sender: Any?) {
        guard let tab = currentTab else { return }
        _ = tab.editor.sortLines(ascending: true, removeDuplicates: true)
    }

    /// 排序设置对话框（升序/降序 + 忽略大小写 + 去重 + 按列）
    private var sortSettingsController: SortSettingsWindowController?

    @objc func menuSortSettings(_ sender: Any?) {
        guard currentTab != nil else { return }
        let controller = SortSettingsWindowController()
        sortSettingsController = controller // 持有防释放
        controller.onConfirm = { [weak self] ascending, caseInsensitive, dedupe, basis, column, separator in
            guard let self = self, let tab = self.currentTab else { return }
            _ = tab.editor.sortLines(ascending: ascending, removeDuplicates: dedupe,
                                     caseInsensitive: caseInsensitive, basis: basis.rawValue,
                                     column: column, separator: separator)
            self.updateStatus()
        }
        controller.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    // MARK: - 注释切换动作

    @objc func menuToggleComment(_ sender: Any?) {
        guard let tab = currentTab else { return }
        let prefix = LanguageManager.lineCommentPrefix(forLexer: tab.document.lexerName)
        guard let p = prefix else {
            NSSound.beep()
            return
        }
        tab.editor.toggleComment(prefix: p)
    }
    @objc func menuSetEncoding(_ sender: NSMenuItem) {
        guard let tab = currentTab, let enc = sender.representedObject as? NppDocument.FileEncoding else { return }
        tab.document.setEncoding(enc)
        updateStatus()
    }
    @objc func menuConvertEOL(_ sender: NSMenuItem) {
        guard let tab = currentTab, let mode = sender.representedObject as? Int else { return }
        tab.editor.convertEOL(to: mode)
        updateStatus()
    }

    // MARK: - 书签 / 多光标动作

    @objc func menuToggleBookmark(_ sender: Any?) {
        currentTab?.editor.toggleBookmark()
        updateStatus()
    }
    @objc func menuNextBookmark(_ sender: Any?) {
        currentTab?.editor.gotoNextBookmark()
        updateStatus()
    }
    @objc func menuPrevBookmark(_ sender: Any?) {
        currentTab?.editor.gotoPrevBookmark()
        updateStatus()
    }
    @objc func menuSelectAllMatches(_ sender: Any?) {
        guard let tab = currentTab, !searchBar.stringValue.isEmpty else { return }
        let count = tab.editor.selectAllMatches(searchBar.stringValue, flags: currentSearchFlags)
        updateStatus()
        if count == 0 { NSSound.beep() }
    }

    // MARK: - 缩进设置动作

    @objc func menuSetTabWidth(_ sender: NSMenuItem) {
        guard let w = sender.representedObject as? Int else { return }
        setTabWidth(w)
        // 刷新菜单勾选
        if let tabMenu = sender.menu {
            for item in tabMenu.items {
                item.state = (item.representedObject as? Int) == w ? .on : .off
            }
        }
    }

    /// 设置 Tab 宽度（快捷工具栏下拉调用）
    func setTabWidth(_ w: Int) {
        UserDefaults.standard.set(w, forKey: "nppx.tabWidth")
        applyIndentToAll()
        refreshStatusBar()
    }

    @objc func menuToggleTabToSpaces(_ sender: NSMenuItem) {
        let current = UserDefaults.standard.object(forKey: "nppx.useSpaces") as? Bool ?? true
        UserDefaults.standard.set(!current, forKey: "nppx.useSpaces")
        sender.state = !current ? .on : .off
        applyIndentToAll()
    }

    /// 缩进设置应用到所有已开编辑器
    private func applyIndentToAll() {
        for pane in panes {
            for vc in pane.allTabViewControllers() {
                vc.editor.applyIndentSettings()
            }
        }
    }

    // MARK: - 空白显示 / 行尾修剪动作

    @objc func menuToggleWhitespace(_ sender: NSMenuItem) {
        let on = sender.state != .on
        UserDefaults.standard.set(on, forKey: "nppx.showWhitespace")
        sender.state = on ? .on : .off
        for pane in panes {
            for vc in pane.allTabViewControllers() {
                vc.editor.setWhitespaceVisible(on)
            }
        }
    }

    @objc func menuToggleTrimTrailingWS(_ sender: NSMenuItem) {
        let on = sender.state != .on
        UserDefaults.standard.set(on, forKey: "nppx.trimTrailingWS")
        sender.state = on ? .on : .off
    }

    @objc func menuToggleWordWrap(_ sender: NSMenuItem) {
        let on = sender.state != .on
        UserDefaults.standard.set(on, forKey: "nppx.wordWrap")
        sender.state = on ? .on : .off
        for pane in panes {
            for vc in pane.allTabViewControllers() {
                vc.editor.setWordWrap(on)
            }
        }
    }

    // MARK: - 主题动作

    @objc func menuToggleTheme(_ sender: Any?) {
        ThemeManager.shared.toggle()
        refreshStatusBar()
    }

    /// 主题子菜单选择（representedObject = 主题名）
    @objc func menuSelectTheme(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String,
              let theme = NppThemePreset.all.first(where: { $0.name == name }) else { return }
        ThemeManager.shared.setTheme(theme)
        // 刷新子菜单勾选状态
        for item in (sender.menu?.items ?? []) {
            item.state = item.representedObject as? String == name ? .on : .off
        }
        refreshStatusBar()
    }

    // MARK: - 字体

    /// 字体设置面板（独立 NSPanel，下拉框事件正常）
    @objc func menuFont(_ sender: Any?) {
        let panel = FontSettingsWindowController { [weak self] font in
            FontManager.shared.setFont(font)
            self?.refreshStatusBar()
        }
        // 持有引用防释放（close 后释放）
        fontSettingsPanel = panel
        panel.showWindow(nil)
        if let w = panel.window {
            NSApp.activate(ignoringOtherApps: true)
            w.center()
            w.makeKeyAndOrderFront(nil)
        }
    }

    private var fontSettingsPanel: FontSettingsWindowController?

    // MARK: - 插件动作

    @objc func menuRunLineCounter(_ sender: Any?) { lineCounter.run() }
    @objc func menuRunFileInfo(_ sender: Any?) { fileInfo.run() }

    // MARK: - 宏动作

    @objc func menuStartMacro(_ sender: Any?) {
        guard let tab = currentTab else { return }
        MacroManager.shared.startRecording()
        tab.editor.setMacroRecording(true)
        updateStatus()
    }

    @objc func menuStopMacro(_ sender: Any?) {
        guard let tab = currentTab else { return }
        tab.editor.setMacroRecording(false)
        let count = MacroManager.shared.stopRecording()
        updateStatus()
        let alert = NSAlert()
        alert.messageText = "宏录制完成"
        alert.informativeText = "共录制 \(count) 条命令，可用\"回放宏\"执行"
        alert.runModal()
    }

    @objc func menuPlaybackMacro(_ sender: Any?) {
        guard let tab = currentTab, MacroManager.shared.commandCount > 0 else {
            NSSound.beep()
            return
        }
        MacroManager.shared.playback(to: tab.editor)
        updateStatus()
    }
    @objc func menuGoToLine(_ sender: Any?) {
        guard let tab = currentTab else { return }
        let alert = NSAlert()
        alert.messageText = "转到行"
        alert.addButton(withTitle: "转到")
        alert.addButton(withTitle: "取消")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 180, height: 24))
        field.placeholderString = "行号（1-\(tab.editor.lineCount)）"
        alert.accessoryView = field
        if alert.runModal() == .alertFirstButtonReturn {
            let line = Int(field.stringValue.trimmingCharacters(in: .whitespaces)) ?? 0
            tab.editor.goToLine(line - 1)
        }
    }

    // MARK: - 工具动作

    @objc func menuPrint(_ sender: Any?) {
        guard let tab = currentTab else { return }
        // Scintilla 无打印支持 → 用临时 NSTextView 渲染（等宽字体 + 文档内容）打印
        let textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 600, height: 800))
        textView.string = tab.editor.text
        textView.font = FontManager.shared.currentFont
        let printInfo = NSPrintInfo.shared
        printInfo.orientation = .portrait
        printInfo.horizontalPagination = .fit
        let operation = NSPrintOperation(view: textView, printInfo: printInfo)
        operation.showsPrintPanel = true
        operation.run()
    }

    @objc func menuCompareFiles(_ sender: Any?) {
        let panel1 = NSOpenPanel()
        panel1.message = "选择第一个文件（原文件）"
        panel1.canChooseDirectories = false
        panel1.allowsMultipleSelection = false
        guard panel1.runModal() == .OK, let leftURL = panel1.url else { return }

        let panel2 = NSOpenPanel()
        panel2.message = "选择第二个文件（对比文件）"
        panel2.canChooseDirectories = false
        panel2.allowsMultipleSelection = false
        guard panel2.runModal() == .OK, let rightURL = panel2.url else { return }

        let controller = CompareWindowController(leftURL: leftURL, rightURL: rightURL)
        compareController = controller // 持有防释放
        controller.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func menuTextStats(_ sender: Any?) {
        guard let tab = currentTab else { return }
        let s = tab.editor.textStats()
        let kb = Double(s.fileSizeBytes) / 1024.0
        let msg = """
        字符数：\(s.characters)
        不含空白：\(s.charactersNoSpaces)
        单词数：\(s.words)
        行数：\(s.lines)
        选中字符：\(s.selectedCharacters)
        文件大小：\(kb < 1 ? "\(s.fileSizeBytes) B" : String(format: "%.1f KB", kb))
        """
        let alert = NSAlert()
        alert.messageText = "文本统计 — \(tab.document.displayTitle)"
        alert.informativeText = msg
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    // MARK: - 语言菜单动作

    /// 状态栏语言区点击 → 弹出语言选择菜单
    @objc private func statusBarLangClicked(_ sender: NSClickGestureRecognizer) {
        guard let menu = languageMenu else { return }
        let location = statusBarRight.convert(sender.location(in: statusBarRight), to: nil)
        menu.popUp(positioning: nil, at: location, in: statusBarRight.window?.contentView)
    }

    /// 手动选择语言（语言菜单点击）→ 应用到当前 tab + 持久化 + 刷新状态栏
    @objc func menuSelectLanguage(_ sender: NSMenuItem) {
        guard let tab = currentTab, let lexer = sender.representedObject as? String else { return }
        tab.document.lexerName = lexer
        tab.editor.setLanguage(lexer)
        // 记录手动覆盖（重启恢复时优先于扩展名推导）
        if let path = tab.document.url?.path {
            SessionStore.shared.setLexerOverride(path: path, lexer: lexer)
        }
        // 切到非 markdown → 自动收掉预览面板
        tab.refreshPreviewEligibility()
        updateStatus()
    }

    /// 视图菜单：Markdown 预览开关
    @objc func menuToggleMarkdownPreview(_ sender: NSMenuItem) {
        toggleMarkdownPreview()
        sender.state = (currentTab?.isPreviewEnabled ?? false) ? .on : .off
    }

    /// Markdown 预览开关（菜单项与工具栏按钮共用）
    func toggleMarkdownPreview() {
        guard let tab = currentTab, tab.canPreview else { return }
        tab.setPreviewEnabled(!tab.isPreviewEnabled)
        updateStatus()
    }

    /// 语言菜单勾选同步（updateStatus 中调用）
    private func syncLanguageMenuState() {
        guard let menu = languageMenu else { return }
        let currentLexer = currentTab?.document.lexerName
        for groupItem in menu.items {
            guard let submenu = groupItem.submenu else { continue }
            for item in submenu.items {
                item.state = (item.representedObject as? String) == currentLexer ? .on : .off
            }
        }
    }
}

// MARK: - 文件搜索结果表

extension MainWindowController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        fileSearchResults.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row < fileSearchResults.count else { return nil }
        let r = fileSearchResults[row]
        let id = NSUserInterfaceItemIdentifier("result")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let tf = NSTextField(labelWithString: "")
            tf.font = NSFont.monospacedSystemFont(ofSize: 11, weight: .regular)
            tf.lineBreakMode = .byTruncatingTail
            tf.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(tf)
            cell.textField = tf
            NSLayoutConstraint.activate([
                tf.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                tf.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                tf.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        let lineText = r.lineText.trimmingCharacters(in: .whitespaces)
        cell.textField?.stringValue = "\(r.fileURL.lastPathComponent):\(r.line):\(r.column)  \(lineText)"
        cell.textField?.toolTip = r.fileURL.path
        return cell
    }
}
