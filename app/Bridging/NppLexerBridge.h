//
//  NppLexerBridge.h
//  ObjC++ 桥接层：Swift 无法直接持有 C++ ILexer5 指针，经此层转发
//  - CreateLexer 来自 libLexilla.a（静态链接的 C 导出）
//
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 持有 ILexer5* 的 ObjC 包装，负责生命周期（create + release）
@interface NppLexerBridge : NSObject

/// 按名字创建 lexer（如 "cpp"、"python"、"xml"），失败返回 nil
+ (nullable instancetype)lexerWithName:(NSString *)name;

/// 暴露原始指针给 Scintilla（SCI_SETILEXER 的 lParam）
@property (nonatomic, readonly) void *rawLexer;

/// 所有可用 lexer 名（用于语言菜单）
+ (NSArray<NSString *> *)allLexerNames;

@end

NS_ASSUME_NONNULL_END
