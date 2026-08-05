//
//  NppDocument.swift
//  文档模型：路径/标题/语言/编码 + 文件 IO
//  编码策略（P1-2/P1-3）：
//    1. BOM 检测（UTF-8/16LE/16BE）→ 最可靠
//    2. 无 BOM → 系统 API（NSString.stringEncoding）
//    3. 系统 API lossy → 默认 UTF-8，用户可在状态栏手动切换
//
import Foundation

final class NppDocument {
    enum DocStatus {
        case newUntitled      // 未命名新文档
        case saved            // 已保存，无修改
        case modified         // 有未保存修改
    }

    enum FileEncoding: Equatable {
        case utf8            // UTF-8（无 BOM）
        case utf8BOM         // UTF-8 with BOM
        case utf16LE         // UTF-16 Little Endian
        case utf16BE         // UTF-16 Big Endian
        case other(UInt)     // 其他 String.Encoding rawValue

        var displayName: String {
            switch self {
            case .utf8: return "UTF-8"
            case .utf8BOM: return "UTF-8-BOM"
            case .utf16LE: return "UTF-16 LE"
            case .utf16BE: return "UTF-16 BE"
            case .other(let raw): return "Enc(0x\(String(raw, radix: 16)))"
            }
        }
    }

    var url: URL?
    /// 固定标签（pinned）：不显示 ×，关闭操作被保护
    var isPinned: Bool = false
    var status: DocStatus = .newUntitled
    var lexerName: String?
    var displayTitleOverride: String?
    var encoding: FileEncoding = .utf8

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

    // MARK: - 编码检测

    /// 从 BOM 检测编码
    static func detectEncodingFromBOM(_ data: Data) -> FileEncoding? {
        if data.starts(with: [0xEF, 0xBB, 0xBF]) { return .utf8BOM }
        if data.starts(with: [0xFF, 0xFE]) { return .utf16LE }
        if data.starts(with: [0xFE, 0xFF]) { return .utf16BE }
        return nil
    }

    /// 完整编码检测：BOM → 系统 API
    static func detectEncoding(_ data: Data) -> FileEncoding {
        if let bom = detectEncodingFromBOM(data) { return bom }

        // 无 BOM：用系统 API
        var converted: NSString?
        var usedLossy: ObjCBool = false
        let enc = NSString.stringEncoding(for: data, encodingOptions: [
            .suggestedEncodingsKey: [
                NSNumber(value: String.Encoding.utf8.rawValue),
                NSNumber(value: String.Encoding.shiftJIS.rawValue),
                NSNumber(value: String.Encoding.isoLatin1.rawValue),
            ],
        ], convertedString: &converted, usedLossyConversion: &usedLossy)

        if enc != 0 && !usedLossy.boolValue {
            return .other(enc)
        }
        return .utf8 // 默认
    }

    // MARK: - 文件 IO（编码感知）

    /// 切换文档编码（仅改内存标记，保存时生效）
    func setEncoding(_ newEncoding: FileEncoding) {
        encoding = newEncoding
    }

    /// 读取文件内容（按检测到的编码解码）
    func readContents() -> String {
        guard let u = url else { return "" }
        do {
            let data = try Data(contentsOf: u)
            self.encoding = NppDocument.detectEncoding(data)
            let body: Data
            switch self.encoding {
            case .utf8BOM:
                body = data.dropFirst(3)
                return String(data: body, encoding: .utf8) ?? ""
            case .utf16LE:
                body = data.dropFirst(2)
                return String(data: body, encoding: .utf16LittleEndian) ?? ""
            case .utf16BE:
                body = data.dropFirst(2)
                return String(data: body, encoding: .utf16BigEndian) ?? ""
            case .utf8:
                return String(data: data, encoding: .utf8) ?? ""
            case .other(let raw):
                return String(data: data, encoding: String.Encoding(rawValue: raw)) ?? ""
            }
        } catch {
            NSLog("NppX: read failed %@", error.localizedDescription)
            return ""
        }
    }

    /// 写文件（保留检测到的编码）
    func writeContents(_ text: String) throws {
        guard let u = url else {
            throw NSError(domain: "NppX", code: 1, userInfo: [NSLocalizedDescriptionKey: "No file URL"])
        }
        var data = Data()
        switch encoding {
        case .utf8BOM:
            data.append(contentsOf: [0xEF, 0xBB, 0xBF])
            data.append(text.data(using: .utf8) ?? Data())
        case .utf16LE:
            data.append(contentsOf: [0xFF, 0xFE])
            data.append(text.data(using: .utf16LittleEndian) ?? Data())
        case .utf16BE:
            data.append(contentsOf: [0xFE, 0xFF])
            data.append(text.data(using: .utf16BigEndian) ?? Data())
        case .utf8:
            data.append(text.data(using: .utf8) ?? Data())
        case .other(let raw):
            // 回退到 UTF-8（其他编码不可逆编码风险大）
            data.append(text.data(using: .utf8) ?? Data())
            _ = raw
        }
        try data.write(to: u, options: .atomic)
    }
}
