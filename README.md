# note-axe — macOS 版 Notepad++

参考 Notepad++ 架构的 macOS 原生源码编辑器。编辑内核复用 Scintilla cocoa 端口 + Lexilla 词法库（MIT 许可），应用层用 Swift + AppKit 全新实现。

## 架构

```
note-axe.app
├── Swift 应用层 (app/Sources/)  窗口/多标签/菜单/文档模型/查找替换
├── libScintilla (scintilla/)    编辑内核（cocoa 端口，826 SCI 消息）
├── libLexilla  (lexilla/)       词法库（128+ lexer，纯 C++）
└── NppLexerBridge (app/Bridging/) ObjC++ 桥接：Swift ↔ C++ ILexer5
```

## 构建（纯 CommandLineTools，无需 Xcode）

```bash
./build_kernel.sh Release   # 编译内核静态库 → build/Release/libScintilla.a + libLexilla.a
./build_app.sh   Release   # 编译 Swift 应用层 → build/Release/note-axe.app
open build/Release/note-axe.app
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
- 编码感知的文档读写（BOM + 系统 API 检测，P5 增加 GBK 中文编码）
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

### P5 — 生产力工具

- **在文件中查找/替换**：递归多文件搜索（大小写/全字/正则），结果面板双击跳转；批量替换带确认与统计
- **字体管理**：系统字体面板 → 窗口内字体对话框（字体/字号下拉 + 实时预览），UserDefaults 持久化
- **窗口内菜单栏**（Windows 风格）：文件/编辑/视图/转到/插件，与系统菜单共享实例
- **标签增强**：右键菜单（固定/关闭其他/关闭左侧/复制路径）、标签固定（pin，关闭保护）、重开已关闭标签（⌃⇧T）
- **自动完成**：9 种语言关键字 + 文档标识符，输入 ≥2 字符弹出（Enter/Tab 完成，Esc 取消）
- **写代码体验**：自动缩进（回车对齐上一行）、Tab 宽度设置（2/4/8）+ Tab 转空格、缩进指南线、括号自动配对（([{ → )]}）
- **显示辅助**：空白字符显示、自动换行（SC_WRAP_WORD）、保存时修剪行尾空白
- **行排序**：升序/降序/去重（支持选区）
- **列编辑**：⌥(Option)+拖拽矩形选择（Scintilla 原生）
- **注释切换**：⌘/ 按语言自动识别前缀（// # -- 等），选区多行逐行切换
- **GBK 中文编码**：自动检测/读取/写入（UTF-8 解码失败时回退探测）
- **函数列表大纲**：侧栏「文件 | 大纲」分段切换，8 类语言函数/类提取，点击跳转

### P6 — 生产力工具增强

- **文本统计**：工具菜单 → 文本统计对话框（字符/不含空白/单词/行数/选中/大小）
- **新窗口**：文件菜单 → 新窗口（⌘⇧N），多窗口独立编辑
- **书签面板**：侧栏「文件 | 大纲 | 书签」三段切换，书签列表点击跳转
- **打印**：文件菜单 → 打印…（⌘P），NSTextView 渲染 → 系统打印面板
- **标签拖出独立窗口**：拖拽标签出窗口边界 → 新窗口打开该文件
- **文件对比**：文件菜单 → 文件对比…，并排 diff 高亮（红=删除 绿=新增）

### P7 — 会话与可靠性

- **崩溃恢复**：每 30 秒内容快照（Application Support/snapshots），异常退出后下次启动恢复未保存修改（弹窗提示数量）
- **多窗口会话**：重启恢复全部窗口布局（窗口 → 分屏 → 标签），向后兼容旧单窗口格式
- **标签拖回合并**：拖出窗口又拖回 = 取消 detach；完全拖出松开 = 独立窗口
- **标签滚动到可视区**：标签溢出时激活标签自动滚入可视区
- **CI 流水线**：.gitlab-ci.yml（Linux runner 纯逻辑套件）+ scripts/ci_pure_tests.sh

### P8 — Markdown 渲染预览

- **并排预览**：视图 → Markdown 预览（Cmd+Option+P）或工具栏「MD 预览」按钮，编辑器右侧 WKWebView 渲染当前 md，分隔条可拖
- **渲染覆盖**：标题/段落/粗斜体/删除线/行内代码/围栏代码块(带语言)/引用/有序无序列表/嵌套列表/任务清单/表格(对齐)/链接/图片/自动链接/分隔线/setext 标题
- **滚动联动**：编辑器滚动按比例带动预览
- **编辑即刷新**：内容变化 300ms 防抖重绘（连续输入不卡）
- **本地图片**：相对路径图片读文件内联为 data: URL（预览自包含，不向 WebView 开目录读权限）
- **主题跟随**：亮/暗随 ThemeManager 自动重绘
- 仅在 markdown 语言标签可用；切走语言自动收起

## 关键机制

- **SCI 消息**：826 个常量由 `gen_scintilla_constants.py` 从 Scintilla.h 自动生成（单一真源，禁止手抄）
- **Lexer 挂载**：`NppLexerBridge` 创建 ILexer5 实例 → SCI_SETILEXER 注入 Scintilla
- **语言映射**：`LanguageManager` 扩展名 → Lexilla 注册名（注意 Java/C#/Go/Swift 复用 cpp lexer）

## 测试

`tests/` 目录的离屏测试（无 UI，直接编译运行），共 40 套件：

**内核/标签栏**
- `smoke_test.cpp`：C++ 内核冒烟（clang++ 链接 libLexilla.a）
- `tabbar_test.swift` / `tabbar_overflow_test.swift`：自绘标签栏交互/溢出滚动
- `pin_test.swift`：标签固定（pin）宽度/绘制
- `tabmenu_test.swift`：标签右键菜单动作逻辑

**编辑核心（Scintilla 全量编译，需内核静态库）**
- `edit_test.swift`（12）：括号匹配/行操作/EOL
- `bookmark_test.swift`（10）：书签/多光标
- `find_test.swift`（11）：查找 flags/标记
- `indent_test.swift`（8）：自动缩进/括号配对/Tab 设置
- `ws_test.swift`（7）：空白显示/行尾修剪
- `sort_test.swift`（5）：行排序
- `column_test.swift`（4）：矩形列编辑
- `wrap_comment_test.swift`（10）：自动换行/注释切换

**窗口/文件/功能模块**
- `window_test.swift`（7）：最近文件逻辑
- `filesearch_test.swift`（10）：在文件中查找
- `freplace_test.swift`（11）：在文件中替换
- `reopen_test.swift`（9）：重开已关闭标签
- `font_test.swift`（10）：字体管理
- `autoc_test.swift`（16）：自动完成
- `outline_test.swift`（13）：函数列表大纲
- `gbk_test.swift`（8）：GBK 编码
- `stats_bk_test.swift`（9）：文本统计/书签列表
- `detach_test.swift`（4）：标签拖出决策
- `diff_test.swift`（14）：文件对比引擎

**会话 / 语言 / Markdown**
- `session_test.swift`：多窗口会话保存/恢复
- `crash_test.swift`：崩溃快照保存/检测/清理
- `language_test.swift`：扩展名→lexer 映射 + 语言菜单结构
- `detect_test.swift`：内容特征自动识别（含 Markdown）
- `tabrefine_test.swift`：标签滚动到可视区/拖回判定
- `markdown_test.swift`（56）：Markdown 渲染全元素 + 本地图片内联
- `preview_smoke.swift`（14）：真实 WKWebView 离屏渲染/滚动/图片解码 smoke

各套件编译命令见文件头部注释。Scintilla 类测试统一前缀：

```bash
swiftc -o /tmp/xxx_test tests/xxx_test.swift \
  app/Sources/Editor/EditorView.swift app/Sources/Core/ScintillaConstants.swift \
  app/Sources/Core/ThemeManager.swift app/Sources/Core/ZoomableScintillaView.swift \
  app/Sources/Core/FontManager.swift app/Sources/Core/AutoCompleteManager.swift \
  -import-objc-header app/Bridging/NppX-Bridging-Header.h \
  -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa \
  -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib \
  build/Release/app/NppLexerBridge.o build/Release/libScintilla.a build/Release/libLexilla.a \
  -lc++ -framework Cocoa -framework QuartzCore
```

**源码目录结构**（按域组织）：

```
app/Sources/
  Core/     文档模型/语言/主题/字体/会话/宏/文件监听/自动完成/Scintilla 常量
  Editor/   编辑器视图/标签控制器/编辑面板/大纲解析/diff 引擎
  Window/   主窗口/窗口内菜单栏/快捷工具栏/字体与排序对话框/对比窗口
  Sidebar/  文件树/大纲/书签侧栏
  UI/       自绘标签栏
  Plugin/   插件协议与示例
  Tools/    文件搜索
```

## 许可证

- Scintilla / Lexilla：MIT 类宽松许可（scintilla/License.txt, lexilla/License.txt）
- note-axe 应用层（app/Sources/）：全新原创 Swift 代码，MIT 许可
- 参考 Notepad++（GPL v3）的架构思想，但未复制其代码（PowerEditor/ 不在此仓库）

## 已知限制

- 不含 Notepad++ 的 Windows 专用功能（用户自定义语言 LexUser 已排除编译）
- 插件协议已就位，但尚无第三方插件生态（仅内置示例）
- 部署目标 macOS 14+（内核按系统 SDK 编译）
