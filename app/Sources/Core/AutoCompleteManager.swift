//
//  AutoCompleteManager.swift
//  自动完成：内置语言关键字表 + 当前文档标识符提取，生成补全候选
//
import Foundation

enum AutoCompleteManager {

    /// 常用语言关键字（按 lexer 名；覆盖主流语言）
    private static let keywordsByLexer: [String: [String]] = [
        "cpp": ["alignas", "alignof", "auto", "bool", "break", "case", "catch", "char", "class",
                "const", "constexpr", "continue", "default", "delete", "do", "double", "else",
                "enum", "explicit", "extern", "false", "float", "for", "friend", "goto", "if",
                "inline", "int", "long", "namespace", "new", "nullptr", "operator", "private",
                "protected", "public", "register", "return", "short", "signed", "sizeof", "static",
                "struct", "switch", "template", "this", "throw", "true", "try", "typedef",
                "typename", "union", "unsigned", "using", "virtual", "void", "volatile", "while"],
        "python": ["and", "as", "assert", "async", "await", "break", "class", "continue", "def",
                   "del", "elif", "else", "except", "False", "finally", "for", "from", "global",
                   "if", "import", "in", "is", "lambda", "None", "nonlocal", "not", "or", "pass",
                   "raise", "return", "True", "try", "while", "with", "yield"],
        "javascript": ["async", "await", "break", "case", "catch", "class", "const", "continue",
                       "debugger", "default", "delete", "do", "else", "export", "extends", "false",
                       "finally", "for", "from", "function", "get", "if", "import", "in",
                       "instanceof", "let", "new", "null", "of", "return", "set", "static",
                       "super", "switch", "this", "throw", "true", "try", "typeof", "undefined",
                       "var", "void", "while", "with", "yield"],
        "rust": ["as", "async", "await", "break", "const", "continue", "crate", "dyn", "else",
                 "enum", "extern", "false", "fn", "for", "if", "impl", "in", "let", "loop",
                 "match", "mod", "move", "mut", "pub", "ref", "return", "self", "Self", "static",
                 "struct", "super", "trait", "true", "type", "unsafe", "use", "where", "while"],
        "swift": ["associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func",
                  "import", "init", "inout", "internal", "let", "open", "operator", "private",
                  "protocol", "public", "rethrows", "return", "static", "struct", "subscript",
                  "typealias", "var", "break", "case", "continue", "default", "defer", "do",
                  "else", "fallthrough", "for", "guard", "if", "in", "repeat", "switch", "where",
                  "while", "as", "Any", "catch", "false", "is", "nil", "super", "self", "throw",
                  "throws", "true", "try"],
        "sql": ["SELECT", "FROM", "WHERE", "INSERT", "UPDATE", "DELETE", "CREATE", "TABLE",
                "INDEX", "DROP", "ALTER", "JOIN", "LEFT", "RIGHT", "INNER", "OUTER", "ON",
                "GROUP", "BY", "ORDER", "HAVING", "LIMIT", "OFFSET", "VALUES", "SET", "AND",
                "OR", "NOT", "NULL", "PRIMARY", "KEY", "FOREIGN", "UNIQUE", "DEFAULT", "CASE",
                "WHEN", "THEN", "ELSE", "END", "AS", "DISTINCT", "COUNT", "SUM", "AVG", "MIN",
                "MAX", "INTO", "EXISTS", "BETWEEN", "LIKE", "IN"],
        "bash": ["if", "then", "else", "elif", "fi", "for", "while", "until", "do", "done",
                 "case", "esac", "function", "in", "select", "time", "return", "break",
                 "continue", "exit", "export", "local", "readonly", "shift", "source", "echo",
                 "cd", "pwd", "mkdir", "rm", "cp", "mv", "grep", "sed", "awk", "ls", "cat"],
        "hypertext": ["function", "var", "let", "const", "if", "else", "return", "class", "new",
                      "this", "typeof", "for", "while", "switch", "case", "break", "continue",
                      "try", "catch", "finally", "throw", "import", "export", "from", "async",
                      "await", "document", "window", "console", "true", "false", "null",
                      "undefined"],
        "json": ["true", "false", "null"],
        "markdown": [],
        "yaml": ["true", "false", "null", "yes", "no", "on", "off"],
    ]

    /// 获取 lexer 关键字候选
    static func keywords(forLexer lexerName: String?) -> [String] {
        guard let name = lexerName else { return [] }
        return keywordsByLexer[name] ?? []
    }

    /// 从文档文本提取标识符候选（≥3 字符的单词，去重，最多 200 个）
    static func documentWords(from text: String, excluding currentWord: String) -> [String] {
        var seen = Set<String>()
        var words: [String] = []
        // 标识符模式：字母/下划线开头，字母数字下划线
        let pattern = "\\b[A-Za-z_][A-Za-z0-9_]*\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let nsText = text as NSString
        let range = NSRange(location: 0, length: nsText.length)
        regex.enumerateMatches(in: text, options: [], range: range) { m, _, _ in
            guard let m = m else { return }
            let word = nsText.substring(with: m.range)
            guard word.count >= 3, word.lowercased() != currentWord.lowercased() else { return }
            if seen.insert(word).inserted {
                words.append(word)
            }
        }
        return Array(words.prefix(200))
    }

    /// 合并候选（关键字优先，去重，按字母序），过滤掉不是当前词前缀的
    static func candidates(keywords: [String], documentWords: [String], prefix: String) -> [String] {
        let lower = prefix.lowercased()
        var seen = Set<String>()
        var result: [String] = []
        for word in keywords + documentWords {
            guard word.lowercased().hasPrefix(lower), seen.insert(word).inserted else { continue }
            result.append(word)
        }
        return result.sorted { $0.lowercased() < $1.lowercased() }
    }
}
