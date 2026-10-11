//
//  QuickToolbar.swift
//  窗口内快捷工具栏：常用设置一键入口（字体/主题/Tab 宽度/空白/换行/查找/保存/撤销/重做）
//  与 InWindowMenuBar 同层（窗口内菜单条下方），复用 MainWindowController 既有动作
//
import Cocoa

final class QuickToolbar: NSView {

    // 按钮动作回调（MainWindowController 注入）
    var onFont: (() -> Void)?
    var onFind: (() -> Void)?
    var onSave: (() -> Void)?
    var onUndo: (() -> Void)?
    var onRedo: (() -> Void)?
    // 开关状态（菜单项同步）
    var onToggleWhitespace: (() -> Void)?
    var onToggleWordWrap: (() -> Void)?
    var onToggleMarkdownPreview: (() -> Void)?
    // Tab 宽度变更（值 = 2/4/8）
    var onTabWidthChange: ((Int) -> Void)?

    private let stack = NSStackView()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func setup() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        stack.orientation = .horizontal
        stack.spacing = 6
        stack.edgeInsets = NSEdgeInsets(top: 3, left: 8, bottom: 3, right: 8)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    /// 生成普通按钮
    private func makeButton(_ title: String, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.bezelStyle = .texturedRounded
        b.font = NSFont.systemFont(ofSize: 11)
        return b
    }

    /// 生成开关按钮（显示空白 / 自动换行，点击后勾选态切换）
    private func makeToggleButton(_ title: String, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.setButtonType(.pushOnPushOff)
        b.bezelStyle = .texturedRounded
        b.font = NSFont.systemFont(ofSize: 11)
        return b
    }

    func build() {
        // 字体…
        stack.addArrangedSubview(makeButton("字体…", action: #selector(fontClicked(_:))))
        stack.addArrangedSubview(makeButton("查找", action: #selector(findClicked(_:))))
        stack.addArrangedSubview(makeButton("保存", action: #selector(saveClicked(_:))))
        stack.addArrangedSubview(makeButton("撤销", action: #selector(undoClicked(_:))))
        stack.addArrangedSubview(makeButton("重做", action: #selector(redoClicked(_:))))

        stack.addArrangedSubview(separator())

        // Tab 宽度下拉
        let tabLabel = NSTextField(labelWithString: "Tab 宽度")
        tabLabel.font = NSFont.systemFont(ofSize: 11)
        tabLabel.textColor = .secondaryLabelColor
        stack.addArrangedSubview(tabLabel)
        let tabPopup = NSPopUpButton()
        tabPopup.addItems(withTitles: ["2", "4", "8"])
        tabPopup.font = NSFont.systemFont(ofSize: 11)
        tabPopup.target = self
        tabPopup.action = #selector(tabWidthChanged(_:))
        stack.addArrangedSubview(tabPopup)
        self.tabPopup = tabPopup

        stack.addArrangedSubview(separator())

        // 开关
        let wsBtn = makeToggleButton("显示空白", action: #selector(toggleWhitespaceClicked(_:)))
        stack.addArrangedSubview(wsBtn)
        whitespaceButton = wsBtn
        let wrapBtn = makeToggleButton("自动换行", action: #selector(toggleWordWrapClicked(_:)))
        stack.addArrangedSubview(wrapBtn)
        wrapButton = wrapBtn

        stack.addArrangedSubview(separator())

        // Markdown 预览开关（非 markdown 标签置灰）
        let mdBtn = makeToggleButton("MD 预览", action: #selector(toggleMarkdownPreviewClicked(_:)))
        mdBtn.toolTip = "Markdown 渲染预览（Cmd+Option+P）；仅 .md 标签可用"
        mdBtn.isEnabled = false
        stack.addArrangedSubview(mdBtn)
        markdownButton = mdBtn
    }

    private func separator() -> NSView {
        let v = NSBox()
        v.boxType = .separator
        v.translatesAutoresizingMaskIntoConstraints = false
        v.heightAnchor.constraint(equalToConstant: 18).isActive = true
        return v
    }

    // MARK: - 状态同步

    private var tabPopup: NSPopUpButton?
    private var whitespaceButton: NSButton?
    private var wrapButton: NSButton?
    private var markdownButton: NSButton?

    /// 从 UserDefaults 同步控件状态
    func syncState() {
        let width = UserDefaults.standard.integer(forKey: "nppx.tabWidth")
        let idx = [2, 4, 8].firstIndex(of: width) ?? 1
        tabPopup?.selectItem(at: idx)
        whitespaceButton?.state = UserDefaults.standard.bool(forKey: "nppx.showWhitespace") ? .on : .off
        wrapButton?.state = UserDefaults.standard.bool(forKey: "nppx.wordWrap") ? .on : .off
    }

    /// Markdown 预览按钮：可用性 + 勾选态（随当前标签变化）
    func setMarkdownPreviewState(canUse: Bool, isOn: Bool) {
        markdownButton?.isEnabled = canUse
        markdownButton?.state = isOn ? .on : .off
    }

    // MARK: - 动作

    @objc private func fontClicked(_ sender: Any?) { onFont?() }
    @objc private func findClicked(_ sender: Any?) { onFind?() }
    @objc private func saveClicked(_ sender: Any?) { onSave?() }
    @objc private func undoClicked(_ sender: Any?) { onUndo?() }
    @objc private func redoClicked(_ sender: Any?) { onRedo?() }

    @objc private func tabWidthChanged(_ sender: NSPopUpButton) {
        guard let v = Int(sender.titleOfSelectedItem ?? "") else { return }
        onTabWidthChange?(v)
    }

    @objc private func toggleWhitespaceClicked(_ sender: NSButton) {
        onToggleWhitespace?()
        // 状态翻转（与菜单逻辑一致）
        let newState = sender.state == .on
        UserDefaults.standard.set(newState, forKey: "nppx.showWhitespace")
    }

    @objc private func toggleWordWrapClicked(_ sender: NSButton) {
        onToggleWordWrap?()
        let newState = sender.state == .on
        UserDefaults.standard.set(newState, forKey: "nppx.wordWrap")
    }

    @objc private func toggleMarkdownPreviewClicked(_ sender: NSButton) {
        onToggleMarkdownPreview?()
    }
}
