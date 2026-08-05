// SessionStore 多窗口会话离屏单元测试
// 验证：多窗口保存/消费式恢复/旧格式回退
// 编译: swiftc -o /tmp/session_test session_test.swift app/Sources/Core/SessionStore.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct SessionTestMain {
    static func main() {
        let store = SessionStore.shared

        // 1. 初始空
        check("初始无窗口", store.restoredWindows().isEmpty)

        // 2. 保存多窗口
        let windows: [[[String]]] = [
            [["/a/1.txt", "/a/2.txt"], ["/b/3.txt"]],   // 窗口1: 2 pane
            [["/c/4.txt"]],                              // 窗口2: 1 pane
        ]
        store.save(windows: windows, activeTab: 0)

        // 3. 消费式恢复
        let restored = store.restoredWindows()
        check("恢复 2 窗口", restored.count == 2)
        check("窗口1 有 2 pane", restored[0].count == 2)
        check("窗口1 pane0 2 文件", restored[0][0] == ["/a/1.txt", "/a/2.txt"])
        check("窗口2 pane0 1 文件", restored[1][0] == ["/c/4.txt"])

        // 4. 消费后清空（避免重复恢复）
        check("消费后为空", store.restoredWindows().isEmpty)

        // 5. 旧格式回退（单窗口 panes）
        store.save(panes: [["/x.txt"]], activeTab: 0)
        let old = store.restoredWindows()
        check("旧格式回退 1 窗口", old.count == 1 && old[0][0] == ["/x.txt"])
        check("旧格式消费后为空", store.restoredWindows().isEmpty)

        // 6. 清空
        store.clear()
        check("clear 后空", store.restoredWindows().isEmpty)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
