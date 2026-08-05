// 最近关闭重开逻辑离屏单元测试
// 验证：closedTab 去重置顶/上限、复刻 reopen 逻辑
// 编译: swiftc -o /tmp/reopen_test reopen_test.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

final class ClosedTabHarness {
    private(set) var urls: [URL] = []
    func record(_ url: URL?) {
        guard let u = url else { return }
        urls.removeAll { $0 == u }
        urls.insert(u, at: 0)
        if urls.count > 10 { urls.removeLast() }
    }
    func reopen() -> URL? {
        guard let first = urls.first else { return nil }
        urls.removeFirst()
        return first
    }
}

let h = ClosedTabHarness()
let f1 = URL(fileURLWithPath: "/a/one.swift")
let f2 = URL(fileURLWithPath: "/a/two.swift")
let f3 = URL(fileURLWithPath: "/a/three.swift")

// 1. 记录 + 置顶
h.record(f1); h.record(f2); h.record(f3)
check("记录 3 个", h.urls.count == 3)
check("最新在前", h.urls.first == f3)

// 2. 重复关闭去重置顶
h.record(f1)
check("重复去重后 3 个", h.urls.count == 3)
check("重复项置顶", h.urls.first == f1)

// 3. 上限 10
for i in 0..<20 { h.record(URL(fileURLWithPath: "/a/f\(i).swift")) }
check("上限 10", h.urls.count == 10)

// 4. reopen 弹出栈顶
let popped = h.reopen()
check("重开弹出最新", popped?.path.contains("/a/f19.swift") ?? false)
check("弹出后剩 9", h.urls.count == 9)

// 5. nil URL 不记录
h.record(nil)
check("nil 不记录", h.urls.count == 9)

// 6. 空栈重开 → nil
let empty = ClosedTabHarness()
check("空栈重开 nil", empty.reopen() == nil)

print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
exit(failures == 0 ? 0 : 1)
