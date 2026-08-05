//
//  LanguageManager.swift
//  扩展名 → Lexilla lexer 注册名映射（注册名取自 Lexilla.cxx，单一真源验证）
//
import Foundation

struct LanguageManager {
    /// 扩展名（小写，不含点）→ lexer 注册名
    private static let extensionMap: [String: String] = [
        // C/C++ 家族（Java/C#/Go/Swift 在 Lexilla 中复用 cpp lexer，P0 近似高亮）
        "c": "cpp", "h": "cpp", "cpp": "cpp", "cc": "cpp", "cxx": "cpp", "hpp": "cpp", "hxx": "cpp",
        "mm": "cpp", "m": "objc",
        "java": "cpp", "kt": "cpp", "cs": "cpp", "go": "cpp", "swift": "cpp",
        // Web（hypertext 嵌套模式覆盖 JS/PHP/XML）
        "html": "hypertext", "htm": "hypertext", "xhtml": "hypertext", "vue": "hypertext",
        "css": "css", "scss": "css", "less": "css",
        "js": "hypertext", "mjs": "hypertext", "cjs": "hypertext", "jsx": "hypertext",
        "ts": "hypertext", "tsx": "hypertext", "json": "json",
        "xml": "xml", "svg": "xml", "plist": "xml", "xsd": "xml",
        // 脚本
        "py": "python", "pyw": "python", "rb": "ruby", "pl": "perl", "pm": "perl",
        "sh": "bash", "bash": "bash", "zsh": "bash", "fish": "bash",
        "php": "phpscript", "lua": "lua", "ps1": "powershell", "bat": "batch", "cmd": "batch",
        // Java/.NET（cpp 方言已在上方）
        "vb": "vb", "fs": "fsharp",
        // 数据/标记
        "md": "markdown", "markdown": "markdown", "yaml": "yaml", "yml": "yaml",
        "toml": "toml", "ini": "props", "cfg": "props", "conf": "conf",
        "sql": "sql", "csv": "props", "tsv": "props",
        // 其他常见
        "rs": "rust", "dart": "dart", "r": "r",
        "tex": "tex", "latex": "latex",
        "diff": "diff", "patch": "diff",
    ]

    /// 文件名（含扩展名）→ lexer 注册名
    static func lexerName(forFilename filename: String) -> String? {
        let lower = filename.lowercased()
        // 特殊文件名
        if lower == "makefile" || lower == "gnumakefile" { return "makefile" }
        if lower == "dockerfile" { return "makefile" } // Dockerfile 用 makefile 近似高亮
        if lower == "cmakelists.txt" { return "cmake" }
        if lower == ".gitignore" || lower == ".env" { return "props" }
        // 取扩展名
        guard let ext = filename.split(separator: ".").last else { return nil }
        return extensionMap[String(ext).lowercased()]
    }

    // MARK: - 语言菜单（手动选择语言）

    /// 语言菜单结构：类别 → [(显示名, lexer 名)]
    static let languageMenu: [(category: String, items: [(display: String, lexer: String)])] = [
        ("C/C++", [("C/C++", "cpp"), ("Objective-C", "objc")]),
        ("Java 系", [("Java", "cpp"), ("Kotlin", "cpp"), ("C#", "cpp"), ("Go", "cpp"), ("Swift", "cpp"), ("Rust", "rust"), ("Dart", "dart")]),
        ("Web", [("HTML", "hypertext"), ("JavaScript", "hypertext"), ("TypeScript", "hypertext"), ("CSS", "css"), ("JSON", "json"), ("XML", "xml"), ("PHP", "phpscript")]),
        ("脚本", [("Python", "python"), ("Ruby", "ruby"), ("Perl", "perl"), ("Shell/Bash", "bash"), ("Lua", "lua"), ("PowerShell", "powershell"), ("Batch", "batch")]),
        ("数据/配置", [("SQL", "sql"), ("YAML", "yaml"), ("TOML", "toml"), ("INI/Props", "props"), ("Markdown", "markdown"), ("CSV", "props")]),
        ("其他", [("TeX/LaTeX", "latex"), ("Visual Basic", "vb"), ("F#", "fsharp"), ("Diff/Patch", "diff")]),
    ]

