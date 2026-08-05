// 生成 NppX 应用图标 v2（斧头主题，macOS Big Sur 风格）
// 用法: swiftc -o /tmp/gen_icon gen_icon.swift -framework AppKit && /tmp/gen_icon <output_dir>
import AppKit

// ---- 绘制参数 ----
let size: CGFloat = 1024
let cornerRadius: CGFloat = 225   // Big Sur squircle 近似
let blueTop = NSColor(srgbRed: 0.10, green: 0.38, blue: 0.88, alpha: 1)    // 品牌蓝
let blueBottom = NSColor(srgbRed: 0.04, green: 0.20, blue: 0.62, alpha: 1)
let steelTop = NSColor(srgbRed: 0.97, green: 0.98, blue: 1.0, alpha: 1)    // 钢刃亮
let steelBottom = NSColor(srgbRed: 0.72, green: 0.78, blue: 0.88, alpha: 1) // 钢刃暗
let woodTop = NSColor(srgbRed: 0.62, green: 0.40, blue: 0.20, alpha: 1)    // 木柄亮
let woodBottom = NSColor(srgbRed: 0.40, green: 0.24, blue: 0.10, alpha: 1) // 木柄暗

let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

guard let ctx = NSGraphicsContext.current?.cgContext else {
    print("no context"); exit(1)
}

// 1. 圆角方块背景（垂直渐变）
let bgRect = CGRect(x: 0, y: 0, width: size, height: size)
let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: cornerRadius, yRadius: cornerRadius)
bgPath.addClip()
let colors = [blueTop.cgColor, blueBottom.cgColor] as CFArray
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
ctx.drawLinearGradient(gradient,
                       start: CGPoint(x: size/2, y: size),
                       end: CGPoint(x: size/2, y: 0),
                       options: [])

// ---- 斧头组件（旋转 225° = 180°竖直 + 45°斜放 → 刃朝左上）----
ctx.saveGState()
// 绕中心 (512,512) 旋转 225°（AppKit lockFocus 坐标系 y 向下，正角度顺时针）
ctx.translateBy(x: size / 2, y: size / 2)
ctx.rotate(by: CGFloat.pi * 1.25)
ctx.translateBy(x: -size / 2, y: -size / 2)

// 2. 斧柄（圆角矩形，从刃底向下延伸，缩短）
let handleRect = CGRect(x: 458, y: 560, width: 76, height: 300)
let handlePath = NSBezierPath(roundedRect: handleRect, xRadius: 38, yRadius: 38)
ctx.saveGState()
// 木柄渐变（沿柄方向）
let woodGradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                              colors: [woodTop.cgColor, woodBottom.cgColor] as CFArray,
                              locations: [0, 1])!
handlePath.addClip()
ctx.drawLinearGradient(woodGradient,
                       start: CGPoint(x: handleRect.midX, y: handleRect.maxY),
                       end: CGPoint(x: handleRect.midX, y: handleRect.minY),
                       options: [])
ctx.restoreGState()
// 柄描边（深色轮廓）
ctx.setStrokeColor(NSColor(srgbRed: 0.25, green: 0.15, blue: 0.06, alpha: 1).cgColor)
ctx.setLineWidth(6)
handlePath.stroke()

// 3. 柄尾（握把膨大，缩短版）
let tailRect = CGRect(x: 436, y: 800, width: 120, height: 84)
let tailPath = NSBezierPath(roundedRect: tailRect, xRadius: 42, yRadius: 42)
ctx.setFillColor(woodBottom.cgColor)
tailPath.fill()
ctx.setStrokeColor(NSColor(srgbRed: 0.25, green: 0.15, blue: 0.06, alpha: 1).cgColor)
ctx.setLineWidth(6)
tailPath.stroke()

// 4. 斧刃（背直线 + 顶部 + 刃口凸弧 + 底部）——放大
let bladePath = CGMutablePath()
bladePath.move(to: CGPoint(x: 408, y: 220))       // 背顶部
bladePath.addLine(to: CGPoint(x: 700, y: 258))    // 刃口顶
// 刃口凸弧（向右凸出）
bladePath.addQuadCurve(to: CGPoint(x: 668, y: 570),
                       control: CGPoint(x: 790, y: 395))
bladePath.addLine(to: CGPoint(x: 440, y: 570))    // 底
bladePath.addLine(to: CGPoint(x: 408, y: 220))    // 闭合（背线略斜）
bladePath.closeSubpath()

ctx.saveGState()
ctx.addPath(bladePath)
ctx.clip()
// 钢刃渐变（沿刃高方向）
let steelGradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [steelTop.cgColor, steelBottom.cgColor] as CFArray,
                               locations: [0, 1])!
ctx.drawLinearGradient(steelGradient,
                       start: CGPoint(x: 550, y: 570),
                       end: CGPoint(x: 550, y: 220),
                       options: [])
ctx.restoreGState()
// 刃口轮廓
ctx.setStrokeColor(NSColor(srgbRed: 0.35, green: 0.42, blue: 0.55, alpha: 1).cgColor)
ctx.setLineWidth(5)
ctx.addPath(bladePath)
ctx.strokePath()

// 5. 磨刃线（刃口内侧高光弧）
let edgePath = CGMutablePath()
edgePath.move(to: CGPoint(x: 692, y: 275))
edgePath.addQuadCurve(to: CGPoint(x: 664, y: 555),
                      control: CGPoint(x: 762, y: 395))
ctx.setStrokeColor(NSColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.9).cgColor)
ctx.setLineWidth(9)
ctx.setLineCap(.round)
ctx.addPath(edgePath)
ctx.strokePath()

ctx.restoreGState() // 斧头旋转块结束

image.unlockFocus()

// 输出 PNG
let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
let pngURL = URL(fileURLWithPath: "\(outDir)/icon_1024.png")
guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    print("png fail"); exit(1)
}
try! png.write(to: pngURL)
print("written: \(pngURL.path)")
