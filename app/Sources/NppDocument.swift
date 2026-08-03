//
//  NppDocument.swift
//  文档模型：路径/标题/语言/编码 + 文件 IO（参考 Notepad++ Buffer 思想，P0 简化版）
//
import Foundation

final class NppDocument {
    enum DocStatus {
        case newUntitled      // 未命名新文档
        case saved            // 已保存，无修改
        case modified         // 有未保存修改
    }

    var url: URL?
    var status: DocStatus = .newUntitled
    var lexerName: String?
    var displayTitleOverride: String?

    /// 是否已保存到磁盘（决定"保存"还是"另存为"）
    var hasFile: Bool { url != nil }

    init(url: URL?) {
        self.url = url
        if let u = url {
            self.lexerName = LanguageManager.lexerName(forFilename: u.lastPathComponent)
            self.status = .saved
        }
    }

    var displayTitle: String {
        if let u = url { return u.lastPathComponent }
        return displayTitleOverride ?? "new 1"
    }

    // MARK: - 文件 IO

    /// 读取文件内容（UTF-8 优先，带 BOM 检测）
    func readContents() -> String {
        guard let u = url else { return "" }
        do {
            let data = try Data(contentsOf: u)
            // BOM 检测
            if data.starts(with: [0xEF, 0xBB, 0xBF]) {
                return String(data: data.dropFirst(3), encoding: .utf8) ?? ""
            }
            if let s = String(data: data, encoding: .utf8) { return s }
            // 回退到系统编码
            if let s = String(data: data, encoding: .isoLatin1) { return s }
            return ""
        } catch {
            NSLog("NppX: read failed %@", error.localizedDescription)
            return ""
        }
    }

    /// 写文件（UTF-8 + BOM 可选）
    func writeContents(_ text: String, withBOM: Bool = true) throws {
        guard let u = url else {
            throw NSError(domain: "NppX", code: 1, userInfo: [NSLocalizedDescriptionKey: "No file URL"])
        }
        var data = Data()
        if withBOM { data.append(contentsOf: [0xEF, 0xBB, 0xBF]) }
        data.append(text.data(using: .utf8) ?? Data())
        try data.write(to: u, options: .atomic)
    }
}
