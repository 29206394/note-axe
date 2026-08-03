// NppX 宏录制内核验证 — 验证 Scintilla StartRecord/MacroRecord 链路
// 编译: clang++ -std=c++17 -fobjc-arc macro_test.mm -Iscintilla/include -Iscintilla/src -Iscintilla/cocoa \
//        build/Release/libScintilla.a -framework Cocoa -framework QuartzCore -lc++ -o /tmp/macro_test
#import <Cocoa/Cocoa.h>
#import <string.h>
#import "ScintillaView.h"
#import "Scintilla.h"

// 宏录制回调
static int g_macroCount = 0;
static int g_lastMessage = 0;

@interface MacroRecorder : NSObject <ScintillaNotificationProtocol>
@end
@implementation MacroRecorder
- (void) notification: (SCNotification *) notification {
    if (notification->nmhdr.code == SCN_MACRORECORD) {
        g_macroCount++;
        g_lastMessage = (int)notification->message;
        printf("  [MacroRecord] msg=%d wParam=%lu lParam=%ld\n",
               (int)notification->message, (unsigned long)notification->wParam, (long)notification->lParam);
    }
}
@end

int main() {
    @autoreleasepool {
        NSApplication *app = [NSApplication sharedApplication];
        ScintillaView *view = [[ScintillaView alloc] initWithFrame:NSMakeRect(0, 0, 400, 300)];
        MacroRecorder *recorder = [[MacroRecorder alloc] init];
        view.delegate = recorder;

        [view setString:@"hello world\n"];

        printf("== 开始录制 ==\n");
        [view message:SCI_STARTRECORD];

        // 模拟编辑操作：插入文本
        const char *text = "INSERTED";
        [view message:SCI_INSERTTEXT wParam:5 lParam:(sptr_t)text];
        // 光标移动
        [view message:SCI_GOTOLINE wParam:0 lParam:0];
        // 再次插入
        [view message:SCI_INSERTTEXT wParam:7 lParam:(sptr_t)"SECOND!"];

        printf("== 停止录制 ==\n");
        [view message:SCI_STOPRECORD];

        printf("录到宏命令数: %d (期望 > 0)\n", g_macroCount);
        if (g_macroCount > 0) {
            printf("RESULT: MACRO-RECORD ✓\n");
            return 0;
        } else {
            printf("RESULT: MACRO-RECORD ✗\n");
            return 1;
        }
    }
}
