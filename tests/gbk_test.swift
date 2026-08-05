// GBK 编码离屏单元测试
// 验证：GBK 检测、读取、写入、显示名
// 编译: swiftc -o /tmp/gbk_test gbk_test.swift app/Sources/Core/NppDocument.swift app/Sources/Core/LanguageManager.swift
import Foundation

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct GbkTestMain {
    static func main() {
        // 1. GBK NSStringEncoding 可用
        guard let gbk = NppDocument.gbkNSStringEncoding else {
            check("GBK 编码可用", false)
            exit(1)
        }
        check("GBK 编码可用", true)

        // 2. GBK 数据检测 → .gbk
        let gbkData = "中文内容".data(using: String.Encoding(rawValue: gbk))!
        check("GBK 字节数(8) < UTF-8(12)", gbkData.count < "中文内容".utf8.count)
        let detected = NppDocument.detectEncoding(gbkData)
        check("GBK 检测为 .gbk", detected == .gbk)

        // 3. UTF-8 数据仍检测为 .utf8（不误判）
        let utf8Data = "中文".data(using: .utf8)!
        check("UTF-8 仍为 .utf8", NppDocument.detectEncoding(utf8Data) == .utf8)

        // 4. BOM 优先
        var bomData = Data([0xEF, 0xBB, 0xBF])
        bomData.append("中文".data(using: .utf8)!)
        check("BOM 优先", NppDocument.detectEncoding(bomData) == .utf8BOM)

        // 5. 读写往返
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("gbk_test_\(UUID().uuidString).txt")
        let doc = NppDocument(url: tmp)
        doc.encoding = .gbk
        try! doc.writeContents("你好，世界！测试123")
        let readDoc = NppDocument(url: tmp)
        let content = try! readDoc.readContents()
        check("GBK 写读往返", content == "你好，世界！测试123")
        check("读后编码为 .gbk", readDoc.encoding == .gbk)

        // 6. 显示名
        check("显示名 GBK", NppDocument.FileEncoding.gbk.displayName == "GBK")

        try? FileManager.default.removeItem(at: tmp)
        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
