// Draws the 1024px app icon from the same mandala as frontend/public/favicon.svg.
//   swift ios/scripts/make-icon.swift ios/VedicPanchanga/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import AppKit

let size = 1024.0
let k = size / 64.0  // the SVG's viewBox is 64 x 64
let space = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ hex: UInt32, _ alpha: Double = 1) -> CGColor {
    CGColor(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255, alpha: alpha)
}

ctx.setFillColor(rgb(0xFFF8F1))
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

func ring(_ r: Double, _ color: CGColor, _ width: Double) {
    ctx.setStrokeColor(color)
    ctx.setLineWidth(width * k)
    ctx.strokeEllipse(in: CGRect(x: (32 - r) * k, y: (32 - r) * k, width: 2 * r * k, height: 2 * r * k))
}
ring(26, rgb(0xCC5200, 0.35), 1.6)
ring(19, rgb(0xCC5200, 0.85), 1.8)
ring(11, rgb(0x1A0F00, 0.55), 1.4)

ctx.setStrokeColor(rgb(0x1A0F00, 0.5))
ctx.setLineWidth(1.0 * k)
let lines: [(Double, Double, Double, Double)] = [
    (32, 6, 32, 14), (32, 50, 32, 58), (6, 32, 14, 32), (50, 32, 58, 32),
    (13.6, 13.6, 19.5, 19.5), (44.5, 44.5, 50.4, 50.4), (13.6, 50.4, 19.5, 44.5), (44.5, 19.5, 50.4, 13.6),
]
for l in lines {
    ctx.move(to: CGPoint(x: l.0 * k, y: l.1 * k))
    ctx.addLine(to: CGPoint(x: l.2 * k, y: l.3 * k))
}
ctx.strokePath()

ctx.setFillColor(rgb(0xCC5200))
ctx.fillEllipse(in: CGRect(x: (32 - 3.2) * k, y: (32 - 3.2) * k, width: 6.4 * k, height: 6.4 * k))

let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
