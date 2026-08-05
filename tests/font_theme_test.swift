// 主题应用后字体保留离屏单元测试
// 验证：STYLECLEARALL 后字体不被冲掉（applyTheme 后 STYLEGETSIZE == 当前字号）
// 编译: swiftc -o /tmp/font_theme_test font_theme_test.swift app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift -import-objc-header app/Bridging/NppX-Bridging-Header.h -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a -lc++ -framework Cocoa
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct FontThemeTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // 固定字号 14（模拟默认；避免 UserDefaults 干扰）
        let fm = FontManager.shared
        let font = NSFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        fm.setFont(font)

        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))

        // 初始化后：STYLE_DEFAULT(32) 字号应为 14
        let size1 = Int(editor.view.message(UInt32(SCI.STYLEGETSIZE), wParam: 32, lParam: 0))
        check("初始化后 STYLE_DEFAULT 字号 14", size1 == 14)

        // 再应用一次主题（模拟切换主题）——字体必须保持
        editor.applyTheme(ThemeManager.shared.current)
        let size2 = Int(editor.view.message(UInt32(SCI.STYLEGETSIZE), wParam: 32, lParam: 0))
        check("applyTheme 后字号仍 14", size2 == 14)

        // 普通 style（如关键字 style 5）字号也应 14
        let size5 = Int(editor.view.message(UInt32(SCI.STYLEGETSIZE), wParam: 5, lParam: 0))
        check("style 5 字号 14", size5 == 14)

        // 改字号 → 主题应用后仍保留新字号
        fm.setFont(NSFont.monospacedSystemFont(ofSize: 18, weight: .regular))
        editor.applyTheme(ThemeManager.shared.current)
        let size3 = Int(editor.view.message(UInt32(SCI.STYLEGETSIZE), wParam: 32, lParam: 0))
        check("18pt 下 applyTheme 后仍 18", size3 == 18)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
