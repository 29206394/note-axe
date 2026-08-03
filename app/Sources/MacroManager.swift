//
//  MacroManager.swift
//  宏录制/回放：利用 Scintilla 原生 StartRecord/StopRecord + MacroRecord 通知
//  录制编辑操作（SCI 消息序列），可回放到任意标签
//
import Foundation

/// 单条宏命令：SCI 消息 + 参数
struct MacroCommand {
    let message: UInt32
    let wParam: UInt
    let lParam: Int
}

final class MacroManager {
    static let shared = MacroManager()

    private(set) var isRecording = false
    private(set) var commands: [MacroCommand] = []
    private var recordingStart: Date?

    /// 当前录制中的宏名（nil = 未命名临时宏）
    private(set) var currentName = "未命名宏"

    // MARK: - 录制

    /// 开始录制
    func startRecording(name: String = "未命名宏") {
        commands = []
        isRecording = true
        currentName = name
        recordingStart = Date()
        NotificationCenter.default.post(name: .macroStateChanged, object: self)
    }

    /// 停止录制并返回录到的命令数
    func stopRecording() -> Int {
        isRecording = false
        recordingStart = nil
        NotificationCenter.default.post(name: .macroStateChanged, object: self)
        return commands.count
    }

    /// 录制一条命令（由 Scintilla MacroRecord 通知回调）
    func record(_ message: UInt32, wParam: UInt, lParam: Int) {
        guard isRecording else { return }
        commands.append(MacroCommand(message: message, wParam: wParam, lParam: lParam))
    }

    /// 取消录制（丢弃）
    func cancelRecording() {
        isRecording = false
        commands = []
        recordingStart = nil
        NotificationCenter.default.post(name: .macroStateChanged, object: self)
    }

    // MARK: - 回放

    /// 回放到指定编辑器
    func playback(to editor: EditorView) {
        guard !commands.isEmpty else { return }
        for cmd in commands {
            _ = editor.view.message(cmd.message, wParam: cmd.wParam, lParam: cmd.lParam)
        }
    }

    /// 回放命令数（用于状态栏显示）
    var commandCount: Int { commands.count }
}

extension Notification.Name {
    static let macroStateChanged = Notification.Name("NppXMacroStateChanged")
}
