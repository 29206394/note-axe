//
//  MainWindowController.swift
//  主窗口：多标签 + 查找替换面板 + 状态栏 + 文件菜单动作
//
import Cocoa

final class MainWindowController: NSWindowController, NSTabViewDelegate {

    private let tabView = NSTabView()
    private let statusBar = NSTextField(labelWithString: "")
    private let searchBar = NSSearchField()
    private let replaceBar = NSSearchField()
    private let replaceButton = NSButton()
    private let searchBox = NSBox()

    // 每个标签对应一个 EditorTabViewController
    private var tabs: [EditorTabViewController] = []
    private var currentTab: EditorTabViewController? {
        guard let item = tabView.selectedTabViewItem else { return nil }
        return item.viewController as? EditorTabViewController
    }

    private var untitledCount = 0

    // MARK: - 初始化

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false
        )
        window.title = "NppX"
        window.center()
        window.setFrameAutosaveName("NppXMainWindow")
        self.init(window: window)
        setupUI()
        setupMenu()
        newTab()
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

        let searchRow = NSStackView(views: [searchBar, replaceBar, replaceButton])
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

        // 标签视图
        tabView.delegate = self

        // 状态栏
        statusBar.font = NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        statusBar.textColor = .secondaryLabelColor

        // 布局：搜索条 → 标签视图 → 状态栏（纵向栈，搜索条显隐推动 tabView）
        let vStack = NSStackView(views: [searchBox, tabView, statusBar])
        vStack.orientation = .vertical
        vStack.spacing = 0
        vStack.detachesHiddenViews = true

        content.addSubview(vStack)
        vStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            vStack.topAnchor.constraint(equalTo: content.topAnchor),
            vStack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            vStack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            vStack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            tabView.heightAnchor.constraint(greaterThanOrEqualToConstant: 200),
            searchBar.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
            replaceBar.widthAnchor.constraint(greaterThanOrEqualToConstant: 220),
            searchBar.heightAnchor.constraint(equalToConstant: 24),
            replaceBar.heightAnchor.constraint(equalToConstant: 24),
            replaceButton.heightAnchor.constraint(equalToConstant: 24),
        ])
        searchBox.isHidden = true
        // 状态栏文字
        updateStatus()
    }

    // MARK: - 标签管理

    @discardableResult
    func newTab(url: URL? = nil) -> EditorTabViewController {
        let doc = NppDocument(url: url)
        doc.displayTitleOverride = "new \(untitledCount > 0 ? untitledCount : 1)"
        let vc = EditorTabViewController(document: doc)
        vc.onStatusChange = { [weak self] _ in
            self?.updateStatus()
        }
        let item = NSTabViewItem(viewController: vc)
        item.label = vc.title ?? doc.displayTitle
        tabView.addTabViewItem(item)
        tabView.selectTabViewItem(item)
        tabs.append(vc)
        untitledCount += 1
        updateStatus()
        return vc
    }

    func closeTab() {
        guard let item = tabView.selectedTabViewItem else { return }
        let vc = item.viewController as? EditorTabViewController
        // 未保存则确认（P0：简单确认）
        if let vc = vc, vc.editor.isModified {
            let alert = NSAlert()
            alert.messageText = "\(vc.document.displayTitle) 有未保存的修改"
            alert.informativeText = "要保存更改吗？"
            alert.addButton(withTitle: "保存")
            alert.addButton(withTitle: "不保存")
            alert.addButton(withTitle: "取消")
            let resp = alert.runModal()
            if resp == .alertFirstButtonReturn {
                do {
                    try saveCurrentDocument()
                } catch {
                    return // 取消保存则不关闭
                }
            } else if resp == .alertThirdButtonReturn {
                return
            }
        }
        tabView.removeTabViewItem(item)
        tabs.removeAll { $0 === vc }
        if tabs.isEmpty {
            newTab() // 保持至少一个空标签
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

    @objc private func searchBarAction(_ sender: NSSearchField) {
        findNext()
    }

    func findNext() {
        guard let tab = currentTab, !searchBar.stringValue.isEmpty else { return }
        let needle = searchBar.stringValue
        let selEnd = Int(tab.editor.view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0))
        if let range = tab.editor.findNext(needle, fromBytePos: selEnd) {
            updateStatus()
        } else {
            // 从头再找（wrap）
            if let range = tab.editor.findNext(needle, fromBytePos: 0) {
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
        // 若当前选中内容 == needle，替换之；否则先查找
        let selStart = Int(tab.editor.view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0))
        let selEnd = Int(tab.editor.view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0))
        let selectedLen = selEnd - selStart
        let needleLen = needle.utf8.count
        if selectedLen == needleLen {
            // 选中处即目标：替换当前命中
            _ = tab.editor.view.message(UInt32(SCI.SETTARGETSTART), wParam: UInt(selStart), lParam: 0)
            _ = tab.editor.view.message(UInt32(SCI.SETTARGETEND), wParam: UInt(selEnd), lParam: 0)
            let replBytes = Array(replacement.utf8)
            replBytes.withUnsafeBufferPointer { buf in
                let ptr = buf.baseAddress!
                _ = tab.editor.view.message(UInt32(SCI.REPLACETARGET), wParam: UInt(replBytes.count), lParam: Int(bitPattern: ptr))
            }
        }
        // 查找下一个
        findNext()
        updateStatus()
    }

    @objc private func replaceAllAction(_ sender: NSButton) {
        guard let tab = currentTab, !searchBar.stringValue.isEmpty else { return }
        let needle = searchBar.stringValue
        let replacement = replaceBar.stringValue
        let count = tab.editor.replaceAll(needle, with: replacement)
        updateStatus()
        let alert = NSAlert()
        alert.messageText = "替换完成"
        alert.informativeText = "共替换 \(count) 处"
        alert.runModal()
    }

    // MARK: - 状态栏

    func updateStatus() {
        guard let tab = currentTab else {
            statusBar.stringValue = ""
            return
        }
        let line = tab.editor.currentLine + 1
        let col = tab.editor.currentColumn + 1
        let len = tab.editor.length
        let lang = tab.document.lexerName ?? "plain text"
        let enc = tab.document.encoding.displayName
        let mod = tab.editor.isModified ? "●" : ""
        statusBar.stringValue = "行 \(line) : 列 \(col)    长度 \(len)    \(enc)    语言: \(lang) \(mod)"
        window?.title = tab.document.displayTitle + (tab.editor.isModified ? " ●" : "") + " — NppX"
    }

    // MARK: - NSTabViewDelegate

    func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        updateStatus()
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
        let fileMenu = NSMenu(title: "文件")
        fileItem.submenu = fileMenu
        menuItem(fileMenu, "新建", #selector(menuNewTab(_:)), "n")
        menuItem(fileMenu, "打开…", #selector(menuOpen(_:)), "o")
        fileMenu.addItem(.separator())
        menuItem(fileMenu, "保存", #selector(menuSave(_:)), "s")
        menuItem(fileMenu, "另存为…", #selector(menuSaveAs(_:)), "S")
        fileMenu.addItem(.separator())
        menuItem(fileMenu, "关闭标签", #selector(menuCloseTab(_:)), "w")

        // 编辑菜单
        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "编辑")
        editItem.submenu = editMenu
        menuItem(editMenu, "撤销", #selector(menuUndo(_:)), "z")
        menuItem(editMenu, "重做", #selector(menuRedo(_:)), "Z")
        editMenu.addItem(.separator())
        menuItem(editMenu, "剪切", #selector(menuCut(_:)), "x")
        menuItem(editMenu, "复制", #selector(menuCopy(_:)), "c")
        menuItem(editMenu, "粘贴", #selector(menuPaste(_:)), "v")
        menuItem(editMenu, "全选", #selector(menuSelectAll(_:)), "a")
        editMenu.addItem(.separator())
        menuItem(editMenu, "查找", #selector(menuFind(_:)), "f")
        menuItem(editMenu, "查找下一个", #selector(menuFindNext(_:)), "g")

        // 转到菜单
        let goItem = NSMenuItem()
        mainMenu.addItem(goItem)
        let goMenu = NSMenu(title: "转到")
        goItem.submenu = goMenu
        menuItem(goMenu, "转到行…", #selector(menuGoToLine(_:)), "l")

        // 窗口菜单（必须，否则窗口关闭/最小化快捷键异常）
        let winItem = NSMenuItem()
        mainMenu.addItem(winItem)
        let winMenu = NSMenu(title: "窗口")
        winItem.submenu = winMenu
        winMenu.addItem(withTitle: "最小化", action: #selector(NSWindow.miniaturize(_:)), keyEquivalent: "m")

        NSApp.mainMenu = mainMenu
    }

    // MARK: - 菜单动作

    @objc func menuNewTab(_ sender: Any?) { newTab() }
    @objc func menuOpen(_ sender: Any?) { openDocument() }
    @objc func menuSave(_ sender: Any?) {
        try? saveCurrentDocument()
    }
    @objc func menuSaveAs(_ sender: Any?) {
        try? saveAsCurrentDocument()
    }
    @objc func menuCloseTab(_ sender: Any?) { closeTab() }
    @objc func menuUndo(_ sender: Any?) { currentTab?.editor.undo(); updateStatus() }
    @objc func menuRedo(_ sender: Any?) { currentTab?.editor.redo(); updateStatus() }
    @objc func menuCut(_ sender: Any?) { currentTab?.editor.cut() }
    @objc func menuCopy(_ sender: Any?) { currentTab?.editor.copy() }
    @objc func menuPaste(_ sender: Any?) { currentTab?.editor.paste(); updateStatus() }
    @objc func menuSelectAll(_ sender: Any?) { currentTab?.editor.selectAll() }
    @objc func menuFind(_ sender: Any?) { showFindBar() }
    @objc func menuFindNext(_ sender: Any?) { findNext() }
    @objc func menuGoToLine(_ sender: Any?) {
        guard let tab = currentTab else { return }
        let alert = NSAlert()
        alert.messageText = "转到行"
        alert.addButton(withTitle: "确定")
        alert.addButton(withTitle: "取消")
        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        input.stringValue = "1"
        alert.accessoryView = input
        if alert.runModal() == .alertFirstButtonReturn, let n = Int(input.stringValue) {
            tab.editor.goToLine(n - 1)
            updateStatus()
        }
    }
}
