// CrashSnapshot 离屏单元测试
// 验证：快照保存/检测/读取/清理 + 编解码
// 编译: swiftc -o /tmp/crash_test crash_test.swift app/Sources/Core/CrashSnapshot.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

// 用临时目录隔离（不污染真实 Application Support）
// CrashSnapshot 硬编码 ~/Library/Application Support/note-axe/snapshots/
// 测试前清理，测后恢复空状态

@main
struct CrashTestMain {
    static func main() {
        let snap = CrashSnapshot.shared

        // 0. 初始无快照
        snap.clear()
        check("初始无待恢复", !snap.hasPendingRecovery)

        // 1. 保存快照
        let docs = [
            CrashDocSnapshot(urlPath: "/tmp/a.txt", title: "a.txt", content: "hello world", modified: true),
            CrashDocSnapshot(urlPath: nil, title: "未命名 1", content: "draft content", modified: true),
            CrashDocSnapshot(urlPath: "/tmp/b.txt", title: "b.txt", content: "saved content", modified: false),
        ]
        snap.save(docs: docs)
        check("保存后有待恢复", snap.hasPendingRecovery)

        // 2. 读取恢复
        let loaded = snap.loadPending()
        check("读取 3 条", loaded.count == 3)
        check("文件文档正确", loaded[0].urlPath == "/tmp/a.txt" && loaded[0].content == "hello world" && loaded[0].modified)
        check("未命名文档正确", loaded[1].urlPath == nil && loaded[1].content == "draft content")
        check("未修改文档标记", loaded[2].modified == false)

        // 3. 清理
        snap.clear()
        check("清理后无待恢复", !snap.hasPendingRecovery)
        check("清理后读取为空", snap.loadPending().isEmpty)

        // 4. 覆盖写（重复快照）
        snap.save(docs: [CrashDocSnapshot(urlPath: "/tmp/x.txt", title: "x.txt", content: "v2", modified: true)])
        let reloaded = snap.loadPending()
        check("覆盖写生效", reloaded.count == 1 && reloaded[0].content == "v2")
        snap.clear()

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
