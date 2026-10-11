#!/bin/bash
# NppX 应用构建脚本 — 纯 CommandLineTools 构建（无需 Xcode）
# 用法: ./build_app.sh [Debug|Release]
# 前置: ./build_kernel.sh 已生成 build/<cfg>/libScintilla.a libLexilla.a
set -e
cd "$(dirname "$0")"

CFG="${1:-Release}"
BUILD_DIR="build/$CFG"
APP_DIR="$BUILD_DIR/note-axe.app"
SDKROOT=$(xcrun --sdk macosx --show-sdk-path)
echo "SDK: $SDKROOT"

# 0. 确保内核已构建
if [ ! -f "$BUILD_DIR/libScintilla.a" ] || [ ! -f "$BUILD_DIR/libLexilla.a" ]; then
    echo "==> 内核未构建，先跑 build_kernel.sh"
    ./build_kernel.sh "$CFG"
fi

# 1. 编译 ObjC++ 桥接层（NppLexerBridge）
mkdir -p "$BUILD_DIR/app"
echo "==> 编译桥接层 NppLexerBridge.mm"
clang++ -std=c++17 -fobjc-arc -fvisibility=hidden -O2 \
    -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa \
    -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib \
    -c app/Bridging/NppLexerBridge.mm -o "$BUILD_DIR/app/NppLexerBridge.o"

# 2. 编译 Swift 应用层
echo "==> 编译 Swift 应用层"
swiftc -O \
    -sdk "$SDKROOT" \
    -target arm64-apple-macosx14.0 \
    -import-objc-header app/Bridging/NppX-Bridging-Header.h \
    -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa \
    -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib \
    -I "$BUILD_DIR" \
    app/Sources/main.swift \
    app/Sources/Core/NppDocument.swift \
    app/Sources/Editor/EditorView.swift \
    app/Sources/Editor/EditorTabViewController.swift \
    app/Sources/Editor/EditorPane.swift \
    app/Sources/UI/TabBarView.swift \
    app/Sources/Core/FileWatcher.swift \
    app/Sources/Core/SessionStore.swift \
    app/Sources/Core/CrashSnapshot.swift \
    app/Sources/Core/MacroManager.swift \
    app/Sources/Plugin/NppXPluginProtocol.swift \
    app/Sources/Plugin/SamplePlugins.swift \
    app/Sources/Sidebar/FileTreeViewController.swift \
    app/Sources/Core/LanguageManager.swift \
    app/Sources/Core/ScintillaConstants.swift \
    app/Sources/Window/MainWindowController.swift \
    app/Sources/Core/ThemeManager.swift \
    app/Sources/Core/ZoomableScintillaView.swift \
    app/Sources/Tools/FileSearcher.swift \
    app/Sources/Core/FontManager.swift \
    app/Sources/Window/InWindowMenuBar.swift \
    app/Sources/Window/QuickToolbar.swift \
    app/Sources/Window/FontSettingsWindowController.swift \
    app/Sources/Window/SortSettingsWindowController.swift \
    app/Sources/Core/AutoCompleteManager.swift \
    app/Sources/Editor/OutlineParser.swift \
    app/Sources/Sidebar/OutlineViewController.swift \
    app/Sources/Sidebar/BookmarkViewController.swift \
    app/Sources/Editor/DiffEngine.swift \
    app/Sources/Window/CompareWindowController.swift \
    app/Sources/Editor/MarkdownRenderer.swift \
    app/Sources/Editor/MarkdownAssetInliner.swift \
    app/Sources/Editor/MarkdownPreviewView.swift \
    "$BUILD_DIR/app/NppLexerBridge.o" \
    "$BUILD_DIR/libScintilla.a" \
    "$BUILD_DIR/libLexilla.a" \
    -lc++ \
    -framework Cocoa -framework QuartzCore -framework WebKit \
    -o "$BUILD_DIR/NppX"

echo "==> 打包 .app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BUILD_DIR/NppX" "$APP_DIR/Contents/MacOS/NppX"
# 应用图标（assets/icon/AppIcon.icns）
if [ -f "assets/icon/AppIcon.icns" ]; then
    cp "assets/icon/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi
cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>note-axe</string>
    <key>CFBundleDisplayName</key><string>note-axe</string>
    <key>CFBundleIdentifier</key><string>com.nppx.editor</string>
    <key>CFBundleVersion</key><string>0.1.0</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleExecutable</key><string>NppX</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key><string>Text Document</string>
            <key>CFBundleTypeRole</key><string>Editor</string>
            <key>LSHandlerRank</key><string>Alternate</string>
            <key>LSItemContentTypes</key><array><string>public.plain-text</string><string>public.text</string><string>public.data</string></array>
        </dict>
    </array>
</dict>
</plist>
PLIST
codesign --force --sign - "$APP_DIR" 2>/dev/null || true

echo ""
echo "=== 构建完成: $APP_DIR ==="
ls -lh "$APP_DIR/Contents/MacOS/NppX"
