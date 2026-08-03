//
//  NppLexerBridge.mm
//  ObjC++ 实现：调用 Lexilla C API
//
#import "NppLexerBridge.h"

// ILexer.h 必须先于 Lexilla.h（Lexilla.h 依赖 Scintilla::ILexer5）
#import "ILexer.h"
#import "Lexilla.h"

@implementation NppLexerBridge {
    void *_lexer; // Scintilla::ILexer5*
}

+ (nullable instancetype)lexerWithName:(NSString *)name {
    const char *cName = name.UTF8String;
    if (!cName) return nil;
    ILexer5 *lexer = CreateLexer(cName); // from libLexilla.a
    if (!lexer) return nil;
    NppLexerBridge *bridge = [[NppLexerBridge alloc] init];
    if (bridge) {
        bridge->_lexer = lexer;
    } else {
        lexer->Release();
    }
    return bridge;
}

+ (NSArray<NSString *> *)allLexerNames {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    int count = GetLexerCount();
    for (int i = 0; i < count; i++) {
        char buf[128];
        GetLexerName((unsigned int)i, buf, sizeof(buf));
        [names addObject:[NSString stringWithUTF8String:buf]];
    }
    return names;
}

- (void *)rawLexer {
    return _lexer;
}

- (void)dealloc {
    // 注意：lexer 所有权已移交 Scintilla（SetInstance 用 unique_ptr 接管），
    // 这里绝不能 Release，否则双重释放崩溃（EXC_BAD_ACCESS）。
}

@end
