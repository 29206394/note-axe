//
//  EditorTabViewController.swift
//  单标签页：ScintillaView + 文档模型绑定
//
import Cocoa

final class EditorTabViewController: NSViewController {
    let editor: EditorView
    let document: NppDocument
    private var fileWatcher: FileWatcher?
    private var suppressReloadPrompt = false
    /// 纯文本自动检测防抖定时器（extension 内不能用 stored property）
    private var autoDetectTimer: Timer?

    // MARK: - Markdown 预览
    private let containerView = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
    private let previewSplitView = NSSplitView()
    private var previewView: MarkdownPreviewView?
    private var previewEnabled = false
    private var previewTimer: Timer?

    /// 当前文档是否可开预览（markdown 语言）
    var canPreview: Bool { document.lexerName == "markdown" }
    var isPreviewEnabled: Bool { previewEnabled }

    // 状态栏更新回调（窗口层监听）
    var onStatusChange: ((String) -> Void)?
    // 光标/选区变化回调（SCN_UPDATEUI，实时刷新状态栏行/列/选中数）
    var onCaretMove: (() -> Void)?
    // 缩放变化回调（Cmd+滚轮，刷新状态栏缩放百分比）
    var onZoomChange: (() -> Void)?

    init(document: NppDocument) {
        self.document = document
        self.editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        super.init(nibName: nil, bundle: nil)
        title = document.displayTitle
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func loadView() {
        // 编辑区 + 右侧 Markdown 预览的容器（预览默认不挂载）
        previewSplitView.isVertical = true
        previewSplitView.dividerStyle = .thin
        previewSplitView.translatesAutoresizingMaskIntoConstraints = false
        containerView.addSubview(previewSplitView)
        NSLayoutConstraint.activate([
            previewSplitView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
            previewSplitView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
            previewSplitView.topAnchor.constraint(equalTo: containerView.topAnchor),
            previewSplitView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
        ])
        previewSplitView.addArrangedSubview(editor.view)
        view = containerView
        // 主题切换 → 预览重绘
        NotificationCenter.default.addObserver(
            self, selector: #selector(themeChangedForPreview),
            name: ThemeManager.themeChangedNotification, object: nil
        )
        // 加载文档内容并设置语言；读取失败时显示错误信息而非空白
        // 无路径的文档（新建标签）直接空白，不尝试读取
        if document.url != nil {
            do {
                editor.text = try document.readContents()
            } catch {
                let msg = "无法读取文件：\(error.localizedDescription)\n\n请检查文件是否存在，或授予 note-axe 访问该目录的权限（系统设置 → 隐私与安全性 → 完全磁盘访问权限 / 文件与文件夹）。"
                NSLog("NppX: read failed %@", error.localizedDescription)
                editor.text = msg
            }
        }
        if let lexer = document.lexerName {
            editor.setLanguage(lexer)
        } else if !editor.text.isEmpty {
            // 无扩展名映射（如 .txt/未知类型）→ 内容特征检测自动识别
            if let detected = LanguageManager.detectByContent(editor.text) {
                document.lexerName = detected
                editor.setLanguage(detected)
            }
        }
        editor.markSaved()
        editor.view.delegate = self
        editor.onZoomChange = { [weak self] in
            self?.onZoomChange?()
        }
        startFileWatching()
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(editor.view)
    }

    // MARK: - Markdown 预览

    /// 开关预览（仅 markdown 标签可开；非 markdown 调用无效）
    func setPreviewEnabled(_ enabled: Bool) {
        guard enabled != previewEnabled else { return }
        if enabled {
            guard canPreview else { return }
            let preview = previewView ?? MarkdownPreviewView(frame: .zero)
            preview.setDark(ThemeManager.shared.isDark)
            preview.translatesAutoresizingMaskIntoConstraints = false
            previewView = preview
            previewSplitView.addArrangedSubview(preview)
            previewSplitView.adjustSubviews()
            let width = previewSplitView.bounds.width
            if width > 100 {
                previewSplitView.setPosition(width * 0.55, ofDividerAt: 0)
            }
            previewEnabled = true
            renderPreviewNow()
        } else {
            previewEnabled = false
            previewTimer?.invalidate()
            if let p = previewView {
                previewSplitView.removeArrangedSubview(p)
                p.removeFromSuperview()
            }
            previewSplitView.adjustSubviews()
        }
    }

    /// 语言变化后调用：不再是 markdown 就自动收掉预览
    func refreshPreviewEligibility() {
        if previewEnabled && !canPreview {
            setPreviewEnabled(false)
        }
    }

    @objc private func themeChangedForPreview() {
        guard previewEnabled else { return }
        renderPreviewNow()
    }

    /// 防抖刷新（默认 300ms）；immediate = 跳过防抖
    func refreshPreview(immediate: Bool = false) {
        guard previewEnabled else { return }
        previewTimer?.invalidate()
        if immediate {
            renderPreviewNow()
            return
        }
        previewTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { [weak self] _ in
            self?.renderPreviewNow()
        }
    }

    private func renderPreviewNow() {
        guard previewEnabled, let preview = previewView else { return }
        preview.setDark(ThemeManager.shared.isDark)
        preview.render(markdown: editor.text, baseDirectory: document.url?.deletingLastPathComponent())
        preview.scroll(toRatio: editor.scrollRatio)
    }

    /// 预览跟随编辑器滚动
    func syncPreviewScroll() {
        guard previewEnabled, let preview = previewView else { return }
        preview.scroll(toRatio: editor.scrollRatio)
    }

    // MARK: - 外部修改监听

    private func startFileWatching() {
        guard let url = document.url else { return }
        let watcher = FileWatcher(fileURL: url)
        watcher.onChange = { [weak self] event in
            self?.handleExternalChange(event)
        }
        watcher.start()
        fileWatcher = watcher
    }

    private func handleExternalChange(_ event: FileWatcher.FileWatcherEvent) {
        // 自身保存触发的事件：抑制提示（保存后短窗口内）
        if suppressReloadPrompt {
            suppressReloadPrompt = false
            return
        }
        switch event {
        case .modified:
            promptReload()
        case .deleted:
            promptReload(message: "文件已被外部删除。重新加载会显示为未保存的空文档。")
        }
    }

    private func promptReload(message: String? = nil) {
        let alert = NSAlert()
        alert.messageText = "\(document.displayTitle) 已被外部修改"
        alert.informativeText = message ?? "要重新加载文件吗？（未保存的更改会丢失）"
        alert.addButton(withTitle: "重新加载")
        alert.addButton(withTitle: "保留当前")
        if alert.runModal() == .alertFirstButtonReturn {
            do {
                let newText = try document.readContents()
                editor.text = newText
                if let lexer = document.lexerName {
                    editor.setLanguage(lexer)
                }
                editor.markSaved()
                document.status = .saved
                onStatusChange?(document.displayTitle)
            } catch {
                let err = NSAlert()
                err.messageText = "重新加载失败"
                err.informativeText = error.localizedDescription
                err.alertStyle = .warning
                err.runModal()
            }
        }
    }

    // MARK: - 文档操作

    func save() throws {
        if document.hasFile {
            // 保存前修剪行尾空白（开关默认关）
            if UserDefaults.standard.bool(forKey: "nppx.trimTrailingWS") {
                editor.trimTrailingWhitespace()
            }
            // 自身写入会触发 watcher，先暂停再写（写后重启）
            fileWatcher?.stop()
            try document.writeContents(editor.text)
            editor.markSaved()
            document.status = .saved
            suppressReloadPrompt = true
            restartFileWatching()
        } else {
            // 无文件路径 → 走另存为（由窗口层处理）
            throw NppSaveError.needSaveAs
        }
    }

    func saveAs(url: URL) throws {
        document.url = url
        document.lexerName = LanguageManager.lexerName(forFilename: url.lastPathComponent)
        if let lexer = document.lexerName {
            editor.setLanguage(lexer)
        }
        title = document.displayTitle
        if UserDefaults.standard.bool(forKey: "nppx.trimTrailingWS") {
            editor.trimTrailingWhitespace()
        }
        try document.writeContents(editor.text)
        editor.markSaved()
        document.status = .saved
        suppressReloadPrompt = true
        restartFileWatching()
        refreshPreview(immediate: true)
    }

    /// 重启文件监听（保存后新文件路径也要监听）
    private func restartFileWatching() {
        fileWatcher?.stop()
        fileWatcher = nil
        startFileWatching()
    }
}

enum NppSaveError: Error {
    case needSaveAs
}

// MARK: - Scintilla 通知代理

extension EditorTabViewController: ScintillaNotificationProtocol {
    func notification(_ notification: UnsafeMutablePointer<SCNotification>?) {
        guard let n = notification?.pointee else { return }
        // 文档被修改 → 刷新标题/状态栏
        if n.nmhdr.code == Int32(SCN_MODIFIED) {
            onStatusChange?(document.displayTitle + (editor.isModified ? " ●" : ""))
            // Markdown 预览：内容变化 → 防抖重绘
            if previewEnabled { refreshPreview() }
            // 纯文本自动检测：未手动选择语言且内容变化 → 尝试识别（节流 1.5s）
            if document.lexerName == nil {
                autoDetectThrottle()
            }
        }
        // 光标/选区移动 → 实时刷新状态栏（行/列/选中数）+ 括号匹配
        if n.nmhdr.code == Int32(SCN_UPDATEUI) {
            editor.updateBraceMatch()
            onCaretMove?()
            syncPreviewScroll()
        }
        // 折叠边距点击 → 切换折叠（margin 1）
        if n.nmhdr.code == Int32(SCN_MARGINCLICK) {
            if n.margin == 1 {
                editor.toggleFold(atLine: Int(n.line))
            }
        }
        // 输入字符 → 触发自动完成（词长 ≥2 时）+ 自动缩进 + 括号配对
        if n.nmhdr.code == Int32(SCN_CHARADDED) {
            let ch = UInt8(truncatingIfNeeded: n.ch)
            if ch == 10 || ch == 13 { // 回车/换行 → 自动缩进
                editor.autoIndent()
            } else {
                editor.handleCharAdded(ch)
            }
        }
        // 宏录制通知：转发到 MacroManager
        if n.nmhdr.code == Int32(SCN_MACRORECORD) {
            MacroManager.shared.record(
                UInt32(n.message),
                wParam: UInt(n.wParam),
                lParam: Int(n.lParam)
            )
        }
    }

    // MARK: - 纯文本内容自动检测（输入/粘贴时）

    /// 内容自动检测（节流：1.5s 防抖，避免每次按键都检测）
    func autoDetectThrottle() {
        autoDetectTimer?.invalidate()
        autoDetectTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: false) { [weak self] _ in
            guard let self = self, self.document.lexerName == nil else { return }
            let text = self.editor.text
            guard text.count > 10 else { return }
            if let detected = LanguageManager.detectByContent(text) {
                self.document.lexerName = detected
                self.editor.setLanguage(detected)
                self.onStatusChange?(self.document.displayTitle + (self.editor.isModified ? " ●" : ""))
            }
        }
    }
}
