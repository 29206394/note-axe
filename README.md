# NppX — macOS 版 Notepad++

参考 Notepad++ 架构的 macOS 原生源码编辑器。编辑内核复用 Scintilla cocoa 端口 + Lexilla 词法库（MIT 许可），应用层用 Swift + AppKit 全新实现。

## 架构

```
NppX.app
├── Swift 应用层 (app/Sources/)  窗口/多标签/菜单/文档模型/查找替换
├── libScintilla (scintilla/)    编辑内核（cocoa 端口，826 SCI 消息）
├── libLexilla  (lexilla/)       词法库（128+ lexer，纯 C++）
└── NppLexerBridge (app/Bridging/) ObjC++ 桥接：Swift ↔ C++ ILexer5
```

## 构建（纯 CommandLineTools，无需 Xcode）

```bash
./build_kernel.sh Release   # 编译内核静态库 → build/Release/libScintilla.a + libLexilla.a
./build_app.sh   Release   # 编译 Swift 应用层 → build/Release/NppX.app
open build/Release/NppX.app
```

## 已实现功能

### P0 — MVP

- 打开/保存/另存为（UTF-8 + BOM 检测）
- 多标签编辑（NSTabView）
- 语法高亮（40+ 扩展名映射到 Lexilla lexer，cpp/python/hypertext/json 等）
- 行号边距
- 查找/替换（SearchInTarget 机制，代码就位）
- 修改状态跟踪（● 标记，SCN_MODIFIED 通知）
- 撤销/重做/剪切/复制/粘贴/全选/转到行

### P1 — 编辑体验

- 查找/替换核心 bug 修复 + 替换框 UI
- 编码感知的文档读写（BOM + 系统 API 检测）
- 外部修改检测（FileWatcher 自动感知文件变更）
- 多视图分屏（垂直分屏 / 取消分屏）
- lexer 双重释放崩溃修复

### P2 — 工作区

- 会话恢复（SessionStore：重启后还原打开的标签页）
- 文件树侧栏（FileTreeViewController）
- 宏录制/回放（MacroManager）
- 插件协议（NppXPluginProtocol + 内置示例插件 SamplePlugins）

### P3 — 界面自绘

- 自绘标签栏（方案A：TabBarView，支持选中/关闭/新建/拖拽排序）
- 标签栏增强：溢出横向滚动（滚轮 + ◀▶ 箭头 + 滚动条指示）、新标签插入激活标签之后
- 状态栏升级：分段布局（行/列/选中字符数 | 长度/文件大小/换行/编码/语言），光标移动实时刷新
- 主题系统：亮色/暗色双主题（类 VS Code Dark+），编辑器/标签栏/状态栏一键换肤，持久化
- 代码折叠：折叠边距 + marker + 点击切换（cpp/hypertext 等语言）
- 缩放控制：Cmd+滚轮逐点缩放（50%–400%），状态栏显示百分比

### P4 — 编辑与窗口增强

- 括号匹配高亮（光标实时配对，主题色）
- 行操作：删除/复制/上移/下移当前行；大小写转换
- 编码转换（UTF-8/BOM/UTF-16）与行结束符转换（LF/CRLF/CR）子菜单
- 书签：切换/上一个/下一个（循环），独立书签列
- 多光标：选中所有匹配（配合查找框）
- 查找升级：大小写/全字/正则选项 + 标记所有匹配（高亮/一键清除）
- 窗口管理：最近文件（上限 10，动态菜单）、关闭全部、保存全部

## 关键机制

- **SCI 消息**：826 个常量由 `gen_scintilla_constants.py` 从 Scintilla.h 自动生成（单一真源，禁止手抄）
- **Lexer 挂载**：`NppLexerBridge` 创建 ILexer5 实例 → SCI_SETILEXER 注入 Scintilla
- **语言映射**：`LanguageManager` 扩展名 → Lexilla 注册名（注意 Java/C#/Go/Swift 复用 cpp lexer）

## 测试

仓库根目录的离屏测试（无 UI，直接编译运行）：

```bash
clang++ -o /tmp/smoke_test smoke_test.cpp && /tmp/smoke_test          # C++ 内核冒烟
python3 smoke_test.py                                                  # Python 冒烟
swiftc -o /tmp/tabbar_test tabbar_test.swift app/Sources/TabBarView.swift && /tmp/tabbar_test  # 标签栏
swiftc -o /tmp/tabbar_overflow_test tabbar_overflow_test.swift app/Sources/TabBarView.swift app/Sources/ThemeManager.swift && /tmp/tabbar_overflow_test  # 溢出滚动
```

- `smoke_test.cpp` / `smoke_test.py`：内核冒烟
- `search_test.mm`：查找替换
- `macro_test.mm`：宏录制/回放
- `tabbar_test.swift`：自绘标签栏交互
- `tabbar_overflow_test.swift`：标签栏溢出滚动
- `edit_test.swift`：括号匹配/行操作/EOL（P4-A）
- `bookmark_test.swift`：书签/多光标（P4-C）
- `find_test.swift`：查找 flags/标记（P4-B）
- `window_test.swift`：最近文件逻辑（P4-D）

## 许可证

- Scintilla / Lexilla：MIT 类宽松许可（scintilla/License.txt, lexilla/License.txt）
- NppX 应用层（app/Sources/）：全新原创 Swift 代码，MIT 许可
- 参考 Notepad++（GPL v3）的架构思想，但未复制其代码（PowerEditor/ 不在此仓库）

## 已知限制

- 不含 Notepad++ 的 Windows 专用功能（用户自定义语言 LexUser 已排除编译）
- 插件协议已就位，但尚无第三方插件生态（仅内置示例）
- 部署目标 macOS 14+（内核按系统 SDK 编译）
