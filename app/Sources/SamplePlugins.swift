//
//  SamplePlugins.swift
//  示例插件：验证插件协议（行数统计 + 文件名回显）
//  注册方式：App 启动时 PluginManager.register(SampleLineCounterPlugin())
//

/// 示例插件：统计当前文件行数并弹窗
final class LineCounterPlugin: NppXPlugin {
    var pluginName: String { "行数统计" }
    private weak var context: NppXPluginContext?

    func didLoad(context: NppXPluginContext) {
        self.context = context
    }

    /// 插件菜单触发：显示当前行数
    func run() {
        guard let editor = context?.currentEditor else { return }
        let lines = editor.lineCount
        let alert = NSAlert()
        alert.messageText = "行数统计"
        alert.informativeText = "当前文件共 \(lines) 行"
        alert.runModal()
    }
}

/// 示例插件：通过 NPPM_ 消息获取文件名
final class FileInfoPlugin: NppXPlugin {
    var pluginName: String { "文件信息" }
    private weak var context: NppXPluginContext?

    func didLoad(context: NppXPluginContext) {
        self.context = context
    }

    func run() {
        guard let ctx = context, let sender = ctx.sendMessage else { return }
        // 通过消息机制查询文件名（模拟 NPPM_GETFILENAME）
        let result = sender(NppxMsg.GETFILENAME, 0, 0)
        let alert = NSAlert()
        alert.messageText = "文件信息"
        alert.informativeText = "消息查询返回: \(result)"
        alert.runModal()
    }
}
