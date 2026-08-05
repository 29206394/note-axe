//
//  SessionStore.swift
//  会话持久化：记录打开的标签/分屏状态，重启恢复（参考 Notepad++ session 思想）
//
import Foundation

final class SessionStore {
    static let shared = SessionStore()

    private struct SessionData: Codable {
        var panes: [[String]] = []        // 单窗口兼容：每个 pane 的文件路径数组
        var windows: [[[String]]] = []    // 多窗口：每个窗口的 panes（新格式）
        var activeTab: Int = 0            // 激活的 pane 内标签索引
        var lexerOverrides: [String: String] = [:]  // 手动选择的语言（path → lexer 名）
    }

    private let defaultsKey = "NppXSession"
    private var data = SessionData()

    private init() {
        load()
    }

    // MARK: - 读取

    /// 恢复的窗口列表（每个窗口 = pane 数组，每个 pane = 文件路径数组）
    /// 消费式读取：恢复后清空（避免多窗口 init 重复恢复）
    /// 优先新格式 windows；无则回退单窗口 panes
    func restoredWindows() -> [[[String]]] {
        var result: [[[String]]] = []
        if !data.windows.isEmpty {
            result = data.windows.map { $0.filter { !$0.isEmpty } }.filter { !$0.isEmpty }
        } else if !data.panes.isEmpty {
            result = [data.panes.filter { !$0.isEmpty }]
        }
        if !result.isEmpty {
            data.windows = []
            data.panes = []
            persist()
        }
        return result
    }

    // MARK: - 写入

    /// 保存当前会话（由窗口控制器在标签变化时调用）
    /// - Parameters:
    ///   - windows: 每个窗口的 pane 文件路径
    func save(windows: [[[String]]], activeTab: Int) {
        data.windows = windows
        data.panes = windows.first ?? []
        data.activeTab = activeTab
        persist()
    }

    /// 兼容旧调用（单窗口）
    func save(panes: [[String]], activeTab: Int) {
        save(windows: [panes], activeTab: activeTab)
    }

    // MARK: - 手动语言覆盖（path → lexer）

    /// 记录手动选择的语言（仅覆盖扩展名推导，非默认）
    func setLexerOverride(path: String, lexer: String) {
        data.lexerOverrides[path] = lexer
        persist()
    }

    /// 读取手动语言覆盖
    func lexerOverride(forPath path: String) -> String? {
        data.lexerOverrides[path]
    }

    /// 清空会话（用户明确要求时）
    func clear() {
        data = SessionData()
        persist()
    }

    // MARK: - 持久化

    private func persist() {
        guard let encoded = try? JSONEncoder().encode(data) else { return }
        UserDefaults.standard.set(encoded, forKey: defaultsKey)
    }

    private func load() {
        guard let raw = UserDefaults.standard.data(forKey: defaultsKey) else {
            NSLog("NppX: session load - no data")
            return
        }
        guard let decoded = try? JSONDecoder().decode(SessionData.self, from: raw) else {
            NSLog("NppX: session load - decode FAILED, bytes=%ld", raw.count)
            return
        }
        data = decoded
        NSLog("NppX: session load - OK panes=%@", data.panes)
    }
}
