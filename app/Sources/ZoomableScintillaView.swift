//
//  ZoomableScintillaView.swift
//  支持 Cmd+滚轮缩放的 ScintillaView 子类
//  默认 ScintillaView 的 SCROLL_WHEEL_MAGNIFICATION 宏未启用，Cmd+滚轮会丢失；
//  这里显式拦截：Cmd 按下 → 缩放回调；否则走正常滚动
//
import Cocoa

final class ZoomableScintillaView: ScintillaView {

    /// Cmd+滚轮向上 = 放大，向下 = 缩小
    var onZoom: ((_ direction: Int) -> Void)? // 1 放大 / -1 缩小

    override func scrollWheel(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            let delta = event.scrollingDeltaY
            if delta != 0 {
                onZoom?(delta > 0 ? 1 : -1)
            }
            return // 吞掉事件，不触发滚动
        }
        super.scrollWheel(with: event)
    }
}
