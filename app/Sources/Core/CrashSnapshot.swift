//
//  CrashSnapshot.swift
//  崩溃恢复快照：定期保存打开的文档内容，异常退出后下次启动可恢复
//  机制：正常退出（applicationWillTerminate）删除快照目录；目录存在 = 上次异常退出
//
import Foundation

/// 单个文档快照
struct CrashDocSnapshot: Codable {
    let urlPath: String?      // 文件路径（未命名草稿为 nil）
    let title: String         // 显示标题（草稿恢复用）
    let content: String       // 完整内容
    let modified: Bool        // 是否未保存修改
}

final class CrashSnapshot {
    static let shared = CrashSnapshot()

    private let fileManager = FileManager.default

    /// 快照目录：~/Library/Application Support/note-axe/snapshots/
    private var snapshotDir: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("note-axe", isDirectory: true)
        return base.appendingPathComponent("snapshots", isDirectory: true)
    }

    private var snapshotFile: URL { snapshotDir.appendingPathComponent("session.json") }

    private init() {}

    // MARK: - 快照

    /// 保存快照（正常退出前不调用——由 applicationWillTerminate 清理标记）
    func save(docs: [CrashDocSnapshot]) {
        do {
            try fileManager.createDirectory(at: snapshotDir, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(docs)
            try data.write(to: snapshotFile, options: .atomic)
        } catch {
            NSLog("NppX: snapshot save failed %@", error.localizedDescription)
        }
    }

    // MARK: - 检测与恢复

    /// 是否有上次异常退出的快照（快照文件存在 = 未正常清理）
    var hasPendingRecovery: Bool {
        fileManager.fileExists(atPath: snapshotFile.path)
    }

    /// 读取待恢复的快照（读取后不清除——由恢复流程决定）
    func loadPending() -> [CrashDocSnapshot] {
        guard hasPendingRecovery,
              let data = try? Data(contentsOf: snapshotFile),
              let docs = try? JSONDecoder().decode([CrashDocSnapshot].self, from: data) else {
            return []
        }
        return docs
    }

    /// 正常退出清理（applicationWillTerminate 调用）
    func clear() {
        try? fileManager.removeItem(at: snapshotDir)
    }
}
