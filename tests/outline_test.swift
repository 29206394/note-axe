// 函数列表大纲离屏单元测试
// 验证：cpp/python/shell 解析、行号、注释跳过
// 编译: swiftc -o /tmp/outline_test outline_test.swift app/Sources/Editor/OutlineParser.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct OutlineTestMain {
    static func main() {
        // ===== C++ =====
        let cpp = """
        #include <iostream>
        using namespace std;

        // 注释行
        int helper(int a) {
            return a * 2;
        }

        class Foo {
        public:
            void bar() {
            }
        private:
            int x_;
        };

        struct Point {
            int x;
        };
        """
        let cppItems = OutlineParser.parse(cpp, lexer: "cpp")
        let names = cppItems.map { $0.name }
        check("cpp 含 helper", names.contains { $0.hasPrefix("int helper") })
        check("cpp 含 class Foo", names.contains { $0.hasPrefix("class Foo") })
        check("cpp 含 void bar", names.contains { $0.hasPrefix("void bar") })
        check("cpp 含 struct Point", names.contains { $0.hasPrefix("struct Point") })
        check("cpp 注释行不出现", !names.contains { $0.hasPrefix("//") })
        // 行号：helper 在第 5 行
        if let h = cppItems.first(where: { $0.name.hasPrefix("int helper") }) {
            check("helper 行号 5", h.line == 5)
        } else {
            check("helper 行号 5", false)
        }

        // ===== Python =====
        let py = """
        import os

        def process(data):
            pass

        class Handler:
            def run(self):
                pass
        """
        let pyItems = OutlineParser.parse(py, lexer: "python")
        let pyNames = pyItems.map { $0.name }
        check("python 含 def process", pyNames.contains { $0.hasPrefix("def process") })
        check("python 含 class Handler", pyNames.contains { $0.hasPrefix("class Handler") })
        check("python 含 def run", pyNames.contains { $0.hasPrefix("def run") })
        check("python 无 import", !pyNames.contains { $0.hasPrefix("import") })

        // ===== 排序（按行号） =====
        let lines = cppItems.map { $0.line }
        check("行号递增", lines == lines.sorted())

        // ===== 未知语言 =====
        let empty = OutlineParser.parse("hello world", lexer: "zzz")
        check("未知语言无条目", empty.isEmpty)

        // ===== 空文本 =====
        check("空文本无条目", OutlineParser.parse("", lexer: "cpp").isEmpty)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
