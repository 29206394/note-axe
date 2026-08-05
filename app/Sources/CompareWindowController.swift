//
//  CompareWindowController.swift
//  文件对比窗口：并排两个只读文本视图，差异行背景高亮（红=删/绿=增/黄=改）
//
import Cocoa

final class CompareWindowController: NSWindowController {
    private let leftTextView = NSTextView()
    private let rightTextView = NSTextView()
    private let leftLabel = NSTextField(labelWithString: "")
    private let rightLabel = NSTextField(labelWithString: "")

    convenience init(leftURL: URL, rightURL: URL) {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered, defer: false
        )
        window.title = "文件对比 — \(leftURL.lastPathComponent) ↔ \(rightURL.lastPathComponent)"
        window.center()
        self.init(window: window)

        // 读取内容
        let leftText = (try? String(contentsOf: leftURL, encoding: .utf8)) ?? "(无法读取)"
        let rightText = (try? String(contentsOf: rightURL, encoding: .utf8)) ?? "(无法读取)"
        let diff = DiffEngine.diff(left: leftText, right: rightText)

        leftLabel.stringValue = "\(leftURL.lastPathComponent)（红色=删除 黄色=修改）"
        rightLabel.stringValue = "\(rightURL.lastPathComponent)（绿色=新增 黄色=修改）"
        for label in [leftLabel, rightLabel] {
            label.font = NSFont.systemFont(ofSize: 11, weight: .medium)
            label.textColor = .secondaryLabelColor
        }

        setupTextView(leftTextView)
        setupTextView(rightTextView)
        leftTextView.string = leftText
        rightTextView.string = rightText

        applyDiffHighlights(to: leftTextView, statuses: diff.leftStatus, isLeft: true)
        applyDiffHighlights(to: rightTextView, statuses: diff.rightStatus, isLeft: false)

        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin
        split.translatesAutoresizingMaskIntoConstraints = false

        let leftContainer = makeContainer(textView: leftTextView, label: leftLabel)
        let rightContainer = makeContainer(textView: rightTextView, label: rightLabel)
        split.addArrangedSubview(leftContainer)
        split.addArrangedSubview(rightContainer)
        leftContainer.widthAnchor.constraint(greaterThanOrEqualToConstant: 300).isActive = true
        rightContainer.widthAnchor.constraint(greaterThanOrEqualToConstant: 300).isActive = true

        let content = window.contentView!
        content.addSubview(split)
        NSLayoutConstraint.activate([
            split.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            split.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            split.topAnchor.constraint(equalTo: content.topAnchor),
            split.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
    }

    private func setupTextView(_ tv: NSTextView) {
        tv.isEditable = false
        tv.isSelectable = true
        tv.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        tv.autoresizingMask = [.width]
        tv.textContainerInset = NSSize(width: 6, height: 6)
    }

    private func makeContainer(textView: NSTextView, label: NSTextField) -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let scroll = NSScrollView()
        scroll.documentView = textView
        scroll.hasVerticalScroller = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)
        container.addSubview(scroll)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 4),
            scroll.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        return container
    }

    /// 按行状态给文本加背景色
    private func applyDiffHighlights(to textView: NSTextView, statuses: [DiffResult.DiffLineStatus], isLeft: Bool) {
        guard let textStorage = textView.textStorage else { return }
        let fullRange = NSRange(location: 0, length: textStorage.length)
        textStorage.beginEditing()
        textStorage.removeAttribute(.backgroundColor, range: fullRange)

        let color: (DiffResult.DiffLineStatus) -> NSColor = { status in
            switch status {
            case .same: return .clear
            case .changed: return NSColor.systemYellow.withAlphaComponent(0.35)
            case .removed: return NSColor.systemRed.withAlphaComponent(0.3)   // 仅左
            case .added: return NSColor.systemGreen.withAlphaComponent(0.3)   // 仅右
            }
        }

        // 逐行定位并着色
        var lineStart = 0
        var idx = 0
        let ns = textStorage.string as NSString
        let totalLines = statuses.count
        while lineStart < ns.length && idx < totalLines {
            let lineRange = ns.lineRange(for: NSRange(location: lineStart, length: 0))
            let status = statuses[idx]
            if status != .same {
                textStorage.addAttribute(.backgroundColor, value: color(status), range: lineRange)
            }
            lineStart = NSMaxRange(lineRange)
            idx += 1
        }
        // 最后一行（无换行结尾）
        if idx < totalLines {
            let tailRange = NSRange(location: lineStart, length: ns.length - lineStart)
            let status = statuses[idx]
            if status != .same {
                textStorage.addAttribute(.backgroundColor, value: color(status), range: tailRange)
            }
        }
        textStorage.endEditing()
        textView.scrollToBeginningOfDocument(nil)
    }
}
