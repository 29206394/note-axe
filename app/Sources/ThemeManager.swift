//
//  ThemeManager.swift
//  主题管理：多主题（亮/暗/护眼）+ 全局切换广播
//  应用范围：编辑器（背景/前景/行号/当前行/选区/光标/语法高亮）、自绘标签栏、状态栏
//
import Cocoa

/// 语法高亮配色（Lexilla style 位映射）
struct SyntaxColors {
    let keyword: NSColor    // style 5/7/16/17（关键字）
    let string: NSColor     // style 6/9/12（字符串）
    let comment: NSColor    // style 2/3（注释）
    let number: NSColor     // style 4（数字）
    let operatorChar: NSColor // style 10（操作符）
    let identifier: NSColor // style 11（标识符/函数名）
}

/// 主题配色定义
struct NppTheme {
    let name: String
    let displayName: String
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

    // 语法高亮
    let syntax: SyntaxColors
}

/// 预设主题集合（主题名 = 持久化键值）
enum NppThemePreset {
    static let all: [NppTheme] = [light, solarizedLight, dark, graphite, oneDark, vimDark, solarizedDark]

    /// 亮色（默认）
    static let light = NppTheme(
        name: "light",
        displayName: "亮色",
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
        statusText: NSColor(calibratedWhite: 0.33, alpha: 1.0),
        syntax: SyntaxColors(
            keyword: NSColor(srgbRed: 0.0, green: 0.0, blue: 0.8, alpha: 1.0),      // 蓝
            string: NSColor(srgbRed: 0.8, green: 0.13, blue: 0.13, alpha: 1.0),      // 红
            comment: NSColor(srgbRed: 0.13, green: 0.55, blue: 0.13, alpha: 1.0),    // 绿
            number: NSColor(srgbRed: 0.55, green: 0.27, blue: 0.07, alpha: 1.0),     // 橙棕
            operatorChar: NSColor(srgbRed: 0.3, green: 0.3, blue: 0.3, alpha: 1.0),  // 灰
            identifier: NSColor(srgbRed: 0.1, green: 0.35, blue: 0.6, alpha: 1.0)    // 深蓝
        )
    )

    /// Solarized Light（护眼浅色）
    static let solarizedLight = NppTheme(
        name: "solarized-light",
        displayName: "Solarized Light",
        isDark: false,
        editorBG: NSColor(srgbRed: 0.996, green: 0.965, blue: 0.890, alpha: 1.0),  // #FDF6E3
        editorFG: NSColor(srgbRed: 0.263, green: 0.353, blue: 0.416, alpha: 1.0),  // #586E75
        lineNumberFG: NSColor(srgbRed: 0.533, green: 0.600, blue: 0.608, alpha: 1.0), // #839496
        lineNumberBG: NSColor(srgbRed: 0.929, green: 0.875, blue: 0.788, alpha: 1.0), // #EEE8D5
        caretLineBG: NSColor(srgbRed: 0.929, green: 0.875, blue: 0.788, alpha: 1.0),
        selectionBG: NSColor(srgbRed: 0.702, green: 0.788, blue: 0.792, alpha: 1.0), // #B3C6C7
        selectionFG: NSColor(srgbRed: 0.263, green: 0.353, blue: 0.416, alpha: 1.0),
        caretFG: NSColor(srgbRed: 0.129, green: 0.216, blue: 0.275, alpha: 1.0),   // #21313F
        tabBarBG: NSColor(srgbRed: 0.929, green: 0.875, blue: 0.788, alpha: 1.0),
        tabActiveBG: NSColor(srgbRed: 0.996, green: 0.965, blue: 0.890, alpha: 1.0),
        tabActiveFG: NSColor(srgbRed: 0.129, green: 0.216, blue: 0.275, alpha: 1.0),
        tabInactiveFG: NSColor(srgbRed: 0.533, green: 0.600, blue: 0.608, alpha: 1.0),
        tabSeparator: NSColor(srgbRed: 0.812, green: 0.773, blue: 0.690, alpha: 1.0), // #CFC7B0
        braceMatchFG: NSColor(srgbRed: 0.129, green: 0.216, blue: 0.275, alpha: 1.0),
        braceMatchBG: NSColor(srgbRed: 0.718, green: 0.353, blue: 0.427, alpha: 1.0), // #B7544B 底
        statusText: NSColor(srgbRed: 0.439, green: 0.502, blue: 0.514, alpha: 1.0), // #707C80
        syntax: SyntaxColors(
            keyword: NSColor(srgbRed: 0.129, green: 0.396, blue: 0.675, alpha: 1.0),  // #216AAC 蓝
            string: NSColor(srgbRed: 0.600, green: 0.282, blue: 0.275, alpha: 1.0),   // #994847 红
            comment: NSColor(srgbRed: 0.533, green: 0.600, blue: 0.608, alpha: 1.0),  // #839496 灰
            number: NSColor(srgbRed: 0.631, green: 0.373, blue: 0.157, alpha: 1.0),   // #A15F28 橙
            operatorChar: NSColor(srgbRed: 0.439, green: 0.502, blue: 0.514, alpha: 1.0),
            identifier: NSColor(srgbRed: 0.545, green: 0.294, blue: 0.455, alpha: 1.0) // #8B4B74 紫
        )
    )

