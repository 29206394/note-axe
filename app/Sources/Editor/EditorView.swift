//
//  EditorView.swift
//  ScintillaView 的 Swift 封装：SCI 消息便捷方法 + lexer 挂载 + 样式
//
import Cocoa

/// 单个编辑器视图（一个文档标签对应一个实例）
final class EditorView: NSObject {
    let view: ZoomableScintillaView

    // 当前 lexer 桥（持有引用防释放）
    private var currentLexer: NppLexerBridge?
    // 当前语言名（自动完成取关键字用）
    private(set) var lexerName: String?
    // 缩放变化回调（状态栏显示缩放百分比）
    var onZoomChange: (() -> Void)?

    init(frame: NSRect) {
        view = ZoomableScintillaView(frame: frame)
        super.init()
        setupDefaults()
        applyTheme(ThemeManager.shared.current)
        // Cmd+滚轮 → 缩放
        view.onZoom = { [weak self] direction in
            self?.zoom(by: direction)
        }
        // 主题切换广播 → 自动换肤
        NotificationCenter.default.addObserver(
            self, selector: #selector(themeChanged),
            name: ThemeManager.themeChangedNotification, object: nil
        )
        // 字体切换广播 → 自动换字体
        NotificationCenter.default.addObserver(
            self, selector: #selector(fontChanged),
            name: FontManager.fontChangedNotification, object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func themeChanged() {
        applyTheme(ThemeManager.shared.current)
    }

    @objc private func fontChanged() {
        FontManager.shared.applyFont(to: view)
        // 字号变化后重算缩放基准，避免百分比失真
        colourise()
    }

    // MARK: - 主题

    /// 应用主题：背景/前景/行号/当前行/选区/光标（BGR 格式）
    func applyTheme(_ theme: NppTheme) {
        let bg = ThemeManager.scintillaColor(theme.editorBG)
        let fg = ThemeManager.scintillaColor(theme.editorFG)
        let lineNumFG = ThemeManager.scintillaColor(theme.lineNumberFG)
        let lineNumBG = ThemeManager.scintillaColor(theme.lineNumberBG)

        // 默认样式（STYLE_DEFAULT=32）：前景+背景
        _ = view.message(UInt32(SCI.STYLESETFORE), wParam: 32, lParam: fg)
        _ = view.message(UInt32(SCI.STYLESETBACK), wParam: 32, lParam: bg)
        _ = view.message(UInt32(SCI.STYLECLEARALL), wParam: 0, lParam: 0)
        // STYLECLEARALL 会重置所有 style 的字体 → 重新应用当前字体（否则新标签字体被冲掉）
        FontManager.shared.applyFont(to: view)
        // 行号边距样式（STYLE_LINENUMBER=33）
        _ = view.message(UInt32(SCI.STYLESETFORE), wParam: 33, lParam: lineNumFG)
        _ = view.message(UInt32(SCI.STYLESETBACK), wParam: 33, lParam: lineNumBG)
        // 当前行高亮
        _ = view.message(UInt32(SCI.SETCARETLINEVISIBLE), wParam: 1, lParam: 0)
        _ = view.message(UInt32(SCI.SETCARETLINEBACK), wParam: UInt(ThemeManager.scintillaColor(theme.caretLineBG)), lParam: 0)
        // 选区
        _ = view.message(UInt32(SCI.SETSELFORE), wParam: 1, lParam: ThemeManager.scintillaColor(theme.selectionFG))
        _ = view.message(UInt32(SCI.SETSELBACK), wParam: 1, lParam: ThemeManager.scintillaColor(theme.selectionBG))
        // 光标
        _ = view.message(UInt32(SCI.SETCARETFORE), wParam: UInt(ThemeManager.scintillaColor(theme.caretFG)), lParam: 0)
        // 括号匹配样式（STYLE_BRACELIGHT=34 / STYLE_BRACEBAD=35）
        _ = view.message(UInt32(SCI.STYLESETFORE), wParam: 34, lParam: ThemeManager.scintillaColor(theme.braceMatchFG))
        _ = view.message(UInt32(SCI.STYLESETBACK), wParam: 34, lParam: ThemeManager.scintillaColor(theme.braceMatchBG))
        _ = view.message(UInt32(SCI.STYLESETFORE), wParam: 35, lParam: ThemeManager.scintillaColor(theme.braceMatchFG))
        _ = view.message(UInt32(SCI.STYLESETBACK), wParam: 35, lParam: ThemeManager.scintillaColor(theme.braceMatchBG))
        // 折叠 marker 颜色（30=+ 31=- 及辅助线）
        let markerFG = ThemeManager.scintillaColor(theme.tabInactiveFG)
        let markerBG = ThemeManager.scintillaColor(theme.editorBG)
        for marker in [25, 26, 27, 28, 29, 30, 31] {
            _ = view.message(UInt32(SCI.MARKERSETFORE), wParam: UInt(marker), lParam: markerFG)
            _ = view.message(UInt32(SCI.MARKERSETBACK), wParam: UInt(marker), lParam: markerBG)
        }
        // 书签 marker（0）用主题强调色
        _ = view.message(UInt32(SCI.MARKERSETFORE), wParam: UInt(Self.bookmarkMarker), lParam: ThemeManager.scintillaColor(theme.braceMatchBG))
        _ = view.message(UInt32(SCI.MARKERSETBACK), wParam: UInt(Self.bookmarkMarker), lParam: ThemeManager.scintillaColor(theme.editorBG))

        // 语法高亮（Lexilla 通用 style 位：注释 2/3、数字 4、关键字 5/7/16/17、字符串 6/9/12、操作符 10、标识符 11）
        let kw = ThemeManager.scintillaColor(theme.syntax.keyword)
        let str = ThemeManager.scintillaColor(theme.syntax.string)
        let cmt = ThemeManager.scintillaColor(theme.syntax.comment)
        let num = ThemeManager.scintillaColor(theme.syntax.number)
        let op = ThemeManager.scintillaColor(theme.syntax.operatorChar)
        let idn = ThemeManager.scintillaColor(theme.syntax.identifier)
        for style in [2, 3] { _ = view.message(UInt32(SCI.STYLESETFORE), wParam: UInt(style), lParam: cmt) }
        for style in [4] { _ = view.message(UInt32(SCI.STYLESETFORE), wParam: UInt(style), lParam: num) }
        for style in [5, 7, 16, 17] { _ = view.message(UInt32(SCI.STYLESETFORE), wParam: UInt(style), lParam: kw) }
        for style in [6, 9, 12] { _ = view.message(UInt32(SCI.STYLESETFORE), wParam: UInt(style), lParam: str) }
        for style in [10] { _ = view.message(UInt32(SCI.STYLESETFORE), wParam: UInt(style), lParam: op) }
        for style in [11] { _ = view.message(UInt32(SCI.STYLESETFORE), wParam: UInt(style), lParam: idn) }

        colourise()
    }

    // MARK: - 初始化

    private func setupDefaults() {
        // 字体（UserDefaults 持久化，默认 Menlo 13）
        FontManager.shared.applyFont(to: view)
        // UTF-8
        view.message(UInt32(SCI.SETCODEPAGE), wParam: 65001, lParam: 0)
        // 行号边距（margin 0）
        view.message(UInt32(SCI.SETMARGINTYPEN), wParam: 0, lParam: 1) // SC_MARGIN_NUMBER
        view.message(UInt32(SCI.SETMARGINWIDTHN), wParam: 0, lParam: 40)
        // 折叠边距（margin 1：symbol 型 + 可点击）
        setupFoldMargin()
        // 书签边距（margin 2：书签图标列）
        setupBookmarkMargin()
        // 多光标支持
        view.message(UInt32(SCI.SETMULTIPLESELECTION), wParam: 1, lParam: 0)
        view.message(UInt32(SCI.SETADDITIONALSELECTIONTYPING), wParam: 1, lParam: 0)
        view.message(UInt32(SCI.SETMULTIPASTE), wParam: 1, lParam: 0) // SC_MULTIPASTE_EACH
        // 自动完成
        setupAutocomplete()
        // 缩进设置（Tab 宽度/空格转换，UserDefaults 持久化）
        applyIndentSettings()
        // 自动换行（UserDefaults 持久化）
        setWordWrap(UserDefaults.standard.bool(forKey: "nppx.wordWrap"))
        // 语法高亮默认样式
        resetDefaultStyles()
    }

    // MARK: - 书签

    /// 书签 marker 编号（独立于折叠 marker 25-31）
    static let bookmarkMarker = 0

    /// 配置书签边距：symbol 型、书签图标、仅含书签 mask
    private func setupBookmarkMargin() {
        let margin = 2
        view.message(UInt32(SCI.SETMARGINTYPEN), wParam: UInt(margin), lParam: 0) // SC_MARGIN_SYMBOL
        view.message(UInt32(SCI.SETMARGINWIDTHN), wParam: UInt(margin), lParam: 16)
        view.message(UInt32(SCI.SETMARGINMASKN), wParam: UInt(margin), lParam: 1 << Self.bookmarkMarker)
        view.message(UInt32(SCI.MARKERDEFINE), wParam: UInt(Self.bookmarkMarker), lParam: 31) // SC_MARK_BOOKMARK
    }

    /// 当前行切换书签
    func toggleBookmark() {
        let line = currentLine
        let mask = Int(view.message(UInt32(SCI.MARKERGET), wParam: UInt(line), lParam: 0))
        if mask & (1 << Self.bookmarkMarker) != 0 {
            _ = view.message(UInt32(SCI.MARKERDELETE), wParam: UInt(line), lParam: Self.bookmarkMarker)
        } else {
            _ = view.message(UInt32(SCI.MARKERADD), wParam: UInt(line), lParam: Self.bookmarkMarker)
        }
    }

    /// 跳转到下一个书签（循环）
    func gotoNextBookmark() {
        let start = currentLine + 1
        let found = Int(view.message(UInt32(SCI.MARKERNEXT), wParam: UInt(start), lParam: 1 << Self.bookmarkMarker))
        let line = found >= 0 ? found : Int(view.message(UInt32(SCI.MARKERNEXT), wParam: 0, lParam: 1 << Self.bookmarkMarker))
        if line >= 0 { goToLine(line) }
    }

    /// 跳转到上一个书签（循环）
    func gotoPrevBookmark() {
        let start = currentLine - 1
        let found = Int(view.message(UInt32(SCI.MARKERPREVIOUS), wParam: UInt(max(0, start)), lParam: 1 << Self.bookmarkMarker))
        let line = found >= 0 ? found : Int(view.message(UInt32(SCI.MARKERPREVIOUS), wParam: UInt(lineCount - 1), lParam: 1 << Self.bookmarkMarker))
        if line >= 0 { goToLine(line) }
    }

    /// 所有书签行号（升序）
    func bookmarkLines() -> [Int] {
        var lines: [Int] = []
        let total = lineCount
        var line = 0
        while line < total {
            let found = Int(view.message(UInt32(SCI.MARKERNEXT), wParam: UInt(line), lParam: 1 << Self.bookmarkMarker))
            if found < 0 || found >= total { break }
            lines.append(found)
            line = found + 1
        }
        return lines
    }

    /// 指定行文本（不含行尾换行）
    func lineText(at line: Int) -> String {
        let count = lineCount
        guard line >= 0, line < count else { return "" }
        let start = Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(line), lParam: 0))
        let end = Int(view.message(UInt32(SCI.GETLINEENDPOSITION), wParam: UInt(line), lParam: 0))
        return textRange(from: start, to: end)
    }

