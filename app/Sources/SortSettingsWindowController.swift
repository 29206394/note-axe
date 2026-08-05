//
//  SortSettingsWindowController.swift
//  排序对话框（对标 Notepad++）：升序/降序 + 忽略大小写 + 去重 + 按列排序
//
import Cocoa

final class SortSettingsWindowController: NSWindowController {
    /// 确定回调（参数：升序/忽略大小写/去重/列号/分隔符）
    var onConfirm: ((_ ascending: Bool, _ caseInsensitive: Bool, _ removeDuplicates: Bool, _ column: Int, _ separator: String) -> Void)?

    private let ascendingRadio = NSButton(radioButtonWithTitle: "升序", target: nil, action: nil)
    private let descendingRadio = NSButton(radioButtonWithTitle: "降序", target: nil, action: nil)
    private let caseSensitiveCheck = NSButton(checkboxWithTitle: "区分大小写", target: nil, action: nil)
    private let dedupeCheck = NSButton(checkboxWithTitle: "去除重复行", target: nil, action: nil)
    private let columnCheck = NSButton(checkboxWithTitle: "按列排序", target: nil, action: nil)
    private let columnField = NSTextField(string: "1")
    private let separatorField = NSTextField(string: ",")

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 250),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false
        )
        window.title = "排序"
        self.init(window: window)
    }

    override func windowDidLoad() {
        super.windowDidLoad()
        guard let content = window?.contentView else { return }

        ascendingRadio.state = .on
        descendingRadio.state = .off
        caseSensitiveCheck.state = .off
        dedupeCheck.state = .off
        columnCheck.state = .off
        columnField.isEnabled = false
        separatorField.isEnabled = false
        columnField.placeholderString = "列号（1 基）"
        separatorField.placeholderString = "分隔符"
        columnCheck.target = self
        columnCheck.action = #selector(columnToggled(_:))

        let stack = NSStackView(views: [
            ascendingRadio, descendingRadio,
            caseSensitiveCheck, dedupeCheck,
            columnCheck,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)

        // 列号 + 分隔符行
        let colLabel = NSTextField(labelWithString: "列号:")
        colLabel.font = NSFont.systemFont(ofSize: 12)
        let sepLabel = NSTextField(labelWithString: "分隔符:")
        sepLabel.font = NSFont.systemFont(ofSize: 12)
        let colRow = NSStackView(views: [colLabel, columnField, sepLabel, separatorField])
        colRow.orientation = .horizontal
        colRow.spacing = 6
        colRow.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(colRow)
        columnField.widthAnchor.constraint(equalToConstant: 50).isActive = true
        separatorField.widthAnchor.constraint(equalToConstant: 60).isActive = true

        // 确定/取消
        let okButton = NSButton(title: "排序", target: self, action: #selector(okClicked(_:)))
        okButton.bezelStyle = .rounded
        okButton.keyEquivalent = "\r"
        let cancelButton = NSButton(title: "取消", target: self, action: #selector(cancelClicked(_:)))
        cancelButton.bezelStyle = .rounded
        cancelButton.keyEquivalent = "\u{1b}"
        let btnRow = NSStackView(views: [NSView(), okButton, cancelButton])
        btnRow.orientation = .horizontal
        btnRow.spacing = 8
        btnRow.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(btnRow)
        okButton.widthAnchor.constraint(equalToConstant: 70).isActive = true

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            colRow.topAnchor.constraint(equalTo: stack.bottomAnchor, constant: 10),
            colRow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            btnRow.topAnchor.constraint(equalTo: colRow.bottomAnchor, constant: 14),
            btnRow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            btnRow.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
        ])
    }

    @objc private func columnToggled(_ sender: NSButton) {
        let on = sender.state == .on
        columnField.isEnabled = on
        separatorField.isEnabled = on
    }

    @objc private func okClicked(_ sender: Any?) {
        let ascending = ascendingRadio.state == .on
        let caseInsensitive = caseSensitiveCheck.state == .off
        let dedupe = dedupeCheck.state == .on
        let column = columnCheck.state == .on ? (Int(columnField.stringValue) ?? 1) : 0
        let separator = separatorField.stringValue.isEmpty ? "," : separatorField.stringValue
        onConfirm?(ascending, caseInsensitive, dedupe, column, separator)
        window?.close()
    }

    @objc private func cancelClicked(_ sender: Any?) {
        window?.close()
    }
}
