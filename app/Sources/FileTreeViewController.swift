//
//  FileTreeViewController.swift
//  文件树侧栏：NSOutlineView 浏览目录，点击文件在编辑器打开
//  参考 Notepad++ Folder Tree 面板
//
import Cocoa

final class FileTreeViewController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate {
    private let outlineView = NSOutlineView()
    private let scrollView = NSScrollView()

    /// 点击文件回调（路径 → 窗口层打开）
    var onFileOpen: ((URL) -> Void)?

    /// 根目录（nil = 未打开目录）
    private(set) var rootURL: URL?

    private var directoryContents: [URL] = []

    override func loadView() {
        view = NSView(frame: NSRect(x: 0, y: 0, width: 220, height: 600))

        scrollView.hasVerticalScroller = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.headerView = nil
        outlineView.rowSizeStyle = .small

        scrollView.documentView = outlineView
        view.addSubview(scrollView)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
    }

    // MARK: - 目录加载

    /// 打开目录作为树根
    func openDirectory(_ url: URL) {
        rootURL = url
        reload()
    }

    /// 重新扫描当前目录
    func reload() {
        guard let root = rootURL else {
            directoryContents = []
            outlineView.reloadData()
            return
        }
        do {
            let keys: [URLResourceKey] = [.isDirectoryKey, .isHiddenKey]
            let contents = try FileManager.default.contentsOfDirectory(
                at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]
            )
            directoryContents = contents.sorted {
                ($0.lastPathComponent).localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending
            }
        } catch {
            directoryContents = []
        }
        outlineView.reloadData()
        outlineView.expandItem(nil, expandChildren: false)
    }

    // MARK: - NSOutlineViewDataSource

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        if item == nil { return directoryContents.count }
        guard let url = item as? URL, url.isDirectoryURL else { return 0 }
        return childrenOfDirectory(url).count
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        if item == nil { return directoryContents[index] }
        guard let url = item as? URL else { return directoryContents[index] }
        return childrenOfDirectory(url)[index]
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        guard let url = item as? URL else { return false }
        return url.isDirectoryURL && !childrenOfDirectory(url).isEmpty
    }

    // MARK: - NSOutlineViewDelegate

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let url = item as? URL else { return nil }
        let id = NSUserInterfaceItemIdentifier("FileCell")
        let cell: NSTableCellView
        if let reused = outlineView.makeView(withIdentifier: id, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let textField = NSTextField(labelWithString: "")
            textField.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(textField)
            cell.textField = textField
            NSLayoutConstraint.activate([
                textField.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                textField.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -2),
                textField.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        cell.textField?.stringValue = url.lastPathComponent
        cell.textField?.textColor = url.isDirectoryURL ? .labelColor : .labelColor
        return cell
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        let row = outlineView.selectedRow
        guard row >= 0, let url = outlineView.item(atRow: row) as? URL, !url.isDirectoryURL else { return }
        onFileOpen?(url)
    }

    // MARK: - 工具

    private func childrenOfDirectory(_ url: URL) -> [URL] {
        guard let contents = try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey], options: [.skipsHiddenFiles]
        ) else { return [] }
        return contents.sorted {
            // 目录优先，再按名称
            let d1 = $0.isDirectoryURL, d2 = $1.isDirectoryURL
            if d1 != d2 { return d1 }
            return $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending
        }
    }
}

extension URL {
    var isDirectoryURL: Bool {
        (try? resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
    }
}