    // MARK: - 代码折叠

    /// 配置折叠边距：symbol 类型、marker 图标、点击切换
    private func setupFoldMargin() {
        let foldMargin = 1
        // margin 1：symbol 型（放折叠箭头）
        view.message(UInt32(SCI.SETMARGINTYPEN), wParam: UInt(foldMargin), lParam: 0) // SC_MARGIN_SYMBOL
        view.message(UInt32(SCI.SETMARGINWIDTHN), wParam: UInt(foldMargin), lParam: 16)
        // 用 fold 掩码位（SC_MASK_FOLDERS = 0xFE000000）
        view.message(UInt32(SCI.SETMARGINMASKN), wParam: UInt(foldMargin), lParam: 0xFE000000)
        // 点击 margin 触发 SCN_MARGINCLICK
        view.message(UInt32(SCI.SETMARGINSENSITIVEN), wParam: UInt(foldMargin), lParam: 1)
        // 折叠辅助线（虚线）
        view.message(UInt32(SCI.SETFOLDFLAGS), wParam: 16, lParam: 0) // SC_FOLDFLAG_LINEAFTER_CONTRACTED=16 精简

        // 定义折叠 marker：SC_MARKNUM_FOLDER(30) 用 + ，FOLDEROPEN(31) 用 -
        view.message(UInt32(SCI.MARKERDEFINE), wParam: 30, lParam: 8)  // SC_MARK_PLUS
        view.message(UInt32(SCI.MARKERDEFINE), wParam: 31, lParam: 7)  // SC_MARK_MINUS
        view.message(UInt32(SCI.MARKERDEFINE), wParam: 29, lParam: 9)  // SC_MARKNUM_FOLDERSUB → SC_MARK_VLINE
        view.message(UInt32(SCI.MARKERDEFINE), wParam: 25, lParam: 10) // SC_MARKNUM_FOLDEREND → SC_MARK_LCORNER
        view.message(UInt32(SCI.MARKERDEFINE), wParam: 26, lParam: 11) // SC_MARKNUM_FOLDEROPENMID → SC_MARK_TCORNER
        view.message(UInt32(SCI.MARKERDEFINE), wParam: 27, lParam: 10) // SC_MARKNUM_FOLDERMIDTAIL → SC_MARK_LCORNER
        view.message(UInt32(SCI.MARKERDEFINE), wParam: 28, lParam: 9)  // SC_MARKNUM_FOLDERTAIL → SC_MARK_VLINE
    }

