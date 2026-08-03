// NppX Scintilla 搜索集成测试 — 验证 SearchInTarget 在 cocoa 端口的行为
// 需要 NSApplication 环境 + 手动创建 ScintillaView
// 编译: clang++ -std=c++17 -fobjc-arc search_test.mm -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa \
//        build/Release/libScintilla.a -framework Cocoa -framework QuartzCore -lc++ -o /tmp/search_test
#import <Cocoa/Cocoa.h>
#import <string.h>
#import "ScintillaView.h"
#import "Scintilla.h"

int main() {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];

        // 创建 ScintillaView
        ScintillaView *view = [[ScintillaView alloc] initWithFrame:NSMakeRect(0, 0, 400, 300)];
        [view setString:@"hello world\nprint(\"hi\")\nfoo bar"];

        long len = [view message:SCI_GETLENGTH];
        printf("文档长度: %ld\n", len);

        // 设置目标范围（position 参数走 wParam！）
        [view message:SCI_SETTARGETSTART wParam:0 lParam:0];
        [view message:SCI_SETTARGETEND wParam:len lParam:0];
        [view message:SCI_SETSEARCHFLAGS wParam:0 lParam:0];

        // 验证 target 设置是否生效
        long ts0 = [view message:SCI_GETTARGETSTART];
        long te0 = [view message:SCI_GETTARGETEND];
        long sf0 = [view message:SCI_GETSEARCHFLAGS];
        printf("设置后 target: [%ld, %ld), flags=%ld\n", ts0, te0, sf0);

        // 先测 hello（位于文首）
        const char *needle2 = "hello";
        long found2 = [view message:SCI_SEARCHINTARGET wParam:5 lParam:(sptr_t)needle2];
        printf("搜 hello: %ld\n", found2);

        // 再测 print（每次搜索前必须重置 target！SearchInTarget 会改写 target）
        [view message:SCI_SETTARGETSTART wParam:0 lParam:0];
        [view message:SCI_SETTARGETEND wParam:len lParam:0];
        const char *needle = "print";
        long nlen = (long)strlen(needle);
        long found = [view message:SCI_SEARCHINTARGET wParam:nlen lParam:(sptr_t)needle];
        printf("搜 print: %ld\n", found);

        long ts = [view message:SCI_GETTARGETSTART];
        long te = [view message:SCI_GETTARGETEND];
        printf("目标范围: [%ld, %ld)\n", ts, te);

        if (found >= 0) {
            printf("RESULT: HIT ✓ (找到 print @ %ld)\n", found);
            return 0;
        } else {
            printf("RESULT: MISS ✗\n");
            return 1;
        }
    }
}
