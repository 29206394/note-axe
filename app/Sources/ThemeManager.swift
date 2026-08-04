//
//  ThemeManager.swift
//  主题管理：亮色/暗色配色 + 全局切换广播
//  应用范围：编辑器（背景/前景/行号/当前行/选区/光标）、自绘标签栏、状态栏
//
import Cocoa

/// 主题配色定义
struct NppTheme {
    let name: String
    let isDark: Bool

    // 编辑器
    let editorBG: NSColor
    let editorFG: NSColor
    let lineNumberFG: NSColor
    let lineNumberBG: NSColor
    let caretLineBG: NSColor
    let selectionBG: NSColor
    let selectionFG: NSColor
    let caretFG: NSColor

    // 自绘标签栏
    let tabBarBG: NSColor
    let tabActiveBG: NSColor
    let tabActiveFG: NSColor
    let tabInactiveFG: NSColor
    let tabSeparator: NSColor

    // 括号匹配高亮
    let braceMatchFG: NSColor
    let braceMatchBG: NSColor

    // 状态栏
    let statusText: NSColor
}

enum NppThemePreset {
    /// 亮色（默认）
    static let light = NppTheme(
        name: "亮色",
        isDark: false,
        editorBG: NSColor(calibratedWhite: 1.0, alpha: 1.0),
        editorFG: NSColor(calibratedWhite: 0.0, alpha: 1.0),
        lineNumberFG: NSColor(calibratedWhite: 0.53, alpha: 1.0),
        lineNumberBG: NSColor(calibratedWhite: 0.96, alpha: 1.0),
        caretLineBG: NSColor(calibratedWhite: 0.94, alpha: 1.0),
        selectionBG: NSColor(srgbRed: 0.68, green: 0.84, blue: 1.0, alpha: 1.0),
        selectionFG: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 1.0),
        caretFG: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 1.0),
        tabBarBG: NSColor(calibratedWhite: 0.94, alpha: 1.0),
        tabActiveBG: NSColor(calibratedWhite: 1.0, alpha: 1.0),
        tabActiveFG: NSColor(calibratedWhite: 0.0, alpha: 1.0),
        tabInactiveFG: NSColor(calibratedWhite: 0.4, alpha: 1.0),
        tabSeparator: NSColor(calibratedWhite: 0.82, alpha: 1.0),
        braceMatchFG: NSColor(calibratedWhite: 0.0, alpha: 1.0),
        braceMatchBG: NSColor(srgbRed: 1.0, green: 0.85, blue: 0.35, alpha: 1.0),
        statusText: NSColor(calibratedWhite: 0.33, alpha: 1.0)
    )

    /// 暗色（类 VS Code Dark+）
    static let dark = NppTheme(
        name: "暗色",
        isDark: true,
        editorBG: NSColor(srgbRed: 0.118, green: 0.118, blue: 0.118, alpha: 1.0),   // #1E1E1E
        editorFG: NSColor(srgbRed: 0.831, green: 0.831, blue: 0.831, alpha: 1.0),   // #D4D4D4
        lineNumberFG: NSColor(srgbRed: 0.522, green: 0.522, blue: 0.522, alpha: 1.0),
        lineNumberBG: NSColor(srgbRed: 0.118, green: 0.118, blue: 0.118, alpha: 1.0),
        caretLineBG: NSColor(srgbRed: 0.157, green: 0.157, blue: 0.157, alpha: 1.0),
        selectionBG: NSColor(srgbRed: 0.149, green: 0.31, blue: 0.471, alpha: 1.0),
        selectionFG: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        caretFG: NSColor(srgbRed: 0.682, green: 0.682, blue: 0.678, alpha: 1.0),
        tabBarBG: NSColor(srgbRed: 0.176, green: 0.176, blue: 0.176, alpha: 1.0),
        tabActiveBG: NSColor(srgbRed: 0.118, green: 0.118, blue: 0.118, alpha: 1.0),
        tabActiveFG: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        tabInactiveFG: NSColor(srgbRed: 0.616, green: 0.616, blue: 0.616, alpha: 1.0),
        tabSeparator: NSColor(srgbRed: 0.22, green: 0.22, blue: 0.22, alpha: 1.0),
        braceMatchFG: NSColor(srgbRed: 0.1, green: 0.1, blue: 0.1, alpha: 1.0),
        braceMatchBG: NSColor(srgbRed: 0.35, green: 0.55, blue: 0.8, alpha: 1.0),
        statusText: NSColor(srgbRed: 0.68, green: 0.68, blue: 0.68, alpha: 1.0)
    )
}

/// 主题管理器：单例，持有当前主题，切换时广播通知
final class ThemeManager {
    static let shared = ThemeManager()
    static let themeChangedNotification = Notification.Name("NppXThemeChanged")

    private let defaultsKey = "nppx.theme.dark"
    private(set) var current: NppTheme

    private init() {
        let useDark = UserDefaults.standard.bool(forKey: defaultsKey)
        current = useDark ? NppThemePreset.dark : NppThemePreset.light
    }

    var isDark: Bool { current.isDark }

    /// 切换主题并广播（所有 EditorView / TabBarView / 状态栏监听响应）
    func toggle() {
        setDark(!current.isDark)
    }

    func setDark(_ dark: Bool) {
        current = dark ? NppThemePreset.dark : NppThemePreset.light
        UserDefaults.standard.set(dark, forKey: defaultsKey)
        NotificationCenter.default.post(name: Self.themeChangedNotification, object: nil)
    }

    // MARK: - 颜色工具

    /// NSColor → Scintilla 0xBBGGRR 格式
    static func scintillaColor(_ color: NSColor) -> Int {
        let c = color.usingColorSpace(.sRGB) ?? color
        let r = Int((c.redComponent * 255).rounded())
        let g = Int((c.greenComponent * 255).rounded())
        let b = Int((c.blueComponent * 255).rounded())
        return (b << 16) | (g << 8) | r
    }
}
