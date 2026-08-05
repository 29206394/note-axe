// 在文件中替换离屏单元测试
// 验证：多文件批量替换、大小写/全字 flags、统计结果
// 编译: swiftc -o /tmp/freplace_test freplace_test.swift app/Sources/Tools/FileSearcher.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct FReplaceTestMain {
    static func main() {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("freplace_test_\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)

        func makeDir(_ name: String) -> URL {
            let d = base.appendingPathComponent(name)
            try! FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
            return d
        }
        func write(_ dir: URL, _ name: String, _ content: String) {
            try! content.write(to: dir.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }
        func read(_ dir: URL, _ name: String) -> String {
            try! String(contentsOf: dir.appendingPathComponent(name), encoding: .utf8)
        }

        // ===== 1. 普通替换：a(2处) + b(1处小写+1处FOO) + sub/c(1处) = 4 文件 5 处
        let d1 = makeDir("t1")
        write(d1, "a.txt", "foo bar\nfoo baz\nplain\n")
        write(d1, "b.txt", "FOO x\nfoo y\n")
        try! FileManager.default.createDirectory(at: d1.appendingPathComponent("sub"), withIntermediateDirectories: true)
        write(d1, "sub/c.txt", "hello foo\n")
        let (f1, o1, fail1) = FileSearcher.replaceAll(in: d1, needle: "foo", replacement: "FOO")
        check("替换 3 个文件", f1 == 3)
        check("替换 5 处", o1 == 5)
        check("无失败", fail1 == 0)
        check("a.txt 已替换", read(d1, "a.txt") == "FOO bar\nFOO baz\nplain\n")
        check("c.txt 子目录已替换", read(d1, "sub/c.txt") == "hello FOO\n")

        // ===== 2. 大小写敏感 =====
        let d2 = makeDir("t2")
        write(d2, "a.txt", "foo bar\nFOO baz\n")
        let (f2, o2, _) = FileSearcher.replaceAll(in: d2, needle: "foo", replacement: "X", flags: 4)
        check("大小写敏感: 1 文件 1 处", f2 == 1 && o2 == 1)
        check("大小写敏感替换", read(d2, "a.txt") == "X bar\nFOO baz\n")

        // ===== 3. 全字匹配（独立目录，只有 a.txt 匹配）=====
        let d3 = makeDir("t3")
        write(d3, "a.txt", "foo foobar foo\n")
        let (f3, o3, _) = FileSearcher.replaceAll(in: d3, needle: "foo", replacement: "Z", flags: 2)
        check("全字: 1 文件 2 处", f3 == 1 && o3 == 2)
        check("全字替换", read(d3, "a.txt") == "Z foobar Z\n")

        // ===== 4. 空串安全 =====
        let (f4, o4, _) = FileSearcher.replaceAll(in: d3, needle: "", replacement: "x")
        check("空串安全", f4 == 0 && o4 == 0)

        // ===== 5. 无命中不写 =====
        let d5 = makeDir("t5")
        write(d5, "a.txt", "abc\n")
        let (f5, o5, _) = FileSearcher.replaceAll(in: d5, needle: "zzz", replacement: "x")
        check("无命中不写", f5 == 0 && o5 == 0)

        try? FileManager.default.removeItem(at: base)
        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