    /// 启用/禁用代码折叠（语言挂载后调用；纯文本无折叠）
    func setFoldingEnabled(_ enabled: Bool) {
        if enabled {
            setProperty("fold", value: "1")
            setProperty("fold.compact", value: "0")
        } else {
            setProperty("fold", value: "0")
        }
    }

    /// 设置 lexer 属性（SCI_SETPROPERTY：wParam=key 指针，lParam=value 指针）
    func setProperty(_ key: String, value: String) {
        withUTF8Buffer(key + "\0") { kptr in
            withUTF8Buffer(value + "\0") { vptr in
                _ = view.message(UInt32(SCI.SETPROPERTY),
                                 wParam: UInt(bitPattern: kptr),
                                 lParam: Int(bitPattern: vptr))
            }
        }
    }

    // MARK: - 指针工具

    /// 通用 UTF-8 指针闭包（Scintilla 消息传 C 字符串指针的统一入口）
    /// 指针在闭包内有效，返回泛型结果
    @discardableResult
    private func withUTF8Buffer<T>(_ string: String, _ body: (UnsafePointer<UInt8>) -> T) -> T {
        Array(string.utf8).withUnsafeBufferPointer { buf in
            body(buf.baseAddress!)
        }
    }

    /// 切换某行折叠状态（margin click 调用）
    func toggleFold(atLine line: Int) {
        _ = view.message(UInt32(SCI.TOGGLEFOLD), wParam: UInt(line), lParam: 0)
    }

    private func resetDefaultStyles() {
        let fgDefault: Int = 0x000000
        view.message(UInt32(SCI.STYLECLEARALL), wParam: 0, lParam: 0)
        view.message(UInt32(SCI.STYLERESETDEFAULT), wParam: 0, lParam: 0)
        _ = view.message(UInt32(SCI.STYLESETFORE), wParam: 0, lParam: fgDefault)
    }

    // MARK: - 文本访问

    var text: String {
        get {
            view.string() ?? ""
        }
        set {
            view.setString(newValue)
        }
    }

    var length: Int {
        Int(view.message(UInt32(SCI.GETLENGTH), wParam: 0, lParam: 0))
    }

    var isModified: Bool {
        view.message(UInt32(SCI.GETMODIFY), wParam: 0, lParam: 0) != 0
    }

    var selectedText: String {
        view.selectedString() ?? ""
    }

    // MARK: - 语言（Lexilla lexer 挂载）

    /// 设置语言：经 NppLexerBridge 创建 lexer 实例，SCI_SETILEXER 挂载
    /// 注意：必须先 SETILEXER(0) 解除旧挂载（Scintilla unique_ptr 会释放旧 lexer），
    ///      再替换 bridge 引用，最后挂新 lexer——顺序颠倒会野指针崩溃。
    func setLanguage(_ lexerName: String?) {
        // 1. 解除旧 lexer（Scintilla 释放旧实例所有权）
        _ = view.message(UInt32(SCI.SETILEXER), wParam: 0, lParam: 0)
        currentLexer = nil
        self.lexerName = lexerName
        setFoldingEnabled(false)

        guard let name = lexerName, !name.isEmpty else {
            return // 纯文本：不挂 lexer
        }
        guard let bridge = NppLexerBridge.lexer(withName: name) else {
            NSLog("NppX: lexer '%@' not found, fallback to plain text", name)
            return
        }
        // 2. 持有新 bridge（所有权随 Scintilla，bridge 不 Release）
        currentLexer = bridge
        let raw = bridge.rawLexer // UnsafeMutableRawPointer
        // 3. 挂载新 lexer（Scintilla 接管所有权）
        _ = view.message(UInt32(SCI.SETILEXER), wParam: 0, lParam: Int(bitPattern: raw))
        // 4. 启用折叠（lexer 需在挂载后接收属性；cpp/hypertext 等支持）
        setFoldingEnabled(true)
        colourise()
    }

    /// 触发全文档着色
    func colourise() {
        let len = length
        _ = view.message(UInt32(SCI.COLOURISE), wParam: 0, lParam: len)
    }

    // MARK: - 查找替换（SearchInTarget 机制，字节级定位）
    // flags: SCFIND_MATCHCASE=4 SCFIND_WHOLEWORD=2 SCFIND_REGEXP=0x200000 SCFIND_CXX11REGEX=0x800000

