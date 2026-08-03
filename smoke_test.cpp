// NppX 词法层冒烟测试 — 链接 libLexilla，验证 lexer 注册与创建
// 编译: clang++ -std=c++17 smoke_test.cpp -Iscintilla/include -Ilexilla/include \
//        -Ilexilla/src -Ilexilla/lexlib build/Release/libLexilla.a -lc++ -o smoke_test
#include <cstdio>
#include <cstring>

#include "ILexer.h"
#include "Lexilla.h"

int main() {
    int failures = 0;
#define CHECK(cond, msg) do { \
    if (cond) { printf("  [PASS] %s\n", msg); } \
    else { printf("  [FAIL] %s\n", msg); failures++; } \
} while (0)

    printf("== Lexilla 词法层冒烟测试 ==\n");
    int lexerCount = GetLexerCount();
    CHECK(lexerCount > 100, "GetLexerCount 返回大量 lexer");
    printf("  lexer 总数: %d\n", lexerCount);

    // 验证关键 lexer 可创建（NppX 语言映射表引用的注册名）
    const char* testLexers[] = {"cpp", "python", "hypertext", "json", "bash",
                                "xml", "markdown", "yaml", "rust", "objc"};
    for (const char* name : testLexers) {
        ILexer5* lexer = CreateLexer(name);
        CHECK(lexer != nullptr, "CreateLexer 创建成功");
        if (lexer) {
            printf("    lexer[%s] 实例化 OK\n", lexer->GetName());
            lexer->Release();
        }
    }

    // 验证不存在的 lexer 返回 null
    ILexer5* bad = CreateLexer("no_such_language_xyz");
    CHECK(bad == nullptr, "非法 lexer 名返回 null");

    printf("\n== 结果: %d 失败 ==\n", failures);
    return failures == 0 ? 0 : 1;
}