    /// 暗色（类 VS Code Dark+）
    static let dark = NppTheme(
        name: "dark",
        displayName: "暗色",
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
        statusText: NSColor(srgbRed: 0.68, green: 0.68, blue: 0.68, alpha: 1.0),
        syntax: SyntaxColors(
            keyword: NSColor(srgbRed: 0.29, green: 0.51, blue: 0.9, alpha: 1.0),     // #4A82E6 亮蓝
            string: NSColor(srgbRed: 0.85, green: 0.58, blue: 0.5, alpha: 1.0),      // #D99480 橙红
            comment: NSColor(srgbRed: 0.42, green: 0.55, blue: 0.37, alpha: 1.0),    // #6B8D5E 灰绿
            number: NSColor(srgbRed: 0.75, green: 0.66, blue: 0.32, alpha: 1.0),     // #BFA852 黄
            operatorChar: NSColor(srgbRed: 0.63, green: 0.63, blue: 0.63, alpha: 1.0),
            identifier: NSColor(srgbRed: 0.58, green: 0.78, blue: 0.95, alpha: 1.0)  // #94C7F2 淡蓝
        )
    )

    /// 灰色暗色（石墨灰，类 GitHub Dark 灰调）
    static let graphite = NppTheme(
        name: "graphite",
        displayName: "石墨灰",
        isDark: true,
        editorBG: NSColor(srgbRed: 0.137, green: 0.145, blue: 0.165, alpha: 1.0),  // #232530
        editorFG: NSColor(srgbRed: 0.87, green: 0.875, blue: 0.89, alpha: 1.0),    // #DEDFE3
        lineNumberFG: NSColor(srgbRed: 0.42, green: 0.44, blue: 0.48, alpha: 1.0),
        lineNumberBG: NSColor(srgbRed: 0.137, green: 0.145, blue: 0.165, alpha: 1.0),
        caretLineBG: NSColor(srgbRed: 0.18, green: 0.19, blue: 0.215, alpha: 1.0), // #2E3037
        selectionBG: NSColor(srgbRed: 0.29, green: 0.36, blue: 0.48, alpha: 1.0),  // #4A5C7A
        selectionFG: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        caretFG: NSColor(srgbRed: 0.87, green: 0.875, blue: 0.89, alpha: 1.0),
        tabBarBG: NSColor(srgbRed: 0.173, green: 0.184, blue: 0.208, alpha: 1.0),  // #2C2F35
        tabActiveBG: NSColor(srgbRed: 0.137, green: 0.145, blue: 0.165, alpha: 1.0),
        tabActiveFG: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        tabInactiveFG: NSColor(srgbRed: 0.55, green: 0.57, blue: 0.61, alpha: 1.0),
        tabSeparator: NSColor(srgbRed: 0.24, green: 0.25, blue: 0.28, alpha: 1.0),
        braceMatchFG: NSColor(srgbRed: 0.9, green: 0.9, blue: 0.9, alpha: 1.0),
        braceMatchBG: NSColor(srgbRed: 0.36, green: 0.5, blue: 0.68, alpha: 1.0),  // #5C80AD
        statusText: NSColor(srgbRed: 0.55, green: 0.57, blue: 0.61, alpha: 1.0),
        syntax: SyntaxColors(
            keyword: NSColor(srgbRed: 0.56, green: 0.65, blue: 0.95, alpha: 1.0),  // #8FA6F2 淡蓝
            string: NSColor(srgbRed: 0.72, green: 0.59, blue: 0.46, alpha: 1.0),   // #B89675 卡其
            comment: NSColor(srgbRed: 0.48, green: 0.52, blue: 0.57, alpha: 1.0),  // #7A858F 灰
            number: NSColor(srgbRed: 0.82, green: 0.62, blue: 0.42, alpha: 1.0),   // #D19E6B 橙
            operatorChar: NSColor(srgbRed: 0.65, green: 0.67, blue: 0.71, alpha: 1.0),
            identifier: NSColor(srgbRed: 0.62, green: 0.78, blue: 0.88, alpha: 1.0) // #9EC7E0 浅青
        )
    )

