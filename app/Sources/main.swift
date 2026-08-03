//
//  main.swift
//  NppX 入口
//
import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
    var mainWindow: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let wc = MainWindowController()
        mainWindow = wc
        wc.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        // 处理打开文件事件（Finder 拖入等）
        for url in urls {
            mainWindow?.newTab(url: url)
        }
    }
}

// 手动创建应用（不用 NSApplicationMain，便于纯命令行构建）
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
