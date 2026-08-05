// FileSearcher 离屏单元测试
// 验证：多文件递归搜索、大小写/全字/正则、目录跳过、上限
// 编译: swiftc -o /tmp/filesearch_test filesearch_test.swift app/Sources/Tools/FileSearcher.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct FileSearchTestMain {
    static func main() {
        // 构造测试目录
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("nppx_fs_test_\(Int(Date().timeIntervalSince1970))")
        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)

        func write(_ name: String, _ content: String) {
            let url = tmp.appendingPathComponent(name)
            try? content.write(to: url, atomically: true, encoding: .utf8)
        }

        write("a.swift", "let foo = 1\nlet bar = 2\nFOO is here\n")
        write("b.txt", "foo bar\nnothing\nfoo\n")
        try? FileManager.default.createDirectory(at: tmp.appendingPathComponent("sub"), withIntermediateDirectories: true)
        write("sub/c.swift", "baz foo baz\n")
        try? FileManager.default.createDirectory(at: tmp.appendingPathComponent(".git"), withIntermediateDirectories: true)
        write(".git/ignored.swift", "foo should not match\n")

        // 1. 基础搜索：a.swift 2 + b.txt 2 + sub/c.swift 1 = 5 处
        let r1 = FileSearcher.search(root: tmp, needle: "foo")
        check("默认搜索 5 处命中", r1.count == 5)
        check("跳过 .git", !r1.contains { $0.fileURL.path.contains(".git") })

        // 2. 大小写敏感：FOO 只在 a.swift 第 3 行
        let r2 = FileSearcher.search(root: tmp, needle: "FOO", flags: 4)
        check("大小写敏感 1 处", r2.count == 1)
        check("命中 a.swift 行3", r2.first?.line == 3)

        // 3. 全字：bar 全字匹配 a.swift 行2 和 b.txt 行1
        let r3 = FileSearcher.search(root: tmp, needle: "bar", flags: 2)
        check("全字 bar 2 处", r3.count == 2)

        // 4. 正则
        let r4 = FileSearcher.search(root: tmp, needle: "f.o", flags: 0x00200000)
        check("正则 f.o 命中", !r4.isEmpty)

        // 5. 结果包含行列
        if let first = r1.first {
            check("结果含行号", first.line >= 1)
            check("结果含列号", first.column >= 1)
            check("结果含行文本", !first.lineText.isEmpty)
        }

        // 6. 空串
        let r5 = FileSearcher.search(root: tmp, needle: "")
        check("空串返回 0", r5.isEmpty)

        try? FileManager.default.removeItem(at: tmp)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
