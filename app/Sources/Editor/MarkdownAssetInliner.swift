//
//  MarkdownAssetInliner.swift
//  note-axe — 把预览 HTML 里的本地相对图片内联成 data: URL
//
//  为什么内联：WKWebView 用 loadHTMLString 加载时，file:// 相对资源受限；
//  内联成 data: 后预览完全自包含，不需要向 WebView 开放任何目录读权限。
//  只依赖 Foundation，可离屏单测。
//

import Foundation

enum MarkdownAssetInliner {

    /// 单张图片的内联上限（8MB）——超过则保留原 src，避免预览卡顿
    static let maxInlineBytes = 8 * 1024 * 1024

    /// 把 <img src="相对路径"> 读成本地文件并内联为 data: URL；不可解析/超限的原样保留
    static func inlineImages(_ html: String, baseDirectory: URL?) -> String {
        guard let baseDir = baseDirectory else { return html }
        guard let re = try? NSRegularExpression(pattern: "<img src=\"([^\"]+)\"") else { return html }
        let ns = html as NSString
        let matches = re.matches(in: html, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return html }

        var result = ""
        var last = 0
        for m in matches {
            guard m.numberOfRanges >= 2 else { continue }
            let src = ns.substring(with: m.range(at: 1))
            result += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            if let dataURL = dataURL(forSource: src, baseDirectory: baseDir) {
                result += "<img src=\"\(dataURL)\""
            } else {
                result += ns.substring(with: m.range(at: 0))
            }
            last = m.range.location + m.range.length
        }
        result += ns.substring(from: last)
        return result
    }

    /// 远端 / data: / 绝对 file: 一律不处理；相对路径读文件 → data: URL
    static func dataURL(forSource src: String, baseDirectory: URL) -> String? {
        let lower = src.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("data:") || lower.hasPrefix("file://") {
            return nil
        }
        let decoded = src.removingPercentEncoding ?? src
        let fileURL = decoded.hasPrefix("/")
            ? URL(fileURLWithPath: decoded)
            : baseDirectory.appendingPathComponent(decoded)
        guard let data = try? Data(contentsOf: fileURL), !data.isEmpty, data.count <= maxInlineBytes else { return nil }
        return "data:\(mimeType(forPathExtension: fileURL.pathExtension));base64,\(data.base64EncodedString())"
    }

    static func mimeType(forPathExtension ext: String) -> String {
        switch ext.lowercased() {
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "gif": return "image/gif"
        case "svg": return "image/svg+xml"
        case "webp": return "image/webp"
        case "bmp": return "image/bmp"
        case "ico": return "image/x-icon"
        case "tiff", "tif": return "image/tiff"
        default: return "application/octet-stream"
        }
    }
}
