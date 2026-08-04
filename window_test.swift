// P4-D 窗口管理离屏单元测试
// 验证：最近文件去重/上限/排序、recordRecentFile 逻辑
// 编译: swiftc -o /tmp/window_test window_test.swift
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

/// 复刻 MainWindowController 的最近文件逻辑做数据层验证
final class RecentFilesHarness {
    private let max = 10
    private(set) var files: [String] = []

    func record(_ path: String) {
        var f = files.filter { $0 != path }
        f.insert(path, at: 0)
        files = Array(f.prefix(max))
    }
}

let app = NSApplication.shared
_ = app
let h = RecentFilesHarness()

// 1. 顺序记录
h.record("/a/one.txt")
h.record("/a/two.txt")
h.record("/a/three.txt")
check("顺序记录 3 个", h.files.count == 3)
check("最新在前", h.files[0] == "/a/three.txt")

// 2. 重复打开去重 + 置顶
h.record("/a/one.txt")
check("重复去重后仍 3 个", h.files.count == 3)
check("重复项置顶", h.files[0] == "/a/one.txt")

// 3. 上限 10
for i in 4...15 { h.record("/a/file\(i).txt") }
check("上限 10 个", h.files.count == 10)
check("最旧被挤出", !h.files.contains("/a/two.txt"))

// 4. 再次打开置顶
h.record("/a/three.txt")
check("再次打开置顶", h.files[0] == "/a/three.txt")

print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
exit(failures == 0 ? 0 : 1)
