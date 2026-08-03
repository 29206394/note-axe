# NppX 内核构建脚本 — Scintilla cocoa 端口 + Lexilla 词法库
# 用法: ./build_kernel.sh [Debug|Release]
# 产物: build/<cfg>/libScintilla.a, libLexilla.a
#
# 注意: Scintilla/Lexilla 是 MIT 类许可，可自由嵌入。
#       本脚本用 CommandLineTools 的 clang++ 构建，无需完整 Xcode。

set -e
cd "$(dirname "$0")"

CFG="${1:-Release}"
BUILD_DIR="build/$CFG"
mkdir -p "$BUILD_DIR"

# macOS SDK 路径
SDKROOT=$(xcrun --sdk macosx --show-sdk-path)
echo "SDK: $SDKROOT"

CXX_FLAGS="-std=c++17 -fvisibility=hidden -O2 -DNDEBUG"
if [ "$CFG" = "Debug" ]; then
    CXX_FLAGS="-std=c++17 -fvisibility=hidden -O0 -g"
fi

OBJCXX_FLAGS="$CXX_FLAGS -fobjc-arc"
COMMON="-fPIC -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa -Ilexilla/include -Ilexilla/src -Ilexilla/lexlib"

echo "=== [1/3] 编译 Scintilla 核心 (src) ==="
SCINTILLA_OBJS=""
for f in scintilla/src/*.cxx; do
    obj="$BUILD_DIR/$(basename "${f%.cxx}").o"
    clang++ $CXX_FLAGS $COMMON -c "$f" -o "$obj"
    SCINTILLA_OBJS="$SCINTILLA_OBJS $obj"
done

echo "=== [2/3] 编译 Scintilla cocoa 端口 ==="
COCOA_OBJS=""
for f in scintilla/cocoa/*.mm; do
    obj="$BUILD_DIR/cocoa_$(basename "${f%.mm}").o"
    clang++ $OBJCXX_FLAGS $COMMON -c "$f" -o "$obj"
    COCOA_OBJS="$COCOA_OBJS $obj"
done

echo "=== [3/3] 编译 Lexilla (src + lexlib + 128 lexers) ==="
# 排除 Windows 专用 lexer（依赖 windows.h，macOS 无法编译）
EXCLUDE_LEXERS="LexUser"
LEXILLA_OBJS=""
for f in lexilla/src/*.cxx lexilla/lexlib/*.cxx lexilla/lexers/*.cxx; do
    base="$(basename "${f%.cxx}")"
    skip=0
    for ex in $EXCLUDE_LEXERS; do
        [ "$base" = "$ex" ] && skip=1
    done
    [ $skip = 1 ] && echo "  [skip] $base (Windows-only)" && continue
    obj="$BUILD_DIR/lex_${base}.o"
    clang++ $CXX_FLAGS $COMMON -c "$f" -o "$obj"
    LEXILLA_OBJS="$LEXILLA_OBJS $obj"
done

echo "=== 打包静态库 ==="
ar rcs "$BUILD_DIR/libScintilla.a" $SCINTILLA_OBJS $COCOA_OBJS
ar rcs "$BUILD_DIR/libLexilla.a" $LEXILLA_OBJS
ranlib "$BUILD_DIR/libScintilla.a"
ranlib "$BUILD_DIR/libLexilla.a"

echo ""
echo "=== 构建完成 ==="
ls -lh "$BUILD_DIR/libScintilla.a" "$BUILD_DIR/libLexilla.a"
