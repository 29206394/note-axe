//
//  SessionStore.swift
//  会话持久化：记录打开的标签/分屏状态，重启恢复（参考 Notepad++ session 思想）
//
import Foundation

final class SessionStore {
    static let shared = SessionStore()

    private struct SessionData: Codable {
        var panes: [[String]] = []   // 每个 pane 的文件路径数组
        var activeTab: Int = 0       // 激活的 pane 内标签索引
    }

    private let defaultsKey = "NppXSession"
    private var data = SessionData()

    private init() {
        load()
    }

    // MARK: - 读取

    /// 恢复的 pane 文件列表（每个 pane 一组路径）
    func restoredPaneFiles() -> [[String]] {
        data.panes.filter { !$0.isEmpty }
    }

    // MARK: - 写入

    /// 保存当前会话（由窗口控制器在标签变化时调用）
    func save(panes: [[String]], activeTab: Int) {
        data.panes = panes
        data.activeTab = activeTab
        persist()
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
