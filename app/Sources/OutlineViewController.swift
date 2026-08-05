//
//  OutlineViewController.swift
//  函数列表大纲面板：展示当前文档的函数/类定义，点击跳转
//
import Cocoa

final class OutlineViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    private let tableView = NSTableView()
    private let scrollView = NSScrollView()
    private let emptyLabel = NSTextField(labelWithString: "无大纲条目")

    /// 条目点击回调（行号 0 基，供编辑器跳转）
    var onJump: ((Int) -> Void)?

    private var items: [OutlineItem] = []

    override func loadView() {
        let container = NSView()

        // 空态标签
        emptyLabel.font = NSFont.systemFont(ofSize: 12)
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.alignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.isHidden = true

        // 表格
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("outline"))
        col.title = "大纲"
        col.width = 180
        tableView.addTableColumn(col)
        tableView.headerView = nil
        tableView.rowHeight = 20
        tableView.dataSource = self
        tableView.delegate = self
        tableView.translatesAutoresizingMaskIntoConstraints = false

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        container.addSubview(scrollView)
        container.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: container.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
        view = container
    }

    /// 更新大纲内容
    func update(items: [OutlineItem]) {
        self.items = items
        tableView.reloadData()
        emptyLabel.isHidden = !items.isEmpty
        scrollView.isHidden = items.isEmpty
    }

    // MARK: - NSTableViewDataSource

    func numberOfRows(in tableView: NSTableView) -> Int {
        items.count
    }

    // MARK: - NSTableViewDelegate

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard row < items.count else { return nil }
        let item = items[row]
        let id = NSUserInterfaceItemIdentifier("outlineCell")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let label = NSTextField(labelWithString: "")
            label.translatesAutoresizingMaskIntoConstraints = false
            label.lineBreakMode = .byTruncatingTail
            cell.addSubview(label)
            cell.textField = label
            NSLayoutConstraint.activate([
                label.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        // 分类前缀（函数/类 等）
        let prefix: String
        switch item.kind {
        case "函数": prefix = "ƒ "
        case "类": prefix = "◈ "
        case "结构体": prefix = "▣ "
        case "枚举": prefix = "▤ "
        case "协议": prefix = "◇ "
        case "扩展": prefix = "▷ "
        default: prefix = ""
        }
        cell.textField?.stringValue = prefix + item.name
        cell.textField?.toolTip = "第 \(item.line) 行"
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        let row = tableView.selectedRow
        guard row >= 0, row < items.count else { return }
        onJump?(items[row].line - 1)
        // 保持选中但允许再次点击同一行
        tableView.deselectAll(nil)
    }
}