    /// One Dark（Atom 风格）
    static let oneDark = NppTheme(
        name: "one-dark",
        displayName: "One Dark",
        isDark: true,
        editorBG: NSColor(srgbRed: 0.129, green: 0.149, blue: 0.18, alpha: 1.0),    // #21252B
        editorFG: NSColor(srgbRed: 0.702, green: 0.718, blue: 0.749, alpha: 1.0),   // #B3B7C0
        lineNumberFG: NSColor(srgbRed: 0.322, green: 0.353, blue: 0.42, alpha: 1.0), // #525A68
        lineNumberBG: NSColor(srgbRed: 0.129, green: 0.149, blue: 0.18, alpha: 1.0),
        caretLineBG: NSColor(srgbRed: 0.157, green: 0.18, blue: 0.216, alpha: 1.0), // #282E36
        selectionBG: NSColor(srgbRed: 0.275, green: 0.353, blue: 0.478, alpha: 1.0), // #46617A
        selectionFG: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        caretFG: NSColor(srgbRed: 0.682, green: 0.69, blue: 0.722, alpha: 1.0),
        tabBarBG: NSColor(srgbRed: 0.173, green: 0.2, blue: 0.235, alpha: 1.0),     // #2C3340
        tabActiveBG: NSColor(srgbRed: 0.129, green: 0.149, blue: 0.18, alpha: 1.0),
        tabActiveFG: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        tabInactiveFG: NSColor(srgbRed: 0.478, green: 0.51, blue: 0.569, alpha: 1.0), // #7A8291
        tabSeparator: NSColor(srgbRed: 0.216, green: 0.247, blue: 0.29, alpha: 1.0),
        braceMatchFG: NSColor(srgbRed: 0.9, green: 0.9, blue: 0.9, alpha: 1.0),
        braceMatchBG: NSColor(srgbRed: 0.278, green: 0.439, blue: 0.667, alpha: 1.0), // #4770AA
        statusText: NSColor(srgbRed: 0.478, green: 0.51, blue: 0.569, alpha: 1.0),
        syntax: SyntaxColors(
            keyword: NSColor(srgbRed: 0.78, green: 0.44, blue: 0.83, alpha: 1.0),    // #C678DD 紫
            string: NSColor(srgbRed: 0.62, green: 0.78, blue: 0.38, alpha: 1.0),     // #98C379 绿
            comment: NSColor(srgbRed: 0.42, green: 0.47, blue: 0.54, alpha: 1.0),    // #6B7280 灰
            number: NSColor(srgbRed: 0.91, green: 0.56, blue: 0.34, alpha: 1.0),     // #E8A052 橙
            operatorChar: NSColor(srgbRed: 0.56, green: 0.58, blue: 0.62, alpha: 1.0),
            identifier: NSColor(srgbRed: 0.44, green: 0.67, blue: 0.92, alpha: 1.0)  // #71AEEB 蓝
        )
    )

