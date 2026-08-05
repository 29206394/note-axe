//
//  NppXPluginProtocol.swift
//  插件协议（参考 Notepad++ PluginInterface 思想，Swift 化）
//  插件 = 注册到 PluginManager 的对象，接收 NPPM_ 风格消息
//

/// 插件上下文：暴露给插件的最小编辑器接口
final class NppXPluginContext {
    /// 当前激活编辑器（可发 SCI 消息）
    weak var currentEditor: EditorView?

    /// 发送 NPPM_ 风格消息给主程序
    /// 支持的消息见 NppxMsg 枚举
    var sendMessage: ((Int, UInt, Int) -> Int)?
}

/// 插件协议：实现此协议即可注册为插件
protocol NppXPlugin: AnyObject {
    /// 插件名（菜单/列表显示）
    var pluginName: String { get }

    /// 初始化（拿到上下文后可发消息）
    func didLoad(context: NppXPluginContext)

    /// 收到 NPPM_ 消息（主程序→插件）
    func onMessage(_ message: Int, wParam: UInt, lParam: Int) -> Int
}

extension NppXPlugin {
    func onMessage(_ message: Int, wParam: UInt, lParam: Int) -> Int { 0 }
}

/// NPPM_ 风格消息（NppX 精简集，参照 Notepad++ 常用消息）
enum NppxMsg {
    static let GETCURRENTLANGTYPE = 10005   // 返回当前语言名（lParam 填缓冲区）
    static let GETFILENAME = 10006          // 返回当前文件名（lParam 填缓冲区）
    static let GETNBOPENFILES = 10007       // 返回打开文件数
    static let SAVECURRENTFILE = 10008      // 保存当前文件
    static let GETCURRENTLINE = 10009       // 返回当前行号
}

/// 插件注册表：管理插件生命周期 + 消息分发
final class PluginManager {
    static let shared = PluginManager()

    private var plugins: [NppXPlugin] = []
    private var contexts: [ObjectIdentifier: NppXPluginContext] = [:]

    private init() {}

    /// 注册插件（返回是否成功）
    @discardableResult
    func register(_ plugin: NppXPlugin) -> Bool {
        guard !plugins.contains(where: { $0 === plugin }) else { return false }
        let context = NppXPluginContext()
        contexts[ObjectIdentifier(plugin)] = context
        plugins.append(plugin)
        plugin.didLoad(context: context)
        return true
    }

    /// 所有插件名
    var pluginNames: [String] { plugins.map { $0.pluginName } }

    /// 广播 NPPM_ 消息给所有插件（插件菜单动作用）
    func broadcast(_ message: Int, wParam: UInt = 0, lParam: Int = 0) {
        for plugin in plugins {
            _ = plugin.onMessage(message, wParam: wParam, lParam: lParam)
        }
    }

    /// 更新所有插件上下文（窗口层在状态变化时调用）
    func updateContexts(currentEditor: EditorView?, sender: @escaping (Int, UInt, Int) -> Int) {
        for (key, context) in contexts {
            context.currentEditor = currentEditor
            context.sendMessage = sender
            _ = key
        }
    }
}
