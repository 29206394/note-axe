// FontManager 离屏单元测试
// 验证：默认字体、setFont 持久化、范围钳制、广播触发
// 编译: swiftc -o /tmp/font_test font_test.swift app/Sources/Core/FontManager.swift -framework Cocoa
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct FontTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // 0. 清理持久化（保证默认值断言独立）
        UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier ?? "com.nppx.editor")
        UserDefaults.standard.removeObject(forKey: "nppx.font.size")
        UserDefaults.standard.removeObject(forKey: "nppx.font.name")
        UserDefaults.standard.removeObject(forKey: "nppx.font.bold")
        UserDefaults.standard.removeObject(forKey: "nppx.font.italic")

        // 1. 默认值
        let fm = FontManager.shared
        check("默认字体 Menlo", fm.fontName == "Menlo")
        check("默认字号 14", fm.fontSize == 14)
        check("默认非粗体", !fm.bold)
        check("默认非斜体", !fm.italic)

        // 2. setFont + 持久化 + 广播
        var broadcast = false
        let token = NotificationCenter.default.addObserver(
            forName: FontManager.fontChangedNotification, object: nil, queue: nil
        ) { _ in broadcast = true }

        let newFont = NSFont.monospacedSystemFont(ofSize: 18, weight: .semibold)
        fm.setFont(newFont)
        check("setFont 后字号 18", fm.fontSize == 18)
        check("setFont 触发广播", broadcast)
        check("持久化到 UserDefaults", UserDefaults.standard.object(forKey: "nppx.font.size") as? Int == 18)

        // 3. 字号钳制（72 上限 / 6 下限）
        fm.setFont(NSFont.monospacedSystemFont(ofSize: 200, weight: .regular))
        check("超大字号钳制到 72", fm.fontSize == 72)
        fm.setFont(NSFont.monospacedSystemFont(ofSize: 2, weight: .regular))
        check("超小字号钳制到 6", fm.fontSize == 6)

        // 4. currentFont 可用
        check("currentFont 非 nil", fm.currentFont.pointSize >= 6)

        // 恢复默认，避免污染其他测试
        UserDefaults.standard.removeObject(forKey: "nppx.font.name")
        UserDefaults.standard.removeObject(forKey: "nppx.font.size")
        UserDefaults.standard.removeObject(forKey: "nppx.font.bold")
        UserDefaults.standard.removeObject(forKey: "nppx.font.italic")
        NotificationCenter.default.removeObserver(token)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
