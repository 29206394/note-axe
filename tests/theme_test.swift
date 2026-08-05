// 主题系统 v2 离屏单元测试
// 验证：6 主题、按名设置、持久化、广播、isDark、语法色
// 编译: swiftc -o /tmp/theme_test theme_test.swift app/Sources/Core/ThemeManager.swift -framework Cocoa
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct ThemeTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // ===== 6 主题齐全 =====
        check("7 个主题", NppThemePreset.all.count == 7)
        let names = NppThemePreset.all.map { $0.name }
        check("主题名唯一", Set(names).count == 7)
        check("含 light", names.contains("light"))
        check("含 dark", names.contains("dark"))
        check("含 solarized-light", names.contains("solarized-light"))
        check("含 one-dark", names.contains("one-dark"))
        check("含 vim-dark", names.contains("vim-dark"))
        check("含 solarized-dark", names.contains("solarized-dark"))
        check("含 graphite", names.contains("graphite"))
        check("graphite 是暗色", NppThemePreset.all.first(where: { $0.name == "graphite" })?.isDark == true)

        // ===== 语法色字段完整 =====
        for theme in NppThemePreset.all {
            check("\(theme.name) 语法色完整",
                  theme.syntax.keyword != .clear && theme.syntax.string != .clear &&
                  theme.syntax.comment != .clear && theme.syntax.number != .clear &&
                  theme.syntax.operatorChar != .clear && theme.syntax.identifier != .clear)
        }

        // ===== isDark 分类 =====
        check("light 非暗", !NppThemePreset.light.isDark)
        check("one-dark 暗", NppThemePreset.oneDark.isDark)

        // ===== 设置 + 持久化 + 广播 =====
        var notified = false
        let token = NotificationCenter.default.addObserver(
            forName: ThemeManager.themeChangedNotification, object: nil, queue: nil
        ) { _ in notified = true }

        ThemeManager.shared.setTheme(NppThemePreset.oneDark)
        check("切换 one-dark", ThemeManager.shared.current.name == "one-dark")
        check("广播触发", notified)
        check("isDark 更新", ThemeManager.shared.isDark)

        // 持久化（重新读取 UserDefaults）
        let saved = UserDefaults.standard.string(forKey: "nppx.theme.name")
        check("持久化主题名", saved == "one-dark")

        // 恢复默认
        ThemeManager.shared.setTheme(NppThemePreset.light)
        NotificationCenter.default.removeObserver(token)
        check("恢复 light", ThemeManager.shared.current.name == "light")

        // ===== toggle 循环 =====
        ThemeManager.shared.setTheme(NppThemePreset.light)
        ThemeManager.shared.toggle() // light → solarized-light（下一个）
        check("toggle 到下一主题", ThemeManager.shared.current.name == "solarized-light")
        ThemeManager.shared.setTheme(NppThemePreset.light)

        // ===== scintillaColor 格式 =====
        let c = NSColor(srgbRed: 1.0, green: 0.5, blue: 0.25, alpha: 1.0)
        let sc = ThemeManager.scintillaColor(c)
        check("scintillaColor BGR", sc == 0x4080FF) // B=0x40 G=0x80 R=0xFF

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