    /// lexer 名 → 菜单显示名（勾选判断用）
    static func displayName(forLexer lexer: String?) -> String? {
        guard let lexer = lexer else { return nil }
        for group in languageMenu {
            for item in group.items where item.lexer == lexer {
                return item.display
            }
        }
        return nil
    }

    // MARK: - 内容自动检测（无扩展名/未知类型时按文本特征识别）

    /// 按内容特征检测语言（取前 2000 字符，逐项打分）
    /// - Returns: lexer 名；无法判断返回 nil（保持纯文本）
    static func detectByContent(_ text: String) -> String? {
        let sample = String(text.prefix(2000))
        guard sample.count > 10 else { return nil }

        var scores: [(lexer: String, score: Int)] = []

        // JSON：{ 开头 + "key": 模式
        let trimmed = sample.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("{") && trimmed.contains("\":") {
            scores.append(("json", 6))
        }
        if trimmed.hasPrefix("[") && trimmed.contains("\":") {
            scores.append(("json", 5))
        }

        // SQL：SELECT/INSERT/UPDATE/DELETE/CREATE TABLE 等关键字
        let upper = sample.uppercased()
        var sqlHits = 0
        for kw in ["SELECT ", "FROM ", "WHERE ", "INSERT INTO", "UPDATE ", "DELETE FROM", "CREATE TABLE", "JOIN ", "GROUP BY", "ORDER BY", "LIMIT "] {
            if upper.contains(kw) { sqlHits += 1 }
        }
        if sqlHits >= 3 { scores.append(("sql", sqlHits)) }

        // Python：def/import/print( 特征
        var pyHits = 0
        for kw in ["def ", "import ", "print(", "if __name__", "class ", "return "] {
            if sample.contains(kw) { pyHits += 1 }
        }
        if pyHits >= 2 { scores.append(("python", pyHits)) }

        // XML/HTML：<xxx> 标签
        if sample.contains("<html") || sample.contains("<!DOCTYPE") { scores.append(("hypertext", 5)) }
        if sample.contains("<?xml") || (trimmed.hasPrefix("<") && sample.contains("</")) {
            if !sample.contains("<html") { scores.append(("xml", 5)) }
        }

        // YAML：key: value 缩进模式
        if sample.contains(":\n") || (sample.contains(": ") && sample.contains("- ")) {
            scores.append(("yaml", 2))
        }

        // Markdown：标题/列表标记
        var mdHits = 0
        for line in sample.split(separator: "\n").prefix(15) {
            let l = line.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("#") || l.hasPrefix("- ") || l.hasPrefix("* ") || l.hasPrefix("```") { mdHits += 1 }
        }
        if mdHits >= 2 { scores.append(("markdown", mdHits)) }

        // 冲突消解：取最高分；同分优先 sql > python > json（更特异）
        guard let best = scores.max(by: { $0.score < $1.score }) else { return nil }
        return best.lexer
    }

    /// 注释风格（注释切换用）

    /// 行注释前缀（按 lexer 名）；nil 表示该语言无行注释或未知
    static func lineCommentPrefix(forLexer lexer: String?) -> String? {
        guard let lexer = lexer?.lowercased() else { return nil }
        // 无行注释的语言
        let noLineComment: Set<String> = ["hypertext", "html", "markdown", "yaml", "props", "conf", "ini", "json", "xml", "vb", "batch", "cmake", "makefile", "diff"]
        if noLineComment.contains(lexer) { return nil }
        // // 风格
        let doubleSlash: Set<String> = ["cpp", "objc", "rust", "dart", "go", "swift", "java", "kotlin", "csharp", "fsharp", "javascript", "typescript", "php", "css", "scss", "less", "bash", "shell", "zsh", "perl", "ruby", "lua", "ada", "pascal"]
        if doubleSlash.contains(lexer) { return "//" }
        // # 风格
        let hash: Set<String> = ["python", "ruby", "perl", "shell", "zsh", "bash", "makefile", "cmake", "r", "yaml", "conf", "ini", "props", "docker", "tcl"]
        if hash.contains(lexer) { return "#" }
        // 特定语言
        switch lexer {
        case "sql": return "--"
        case "vb", "vbs": return "'"
        case "batch", "bat": return "REM "
        case "tex", "latex": return "%"
        case "lua": return "--"
        case "ada": return "--"
        default: return nil
        }
    }
}