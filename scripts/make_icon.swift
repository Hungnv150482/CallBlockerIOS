// Vẽ ảnh đại diện 1024x1024 cho app (chạy trên macOS khi build).
// Cách dùng: swift scripts/make_icon.swift <đường-dẫn-AppIcon.png>
import AppKit

let size: CGFloat = 1024
let output = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "CallBlockerIOS/Assets.xcassets/AppIcon.appiconset/AppIcon.png"

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { fatalError("Không tạo được ảnh") }

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let canvas = NSRect(x: 0, y: 0, width: size, height: size)

// 1. Nền xanh đậm chuyển màu
NSGradient(
    starting: NSColor(srgbRed: 0.16, green: 0.45, blue: 0.96, alpha: 1),
    ending: NSColor(srgbRed: 0.06, green: 0.14, blue: 0.45, alpha: 1)
)!.draw(in: canvas, angle: -90)

// 2. Ống nghe điện thoại màu trắng (SF Symbol)
let config = NSImage.SymbolConfiguration(pointSize: 430, weight: .semibold)
    .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
if let phone = NSImage(systemSymbolName: "phone.fill", accessibilityDescription: nil)?
    .withSymbolConfiguration(config) {
    let s = phone.size
    phone.draw(in: NSRect(x: (size - s.width) / 2, y: (size - s.height) / 2,
                          width: s.width, height: s.height))
} else {
    print("Cảnh báo: không có SF Symbol phone.fill")
}

// 3. Biển cấm màu đỏ: vòng tròn + gạch chéo
let red = NSColor(srgbRed: 0.96, green: 0.22, blue: 0.24, alpha: 1)
red.setStroke()
let inset: CGFloat = 140
let ring = NSBezierPath(ovalIn: canvas.insetBy(dx: inset, dy: inset))
ring.lineWidth = 78
ring.stroke()

let c = size / 2
let r = c - inset - 20
let d = r * cos(.pi / 4)
let slash = NSBezierPath()
slash.move(to: NSPoint(x: c - d, y: c + d))      // trên-trái
slash.line(to: NSPoint(x: c + d, y: c - d))      // dưới-phải
slash.lineWidth = 78
slash.lineCapStyle = .butt
slash.stroke()

NSGraphicsContext.restoreGraphicsState()

let url = URL(fileURLWithPath: output)
try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                        withIntermediateDirectories: true)
try rep.representation(using: .png, properties: [:])!.write(to: url)
print("Đã tạo \(output)")
