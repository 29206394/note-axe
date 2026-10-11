//
//  MarkdownRenderer.swift
//  note-axe — Markdown → HTML 渲染（纯逻辑，无 UI 依赖，可离屏单测）
//
//  设计：行式块解析（fence / 标题 / 引用 / 列表 / 表格 / 分隔线 / 段落）+ 行内解析
//  （code span / 图片 / 链接 / 加粗 / 斜体 / 删除线 / 自动链接）。
//  只依赖 Foundation，禁止引入外部 Swift 包（项目纯 CommandLineTools 构建）。
//

import Foundation

enum MarkdownRenderer {

    // MARK: - 主题 CSS 变量

    /// 渲染整页 HTML（含样式），isDark 决定配色
    static func renderPage(_ markdown: String, title: String = "", isDark: Bool = false) -> String {
        let body = renderBody(markdown)
        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>\(escapeHTML(title))</title>
        <style>
        \(css(isDark: isDark))
        </style>
        </head>
        <body>
        <article class="markdown-body">
        \(body)
        </article>
        </body>
        </html>
        """
    }

    static func css(isDark: Bool) -> String {
        let bg = isDark ? "#1e1f22" : "#ffffff"
        let fg = isDark ? "#d4d4d4" : "#24292f"
        let muted = isDark ? "#9aa0a6" : "#57606a"
        let border = isDark ? "#3a3d42" : "#d8dee4"
        let codeBG = isDark ? "#2b2d31" : "#f6f8fa"
        let link = isDark ? "#6cb6ff" : "#0969da"
        let quoteBG = isDark ? "#26282c" : "#f6f8fa"
        return """
        :root { color-scheme: \(isDark ? "dark" : "light"); }
        * { box-sizing: border-box; }
        html, body { margin: 0; padding: 0; background: \(bg); }
        body {
          font: 13px/1.65 -apple-system, "Helvetica Neue", "PingFang SC", sans-serif;
          color: \(fg);
          -webkit-font-smoothing: antialiased;
        }
        .markdown-body { padding: 16px 20px 64px; word-wrap: break-word; }
        .markdown-body h1, .markdown-body h2 { border-bottom: 1px solid \(border); padding-bottom: .3em; }
        .markdown-body h1 { font-size: 1.9em; margin: .6em 0 .6em; }
        .markdown-body h2 { font-size: 1.5em; margin: 1.1em 0 .6em; }
        .markdown-body h3 { font-size: 1.25em; margin: 1.1em 0 .5em; }
        .markdown-body h4 { font-size: 1.05em; margin: 1em 0 .5em; }
        .markdown-body h5, .markdown-body h6 { font-size: 1em; margin: 1em 0 .5em; color: \(muted); }
        .markdown-body p { margin: 0 0 1em; }
        .markdown-body a { color: \(link); text-decoration: none; }
        .markdown-body a:hover { text-decoration: underline; }
        .markdown-body code {
          font: 12px/1.5 ui-monospace, SFMono-Regular, Menlo, monospace;
          background: \(codeBG); padding: .2em .4em; border-radius: 4px;
        }
        .markdown-body pre {
          background: \(codeBG); padding: 12px 14px; border-radius: 6px;
          overflow: auto; margin: 0 0 1em;
        }
        .markdown-body pre code { background: none; padding: 0; font-size: 12px; }
        .markdown-body blockquote {
          margin: 0 0 1em; padding: .2em 1em; color: \(muted);
          border-left: 4px solid \(border); background: \(quoteBG);
        }
        .markdown-body ul, .markdown-body ol { margin: 0 0 1em; padding-left: 2em; }
        .markdown-body li { margin: .2em 0; }
        .markdown-body li.task { list-style: none; margin-left: -1.4em; }
        .markdown-body li.task input { margin-right: .45em; }
        .markdown-body table { border-collapse: collapse; margin: 0 0 1em; display: block; overflow: auto; }
        .markdown-body th, .markdown-body td { border: 1px solid \(border); padding: 6px 12px; }
        .markdown-body th { background: \(codeBG); font-weight: 600; }
        .markdown-body hr { border: 0; border-top: 1px solid \(border); margin: 1.6em 0; }
        .markdown-body img { max-width: 100%; }
        """
    }

    // MARK: - 块级解析

    static func renderBody(_ markdown: String) -> String {
        let normalized = markdown
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        return renderBlocks(lines).joined(separator: "\n")
    }

    private static func renderBlocks(_ lines: [String]) -> [String] {
        var out: [String] = []
        var i = 0
        let end = lines.count

        while i < end {
            let raw = lines[i]
            let line = raw.trimmingCharacters(in: .whitespaces)

            // 空行
            if line.isEmpty { i += 1; continue }

            // 围栏代码块 ``` 或 ~~~
            if let info = fenceMarker(line) {
                var code: [String] = []
                var j = i + 1
                while j < end && fenceMarker(lines[j].trimmingCharacters(in: .whitespaces)) == nil {
                    code.append(lines[j]); j += 1
                }
                let lang = info.isEmpty ? "" : " class=\"language-\(escapeAttribute(info))\""
                out.append("<pre><code\(lang)>\(escapeHTML(code.joined(separator: "\n")))</code></pre>")
                i = min(j + 1, end)
                continue
            }

            // 分隔线
            if isThematicBreak(line) {
                out.append("<hr>")
                i += 1
                continue
            }

            // ATX 标题
            if let (level, text) = atxHeading(line) {
                out.append("<h\(level)>\(inline(text))</h\(level)>")
                i += 1
                continue
            }

            // 引用（连续 > 行合并后递归）
            if line.hasPrefix(">") {
                var quoted: [String] = []
                var j = i
                while j < end {
                    let l = lines[j].trimmingCharacters(in: .whitespaces)
                    guard l.hasPrefix(">") else { break }
                    var inner = String(l.dropFirst())
                    if inner.hasPrefix(" ") { inner.removeFirst() }
                    quoted.append(inner)
                    j += 1
                }
                let innerHTML = renderBlocks(quoted).joined(separator: "\n")
                out.append("<blockquote>\n\(innerHTML)\n</blockquote>")
                i = j
                continue
            }

            // 表格：当前行含 |，下一行是分隔行
            if line.contains("|"), i + 1 < end, isTableSeparator(lines[i + 1].trimmingCharacters(in: .whitespaces)) {
                let aligns = tableAlignments(lines[i + 1].trimmingCharacters(in: .whitespaces))
                let header = splitTableRow(line)
                var rows: [[String]] = []
                var j = i + 2
                while j < end {
                    let l = lines[j].trimmingCharacters(in: .whitespaces)
                    if l.isEmpty || !l.contains("|") { break }
                    rows.append(splitTableRow(l))
                    j += 1
                }
                out.append(tableHTML(header: header, rows: rows, aligns: aligns))
                i = j
                continue
            }

            // 列表（有序/无序，支持一层嵌套）
            if listItem(raw) != nil {
                let (html, next) = listHTML(lines, from: i)
                out.append(html)
                i = next
                continue
            }

            // setext 标题：下一行是全 = 或 -
            if i + 1 < end {
                let next = lines[i + 1].trimmingCharacters(in: .whitespaces)
                if isSetextUnderline(next, char: "=") {
                    out.append("<h1>\(inline(line))</h1>")
                    i += 2
                    continue
                }
                if isSetextUnderline(next, char: "-") && !line.contains("|") {
                    out.append("<h2>\(inline(line))</h2>")
                    i += 2
                    continue
                }
            }

            // 段落：连续非空且非块起始行
            var para: [String] = []
            var j = i
            while j < end {
                let l = lines[j]
                let t = l.trimmingCharacters(in: .whitespaces)
                if t.isEmpty { break }
                if !para.isEmpty && isBlockStarter(lines, at: j) { break }
                para.append(t)
                j += 1
            }
            out.append("<p>\(inline(para.joined(separator: "\n")))</p>")
            i = j
        }
        return out
    }

    private static func isBlockStarter(_ lines: [String], at index: Int) -> Bool {
        let line = lines[index].trimmingCharacters(in: .whitespaces)
        if fenceMarker(line) != nil { return true }
        if isThematicBreak(line) { return true }
        if atxHeading(line) != nil { return true }
        if line.hasPrefix(">") { return true }
        if listItem(lines[index]) != nil { return true }
        if line.contains("|"), index + 1 < lines.count,
           isTableSeparator(lines[index + 1].trimmingCharacters(in: .whitespaces)) { return true }
        return false
    }

    // MARK: - 列表

    private struct ListItem {
        let ordered: Bool
        let start: Int
        let indent: Int
        let content: String
        let task: Bool?   // nil = 非任务项
    }

    private static func listItem(_ line: String) -> ListItem? {
        let indent = line.prefix(while: { $0 == " " }).count
        var rest = String(line.dropFirst(indent))
        var ordered = false
        var start = 1
        if rest.hasPrefix("- ") || rest.hasPrefix("* ") || rest.hasPrefix("+ ") {
            rest = String(rest.dropFirst(2))
        } else {
            // 有序：数字 + . 或 )
            let digits = rest.prefix(while: { $0.isNumber })
            if !digits.isEmpty, let n = Int(digits), n >= 0 {
                let after = rest.dropFirst(digits.count)
                if after.hasPrefix(". ") || after.hasPrefix(") ") {
                    ordered = true
                    start = n
                    rest = String(after.dropFirst(2))
                } else {
                    return nil
                }
            } else {
                return nil
            }
        }
        var task: Bool? = nil
        let lower = rest.lowercased()
        if lower.hasPrefix("[ ] ") { task = false; rest = String(rest.dropFirst(4)) }
        else if lower.hasPrefix("[x] ") { task = true; rest = String(rest.dropFirst(4)) }
        return ListItem(ordered: ordered, start: start, indent: indent, content: rest, task: task)
    }

    /// 收集从 index 起的连续列表 → HTML，返回 (html, 下一行索引)
    private static func listHTML(_ lines: [String], from index: Int) -> (String, Int) {
        let end = lines.count
        guard let first = listItem(lines[index]) else { return ("", index + 1) }
        let baseIndent = first.indent
        let ordered = first.ordered
        let tag = ordered ? "ol" : "ul"
        var items: [String] = []
        var i = index
        let startAttr = ordered && first.start != 1 ? " start=\"\(first.start)\"" : ""

        while i < end {
            let line = lines[i]
            guard let item = listItem(line) else {
                // 宽松续行：缩进 2+ 的非空行并入上一项
                let t = lines[i].trimmingCharacters(in: .whitespaces)
                if !t.isEmpty, !items.isEmpty, lines[i].prefix(while: { $0 == " " }).count > baseIndent {
                    items[items.count - 1] += "<br>" + inline(t)
                    i += 1
                    continue
                }
                break
            }
            if item.indent > baseIndent {
                // 嵌套子列表：递归渲染后并入上一项
                let (sub, next) = listHTML(lines, from: i)
                if !items.isEmpty { items[items.count - 1] += "\n" + sub }
                i = next
                continue
            }
            if item.indent < baseIndent || item.ordered != ordered { break }
            var inner = inline(item.content)
            var cls = ""
            if let t = item.task {
                cls = " class=\"task\""
                inner = "<input type=\"checkbox\" disabled\(t ? " checked" : "")>" + inner
            }
            items.append("<li\(cls)>\(inner)</li>")
            i += 1
        }
        return ("<\(tag)\(startAttr)>\n" + items.joined(separator: "\n") + "\n</\(tag)>", i)
    }

    // MARK: - 表格

    private static func isTableSeparator(_ line: String) -> Bool {
        guard line.contains("-") else { return false }
        let cells = splitTableRow(line)
        guard !cells.isEmpty else { return false }
        return cells.allSatisfy { cell in
            let c = cell.trimmingCharacters(in: .whitespaces)
            guard !c.isEmpty else { return false }
            let stripped = c.trimmingCharacters(in: CharacterSet(charactersIn: ":"))
            return !stripped.isEmpty && stripped.allSatisfy { $0 == "-" }
        }
    }

    private static func splitTableRow(_ line: String) -> [String] {
        var s = line.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("|") { s.removeFirst() }
        if s.hasSuffix("|") { s.removeLast() }
        return s.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }

    private static func tableAlignments(_ separator: String) -> [String] {
        splitTableRow(separator).map { cell in
            let c = cell.trimmingCharacters(in: .whitespaces)
            let left = c.hasPrefix(":")
            let right = c.hasSuffix(":")
            if left && right { return "center" }
            if right { return "right" }
            if left { return "left" }
            return ""
        }
    }

    private static func tableHTML(header: [String], rows: [[String]], aligns: [String]) -> String {
        func alignAttr(_ idx: Int) -> String {
            guard idx < aligns.count, !aligns[idx].isEmpty else { return "" }
            return " style=\"text-align:\(aligns[idx])\""
        }
        var html = "<table>\n<thead>\n<tr>\n"
        for (idx, cell) in header.enumerated() {
            html += "<th\(alignAttr(idx))>\(inline(cell))</th>\n"
        }
        html += "</tr>\n</thead>\n"
        if !rows.isEmpty {
            html += "<tbody>\n"
            for row in rows {
                html += "<tr>\n"
                for idx in 0..<header.count {
                    let cell = idx < row.count ? row[idx] : ""
                    html += "<td\(alignAttr(idx))>\(inline(cell))</td>\n"
                }
                html += "</tr>\n"
            }
            html += "</tbody>\n"
        }
        html += "</table>"
        return html
    }

    // MARK: - 行内解析

    static func inline(_ text: String) -> String {
        var work = text
        // 1) 抽出 code span，占位保护（内部不再解析行内语法）
        var codes: [String] = []
        work = replaceCodeSpans(work, store: &codes)

        // 2) 转义 HTML
        work = escapeHTML(work)

        // 3) 软换行：行尾两空格或反斜杠 → <br>
        work = work.replacingOccurrences(of: "  \n", with: "<br>\n")
        work = work.replacingOccurrences(of: "\\\n", with: "<br>\n")
        // 普通换行在段落内视为空格
        work = work.replacingOccurrences(of: "\n", with: " ")

        // 4) 图片 → 链接 → 自动链接
        work = replaceRegex(work, #"!\[([^\]]*)\]\(([^)\s]+)(?:\s+"([^"]*)")?\)"#) { m in
            let alt = m[1], src = escapeAttribute(m[2]), title = m.count > 3 ? m[3] : ""
            let t = title.isEmpty ? "" : " title=\"\(title)\""
            return "<img src=\"\(src)\" alt=\"\(alt)\"\(t)>"
        }
        work = replaceRegex(work, #"\[([^\]]+)\]\(([^)\s]+)(?:\s+"([^"]*)")?\)"#) { m in
            let label = m[1], href = escapeAttribute(m[2]), title = m.count > 3 ? m[3] : ""
            let t = title.isEmpty ? "" : " title=\"\(title)\""
            return "<a href=\"\(href)\"\(t)>\(label)</a>"
        }
        work = replaceRegex(work, #"&lt;(https?://[^\s&]+)&gt;"#) { m in
            "<a href=\"\(m[1])\">\(m[1])</a>"
        }
        // 裸 URL（不在 href 内：简化判据 = 前面不是 = 或 " ）
        work = replaceRegex(work, #"(^|[\s(])(https?://[^\s<>()]+)"#) { m in
            "\(m[1])<a href=\"\(m[2])\">\(m[2])</a>"
        }

        // 5) 强调（先 ** 后 *，先 __ 后 _）
        work = replaceRegex(work, #"\*\*([^\s][^\*]*?)\*\*"#) { "<strong>\($0[1])</strong>" }
        work = replaceRegex(work, #"__([^\s_][^_]*?)__"#) { "<strong>\($0[1])</strong>" }
        work = replaceRegex(work, #"\*([^\s\*][^\*]*?)\*"#) { "<em>\($0[1])</em>" }
        work = replaceRegex(work, #"(?<![\w_])_([^\s_][^_]*?)_(?![\w_])"#) { "<em>\($0[1])</em>" }
        work = replaceRegex(work, #"~~([^\s][^~]*?)~~"#) { "<del>\($0[1])</del>" }

        // 6) 还原 code span
        for (idx, code) in codes.enumerated() {
            work = work.replacingOccurrences(of: "\u{0}CODE\(idx)\u{0}", with: "<code>\(escapeHTML(code))</code>")
        }
        return work
    }

    private static func replaceCodeSpans(_ text: String, store: inout [String]) -> String {
        var result = ""
        let chars = Array(text)
        var i = 0
        while i < chars.count {
            if chars[i] == "`" {
                // 统计反引号数量
                var ticks = 0
                while i < chars.count && chars[i] == "`" { ticks += 1; i += 1 }
                let closer = String(repeating: "`", count: ticks)
                // 找闭合
                var j = i
                var found = -1
                while j < chars.count {
                    if chars[j] == "`" {
                        var k = j
                        var run = 0
                        while k < chars.count && chars[k] == "`" { run += 1; k += 1 }
                        if run == ticks { found = j; break }
                        j = k
                    } else {
                        j += 1
                    }
                }
                if found >= 0 {
                    var code = String(chars[i..<found])
                    if code.hasPrefix(" ") && code.hasSuffix(" ") && code.count > 1 {
                        code = String(code.dropFirst().dropLast())
                    }
                    result += "\u{0}CODE\(store.count)\u{0}"
                    store.append(code)
                    i = found + closer.count
                    continue
                } else {
                    result += String(repeating: "`", count: ticks)
                    continue
                }
            }
            result.append(chars[i])
            i += 1
        }
        return result
    }

    // MARK: - 小工具

    private static func fenceMarker(_ line: String) -> String? {
        guard line.hasPrefix("```") || line.hasPrefix("~~~") else { return nil }
        let marker = line.hasPrefix("```") ? "```" : "~~~"
        return String(line.dropFirst(marker.count)).trimmingCharacters(in: .whitespaces)
    }

    private static func isThematicBreak(_ line: String) -> Bool {
        let stripped = line.replacingOccurrences(of: " ", with: "")
        guard stripped.count >= 3 else { return false }
        return stripped.allSatisfy { $0 == "-" } || stripped.allSatisfy { $0 == "*" } || stripped.allSatisfy { $0 == "_" }
    }

    private static func atxHeading(_ line: String) -> (Int, String)? {
        var level = 0
        var idx = line.startIndex
        while idx < line.endIndex && line[idx] == "#" && level < 7 {
            level += 1
            idx = line.index(after: idx)
        }
        guard level >= 1 && level <= 6 else { return nil }
        guard idx == line.endIndex || line[idx] == " " else { return nil }
        var text = String(line[idx...]).trimmingCharacters(in: .whitespaces)
        // 去掉结尾的 # 序列
        while text.hasSuffix("#") { text.removeLast() }
        return (level, text.trimmingCharacters(in: .whitespaces))
    }

    private static func isSetextUnderline(_ line: String, char: Character) -> Bool {
        let stripped = line.replacingOccurrences(of: " ", with: "")
        return stripped.count >= 1 && stripped.allSatisfy { $0 == char }
    }

    static func escapeHTML(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    static func escapeAttribute(_ text: String) -> String {
        escapeHTML(text)
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    private static func replaceRegex(_ text: String, _ pattern: String, _ transform: ([String]) -> String) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return text }
        let ns = text as NSString
        let matches = re.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return text }
        var result = ""
        var last = 0
        for m in matches {
            result += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            var groups: [String] = []
            for g in 0..<m.numberOfRanges {
                let r = m.range(at: g)
                groups.append(r.location == NSNotFound ? "" : ns.substring(with: r))
            }
            result += transform(groups)
            last = m.range.location + m.range.length
        }
        result += ns.substring(from: last)
        return result
    }
}
