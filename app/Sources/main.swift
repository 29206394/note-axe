//
//  main.swift
//  NppX 入口
//
import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
    var mainWindow: MainWindowController?
    // 所有窗口（支持多窗口；主窗口固定为第一个）
    private(set) var windows: [MainWindowController] = []
    // Finder/文件关联打开的文件（open 事件可能早于窗口创建到达，先缓存）
    private var pendingOpenURLs: [URL] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let wc = MainWindowController()
        mainWindow = wc
        windows = [wc]
        wc.showWindow(nil)
        // 补投递缓存的打开文件
        if !pendingOpenURLs.isEmpty {
            let urls = pendingOpenURLs
            pendingOpenURLs = []
            for url in urls {
                wc.newTab(url: url)
            }
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        // 正常退出 → 清理崩溃快照（下次启动不再提示恢复）
        CrashSnapshot.shared.clear()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        // 处理打开文件事件（Finder 双击/拖入/打开方式）
        if let wc = mainWindow {
            // 恢复最小化窗口（否则打开事件只新增 tab，窗口仍最小化）
            if let win = wc.window, win.isMiniaturized {
                win.deminiaturize(nil)
            }
            wc.showWindow(nil)
            NSApp.activate(ignoringOtherApps: true)
            for url in urls {
                wc.newTab(url: url)
            }
        } else {
            pendingOpenURLs.append(contentsOf: urls)
        }
    }

    /// 新建独立窗口（⌘⇧N），返回窗口控制器
    @discardableResult
    func newWindow() -> MainWindowController {
        let wc = MainWindowController()
        windows.append(wc)
        if mainWindow == nil { mainWindow = wc }
        wc.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
        return wc
    }
}

// 手动创建应用（不用 NSApplicationMain，便于纯命令行构建）
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
