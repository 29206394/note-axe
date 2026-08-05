//
//  FontManager.swift
//  编辑器字体管理：字体名/字号持久化 + 全局广播（仿 ThemeManager 模式）
//  字体变更广播名：NppFontChangedNotification
//
import Cocoa

final class FontManager {
    static let shared = FontManager()
    static let fontChangedNotification = Notification.Name("NppFontChanged")

    private let defaultsKey = "nppx.font"

    private(set) var fontName: String
    private(set) var fontSize: Int
    private(set) var bold: Bool
    private(set) var italic: Bool

    private init() {
        // 默认：Menlo 14 常规
        let d = UserDefaults.standard
        fontName = d.string(forKey: defaultsKey + ".name") ?? "Menlo"
        fontSize = d.object(forKey: defaultsKey + ".size") as? Int ?? 14
        bold = d.bool(forKey: defaultsKey + ".bold")
        italic = d.bool(forKey: defaultsKey + ".italic")
    }

    /// 当前字体
    var currentFont: NSFont {
        var traits: NSFontTraitMask = []
        if bold { traits.insert(.boldFontMask) }
        if italic { traits.insert(.italicFontMask) }
        let base = NSFont(name: fontName, size: CGFloat(fontSize)) ?? NSFont.monospacedSystemFont(ofSize: CGFloat(fontSize), weight: .regular)
        return NSFontManager.shared.convert(base, toHaveTrait: traits)
    }

    /// 设置新字体并广播（所有打开的编辑器自动换字体）
    func setFont(_ font: NSFont) {
        let d = UserDefaults.standard
        fontName = font.fontName
        fontSize = max(6, min(72, Int(font.pointSize)))
        let fm = NSFontManager.shared
        bold = fm.traits(of: font).contains(.boldFontMask)
        italic = fm.traits(of: font).contains(.italicFontMask)
        d.set(fontName, forKey: defaultsKey + ".name")
        d.set(fontSize, forKey: defaultsKey + ".size")
        d.set(bold, forKey: defaultsKey + ".bold")
        d.set(italic, forKey: defaultsKey + ".italic")
        NotificationCenter.default.post(name: Self.fontChangedNotification, object: nil)
    }

    /// 应用到编辑器视图（Scintilla style 0-127）
    func applyFont(to view: ScintillaView) {
        view.setFontName(fontName, size: Int32(fontSize), bold: bold, italic: italic)
    }
}
