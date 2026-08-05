//
//  FontSettingsWindowController.swift
//  字体设置独立模态面板（NSPanel，不用 NSAlert——alert 模态会拦截下拉框事件）
//  提供：字体下拉 / 字号下拉 / 粗体斜体 / 实时预览 / 确定取消
//
import Cocoa

final class FontSettingsWindowController: NSWindowController {

    private let fontPop = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 200, height: 26), pullsDown: false)
    private let sizePop = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 80, height: 26), pullsDown: false)
    private let boldCheck = NSButton(checkboxWithTitle: "粗体", target: nil, action: nil)
    private let italicCheck = NSButton(checkboxWithTitle: "斜体", target: nil, action: nil)
    private let preview = NSTextField(labelWithString: "AaBbCc 123 中文预览")
    private var onConfirm: ((NSFont) -> Void)?

    init(onConfirm: @escaping (NSFont) -> Void) {
        self.onConfirm = onConfirm
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 190),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false
        )
        panel.title = "字体设置"
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        super.init(window: panel)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func buildUI() {
        guard let content = window?.contentView else { return }

        // 字体下拉（等宽字体为主）
        let fontNames = ["Menlo", "SF Mono", "Monaco", "Courier New", "Consolas", "Andale Mono", "SF Pro", "Helvetica"]
        fontPop.addItems(withTitles: fontNames)
        if fontNames.contains(FontManager.shared.fontName) {
            fontPop.selectItem(withTitle: FontManager.shared.fontName)
        } else {
            fontPop.addItem(withTitle: FontManager.shared.fontName)
            fontPop.selectItem(withTitle: FontManager.shared.fontName)
        }

        // 字号下拉
        let sizes = [8, 9, 10, 11, 12, 13, 14, 16, 18, 20, 24, 28, 32, 36, 48, 64]
        sizePop.addItems(withTitles: sizes.map { "\($0)" })
        if sizes.contains(FontManager.shared.fontSize) {
            sizePop.selectItem(withTitle: "\(FontManager.shared.fontSize)")
        }

        boldCheck.state = FontManager.shared.bold ? .on : .off
        italicCheck.state = FontManager.shared.italic ? .on : .off
        preview.font = FontManager.shared.currentFont

        // 事件（下拉选择 / checkbox 都刷新预览）
        for c in [fontPop, sizePop, boldCheck, italicCheck] {
            c.target = self
            c.action = #selector(controlChanged(_:))
        }

        // 按钮
        let okButton = NSButton(title: "确定", target: self, action: #selector(okClicked(_:)))
        okButton.bezelStyle = .rounded
        okButton.keyEquivalent = "\r"
        let cancelButton = NSButton(title: "取消", target: self, action: #selector(cancelClicked(_:)))
        cancelButton.bezelStyle = .rounded
        cancelButton.keyEquivalent = "\u{1b}"

        // 布局（手动 frame，简单可靠）
        let labelFont = NSTextField(labelWithString: "字体:")
        let labelSize = NSTextField(labelWithString: "字号:")
        let labelStyle = NSTextField(labelWithString: "样式:")
        let labelPreview = NSTextField(labelWithString: "预览:")
        for l in [labelFont, labelSize, labelStyle, labelPreview] {
            l.frame = NSRect(x: 20, y: 0, width: 50, height: 22)
            l.alignment = .right
            l.font = NSFont.systemFont(ofSize: 12)
        }

        fontPop.frame = NSRect(x: 80, y: 0, width: 200, height: 26)
        sizePop.frame = NSRect(x: 80, y: 0, width: 90, height: 26)
        let styleStack = NSStackView(views: [boldCheck, italicCheck])
        styleStack.orientation = .horizontal
        styleStack.spacing = 12
        styleStack.frame = NSRect(x: 80, y: 0, width: 200, height: 22)
        preview.frame = NSRect(x: 80, y: 0, width: 260, height: 22)
        preview.font = NSFont(name: fontPop.titleOfSelectedItem ?? "Menlo", size: 14)

        // 行布局：y 从上往下
        let rowHeight: CGFloat = 32
        let rows: [(NSView, NSView)] = [
            (labelFont, fontPop),
            (labelSize, sizePop),
            (labelStyle, styleStack),
            (labelPreview, preview),
        ]
        for (i, (label, control)) in rows.enumerated() {
            let y = 190 - CGFloat(i + 1) * rowHeight + 10
            label.frame.origin.y = y
            control.frame.origin.y = y
            content.addSubview(label)
            content.addSubview(control)
        }

        // 按钮底部
        okButton.frame = NSRect(x: 190, y: 12, width: 80, height: 28)
        cancelButton.frame = NSRect(x: 280, y: 12, width: 80, height: 28)
        content.addSubview(okButton)
        content.addSubview(cancelButton)
    }

    @objc private func controlChanged(_ sender: Any?) {
        refreshPreview()
    }

    private func refreshPreview() {
        let name = fontPop.titleOfSelectedItem ?? "Menlo"
        let size = CGFloat(sizePop.titleOfSelectedItem.flatMap(Int.init) ?? 13)
        var traits: NSFontTraitMask = []
        if boldCheck.state == .on { traits.insert(.boldFontMask) }
        if italicCheck.state == .on { traits.insert(.italicFontMask) }
        let base = NSFont(name: name, size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        preview.font = NSFontManager.shared.convert(base, toHaveTrait: traits)
    }

    @objc private func okClicked(_ sender: Any?) {
        let name = fontPop.titleOfSelectedItem ?? "Menlo"
        let size = CGFloat(sizePop.titleOfSelectedItem.flatMap(Int.init) ?? 13)
        var traits: NSFontTraitMask = []
        if boldCheck.state == .on { traits.insert(.boldFontMask) }
        if italicCheck.state == .on { traits.insert(.italicFontMask) }
        let base = NSFont(name: name, size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        let font = NSFontManager.shared.convert(base, toHaveTrait: traits)
        onConfirm?(font)
        window?.close()
    }

    @objc private func cancelClicked(_ sender: Any?) {
        window?.close()
    }
}
