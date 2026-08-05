//
//  OutlineParser.swift
//  函数列表大纲：按语言正则提取函数/类/方法定义，供侧栏大纲面板展示
//
import Foundation

/// 大纲条目
struct OutlineItem {
    let name: String      // 显示名（如 "func foo"）
    let line: Int         // 1 基行号
    let kind: String      // 分类（函数/类/方法/属性）
}

enum OutlineParser {

    /// 按 lexer 名解析文本，返回大纲条目（按行号排序）
    static func parse(_ text: String, lexer: String?) -> [OutlineItem] {
        guard !text.isEmpty else { return [] }
        let lines = text.components(separatedBy: "\n")
        var items: [OutlineItem] = []

        // 按语言族选择正则
        let patterns: [(String, String)] = patterns(forLexer: lexer)

        for (idx, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            // 跳过注释行和空行
            if trimmed.isEmpty || trimmed.hasPrefix("//") || trimmed.hasPrefix("#")
                || trimmed.hasPrefix("/*") || trimmed.hasPrefix("*") || trimmed.hasPrefix("<!--") {
                continue
            }
            for (pattern, kind) in patterns {
                if let match = trimmed.range(of: pattern, options: .regularExpression) {
                    var name = String(trimmed[match]).trimmingCharacters(in: .whitespaces)
                    // 截断超长名（保留括号部分）
                    if name.count > 80 { name = String(name.prefix(80)) + "…" }
                    items.append(OutlineItem(name: name, line: idx + 1, kind: kind))
                    break // 每行只取第一个匹配
                }
            }
        }
        return items
    }

    /// 语言族 → [(正则, 分类)]
    private static func patterns(forLexer lexer: String?) -> [(String, String)] {
        guard let lexer = lexer?.lowercased() else {
            return []
        }
        let cFamily: [(String, String)] = [
            (#"^\s*(public|private|protected|internal|static|final|override|async|mutating|nonmutating|@[A-Za-z]+[A-Za-z0-9]*\s+)*func\s+[A-Za-z_][A-Za-z0-9_]*\s*\("#, "函数"),
            (#"^\s*(public|private|protected|internal|static|final|inline|virtual|override|const|extern|template|export)?\s*(static\s+)?[A-Za-z_][A-Za-z0-9_:<>~]*\s+[A-Za-z_~][A-Za-z0-9_]*\s*\([^)]*\)\s*(const\s*)?(\{|$)"#, "函数"),
            (#"^\s*(public|private|protected|internal|final|sealed|abstract|static|open)?\s*class\s+[A-Za-z_][A-Za-z0-9_]*"#, "类"),
            (#"^\s*(public|private|protected|internal|final|sealed|abstract|static|open)?\s*struct\s+[A-Za-z_][A-Za-z0-9_]*"#, "结构体"),
            (#"^\s*(public|private|protected|internal|final|abstract|open)?\s*enum\s+[A-Za-z_][A-Za-z0-9_]*"#, "枚举"),
            (#"^\s*(public|private|protected|internal|final|abstract|open)?\s*protocol\s+[A-Za-z_][A-Za-z0-9_]*"#, "协议"),
            (#"^\s*(public|private|protected|internal|final|abstract|open)?\s*(extension|interface|trait)\s+[A-Za-z_][A-Za-z0-9_]*"#, "扩展"),
        ]
        let python: [(String, String)] = [
            (#"^\s*(async\s+)?def\s+[A-Za-z_][A-Za-z0-9_]*\s*\("#, "函数"),
            (#"^\s*class\s+[A-Za-z_][A-Za-z0-9_]*"#, "类"),
        ]
        let shell: [(String, String)] = [
            (#"^\s*function\s+[A-Za-z_][A-Za-z0-9_]*\s*\{?"#, "函数"),
            (#"^\s*[A-Za-z_][A-Za-z0-9_]*\s*\(\s*\)\s*\{?\s*$"#, "函数"),
        ]
        let sql: [(String, String)] = [
            (#"^\s*CREATE\s+(OR\s+REPLACE\s+)?(PROCEDURE|FUNCTION|TRIGGER|VIEW)\s+[A-Za-z_0-9$.]+"#, "对象"),
        ]
        let ruby: [(String, String)] = [
            (#"^\s*(def|class|module)\s+[A-Za-z_][A-Za-z0-9_!?]*"#, "定义"),
        ]
        let tex: [(String, String)] = [
            (#"^\s*\\(section|subsection|subsubsection|chapter|part)\{[^}]*\}"#, "章节"),
        ]
        let markdown: [(String, String)] = [
            (#"^#{1,6}\s+.+"#, "标题"),
        ]

        switch lexer {
        case "cpp", "objc", "java", "swift", "go", "rust", "kt", "kotlin", "cs", "csharp", "fsharp", "dart", "typescript", "javascript":
            return cFamily
        case "python":
            return python
        case "shell", "zsh", "bash":
            return shell
        case "sql":
            return sql
        case "ruby":
            return ruby
        case "tex", "latex":
            return tex
        case "markdown":
            return markdown
        default:
            return []
        }
    }
}
