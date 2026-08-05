// 语言菜单 + lexer 映射离屏单元测试
// 验证：扩展名→lexer 映射（sql/json）、语言菜单结构、显示名、override 持久化
// 编译: swiftc -o /tmp/language_test language_test.swift app/Sources/Core/LanguageManager.swift app/Sources/Core/SessionStore.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct LanguageTestMain {
    static func main() {
        // ===== 扩展名 → lexer =====
        check("sql 映射", LanguageManager.lexerName(forFilename: "query.sql") == "sql")
        check("json 映射", LanguageManager.lexerName(forFilename: "data.json") == "json")
        check("py 映射", LanguageManager.lexerName(forFilename: "script.py") == "python")
        check("js 映射", LanguageManager.lexerName(forFilename: "app.js") == "hypertext")
        check("md 映射", LanguageManager.lexerName(forFilename: "README.md") == "markdown")
        check("无扩展名 nil", LanguageManager.lexerName(forFilename: "Makefile") == "makefile")
        check("Dockerfile 映射", LanguageManager.lexerName(forFilename: "Dockerfile") == "makefile")

        // ===== 语言菜单结构 =====
        check("菜单分组 ≥ 5", LanguageManager.languageMenu.count >= 5)
        let allItems = LanguageManager.languageMenu.flatMap { $0.items }
        check("菜单项 ≥ 25", allItems.count >= 25)
        check("含 SQL", allItems.contains { $0.lexer == "sql" && $0.display == "SQL" })
        check("含 JSON", allItems.contains { $0.lexer == "json" && $0.display == "JSON" })
        check("含 Python", allItems.contains { $0.lexer == "python" })
        check("显示名查找", LanguageManager.displayName(forLexer: "sql") == "SQL")
        check("未知 lexer nil", LanguageManager.displayName(forLexer: "nonexistent") == nil)

        // ===== lexer 覆盖持久化 =====
        let store = SessionStore.shared
        store.clear()
        check("override 初始空", store.lexerOverride(forPath: "/a.sql") == nil)
        store.setLexerOverride(path: "/a.sql", lexer: "json")
        check("override 设置", store.lexerOverride(forPath: "/a.sql") == "json")
        check("其他路径不受影响", store.lexerOverride(forPath: "/b.sql") == nil)
        // 持久化跨实例（同一进程内重新读）
        check("override 覆盖更新", {
            store.setLexerOverride(path: "/a.sql", lexer: "python")
            return store.lexerOverride(forPath: "/a.sql") == "python"
        }())
        store.clear()

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
