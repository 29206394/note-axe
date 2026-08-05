// 自动完成离屏单元测试
// 验证：关键字表、文档词提取、候选过滤合并、currentWord
// 编译: swiftc -o /tmp/autoc_test autoc_test.swift app/Sources/Core/AutoCompleteManager.swift \
//       app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift \
//       -import-objc-header app/Bridging/NppX-Bridging-Header.h \
//       -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib \
//       build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a \
//       -lc++ -framework Cocoa -framework QuartzCore
import Cocoa

var failures = 0
func check(_ name: String, _ cond: Bool) {
    print("\(cond ? "✅" : "❌") \(name)")
    if !cond { failures += 1 }
}

@main
struct AutocTestMain {
    static func main() {
        let app = NSApplication.shared
        _ = app

        // ===== 关键字表 =====
        let cppKw = AutoCompleteManager.keywords(forLexer: "cpp")
        check("cpp 关键字非空", !cppKw.isEmpty)
        check("cpp 含 return", cppKw.contains("return"))
        let pyKw = AutoCompleteManager.keywords(forLexer: "python")
        check("python 含 def", pyKw.contains("def"))
        let unknown = AutoCompleteManager.keywords(forLexer: "nonexistent")
        check("未知 lexer 返回空", unknown.isEmpty)

        // ===== 文档词提取 =====
        let text = "func processData(input) {\n    return processData(input)\n}\nvar helperValue = 42\n"
        let docWords = AutoCompleteManager.documentWords(from: text, excluding: "process")
        check("文档词含 processData", docWords.contains("processData"))
        check("文档词含 helperValue", docWords.contains("helperValue"))
        check("文档词含 input", docWords.contains("input"))
        check("排除当前词", !docWords.contains("process"))
        check("短词被过滤(2字符 if 不含)", !docWords.contains("if"))

        // ===== 候选合并过滤 =====
        let cands = AutoCompleteManager.candidates(keywords: ["return", "result", "random"], documentWords: ["resume", "reset"], prefix: "re")
        check("前缀 re 过滤", cands.contains("return") && cands.contains("result") && cands.contains("resume"))
        check("排除 random", !cands.contains("random"))
        check("去重", Set(cands).count == cands.count)
        let empty = AutoCompleteManager.candidates(keywords: ["abc"], documentWords: [], prefix: "zz")
        check("无匹配返回空", empty.isEmpty)

        // ===== currentWord（真实 Scintilla） =====
        let editor = EditorView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        editor.text = "func calculate() {\n    return cal\n}\n"
        // 定位最后一个 cal（return cal 中）
        let arr = Array(editor.text)
        var calIdx = -1
        for i in 0..<(arr.count - 2) where arr[i] == "c" && arr[i+1] == "a" && arr[i+2] == "l" {
            calIdx = i
        }
        check("找到 cal 位置", calIdx >= 0)
        if calIdx >= 0 {
            _ = editor.view.message(UInt32(SCI.SETSEL), wParam: UInt(calIdx + 3), lParam: calIdx + 3)
            check("currentWord 取到 cal", editor.currentWord() == "cal")
        }
        // 光标在 func 后空格（位置 4）
        _ = editor.view.message(UInt32(SCI.SETSEL), wParam: 4, lParam: 4)
        let word2 = editor.currentWord()
        check("空白处取词为 func", word2 == "func")

        print("\n\(failures == 0 ? "全部通过 🎉" : "失败 \(failures) 项")")
        exit(failures == 0 ? 0 : 1)
    }
}
