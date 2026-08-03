//
//  EditorPane.swift
//  分屏 pane：封装一个独立的 NSTabView（对应 Notepad++ 的视图概念）
//  每个 pane 有自己独立的标签组，可同时查看不同文件
//
import Cocoa

final class EditorPane: NSView, NSTabViewDelegate {
    let tabView = NSTabView()
    private var tabs: [EditorTabViewController] = []

    // 状态变化回调（窗口层监听：标题/状态栏刷新）
    var onTabChange: ((EditorPane) -> Void)?
    // 标签关闭后回调（用于检查是否全部 pane 为空）
    var onTabsEmptied: ((EditorPane) -> Void)?

    var currentTab: EditorTabViewController? {
        guard let item = tabView.selectedTabViewItem else { return nil }
        return item.viewController as? EditorTabViewController
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        tabView.delegate = self
        tabView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(tabView)
        NSLayoutConstraint.activate([
            tabView.topAnchor.constraint(equalTo: topAnchor),
            tabView.leadingAnchor.constraint(equalTo: leadingAnchor),
            tabView.trailingAnchor.constraint(equalTo: trailingAnchor),
            tabView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    // MARK: - 标签管理

    @discardableResult
    func addTab(url: URL?, titleOverride: String? = nil, onStatusChange: @escaping (String) -> Void) -> EditorTabViewController {
        let doc = NppDocument(url: url)
        doc.displayTitleOverride = titleOverride
        let vc = EditorTabViewController(document: doc)
        vc.onStatusChange = onStatusChange
        let item = NSTabViewItem(viewController: vc)
        item.label = vc.title ?? doc.displayTitle
        tabView.addTabViewItem(item)
        tabView.selectTabViewItem(item)
        tabs.append(vc)
        return vc
    }

    func closeCurrentTab() -> Bool {
        guard let item = tabView.selectedTabViewItem else { return false }
        let vc = item.viewController as? EditorTabViewController
        // 未保存则确认
        if let vc = vc, vc.editor.isModified {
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
        tabView.removeTabViewItem(item)
        tabs.removeAll { $0 === vc }
        if tabs.isEmpty {
            onTabsEmptied?(self)
        }
        onTabChange?(self)
        return true
    }

    /// 保持至少一个空标签
    func ensurePlaceholderTab(titleOverride: String, onStatusChange: @escaping (String) -> Void) {
        if tabs.isEmpty {
            addTab(url: nil, titleOverride: titleOverride, onStatusChange: onStatusChange)
        }
    }

    /// 所有标签的文档（用于会话保存）
    func allTabDocuments() -> [NppDocument] {
        tabs.map { $0.document }
    }

    // MARK: - NSTabViewDelegate

    func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        onTabChange?(self)
    }
}
