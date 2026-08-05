// 内容自动检测离屏单元测试
// 验证：SQL/JSON/Python/XML/HTML/YAML/Markdown 特征识别 + 误判控制
// 编译: swiftc -o /tmp/detect_test detect_test.swift app/Sources/Core/LanguageManager.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct DetectTestMain {
    static func main() {
        // ===== SQL =====
        let sql = """
        SELECT u.id, u.name, COUNT(o.id) AS cnt
        FROM users u
        LEFT JOIN orders o ON o.user_id = u.id
        WHERE u.is_active = 1
        GROUP BY u.id
        ORDER BY cnt DESC
        LIMIT 10;
        """
        check("SQL 识别", LanguageManager.detectByContent(sql) == "sql")

        // ===== JSON =====
        let json = """
        {
            "name": "note-axe",
            "version": "0.1",
            "items": [1, 2, 3]
        }
        """
        check("JSON 识别", LanguageManager.detectByContent(json) == "json")

        // ===== Python =====
        let py = """
        import os

        def main():
            print("hello")
            return 42

        if __name__ == "__main__":
            main()
        """
        check("Python 识别", LanguageManager.detectByContent(py) == "python")

        // ===== XML =====
        let xml = "<?xml version=\"1.0\"?>\n<root><item id=\"1\">value</item></root>"
        check("XML 识别", LanguageManager.detectByContent(xml) == "xml")

        // ===== HTML =====
        let html = "<!DOCTYPE html>\n<html><body><h1>Title</h1></body></html>"
        check("HTML 识别", LanguageManager.detectByContent(html) == "hypertext")

        // ===== Markdown =====
        let md = "# 标题\n\n- 列表项1\n- 列表项2\n\n```swift\nprint(1)\n```"
        check("Markdown 识别", LanguageManager.detectByContent(md) == "markdown")

        // ===== 纯文本不误判 =====
        let plain = "这是一段普通的纯文本内容，没有代码特征，只是随便写点东西。"
        check("纯文本不误判", LanguageManager.detectByContent(plain) == nil)

        // ===== 短文本不判断 =====
        check("短文本 nil", LanguageManager.detectByContent("hi") == nil)

        // ===== 中文 SQL 混合（含 SELECT 特征）=====
        let sqlCn = """
        查询用户订单：
        SELECT id, name FROM users WHERE status = 'active' ORDER BY created_at
        """
        check("中文+SQL 识别", LanguageManager.detectByContent(sqlCn) == "sql")

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
