//
//  FileSearcher.swift
//  在文件中查找（多文件搜索）：递归目录，逐文件全文搜索，返回结构化结果
//
import Foundation

/// 单个搜索结果
struct SearchResult {
    let fileURL: URL
    let line: Int       // 1 基
    let column: Int     // 1 基
    let lineText: String
    let matchRange: NSRange // 行内字节范围
}

/// 多文件搜索器（同步执行；大目录建议在后台队列调用）
enum FileSearcher {

    /// 默认跳过的目录
    private static let skipDirs: Set<String> = [
        ".git", ".svn", ".hg", "node_modules", "build", "DerivedData",
        "Pods", ".build", "dist", ".hermes", ".cache",
    ]

    /// 递归搜索目录，返回所有命中（按文件路径排序）
    /// - Parameters:
    ///   - root: 起始目录
    ///   - needle: 搜索词
    ///   - flags: SCFIND 风格 flags（4=大小写 2=全字 0x200000=正则）
    ///   - maxResults: 结果上限（防超大目录爆炸）
    static func search(root: URL, needle: String, flags: Int = 0, maxResults: Int = 500) -> [SearchResult] {
        guard !needle.isEmpty else { return [] }
        var results: [SearchResult] = []

        // 正则 flag（RE2 兼容子集，用 NSRegularExpression 处理）
        let isRegex = flags & 0x00200000 != 0
        let caseSensitive = flags & 4 != 0
        let wholeWord = flags & 2 != 0

        var regex: NSRegularExpression?
        if isRegex {
            regex = try? NSRegularExpression(pattern: needle, options: caseSensitive ? [] : [.caseInsensitive])
        }

        // 递归遍历
        func walk(_ dir: URL) {
            guard let contents = try? FileManager.default.contentsOfDirectory(
                at: dir, includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey], options: [.skipsHiddenFiles]
            ) else { return }

            for url in contents {
                guard results.count < maxResults else { return }
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
                if isDir {
                    if !skipDirs.contains(url.lastPathComponent) {
                        walk(url)
                    }
                } else {
                    scanFile(url)
                }
            }
        }

        func scanFile(_ url: URL) {
            guard results.count < maxResults else { return }
            // 读文件（限制大小：>5MB 跳过）
            guard let data = try? Data(contentsOf: url), data.count < 5 * 1024 * 1024 else { return }
            guard let content = String(data: data, encoding: .utf8) else { return }

            let lines = content.components(separatedBy: .newlines)

            for (idx, line) in lines.enumerated() {
                guard results.count < maxResults else { return }
                if isRegex, let re = regex {
                    let nsLine = line as NSString
                    let range = NSRange(location: 0, length: nsLine.length)
                    re.enumerateMatches(in: line, options: [], range: range) { m, _, _ in
                        guard results.count < maxResults, let m = m else { return }
                        let r = m.range
                        if wholeWord && !isWholeWord(nsLine, r) { return }
                        results.append(SearchResult(
                            fileURL: url, line: idx + 1, column: r.location + 1,
                            lineText: line, matchRange: r
                        ))
                    }
                } else {
                    let nsLine = line as NSString
                    var searchRange = NSRange(location: 0, length: nsLine.length)
                    while true {
                        guard results.count < maxResults else { return }
                        let found = nsLine.range(of: needle, options: searchOptions(caseSensitive: caseSensitive), range: searchRange)
                        if found.location == NSNotFound { break }
                        if wholeWord && !isWholeWord(nsLine, found) {
                            searchRange = NSRange(location: found.location + 1, length: searchRange.length - (found.location + 1 - searchRange.location))
                            continue
                        }
                        results.append(SearchResult(
                            fileURL: url, line: idx + 1, column: found.location + 1,
                            lineText: line, matchRange: found
                        ))
                        searchRange = NSRange(location: found.location + found.length, length: searchRange.length - (found.location + found.length - searchRange.location))
                    }
                }
            }
        }

        walk(root)
        results.sort { $0.fileURL.path == $1.fileURL.path ? $0.line < $1.line : $0.fileURL.path < $1.fileURL.path }
        return results
    }

    private static func searchOptions(caseSensitive: Bool) -> NSString.CompareOptions {
        caseSensitive ? [.literal] : [.literal, .caseInsensitive]
    }

    /// 全字匹配校验（两侧不是字母/数字/下划线）
    private static func isWholeWord(_ s: NSString, _ range: NSRange) -> Bool {
        func isWordChar(_ c: unichar) -> Bool {
            (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95
        }
        if range.location > 0 && isWordChar(s.character(at: range.location - 1)) { return false }
        let end = range.location + range.length
        if end < s.length && isWordChar(s.character(at: end)) { return false }
        return true
    }
}
