//
//  EditorTabViewController.swift
//  单标签页：ScintillaView + 文档模型绑定
//
import Cocoa

final class EditorTabViewController: NSViewController {
    let editor: EditorView
    let document: NppDocument

    // 状态栏更新回调（窗口层监听）
    var onStatusChange: ((String) -> Void)?

    init(document: NppDocument) {
        self.document = document
        self.editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        super.init(nibName: nil, bundle: nil)
        title = document.displayTitle
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func loadView() {
        view = editor.view
        // 加载文档内容并设置语言
        editor.text = document.readContents()
        if let lexer = document.lexerName {
            editor.setLanguage(lexer)
        }
        editor.markSaved()
        editor.view.delegate = self
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(editor.view)
    }

    // MARK: - 文档操作

    func save() throws {
        if document.hasFile {
            try document.writeContents(editor.text)
            editor.markSaved()
            document.status = .saved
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
        try document.writeContents(editor.text)
        editor.markSaved()
        document.status = .saved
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
        }
    }
}
