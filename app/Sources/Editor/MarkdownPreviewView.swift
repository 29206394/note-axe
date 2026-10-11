//
//  MarkdownPreviewView.swift
//  note-axe — Markdown 渲染预览面板（WKWebView）
//
//  职责：把 markdown 文本渲染成 HTML 并显示；亮/暗主题跟随；支持按比例滚动联动。
//  本地相对图片由 MarkdownAssetInliner 内联成 data: URL —— 预览完全自包含，
//  不给 WebView 开任何目录读权限。
//

import Cocoa
import WebKit

final class MarkdownPreviewView: NSView, WKNavigationDelegate {

    private let webView: WKWebView
    private(set) var isDark: Bool = false
    private var isLoading = false
    private var pendingHTML: String?
    private var currentHTML: String = ""

    /// 每次渲染完成后回调（离屏 smoke 验证用）
    var onRendered: ((String) -> Void)?

    /// 供 smoke 直接拿 webView 做 DOM 断言；业务代码不要用
    var testWebView: WKWebView { webView }

    override init(frame frameRect: NSRect) {
        let config = WKWebViewConfiguration()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init(frame: frameRect)

        wantsLayer = true
        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.setValue(false, forKey: "drawsBackground")   // 底色交给 HTML
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
        showPlaceholder()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) 未实现") }

    // MARK: - 主题

    func setDark(_ dark: Bool) {
        guard dark != isDark else { return }
        isDark = dark
    }

    // MARK: - 渲染

    /// 渲染 markdown；baseDirectory = 当前文件所在目录（相对图片以此为根）
    func render(markdown: String, baseDirectory: URL?) {
        let title = baseDirectory?.lastPathComponent ?? "预览"
        let page = MarkdownRenderer.renderPage(markdown, title: title, isDark: isDark)
        let html = MarkdownAssetInliner.inlineImages(page, baseDirectory: baseDirectory)
        currentHTML = html
        if isLoading {
            pendingHTML = html
            return
        }
        load(html)
    }

    func showPlaceholder() {
        isDark = ThemeManager.shared.isDark
        let page = MarkdownRenderer.renderPage("_在编辑器中打开一个 Markdown 文件_", title: "预览", isDark: isDark)
        currentHTML = page
        if isLoading { pendingHTML = page; return }
        load(page)
    }

    private func load(_ html: String) {
        isLoading = true
        webView.loadHTMLString(html, baseURL: nil)
    }

    // MARK: - 滚动联动

    /// 按比例滚到预览的对应位置（0=顶部，1=底部）
    func scroll(toRatio ratio: Double) {
        let clamped = max(0.0, min(1.0, ratio))
        let js = """
        (function(){var h=document.documentElement.scrollHeight-window.innerHeight;
        if(h>0){window.scrollTo(0,h*\(clamped));}})()
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        if let next = pendingHTML {
            pendingHTML = nil
            load(next)
            return
        }
        onRendered?(currentHTML)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        isLoading = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        isLoading = false
    }
}
