// 用 SF Symbols 畫出工具列小 App 的圖示（.iconset），build.sh 再用 iconutil 轉成 .icns
// Draws the toolbar helper's icon from an SF Symbol into an .iconset; build.sh turns it into .icns
import AppKit

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (points, scale) in [(16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2)] {
    let pixels = points * scale
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let size = CGFloat(pixels)
    let config = NSImage.SymbolConfiguration(pointSize: size * 0.7, weight: .regular)
        .applying(.init(hierarchicalColor: NSColor(red: 0.20, green: 0.52, blue: 0.96, alpha: 1)))
    if let symbol = NSImage(systemSymbolName: "folder.badge.gearshape", accessibilityDescription: nil)?
        .withSymbolConfiguration(config) {
        let s = symbol.size
        let factor = min(size * 0.9 / s.width, size * 0.9 / s.height)
        let w = s.width * factor, h = s.height * factor
        symbol.draw(in: NSRect(x: (size - w) / 2, y: (size - h) / 2, width: w, height: h))
    }
    NSGraphicsContext.restoreGraphicsState()
    let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name)"))
}
