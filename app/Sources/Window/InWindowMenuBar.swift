//
//  InWindowMenuBar.swift
//  窗口内菜单栏（Windows 风格）：横向菜单标题 + 点击弹出 NSMenu
//  与屏幕顶部系统菜单共享同一批 NSMenu 实例（MainWindowController 注入）
//
import Cocoa

final class InWindowMenuBar: NSView {

    /// 菜单项：标题 → NSMenu（点击弹出）
    private var menus: [(title: String, menu: NSMenu)] = []
    private var titleButtons: [NSButton] = []
    private var activeButton: NSButton?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// 设置菜单（标题 + 菜单实例）
    func setMenus(_ menus: [(String, NSMenu)]) {
        self.menus = menus
        rebuild()
    }

    private func rebuild() {
        for b in titleButtons { b.removeFromSuperview() }
        titleButtons = []

        var x: CGFloat = 4
        let h = bounds.height
        for (title, _) in menus {
            let b = NSButton(title: title, target: self, action: #selector(menuTitleClicked(_:)))
            b.setButtonType(.momentaryChange)
            b.bezelStyle = .inline
            b.isBordered = false
            b.font = NSFont.systemFont(ofSize: 13)
            b.frame = NSRect(x: x, y: 0, width: 70, height: h)
            b.target = self
            b.action = #selector(menuTitleClicked(_:))
            addSubview(b)
            titleButtons.append(b)
            x += 74
        }
    }

    override func layout() {
        super.layout()
        rebuild()
    }

    /// 点击菜单标题 → 在按钮下方弹出对应菜单
    @objc private func menuTitleClicked(_ sender: NSButton) {
        guard let idx = titleButtons.firstIndex(of: sender), idx < menus.count else { return }
        let menu = menus[idx].menu
        // 定位弹出点：按钮左下角
        let popupPoint = NSPoint(x: sender.frame.minX, y: sender.frame.minY)
        activeButton = sender
        sender.state = .on
        menu.popUp(positioning: nil, at: popupPoint, in: self)
        sender.state = .off
        activeButton = nil
    }
}