    /// 从 fromBytePos 起搜索 needle，命中后选中并返回字节范围
    func findNext(_ needle: String, fromBytePos from: Int, flags: Int = 0) -> NSRange? {
        guard !needle.isEmpty else { return nil }
        let docLen = length
        _ = view.message(UInt32(SCI.SETSEARCHFLAGS), wParam: UInt(flags), lParam: 0)
        // 设置目标范围（position 参数走 wParam！）
        _ = view.message(UInt32(SCI.SETTARGETSTART), wParam: UInt(from), lParam: 0)
        _ = view.message(UInt32(SCI.SETTARGETEND), wParam: UInt(docLen), lParam: 0)

        let foundPos = withUTF8Buffer(needle) { ptr in
            Int(view.message(UInt32(SCI.SEARCHINTARGET), wParam: UInt(needle.utf8.count), lParam: Int(bitPattern: ptr)))
        }
        guard foundPos >= 0 else { return nil }
        let s = Int(view.message(UInt32(SCI.GETTARGETSTART), wParam: 0, lParam: 0))
        let e = Int(view.message(UInt32(SCI.GETTARGETEND), wParam: 0, lParam: 0))
        // 选中命中范围
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(s), lParam: e)
        return NSRange(location: s, length: e - s)
    }

    /// 从 fromBytePos 向前搜索（Scintilla SEARCHANCHOR + SEARCHPREV 反向语义）
    /// 注意：SEARCHANCHOR 忽略参数、用当前选区起点作锚 → 必须先 SETSEL 设锚
    /// SEARCHPREV: wParam=搜索 flags，lParam=文本指针（长度用 strlen）
    func findPrevious(_ needle: String, fromBytePos from: Int, flags: Int = 0) -> NSRange? {
        guard !needle.isEmpty else { return nil }
        _ = view.message(UInt32(SCI.SETSEARCHFLAGS), wParam: UInt(flags), lParam: 0)
        // 1. 设锚点（选区起点 = from，排除当前位置避免重复命中）
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(max(0, from)), lParam: Int(max(0, from)))
        // 2. 锚点 = 当前选区起点
        _ = view.message(UInt32(SCI.SEARCHANCHOR), wParam: 0, lParam: 0)
        // 3. 反向搜索（wParam = flags）
        let foundPos = withUTF8Buffer(needle) { ptr in
            Int(view.message(UInt32(SCI.SEARCHPREV), wParam: UInt(flags), lParam: Int(bitPattern: ptr)))
        }
        guard foundPos >= 0 else {
            // 还原光标
            _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(from), lParam: Int(from))
            return nil
        }
        return NSRange(location: foundPos, length: needle.utf8.count)
    }

    /// 全部替换，返回替换次数
    func replaceAll(_ needle: String, with replacement: String, flags: Int = 0) -> Int {
        guard !needle.isEmpty else { return 0 }
        _ = view.message(UInt32(SCI.SETSEARCHFLAGS), wParam: UInt(flags), lParam: 0)
        var count = 0
        var searchFrom = 0
        let docLen = length
        let needleBytes = Array(needle.utf8)
        let replBytes = Array(replacement.utf8)

        while searchFrom <= docLen {
            // 每次搜索前重置 target（SearchInTarget 会改写 target）
            _ = view.message(UInt32(SCI.SETTARGETSTART), wParam: UInt(searchFrom), lParam: 0)
            _ = view.message(UInt32(SCI.SETTARGETEND), wParam: UInt(docLen), lParam: 0)
            let foundPos = withUTF8Buffer(needle) { ptr in
                Int(view.message(UInt32(SCI.SEARCHINTARGET), wParam: UInt(needleBytes.count), lParam: Int(bitPattern: ptr)))
            }
            if foundPos < 0 { break }
            let ts = Int(view.message(UInt32(SCI.GETTARGETSTART), wParam: 0, lParam: 0))
            withUTF8Buffer(replacement) { ptr in
                _ = view.message(UInt32(SCI.REPLACETARGET), wParam: UInt(replBytes.count), lParam: Int(bitPattern: ptr))
            }
            count += 1
            // 下一个搜索起点 = 替换后的末尾；防止空串无限循环
            searchFrom = ts + max(1, replBytes.count)
        }
        return count
    }

    // MARK: - 标记所有匹配（indicator 高亮）

    /// 高亮所有匹配，返回匹配数（indicator 0：圆角背景）
    func markAllMatches(_ needle: String, flags: Int = 0) -> Int {
        guard !needle.isEmpty else { return 0 }
        clearMarkedMatches()
        let docLen = length
        _ = view.message(UInt32(SCI.SETSEARCHFLAGS), wParam: UInt(flags), lParam: 0)
        let needleBytes = Array(needle.utf8)

        // 配置 indicator 0：圆角背景 + 半透明黄
        _ = view.message(UInt32(SCI.INDICSETSTYLE), wParam: 0, lParam: 6) // INDIC_ROUNDBOX
        _ = view.message(UInt32(SCI.INDICSETFORE), wParam: 0, lParam: 0x40C8FF) // 0xBBGGRR 浅黄

        var count = 0
        var searchFrom = 0
        while searchFrom <= docLen {
            _ = view.message(UInt32(SCI.SETTARGETSTART), wParam: UInt(searchFrom), lParam: 0)
            _ = view.message(UInt32(SCI.SETTARGETEND), wParam: UInt(docLen), lParam: 0)
            let found = withUTF8Buffer(needle) { ptr in
                Int(view.message(UInt32(SCI.SEARCHINTARGET), wParam: UInt(needleBytes.count), lParam: Int(bitPattern: ptr)))
            }
            if found < 0 { break }
            let s = Int(view.message(UInt32(SCI.GETTARGETSTART), wParam: 0, lParam: 0))
            let e = Int(view.message(UInt32(SCI.GETTARGETEND), wParam: 0, lParam: 0))
            // 填充 indicator
            _ = view.message(UInt32(SCI.SETINDICATORCURRENT), wParam: 0, lParam: 0)
            _ = view.message(UInt32(SCI.SETINDICATORVALUE), wParam: 0, lParam: 1)
            _ = view.message(UInt32(SCI.INDICATORFILLRANGE), wParam: UInt(s), lParam: e - s)
            count += 1
            searchFrom = e + 1 // 不重叠
        }
        return count
    }

    /// 清除所有标记高亮
    func clearMarkedMatches() {
        let docLen = length
        _ = view.message(UInt32(SCI.SETINDICATORCURRENT), wParam: 0, lParam: 0)
        _ = view.message(UInt32(SCI.INDICATORCLEARRANGE), wParam: 0, lParam: docLen)
    }

    // MARK: - 多光标

    /// 选中所有匹配（多光标），返回匹配数
    func selectAllMatches(_ needle: String, flags: Int = 0) -> Int {
        guard !needle.isEmpty else { return 0 }
        let docLen = length
        _ = view.message(UInt32(SCI.SETSEARCHFLAGS), wParam: UInt(flags), lParam: 0)
        let needleBytes = Array(needle.utf8)

        // 收集所有命中范围
        var ranges: [(Int, Int)] = []
        var searchFrom = 0
        while searchFrom <= docLen {
            _ = view.message(UInt32(SCI.SETTARGETSTART), wParam: UInt(searchFrom), lParam: 0)
            _ = view.message(UInt32(SCI.SETTARGETEND), wParam: UInt(docLen), lParam: 0)
            let found = withUTF8Buffer(needle) { ptr in
                Int(view.message(UInt32(SCI.SEARCHINTARGET), wParam: UInt(needleBytes.count), lParam: Int(bitPattern: ptr)))
            }
            if found < 0 { break }
            let s = Int(view.message(UInt32(SCI.GETTARGETSTART), wParam: 0, lParam: 0))
            let e = Int(view.message(UInt32(SCI.GETTARGETEND), wParam: 0, lParam: 0))
            ranges.append((s, e))
            searchFrom = e + 1 // 不重叠
        }

        // 多光标：主选区 + ADDSELECTION 附加
        _ = view.message(UInt32(SCI.CLEARSELECTIONS), wParam: 0, lParam: 0)
        for (i, r) in ranges.enumerated() {
            if i == 0 {
                _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(r.0), lParam: r.1)
            } else {
                _ = view.message(UInt32(SCI.ADDSELECTION), wParam: UInt(r.0), lParam: r.1)
            }
        }
        return ranges.count
    }

    /// 清除所有光标（保留主光标）
    func clearAdditionalSelections() {
        _ = view.message(UInt32(SCI.CLEARSELECTIONS), wParam: 0, lParam: 0)
        _ = view.message(UInt32(SCI.SETSEL), wParam: 0, lParam: 0)
    }

    // MARK: - 光标信息

    var currentLine: Int {
        let pos = Int(view.message(UInt32(SCI.GETCURRENTPOS), wParam: 0, lParam: 0))
        return Int(view.message(UInt32(SCI.LINEFROMPOSITION), wParam: UInt(pos), lParam: 0))
    }

    var currentColumn: Int {
        let pos = Int(view.message(UInt32(SCI.GETCURRENTPOS), wParam: 0, lParam: 0))
        return Int(view.message(UInt32(SCI.GETCOLUMN), wParam: UInt(pos), lParam: 0))
    }

    var lineCount: Int {
        Int(view.message(UInt32(SCI.GETLINECOUNT), wParam: 0, lParam: 0))
    }

    /// 首个可见行号（滚动联动用）
    var firstVisibleLine: Int {
        Int(view.message(UInt32(SCI.GETFIRSTVISIBLELINE), wParam: 0, lParam: 0))
    }

    /// 屏幕可见行数
    var linesOnScreen: Int {
        max(1, Int(view.message(UInt32(SCI.LINESONSCREEN), wParam: 0, lParam: 0)))
    }

    /// 当前滚动比例 0..1（0=顶部，1=底部）——Markdown 预览联动用
    var scrollRatio: Double {
        let total = lineCount
        guard total > 1 else { return 0 }
        let maxFirst = max(1, total - linesOnScreen)
        return min(1.0, max(0.0, Double(firstVisibleLine) / Double(maxFirst)))
    }

    /// 选区起点（字节位置）
    var selectionStartByte: Int {
        Int(view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0))
    }

    /// 选区终点（字节位置）
    var selectionEndByte: Int {
        Int(view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0))
    }

    /// 滚动使光标可见
    func scrollToCaret() {
        _ = view.message(UInt32(SCI.SCROLLCARET), wParam: 0, lParam: 0)
    }

    /// 选中字节范围（SETSEL 封装）
    func selectRange(_ range: NSRange) {
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(range.location), lParam: Int(range.location + range.length))
    }

    /// 指定行起始字节位置（POSITIONFROMLINE 封装）
    func lineStartByte(_ line: Int) -> Int {
        Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(line), lParam: 0))
    }

    /// 替换指定字节范围（SETTARGETSTART/END + REPLACETARGET 封装）
    /// - Returns: 是否发生替换
    @discardableResult
    func replaceRange(_ range: NSRange, with replacement: String) -> Bool {
        let start = range.location
        let end = range.location + range.length
        _ = view.message(UInt32(SCI.SETTARGETSTART), wParam: UInt(start), lParam: 0)
        _ = view.message(UInt32(SCI.SETTARGETEND), wParam: UInt(end), lParam: 0)
        let count = replacement.utf8.count
        let changed = withUTF8Buffer(replacement) { ptr in
            view.message(UInt32(SCI.REPLACETARGET), wParam: UInt(count), lParam: Int(bitPattern: ptr))
        }
        return changed > 0
    }

    // MARK: - 括号匹配

    /// 更新括号匹配高亮（光标移动时调用）
    /// 检查光标前后字符是否为括号，命中则高亮配对括号；无则清除
    func updateBraceMatch() {
        let pos = Int(view.message(UInt32(SCI.GETCURRENTPOS), wParam: 0, lParam: 0))
        let clearPos = UInt(bitPattern: -1)
        for check in [pos - 1, pos] where check >= 0 {
            let match = Int(view.message(UInt32(SCI.BRACEMATCH), wParam: UInt(check), lParam: 0))
            if match >= 0 {
                _ = view.message(UInt32(SCI.BRACEHIGHLIGHT), wParam: UInt(check), lParam: match)
                return
            }
        }
        _ = view.message(UInt32(SCI.BRACEHIGHLIGHT), wParam: clearPos, lParam: -1)
    }

    /// 选中文本的字符数（无选区时为 0）
    var selectionLength: Int {
        let start = Int(view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0))
        let end = Int(view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0))
        guard end > start else { return 0 }
        return selectedText.count
    }

    /// 换行格式名称（CRLF / CR / LF）
    var eolModeName: String {
        let mode = Int(view.message(UInt32(SCI.GETEOLMODE), wParam: 0, lParam: 0))
        switch mode {
        case 0: return "CRLF" // SC_EOL_CRLF
        case 1: return "CR"   // SC_EOL_CR
        case 2: return "LF"   // SC_EOL_LF
        default: return "LF"
        }
    }

    // MARK: - 括号自动配对

    /// 输入字符处理：括号配对 + 自动完成
    func handleCharAdded(_ ch: UInt8) {
        let scalar = UnicodeScalar(ch)
        let char = Character(scalar)
        // 括号配对：([{ 输入时自动补 )]}
        let pairs: [Character: Character] = ["(": ")", "[": "]", "{": "}"]
        if let close = pairs[char] {
            insertMatchingPair(close)
            return
        }
        // 自动完成
        showAutocomplete()
    }

    /// 在光标处插入配对括号，光标保持在中间
    private func insertMatchingPair(_ close: Character) {
        let pos = Int(view.message(UInt32(SCI.GETCURRENTPOS), wParam: 0, lParam: 0))
        withUTF8Buffer(String(close)) { ptr in
            _ = view.message(UInt32(SCI.INSERTTEXT), wParam: UInt(pos), lParam: Int(bitPattern: ptr))
        }
        // 光标回到括号中间
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(pos), lParam: pos)
    }

    // MARK: - 缩进设置 / 自动缩进

    /// 缩进配置的 UserDefaults key
    private enum IndentPrefs {
        static let tabWidth = "nppx.tabWidth"
        static let useSpaces = "nppx.useSpaces"
    }

    /// 应用缩进设置（Tab 宽度 / Tab 转空格 / 缩进指南线）
    func applyIndentSettings() {
        let d = UserDefaults.standard
        let tabWidth = d.object(forKey: IndentPrefs.tabWidth) as? Int ?? 4
        let useSpaces = d.object(forKey: IndentPrefs.useSpaces) as? Bool ?? true
        _ = view.message(UInt32(SCI.SETTABWIDTH), wParam: UInt(tabWidth), lParam: 0)
        // SETUSETABS: 1=Tab 字符, 0=空格
        _ = view.message(UInt32(SCI.SETUSETABS), wParam: useSpaces ? 0 : 1, lParam: 0)
        _ = view.message(UInt32(SCI.SETINDENT), wParam: UInt(tabWidth), lParam: 0)
        _ = view.message(UInt32(SCI.SETTABINDENTS), wParam: 1, lParam: 0)
        _ = view.message(UInt32(SCI.SETBACKSPACEUNINDENTS), wParam: 1, lParam: 0)
        // 缩进指南线：SC_IV_REAL=2（实线，可点击折叠）
        _ = view.message(UInt32(SCI.SETINDENTATIONGUIDES), wParam: 2, lParam: 0)
    }

    /// 自动缩进：复制上一行前导空白（回车后对齐）
    func autoIndent() {
        let line = currentLine
        guard line > 0 else { return }
        let prevLine = line - 1
        let prevStart = Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(prevLine), lParam: 0))
        let prevEnd = Int(view.message(UInt32(SCI.GETLINEENDPOSITION), wParam: UInt(prevLine), lParam: 0))
        guard prevEnd > prevStart else { return }
        let prevText = textRange(from: prevStart, to: prevEnd)
        // 提取前导空白（空格/Tab）
        var indent = ""
        for ch in prevText {
            if ch == " " || ch == "\t" { indent.append(ch) } else { break }
        }
        guard !indent.isEmpty else { return }
        let pos = Int(view.message(UInt32(SCI.GETCURRENTPOS), wParam: 0, lParam: 0))
        withUTF8Buffer(indent) { ptr in
            _ = view.message(UInt32(SCI.INSERTTEXT), wParam: UInt(pos), lParam: Int(bitPattern: ptr))
        }
    }

    /// 取字节区间文本（辅助）
    private func textRange(from start: Int, to end: Int) -> String {
        guard end > start else { return "" }
        // 临时选中取文本
        let prevSel = (Int(view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0)), Int(view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0)))
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(start), lParam: end)
        let s = selectedText
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(prevSel.0), lParam: prevSel.1)
        return s
    }

    // MARK: - 注释切换

    /// 注释/取消注释当前选区（无选区则当前行）
    /// - Parameter prefix: 行注释前缀（如 "//"、"#"）
    func toggleComment(prefix: String) {
        let selStart = Int(view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0))
        let selEnd = Int(view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0))
        let hasSelection = selEnd > selStart

        let startLine: Int
        var endLine: Int
        if hasSelection {
            startLine = Int(view.message(UInt32(SCI.LINEFROMPOSITION), wParam: UInt(selStart), lParam: 0))
            endLine = Int(view.message(UInt32(SCI.LINEFROMPOSITION), wParam: UInt(selEnd), lParam: 0))
            // 选区结束若在该行开头（未选中内容），则排除最后一行
            let selEndLineStart = Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(endLine), lParam: 0))
            if selEndLineStart == selEnd && endLine > startLine { endLine -= 1 }
        } else {
            startLine = Int(view.message(UInt32(SCI.LINEFROMPOSITION), wParam: UInt(selStart), lParam: 0))
            endLine = startLine
        }
        guard startLine >= 0, endLine >= startLine else { return }

        func lineText(_ line: Int) -> String {
            let start = Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(line), lParam: 0))
            let end = Int(view.message(UInt32(SCI.GETLINEENDPOSITION), wParam: UInt(line), lParam: 0))
            return textRange(from: start, to: end)
        }

        let lines = (startLine...endLine).map { lineText($0) }
        // 全行已注释 → 取消；否则注释
        let allCommented = lines.allSatisfy { $0.trimmingCharacters(in: .whitespaces).hasPrefix(prefix) }
        // 从后往前处理（避免位置偏移）
        for (offset, line) in lines.enumerated().reversed() {
            let lineNo = startLine + offset
            let start = Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(lineNo), lParam: 0))
            let end = Int(view.message(UInt32(SCI.GETLINEENDPOSITION), wParam: UInt(lineNo), lParam: 0))
            _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(start), lParam: end)
            if allCommented {
                // 取消注释：去掉行首（含前导空白后）的 prefix
                let trimmed = line.drop { $0 == " " || $0 == "\t" }
                let indentCount = line.count - trimmed.count
                let afterPrefix = String(trimmed).dropFirst(prefix.count)
                // 重建：缩进 + 去掉注释后的内容
                var newText = String(repeating: " ", count: indentCount) + afterPrefix
                if newText.hasSuffix(" ") { newText = String(newText.dropLast()) }
                withUTF8Buffer(newText) { ptr in
                    _ = view.message(UInt32(SCI.REPLACESEL), wParam: 0, lParam: Int(bitPattern: ptr))
                }
            } else {
                // 注释：行首插入 prefix（保留缩进）
                let newText = prefix + line
                withUTF8Buffer(newText) { ptr in
                    _ = view.message(UInt32(SCI.REPLACESEL), wParam: 0, lParam: Int(bitPattern: ptr))
                }
            }
        }
        // 恢复选区（整块行区域）
        let blockStart = Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(startLine), lParam: 0))
        let blockEnd = Int(view.message(UInt32(SCI.GETLINEENDPOSITION), wParam: UInt(endLine), lParam: 0))
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(blockStart), lParam: blockEnd)
    }

    // MARK: - 自动换行

    /// 设置自动换行（SC_WRAP_WORD=1 / SC_WRAP_NONE=0）
    func setWordWrap(_ enabled: Bool) {
        _ = view.message(UInt32(SCI.SETWRAPMODE), wParam: enabled ? 1 : 0, lParam: 0)
    }

    // MARK: - 空白显示 / 行尾修剪

    /// 显示空白字符（空格/制表符可见化）
    /// visible: true = SCWS_VISIBLEALWAYS(1)，false = SCWS_INVISIBLE(0)
    func setWhitespaceVisible(_ visible: Bool) {
        _ = view.message(UInt32(SCI.SETVIEWWS), wParam: visible ? 1 : 0, lParam: 0)
    }

    /// 修剪所有行的行尾空白（空格/Tab），返回是否发生修改
    @discardableResult
    func trimTrailingWhitespace() -> Bool {
        let original = text
        guard !original.isEmpty else { return false }
        // 逐行去掉行尾空格/Tab（保留换行）
        var trimmed = false
        var result = ""
        // 按 \n 分割（保留 \r 在行内容里，统一按行尾空白修剪）
        let parts = original.components(separatedBy: "\n")
        for (i, line) in parts.enumerated() {
            var l = line
            // 去掉行尾 \r（CRLF）后修剪空白，再补回 \r
            let hasCR = l.hasSuffix("\r")
            if hasCR { l.removeLast() }
            while l.hasSuffix(" ") || l.hasSuffix("\t") {
                l.removeLast()
                trimmed = true
            }
            // 最后一段（split 尾部的空串）不补换行
            let isLast = i == parts.count - 1
            result += (hasCR ? l + "\r" : l) + (isLast ? "" : "\n")
        }
        if trimmed {
            text = result
        }
        return trimmed
    }

    // MARK: - 行排序

    /// 排序当前选区行（无选区则全部行）
    /// - Parameters:
    ///   - ascending: 升序
    ///   - removeDuplicates: 去重（保留首次出现）
    ///   - caseInsensitive: 忽略大小写
    ///   - basis: 排序依据（0=整行 1=首字母 2=指定列）
    ///   - column: 按列排序（1 基列号；basis==2 时使用）
    ///   - separator: 列分隔符（basis==2 时使用）
    /// - Returns: 排序后是否发生修改
    @discardableResult
    func sortLines(ascending: Bool, removeDuplicates: Bool = false, caseInsensitive: Bool = true, basis: Int = 0, column: Int = 0, separator: String = " ") -> Bool {
        let selStart = Int(view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0))
        let selEnd = Int(view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0))
        let hasSelection = selEnd > selStart

        let startLine: Int
        var endLine: Int
        if hasSelection {
            startLine = Int(view.message(UInt32(SCI.LINEFROMPOSITION), wParam: UInt(selStart), lParam: 0))
            endLine = Int(view.message(UInt32(SCI.LINEFROMPOSITION), wParam: UInt(selEnd), lParam: 0))
        } else {
            startLine = 0
            endLine = Int(view.message(UInt32(SCI.GETLINECOUNT), wParam: 0, lParam: 0)) - 1
            // 文档以换行结尾时 GETLINECOUNT 含末尾空行，排序范围排除它
            let docLen = length
            if docLen > 0 {
                let lastChar = Character(UnicodeScalar(UInt8(truncatingIfNeeded: view.message(UInt32(SCI.GETCHARAT), wParam: UInt(docLen - 1), lParam: 0))))
                if (lastChar == "\n" || lastChar == "\r") && endLine > 0 {
                    endLine -= 1
                }
            }
        }
        guard endLine > startLine else { return false }

        // 取行文本（不含行尾换行）
        func lineText(_ line: Int) -> String {
            let start = Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(line), lParam: 0))
            let end = Int(view.message(UInt32(SCI.GETLINEENDPOSITION), wParam: UInt(line), lParam: 0))
            return textRange(from: start, to: end)
        }

        var lines = (startLine...endLine).map { lineText($0) }
        var changed = false

        // 排序键提取（整行 / 首字母 / 指定列）
        func sortKey(_ line: String) -> String {
            switch basis {
            case 1: // 首字母
                guard let first = line.first else { return line }
                return String(first)
            case 2: // 指定列
                let comps = line.components(separatedBy: separator)
                guard comps.count >= column else { return line }
                return comps[column - 1]
            default:
                return line
            }
        }

        if removeDuplicates {
            var seen = Set<String>()
            var unique: [String] = []
            for l in lines where seen.insert(sortKey(l)).inserted {
                unique.append(l)
            }
            changed = unique.count != lines.count
            lines = unique
        }

        // 排序（忽略大小写可选；按列键；自然数字排序）
        let sorted = lines.sorted { a, b in
            let ka = sortKey(a), kb = sortKey(b)
            // localizedStandardCompare = Finder 风格：大小写不敏感 + 数字自然排序
            let cmp = caseInsensitive
                ? ka.localizedStandardCompare(kb)
                : ka.compare(kb, options: [.numeric])
            return cmp == (ascending ? .orderedAscending : .orderedDescending)
        }
        if !changed {
            changed = sorted != lines
        }

        guard changed else { return false }

        // 替换行区域（保留原行结束符）
        let startPos = Int(view.message(UInt32(SCI.POSITIONFROMLINE), wParam: UInt(startLine), lParam: 0))
        // 若结束行是文档最后一行且无换行，行尾即结束；否则包含其换行
        let fullEnd = Int(view.message(UInt32(SCI.GETLINEENDPOSITION), wParam: UInt(endLine), lParam: 0))
        var replaceEnd = fullEnd
        let docLen = length
        if replaceEnd < docLen {
            // 包含行尾换行符
            let ch = Character(UnicodeScalar(UInt8(truncatingIfNeeded: view.message(UInt32(SCI.GETCHARAT), wParam: UInt(replaceEnd), lParam: 0))))
            if ch == "\n" || ch == "\r" {
                if ch == "\r" && replaceEnd + 1 < docLen {
                    let next = Character(UnicodeScalar(UInt8(truncatingIfNeeded: view.message(UInt32(SCI.GETCHARAT), wParam: UInt(replaceEnd + 1), lParam: 0))))
                    if next == "\n" { replaceEnd += 1 }
                }
                replaceEnd += 1
            }
        }
        // 用 EOL 模式统一拼回
        let eol: String = eolModeName == "Windows (CRLF)" ? "\r\n" : (eolModeName == "Mac (CR)" ? "\r" : "\n")
        let newBlock = sorted.joined(separator: eol) + eol
        let prevSel = (selStart, selEnd)
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(startPos), lParam: replaceEnd)
        withUTF8Buffer(newBlock) { ptr in
            _ = view.message(UInt32(SCI.REPLACESEL), wParam: 0, lParam: Int(bitPattern: ptr))
        }
        // 恢复选区
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(prevSel.0), lParam: prevSel.1)
        return true
    }

    // MARK: - 自动完成

    /// 配置自动完成列表行为
    func setupAutocomplete() {
        _ = view.message(UInt32(SCI.AUTOCSETIGNORECASE), wParam: 1, lParam: 0)
        _ = view.message(UInt32(SCI.AUTOCSETCHOOSESINGLE), wParam: 0, lParam: 0)
        _ = view.message(UInt32(SCI.AUTOCSETMAXHEIGHT), wParam: 8, lParam: 0)
        _ = view.message(UInt32(SCI.AUTOCSETDROPRESTOFWORD), wParam: 1, lParam: 0)
        // 分隔符：用 \n 分隔候选（避免干扰单词字符）
        _ = view.message(UInt32(SCI.AUTOCSETSEPARATOR), wParam: UInt(Character("\n").asciiValue ?? 10), lParam: 0)
    }

    /// 光标所在词（输入自动完成时用）
    func currentWord() -> String {
        let pos = Int(view.message(UInt32(SCI.GETCURRENTPOS), wParam: 0, lParam: 0))
        let start = Int(view.message(UInt32(SCI.WORDSTARTPOSITION), wParam: UInt(pos), lParam: 1))
        let end = Int(view.message(UInt32(SCI.WORDENDPOSITION), wParam: UInt(pos), lParam: 1))
        guard end > start else { return "" }
        // 临时选中取词
        let prevSel = (Int(view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0)), Int(view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0)))
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(start), lParam: end)
        let word = selectedText
        _ = view.message(UInt32(SCI.SETSEL), wParam: UInt(prevSel.0), lParam: prevSel.1)
        return word
    }

    /// 弹出自动完成（输入时调用）
    func showAutocomplete() {
        let word = currentWord()
        guard word.count >= 2 else { return }
        // 只对标识符触发
        let first = word.unicodeScalars.first!
        guard CharacterSet.letters.contains(first) || first == "_" else { return }

        let keywords = AutoCompleteManager.keywords(forLexer: lexerName)
        let docWords = AutoCompleteManager.documentWords(from: text, excluding: word)
        let cands = AutoCompleteManager.candidates(keywords: keywords, documentWords: docWords, prefix: word)
        guard cands.count >= 1 else { return }

        let list = cands.joined(separator: "\n")
        withUTF8Buffer(list) { ptr in
            // AUTOCSHOW(wParam=剩余输入长度, lParam=候选列表指针)
            _ = view.message(UInt32(SCI.AUTOCSHOW), wParam: UInt(word.count), lParam: Int(bitPattern: ptr))
        }
    }

    // MARK: - 缩放

    /// 当前缩放百分比（基准 100% = 默认字号 13pt）
    var zoomPercent: Int {
        let base = Int(view.message(UInt32(SCI.STYLEGETSIZE), wParam: 32, lParam: 0)) // STYLE_DEFAULT
        let zoom = Int(view.message(UInt32(SCI.GETZOOM), wParam: 0, lParam: 0))
        guard base > 0 else { return 100 }
        return Int((Double(base + zoom) / Double(base) * 100).rounded())
    }

    /// 缩放（direction: 1 放大 / -1 缩小）——用 Scintilla 原生逐点缩放
    func zoom(by direction: Int) {
        let zoom = Int(view.message(UInt32(SCI.GETZOOM), wParam: 0, lParam: 0))
        // 逐点缩放；50%–400% 约对应 zoom ∈ [-6, +33]（11pt 基准）
        let next = direction > 0 ? zoom + 1 : zoom - 1
        guard next >= -6, next <= 33 else { return }
        if direction > 0 {
            _ = view.message(UInt32(SCI.ZOOMIN), wParam: 0, lParam: 0)
        } else {
            _ = view.message(UInt32(SCI.ZOOMOUT), wParam: 0, lParam: 0)
        }
        onZoomChange?()
    }

    /// 设置缩放百分比（换算为 Scintilla zoom 点数增量）
    func setZoomPercent(_ percent: Int) {
        let base = Int(view.message(UInt32(SCI.STYLEGETSIZE), wParam: 32, lParam: 0))
        guard base > 0 else { return }
        let clamped = min(400, max(50, percent))
        let zoom = Int((Double(base) * Double(clamped) / 100.0).rounded()) - base
        // zoom 可为负（缩小）；UInt(bitPattern:) 保留二进制表示
        _ = view.message(UInt32(SCI.SETZOOM), wParam: UInt(bitPattern: zoom), lParam: 0)
        onZoomChange?()
    }

    /// 重置为 100%
    func resetZoom() {
        setZoomPercent(100)
    }

    // MARK: - 编辑操作

    func undo() { _ = view.message(UInt32(SCI.UNDO), wParam: 0, lParam: 0) }
    func redo() { _ = view.message(UInt32(SCI.REDO), wParam: 0, lParam: 0) }
    func cut() { _ = view.message(UInt32(SCI.CUT), wParam: 0, lParam: 0) }
    func copy() { _ = view.message(UInt32(SCI.COPY), wParam: 0, lParam: 0) }
    func paste() { _ = view.message(UInt32(SCI.PASTE), wParam: 0, lParam: 0) }
    func selectAll() { _ = view.message(UInt32(SCI.SELECTALL), wParam: 0, lParam: 0) }
    func goToLine(_ line: Int) {
        let docLine = max(0, min(line, lineCount - 1))
        _ = view.message(UInt32(SCI.GOTOLINE), wParam: UInt(docLine), lParam: 0)
    }

    // MARK: - 文本统计

    /// 文档统计（字符/行/单词/选中）
    struct TextStats {
        let characters: Int      // 字符数（含换行）
        let charactersNoSpaces: Int // 不含空白
        let words: Int           // 单词数
        let lines: Int           // 行数
        let selectedCharacters: Int // 选中字符数
        let fileSizeBytes: Int   // 文件字节数
    }

    /// 计算当前文档统计
    func textStats() -> TextStats {
        let full = text
        let chars = full.count
        let noSpaces = full.filter { !$0.isWhitespace }.count
        // 单词：按空白分割（跳过空串）
        let words = full.split(whereSeparator: { $0.isWhitespace }).count
        let lines = lineCount
        let selStart = Int(view.message(UInt32(SCI.GETSELECTIONSTART), wParam: 0, lParam: 0))
        let selEnd = Int(view.message(UInt32(SCI.GETSELECTIONEND), wParam: 0, lParam: 0))
        let selected = max(0, selEnd - selStart)
        return TextStats(
            characters: chars, charactersNoSpaces: noSpaces, words: words,
            lines: lines, selectedCharacters: selected, fileSizeBytes: full.utf8.count
        )
    }

    // MARK: - 行操作

    /// 删除当前行（有选区则删选区）
    func deleteLine() {
        _ = view.message(UInt32(SCI.LINEDELETE), wParam: 0, lParam: 0)
    }

    /// 复制当前行（有选区则复制选区）
    func duplicateLine() {
        _ = view.message(UInt32(SCI.LINEDUPLICATE), wParam: 0, lParam: 0)
    }

    /// 上移/下移当前行（direction: -1 上 / 1 下）
    /// 注：Scintilla LINETRANSPOSE 交换当前行与上一行
    func moveLine(_ direction: Int) {
        let line = currentLine
        let target = line + direction
        guard target >= 0, target < lineCount else { return }
        if direction > 0 {
            // 下移：光标移到下一行，交换它与上一行（即原当前行）
            goToLine(target)
            _ = view.message(UInt32(SCI.LINETRANSPOSE), wParam: 0, lParam: 0)
            goToLine(line) // 光标跟随原行（现在位于 target）
        } else {
            // 上移：直接与上一行交换
            _ = view.message(UInt32(SCI.LINETRANSPOSE), wParam: 0, lParam: 0)
            goToLine(target)
        }
    }

    // MARK: - 大小写

    /// 转大写（有选区转选区；无选区转当前字符）
    func uppercase() {
        _ = view.message(UInt32(SCI.UPPERCASE), wParam: 0, lParam: 0)
    }

    /// 转小写
    func lowercase() {
        _ = view.message(UInt32(SCI.LOWERCASE), wParam: 0, lParam: 0)
    }

    // MARK: - 行结束符

    /// 当前换行模式名（复用状态栏逻辑）
    var eolMode: Int {
        Int(view.message(UInt32(SCI.GETEOLMODE), wParam: 0, lParam: 0))
    }

    /// 转换行结束符（0=CRLF 1=CR 2=LF）
    func convertEOL(to mode: Int) {
        _ = view.message(UInt32(SCI.SETEOLMODE), wParam: UInt(mode), lParam: 0)
        _ = view.message(UInt32(SCI.CONVERTEOLS), wParam: UInt(mode), lParam: 0)
    }

    /// 标记已保存（清除 dirty 标志）
    func markSaved() {
        _ = view.message(UInt32(SCI.SETSAVEPOINT), wParam: 0, lParam: 0)
    }

    // MARK: - 宏录制

    /// 启用/停用 Scintilla 宏录制（录制期间编辑操作会发 MacroRecord 通知）
    func setMacroRecording(_ on: Bool) {
        if on {
            _ = view.message(UInt32(SCI.STARTRECORD), wParam: 0, lParam: 0)
        } else {
            _ = view.message(UInt32(SCI.STOPRECORD), wParam: 0, lParam: 0)
        }
    }
}
