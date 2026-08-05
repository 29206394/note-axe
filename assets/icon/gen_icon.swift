// 生成 NppX 应用图标（macOS Big Sur 风格）
// 用法: swiftc -o /tmp/gen_icon gen_icon.swift -framework AppKit && /tmp/gen_icon <output_dir>
import AppKit

// ---- 绘制参数 ----
let size: CGFloat = 1024
let cornerRadius: CGFloat = 225   // Big Sur squircle 近似
let blueTop = NSColor(srgbRed: 0.13, green: 0.47, blue: 0.95, alpha: 1)   // 品牌蓝
let blueBottom = NSColor(srgbRed: 0.06, green: 0.27, blue: 0.75, alpha: 1)
let white = NSColor.white
let green = NSColor(srgbRed: 0.15, green: 0.75, blue: 0.35, alpha: 1)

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

// 2. 白色折叠文档（左上角折角）
let docW: CGFloat = 540, docH: CGFloat = 640
let docX: CGFloat = (size - docW) / 2, docY: CGFloat = (size - docH) / 2 - 30
let foldSize: CGFloat = 130

let docPath = CGMutablePath()
docPath.move(to: CGPoint(x: docX, y: docY))                          // 左下
docPath.addLine(to: CGPoint(x: docX, y: docY + docH))                // 左上
docPath.addLine(to: CGPoint(x: docX + docW - foldSize, y: docY + docH)) // 右上（折角前）
docPath.addLine(to: CGPoint(x: docX + docW, y: docY + docH - foldSize)) // 折角斜边
docPath.addLine(to: CGPoint(x: docX + docW, y: docY))                // 右下
docPath.closeSubpath()
ctx.setFillColor(white.cgColor)
ctx.addPath(docPath)
ctx.fillPath()

// 3. 折角阴影三角（区分折叠）
let foldPath = CGMutablePath()
foldPath.move(to: CGPoint(x: docX + docW - foldSize, y: docY + docH))
foldPath.addLine(to: CGPoint(x: docX + docW, y: docY + docH - foldSize))
foldPath.addLine(to: CGPoint(x: docX + docW - foldSize, y: docY + docH - foldSize))
foldPath.closeSubpath()
ctx.setFillColor(NSColor(srgbRed: 0.82, green: 0.87, blue: 0.95, alpha: 1).cgColor)
ctx.addPath(foldPath)
ctx.fillPath()

// 4. 文本行（代码感：三条灰条 + 一行绿色短条）
let lineX = docX + 70
let lineW1: CGFloat = 330, lineW2: CGFloat = 260, lineW3: CGFloat = 390, lineW4: CGFloat = 210
let lineH: CGFloat = 26
let lineGap: CGFloat = 34
var lineY = docY + docH - 170
let lineGray = NSColor(srgbRed: 0.75, green: 0.78, blue: 0.85, alpha: 1).cgColor

func drawLine(_ x: CGFloat, _ w: CGFloat, color: CGColor) {
    ctx.setFillColor(color)
    ctx.fill(CGRect(x: x, y: lineY, width: w, height: lineH))
}
drawLine(lineX, lineW1, color: lineGray)
lineY -= lineGap
drawLine(lineX, lineW2, color: lineGray)
lineY -= lineGap
drawLine(lineX, lineW3, color: lineGray)
lineY -= lineGap
// 绿色高亮行（代表激活代码）
drawLine(lineX, lineW4, color: green.cgColor)

// 5. 右下角 N++ 徽章（品牌标识，白描边区分背景）
let badgeSize: CGFloat = 240
let badgeX = size - badgeSize - 60
let badgeY: CGFloat = 60
let badgeRect = CGRect(x: badgeX, y: badgeY, width: badgeSize, height: badgeSize)
let badgePath = NSBezierPath(roundedRect: badgeRect, xRadius: 55, yRadius: 55)
// 白描边（6pt）
ctx.setStrokeColor(white.cgColor)
ctx.setLineWidth(10)
badgePath.stroke()
ctx.setFillColor(white.cgColor)
badgePath.addClip()
// 徽章内渐变蓝
ctx.drawLinearGradient(gradient,
                       start: CGPoint(x: badgeRect.midX, y: badgeRect.maxY),
                       end: CGPoint(x: badgeRect.midX, y: badgeRect.minY),
                       options: [])
let font = NSFont.boldSystemFont(ofSize: 100)
let badgeText = "N++" as NSString
let attrs: [NSAttributedString.Key: Any] = [
    .font: font,
    .foregroundColor: white,
]
let textSize = badgeText.size(withAttributes: attrs)
badgeText.draw(at: CGPoint(x: badgeRect.midX - textSize.width / 2,
                           y: badgeRect.midY - textSize.height / 2),
               withAttributes: attrs)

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
