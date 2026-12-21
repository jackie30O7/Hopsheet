// 畫出 Hopsheet 的圖示（.iconset），build.sh 再用 iconutil 轉成 .icns。
// 全部用自己畫的圖形，不使用 SF Symbols（Apple 的授權不允許把 SF Symbols 用在 App 圖示上）。
// Draws the Hopsheet icon into an .iconset from plain shapes (no SF Symbols); build.sh runs iconutil.
//
//   swift Tools/make_icon.swift <output.iconset> [preview.png]
import AppKit

let purpleTop = NSColor(red: 0.56, green: 0.46, blue: 1.00, alpha: 1)
let purpleBottom = NSColor(red: 0.29, green: 0.19, blue: 0.76, alpha: 1)
let folderYellow = NSColor(red: 1.00, green: 0.79, blue: 0.29, alpha: 1)
let folderBack = NSColor(red: 0.96, green: 0.66, blue: 0.18, alpha: 1)

func withShadow(_ blur: CGFloat, _ alpha: CGFloat, _ dy: CGFloat = -10, _ body: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let s = NSShadow()
    s.shadowBlurRadius = blur
    s.shadowOffset = NSSize(width: 0, height: dy)
    s.shadowColor = NSColor.black.withAlphaComponent(alpha)
    s.set()
    body()
    NSGraphicsContext.restoreGraphicsState()
}

/// 資料夾：後片（帶標籤）+ 前片
func drawFolder(in r: NSRect) {
    let tabW = r.width * 0.40, tabH = r.height * 0.16, radius = r.width * 0.07
    let back = NSBezierPath()
    back.move(to: NSPoint(x: r.minX, y: r.minY + radius))
    back.line(to: NSPoint(x: r.minX, y: r.maxY - radius))
    back.appendArc(from: NSPoint(x: r.minX, y: r.maxY), to: NSPoint(x: r.minX + radius, y: r.maxY), radius: radius)
    back.line(to: NSPoint(x: r.minX + tabW - tabH * 0.6, y: r.maxY))
    back.line(to: NSPoint(x: r.minX + tabW, y: r.maxY - tabH))
    back.line(to: NSPoint(x: r.maxX - radius, y: r.maxY - tabH))
    back.appendArc(from: NSPoint(x: r.maxX, y: r.maxY - tabH), to: NSPoint(x: r.maxX, y: r.maxY - tabH - radius), radius: radius)
    back.line(to: NSPoint(x: r.maxX, y: r.minY + radius))
    back.appendArc(from: NSPoint(x: r.maxX, y: r.minY), to: NSPoint(x: r.maxX - radius, y: r.minY), radius: radius)
    back.line(to: NSPoint(x: r.minX + radius, y: r.minY))
    back.appendArc(from: NSPoint(x: r.minX, y: r.minY), to: NSPoint(x: r.minX, y: r.minY + radius), radius: radius)
    back.close()
    folderBack.setFill()
    back.fill()
    let front = NSBezierPath(roundedRect: NSRect(x: r.minX, y: r.minY, width: r.width, height: r.height - tabH * 1.6),
                             xRadius: radius, yRadius: radius)
    folderYellow.setFill()
    front.fill()
}

/// 1024×1024 座標系裡的完整圖示
func drawIcon() {
    let base = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    withShadow(28, 0.28) { purpleBottom.setFill(); base.fill() }
    NSGradient(starting: purpleTop, ending: purpleBottom)!.draw(in: base, angle: -90)

    // 存檔面板：從上方垂下的白色面板，三條灰線代表欄位，右下角一個藍紫色按鈕
    let sheet = NSBezierPath(roundedRect: NSRect(x: 214, y: 456, width: 596, height: 368), xRadius: 44, yRadius: 44)
    withShadow(22, 0.30) { NSColor.white.setFill(); sheet.fill() }
    NSColor(white: 0.86, alpha: 1).setFill()
    for (i, w) in [330.0, 250.0, 290.0].enumerated() {
        NSBezierPath(roundedRect: NSRect(x: 276, y: 720 - CGFloat(i) * 72, width: w, height: 38), xRadius: 19, yRadius: 19).fill()
    }
    purpleBottom.setFill()
    NSBezierPath(roundedRect: NSRect(x: 600, y: 500, width: 160, height: 60), xRadius: 30, yRadius: 30).fill()

    // 資料夾
    withShadow(18, 0.30) { drawFolder(in: NSRect(x: 256, y: 168, width: 340, height: 250)) }

    // 從按鈕「跳」進資料夾的弧形箭頭
    let start = NSPoint(x: 700, y: 470), c1 = NSPoint(x: 790, y: 330), c2 = NSPoint(x: 690, y: 230), end = NSPoint(x: 560, y: 268)
    let hop = NSBezierPath()
    hop.move(to: start)
    hop.curve(to: end, controlPoint1: c1, controlPoint2: c2)
    hop.lineWidth = 34
    hop.lineCapStyle = .round
    withShadow(10, 0.25, -4) { NSColor.white.setStroke(); hop.stroke() }
    // 箭頭方向沿著曲線最後一段
    let angle = atan2(end.y - c2.y, end.x - c2.x)
    let size: CGFloat = 92, spread: CGFloat = 0.55
    let tip = NSPoint(x: end.x + cos(angle) * 34, y: end.y + sin(angle) * 34)
    let head = NSBezierPath()
    head.move(to: tip)
    head.line(to: NSPoint(x: tip.x - size * cos(angle - spread), y: tip.y - size * sin(angle - spread)))
    head.line(to: NSPoint(x: tip.x - size * cos(angle + spread), y: tip.y - size * sin(angle + spread)))
    head.close()
    head.lineJoinStyle = .round
    head.lineWidth = 10
    NSColor.white.setFill(); NSColor.white.setStroke()
    head.fill(); head.stroke()
}

func png(pixels: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = CGFloat(pixels) / 1024
    let t = NSAffineTransform(); t.scale(by: scale); t.concat()
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
    try png(pixels: points * scale).write(to: URL(fileURLWithPath: "\(out)/\(name)"))
}
if CommandLine.arguments.count > 2 {
    try png(pixels: 1024).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
}