    /// Vim Dark（类 Vim 深色）
    static let vimDark = NppTheme(
        name: "vim-dark",
        displayName: "Vim Dark",
        isDark: true,
        editorBG: NSColor(srgbRed: 0.031, green: 0.031, blue: 0.043, alpha: 1.0),   // #08080B
        editorFG: NSColor(srgbRed: 0.745, green: 0.745, blue: 0.745, alpha: 1.0),   // #BEBEBE
        lineNumberFG: NSColor(srgbRed: 0.314, green: 0.314, blue: 0.353, alpha: 1.0), // #50505A
        lineNumberBG: NSColor(srgbRed: 0.031, green: 0.031, blue: 0.043, alpha: 1.0),
        caretLineBG: NSColor(srgbRed: 0.075, green: 0.075, blue: 0.098, alpha: 1.0), // #131319
        selectionBG: NSColor(srgbRed: 0.21, green: 0.30, blue: 0.42, alpha: 1.0),
        selectionFG: NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0),
        caretFG: NSColor(srgbRed: 0.78, green: 0.80, blue: 0.82, alpha: 1.0),
        tabBarBG: NSColor(srgbRed: 0.055, green: 0.055, blue: 0.071, alpha: 1.0),   // #0E0E12
        tabActiveBG: NSColor(srgbRed: 0.031, green: 0.031, blue: 0.043, alpha: 1.0),
        tabActiveFG: NSColor(srgbRed: 0.9, green: 0.9, blue: 0.9, alpha: 1.0),
        tabInactiveFG: NSColor(srgbRed: 0.42, green: 0.42, blue: 0.46, alpha: 1.0),
        tabSeparator: NSColor(srgbRed: 0.09, green: 0.09, blue: 0.11, alpha: 1.0),
        braceMatchFG: NSColor(srgbRed: 0.9, green: 0.9, blue: 0.9, alpha: 1.0),
        braceMatchBG: NSColor(srgbRed: 0.25, green: 0.42, blue: 0.65, alpha: 1.0),
        statusText: NSColor(srgbRed: 0.42, green: 0.42, blue: 0.46, alpha: 1.0),
        syntax: SyntaxColors(
            keyword: NSColor(srgbRed: 0.62, green: 0.48, blue: 0.90, alpha: 1.0),   // #9E7AE6 紫
            string: NSColor(srgbRed: 0.76, green: 0.46, blue: 0.40, alpha: 1.0),    // #C27566 砖红
            comment: NSColor(srgbRed: 0.36, green: 0.42, blue: 0.47, alpha: 1.0),   // #5C6B78 蓝灰
            number: NSColor(srgbRed: 0.83, green: 0.61, blue: 0.31, alpha: 1.0),    // #D49C4F 金
            operatorChar: NSColor(srgbRed: 0.58, green: 0.58, blue: 0.62, alpha: 1.0),
            identifier: NSColor(srgbRed: 0.55, green: 0.72, blue: 0.88, alpha: 1.0) // #8CB8E0 淡蓝
        )
    )

    /// Solarized Dark
    static let solarizedDark = NppTheme(
        name: "solarized-dark",
        displayName: "Solarized Dark",
        isDark: true,
        editorBG: NSColor(srgbRed: 0.0, green: 0.169, blue: 0.212, alpha: 1.0),     // #002B36
        editorFG: NSColor(srgbRed: 0.533, green: 0.6, blue: 0.608, alpha: 1.0),     // #839496
        lineNumberFG: NSColor(srgbRed: 0.353, green: 0.42, blue: 0.427, alpha: 1.0), // #5A6A70
        lineNumberBG: NSColor(srgbRed: 0.0, green: 0.169, blue: 0.212, alpha: 1.0),
        caretLineBG: NSColor(srgbRed: 0.027, green: 0.211, blue: 0.259, alpha: 1.0), // #073642
        selectionBG: NSColor(srgbRed: 0.353, green: 0.42, blue: 0.427, alpha: 1.0), // #5A6A70
        selectionFG: NSColor(srgbRed: 0.929, green: 0.875, blue: 0.788, alpha: 1.0), // #EEE8D5
        caretFG: NSColor(srgbRed: 0.929, green: 0.875, blue: 0.788, alpha: 1.0),
        tabBarBG: NSColor(srgbRed: 0.027, green: 0.211, blue: 0.259, alpha: 1.0),
        tabActiveBG: NSColor(srgbRed: 0.0, green: 0.169, blue: 0.212, alpha: 1.0),
        tabActiveFG: NSColor(srgbRed: 0.929, green: 0.875, blue: 0.788, alpha: 1.0),
        tabInactiveFG: NSColor(srgbRed: 0.439, green: 0.502, blue: 0.514, alpha: 1.0), // #707C80
        tabSeparator: NSColor(srgbRed: 0.086, green: 0.29, blue: 0.35, alpha: 1.0),  // #164A59
        braceMatchFG: NSColor(srgbRed: 0.929, green: 0.875, blue: 0.788, alpha: 1.0),
        braceMatchBG: NSColor(srgbRed: 0.718, green: 0.353, blue: 0.427, alpha: 1.0),
        statusText: NSColor(srgbRed: 0.439, green: 0.502, blue: 0.514, alpha: 1.0),
        syntax: SyntaxColors(
            keyword: NSColor(srgbRed: 0.129, green: 0.545, blue: 0.769, alpha: 1.0),  // #218BB9 蓝
            string: NSColor(srgbRed: 0.71, green: 0.42, blue: 0.38, alpha: 1.0),      // #B56A61 红
            comment: NSColor(srgbRed: 0.353, green: 0.42, blue: 0.427, alpha: 1.0),  // #5A6A70 灰
            number: NSColor(srgbRed: 0.808, green: 0.55, blue: 0.22, alpha: 1.0),     // #CE8C38 橙
            operatorChar: NSColor(srgbRed: 0.533, green: 0.6, blue: 0.608, alpha: 1.0),
            identifier: NSColor(srgbRed: 0.55, green: 0.44, blue: 0.71, alpha: 1.0)   // #8C70B4 紫
        )
    )
}

/// 主题管理器：单例，持有当前主题，切换时广播通知
final class ThemeManager {
    static let shared = ThemeManager()
    static let themeChangedNotification = Notification.Name("NppXThemeChanged")

    private let defaultsKey = "nppx.theme.name"
    private(set) var current: NppTheme

    private init() {
        let savedName = UserDefaults.standard.string(forKey: defaultsKey)
        current = NppThemePreset.all.first(where: { $0.name == savedName })
            ?? NppThemePreset.light
    }

    var isDark: Bool { current.isDark }

    /// 切换主题并广播（所有 EditorView / TabBarView / 状态栏监听响应）
    func toggle() {
        let idx = NppThemePreset.all.firstIndex(where: { $0.name == current.name }) ?? 0
        let next = NppThemePreset.all[(idx + 1) % NppThemePreset.all.count]
        setTheme(next)
    }

    /// 按主题名设置（视图菜单主题子菜单调用）
    func setTheme(_ theme: NppTheme) {
        current = theme
        UserDefaults.standard.set(theme.name, forKey: defaultsKey)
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
