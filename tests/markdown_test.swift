// Markdown 渲染离屏单元测试
// 验证：块级（标题/代码块/引用/列表/任务清单/表格/分隔线/段落/setext）+ 行内（强调/代码/链接/图片/自动链接）+ 转义
// 编译: swiftc -o /tmp/markdown_test tests/markdown_test.swift app/Sources/Editor/MarkdownRenderer.swift app/Sources/Editor/MarkdownAssetInliner.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

func has(_ html: String, _ needle: String) -> Bool { html.contains(needle) }

@main
struct MarkdownTestMain {
    static func main() {
        // ===== 标题 =====
        check("h1", has(MarkdownRenderer.renderBody("# 标题"), "<h1>标题</h1>"))
        check("h3", has(MarkdownRenderer.renderBody("### 三级"), "<h3>三级</h3>"))
        check("h6", has(MarkdownRenderer.renderBody("###### 六级"), "<h6>六级</h6>"))
        check("非标题（# 后无空格）", has(MarkdownRenderer.renderBody("#标题"), "<p>#标题</p>"))
        check("setext h1", has(MarkdownRenderer.renderBody("标题\n==="), "<h1>标题</h1>"))
        check("setext h2", has(MarkdownRenderer.renderBody("标题\n---"), "<h2>标题</h2>"))

        // ===== 段落 =====
        check("段落", has(MarkdownRenderer.renderBody("第一行\n第二行"), "<p>第一行 第二行</p>"))
        check("两段落", {
            let h = MarkdownRenderer.renderBody("甲\n\n乙")
            return h.contains("<p>甲</p>") && h.contains("<p>乙</p>")
        }())

        // ===== 行内强调 =====
        check("粗体 **", has(MarkdownRenderer.renderBody("这是 **粗** 体"), "<strong>粗</strong>"))
        check("粗体 __", has(MarkdownRenderer.renderBody("这是 __粗__ 体"), "<strong>粗</strong>"))
        check("斜体 *", has(MarkdownRenderer.renderBody("这是 *斜* 体"), "<em>斜</em>"))
        check("斜体 _", has(MarkdownRenderer.renderBody("这是 _斜_ 体"), "<em>斜</em>"))
        check("删除线", has(MarkdownRenderer.renderBody("~~删~~"), "<del>删</del>"))
        check("行内代码", has(MarkdownRenderer.renderBody("用 `let x = 1` 赋值"), "<code>let x = 1</code>"))
        check("行内代码内不再解析强调", has(MarkdownRenderer.renderBody("`a **b** c`"), "<code>a **b** c</code>"))
        check("行内代码转义", has(MarkdownRenderer.renderBody("`a < b`"), "<code>a &lt; b</code>"))

        // ===== HTML 转义（防注入）=====
        check("正文转义", has(MarkdownRenderer.renderBody("<script>alert(1)</script>"), "&lt;script&gt;"))
        check("段落内尖括号", has(MarkdownRenderer.renderBody("1 < 2 且 3 > 2"), "1 &lt; 2"))

        // ===== 围栏代码块 =====
        check("代码块", {
            let h = MarkdownRenderer.renderBody("```\nlet a = 1\n```")
            return h.contains("<pre><code>let a = 1</code></pre>")
        }())
        check("代码块带语言", has(MarkdownRenderer.renderBody("```swift\nlet a = 1\n```"), "class=\"language-swift\""))
        check("代码块内容转义", has(MarkdownRenderer.renderBody("```\n<div>\n```"), "&lt;div&gt;"))
        check("代码块内不解析", has(MarkdownRenderer.renderBody("```\n# 不是标题\n```"), "# 不是标题"))

        // ===== 引用 =====
        check("引用", has(MarkdownRenderer.renderBody("> 引用文本"), "<blockquote>"))
        check("引用多行合并", {
            let h = MarkdownRenderer.renderBody("> 甲\n> 乙")
            return h.contains("甲") && h.contains("乙") && h.components(separatedBy: "<blockquote>").count == 2
        }())
        check("引用内代码块", {
            let h = MarkdownRenderer.renderBody("> ```\n> x\n> ```")
            return h.contains("<blockquote>") && h.contains("<pre><code>")
        }())

        // ===== 列表 =====
        check("无序列表", {
            let h = MarkdownRenderer.renderBody("- 甲\n- 乙")
            return h.contains("<ul>") && h.contains("<li>甲</li>") && h.contains("<li>乙</li>")
        }())
        check("有序列表", {
            let h = MarkdownRenderer.renderBody("1. 甲\n2. 乙")
            return h.contains("<ol>") && h.contains("<li>甲</li>")
        }())
        check("有序列表起始值", has(MarkdownRenderer.renderBody("3. 甲\n4. 乙"), "<ol start=\"3\">"))
        check("列表中行内解析", has(MarkdownRenderer.renderBody("- **粗**"), "<li><strong>粗</strong></li>"))
        check("嵌套列表", {
            let h = MarkdownRenderer.renderBody("- 甲\n  - 甲一\n- 乙")
            return h.components(separatedBy: "<ul>").count == 3   // 外层 + 内层
        }())

        // ===== 任务清单 =====
        check("任务未勾选", has(MarkdownRenderer.renderBody("- [ ] 待办"), "<input type=\"checkbox\" disabled>"))
        check("任务已勾选", has(MarkdownRenderer.renderBody("- [x] 完成"), "<input type=\"checkbox\" disabled checked>"))

        // ===== 表格 =====
        check("表格结构", {
            let h = MarkdownRenderer.renderBody("| 甲 | 乙 |\n|---|---|\n| 1 | 2 |")
            return h.contains("<table>") && h.contains("<th>甲</th>") && h.contains("<td>1</td>") && h.contains("<td>2</td>")
        }())
        check("表格对齐", {
            let h = MarkdownRenderer.renderBody("| 甲 | 乙 | 丙 |\n|:--|:-:|--:|\n| 1 | 2 | 3 |")
            return h.contains("style=\"text-align:left\"") && h.contains("style=\"text-align:center\"") && h.contains("style=\"text-align:right\"")
        }())
        check("表格缺列补空", {
            let h = MarkdownRenderer.renderBody("| 甲 | 乙 |\n|---|---|\n| 1 |")
            return h.contains("<td>1</td>") && h.contains("<td></td>")
        }())

        // ===== 链接 / 图片 / 自动链接 =====
        check("链接", has(MarkdownRenderer.renderBody("[官网](https://example.com)"), "<a href=\"https://example.com\">官网</a>"))
        check("链接带 title", has(MarkdownRenderer.renderBody("[x](https://a.com \"说明\")"), "title=\"说明\""))
        check("图片", has(MarkdownRenderer.renderBody("![图](./img/a.png)"), "<img src=\"./img/a.png\" alt=\"图\">"))
        check("图片带 title", has(MarkdownRenderer.renderBody("![图](./a.png \"t\")"), "title=\"t\""))
        check("自动链接 <>", has(MarkdownRenderer.renderBody("<https://a.com>"), "<a href=\"https://a.com\">https://a.com</a>"))
        check("裸 URL", has(MarkdownRenderer.renderBody("见 https://a.com/x 处"), "<a href=\"https://a.com/x\">https://a.com/x</a>"))

        // ===== 分隔线 =====
        check("分隔线 ---", has(MarkdownRenderer.renderBody("甲\n\n---\n\n乙"), "<hr>"))
        check("分隔线 ***", has(MarkdownRenderer.renderBody("***"), "<hr>"))

        // ===== 整页 =====
        check("整页含 doctype", has(MarkdownRenderer.renderPage("# 甲"), "<!DOCTYPE html>"))
        check("整页含样式", has(MarkdownRenderer.renderPage("# 甲"), "<style>"))
        check("整页含正文", has(MarkdownRenderer.renderPage("# 甲"), "<h1>甲</h1>"))
        check("暗色主题", has(MarkdownRenderer.renderPage("# 甲", isDark: true), "color-scheme: dark"))

        // ===== 本地图片内联（MarkdownAssetInliner）=====
        let tmpDir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("md-inliner-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        let pngBase64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
        if let data = Data(base64Encoded: pngBase64) {
            try? data.write(to: tmpDir.appendingPathComponent("a.png"))
        }
        let rawHTML = "<img src=\"a.png\"><p>x</p><img src=\"https://x.com/b.png\"><img src=\"missing.png\">"
        let inlined = MarkdownAssetInliner.inlineImages(rawHTML, baseDirectory: tmpDir)
        check("相对图片内联为 data:", has(inlined, "src=\"data:image/png;base64,"))
        check("远端图片不内联", has(inlined, "src=\"https://x.com/b.png\""))
        check("缺失图片保留原样", has(inlined, "src=\"missing.png\""))
        check("其余 HTML 不动", has(inlined, "<p>x</p>"))
        check("baseDirectory 为 nil 时原样返回", MarkdownAssetInliner.inlineImages(rawHTML, baseDirectory: nil) == rawHTML)
        check("mime: png", MarkdownAssetInliner.mimeType(forPathExtension: "PNG") == "image/png")
        check("mime: jpeg", MarkdownAssetInliner.mimeType(forPathExtension: "jpeg") == "image/jpeg")
        check("mime: svg", MarkdownAssetInliner.mimeType(forPathExtension: "svg") == "image/svg+xml")
        check("mime: 未知扩展", MarkdownAssetInliner.mimeType(forPathExtension: "xyz") == "application/octet-stream")
        try? FileManager.default.removeItem(at: tmpDir)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
