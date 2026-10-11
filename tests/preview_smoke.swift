// Markdown 预览离屏 smoke 测试（真实 WKWebView）
// 验证：渲染出的 HTML 在 WebView 里能出正确 DOM、能滚动、内联图片能解码加载
// 编译: swiftc -o /tmp/preview_smoke tests/preview_smoke.swift \
//         app/Sources/Editor/MarkdownRenderer.swift app/Sources/Editor/MarkdownAssetInliner.swift \
//         -framework Cocoa -framework WebKit
import Cocoa
import WebKit

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

/// 跑 run loop 直到条件成立或超时（WebKit 回调在主线程，不能阻塞等待）
func waitUntil(_ timeout: Double, _ cond: () -> Bool) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while !cond() && Date() < deadline {
        RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.05))
    }
    return cond()
}

final class NavBox: NSObject, WKNavigationDelegate {
    var finished = false
    var failed: String?
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finished = true }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed = error.localizedDescription }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed = error.localizedDescription }
}

func evalNumber(_ web: WKWebView, _ js: String) -> Double {
    var result: Double = -1
    var done = false
    web.evaluateJavaScript(js) { value, _ in
        if let n = value as? NSNumber { result = n.doubleValue }
        done = true
    }
    _ = waitUntil(10) { done }
    return result
}

func evalString(_ web: WKWebView, _ js: String) -> String {
    var result = ""
    var done = false
    web.evaluateJavaScript(js) { value, _ in
        if let s = value as? String { result = s }
        done = true
    }
    _ = waitUntil(10) { done }
    return result
}

func load(_ web: WKWebView, _ html: String) -> NavBox {
    let box = NavBox()
    web.navigationDelegate = box
    web.loadHTMLString(html, baseURL: nil)
    _ = waitUntil(30) { box.finished || box.failed != nil }
    return box
}

@main
struct PreviewSmokeMain {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 600, height: 400))

        // ===== 1. 基础渲染 =====
        let md = """
        # 标题一

        正文 **粗体** 与 `代码`

        - 甲
        - 乙
        """
        let box1 = load(web, MarkdownRenderer.renderPage(md, title: "t", isDark: false))
        check("WebView 加载完成", box1.finished && box1.failed == nil)
        check("h1 数量 = 1", evalNumber(web, "document.querySelectorAll('h1').length") == 1)
        check("li 数量 = 2", evalNumber(web, "document.querySelectorAll('li').length") == 2)
        check("strong 渲染", evalNumber(web, "document.querySelectorAll('strong').length") == 1)
        check("code 渲染", evalNumber(web, "document.querySelectorAll('code').length") == 1)
        let text = evalString(web, "document.body.innerText")
        check("正文文本命中", text.contains("标题一") && text.contains("粗体"))
        check("页面高度 > 0", evalNumber(web, "document.documentElement.scrollHeight") > 0)

        // ===== 2. 长文档可滚动 + scrollTo 生效 =====
        let long = (1...200).map { "第 \($0) 行内容" }.joined(separator: "\n\n")
        let box2 = load(web, MarkdownRenderer.renderPage(long, title: "long", isDark: true))
        check("长文档加载完成", box2.finished && box2.failed == nil)
        let contentH = evalNumber(web, "document.documentElement.scrollHeight")
        let viewH = evalNumber(web, "window.innerHeight")
        check("内容高于视口（可滚动）", contentH > viewH)
        _ = evalNumber(web, "(function(){var h=document.documentElement.scrollHeight-window.innerHeight;window.scrollTo(0,h*0.5);return window.scrollY;})()")
        let scrolled = evalNumber(web, "window.scrollY")
        check("scrollTo(50%) 生效", scrolled > 0)
        check("暗色主题生效", evalString(web, "getComputedStyle(document.body).backgroundColor") != "rgba(0, 0, 0, 0)")

        // ===== 3. 本地相对图片内联后能解码 =====
        let tmpDir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("note-axe-preview-smoke-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        let pngBase64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
        let pngURL = tmpDir.appendingPathComponent("pic.png")
        try? Data(base64Encoded: pngBase64)?.write(to: pngURL)
        let imgPage = MarkdownRenderer.renderPage("![本地图](pic.png)\n\n结束", title: "img", isDark: false)
        let inlined = MarkdownAssetInliner.inlineImages(imgPage, baseDirectory: tmpDir)
        check("内联为 data: URL", inlined.contains("src=\"data:image/png;base64,"))
        let box3 = load(web, inlined)
        check("图片页加载完成", box3.finished && box3.failed == nil)
        _ = waitUntil(10) { evalNumber(web, "document.images.length") >= 1 }
        let natural = evalNumber(web, "document.images.length > 0 ? document.images[0].naturalWidth : -1")
        check("内联图片解码成功（naturalWidth > 0）", natural > 0)
        try? FileManager.default.removeItem(at: tmpDir)

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
