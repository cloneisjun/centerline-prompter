import AppKit

let destination = CommandLine.arguments[1]
let image = NSImage(size: NSSize(width: 1024, height: 1024))
image.lockFocus()
NSColor(calibratedRed: 0.94, green: 0.92, blue: 0.86, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: 66, y: 66, width: 892, height: 892), xRadius: 200, yRadius: 200).fill()
NSColor(calibratedRed: 0.12, green: 0.16, blue: 0.16, alpha: 1).setFill()
NSBezierPath(roundedRect: NSRect(x: 174, y: 220, width: 676, height: 584), xRadius: 110, yRadius: 110).fill()
for (y, width, alpha) in [(650.0, 330.0, 0.32), (500.0, 470.0, 1.0), (350.0, 330.0, 0.32)] {
    NSColor(calibratedWhite: 1, alpha: alpha).setFill()
    NSBezierPath(roundedRect: NSRect(x: (1024 - width) / 2, y: y, width: width, height: 44), xRadius: 22, yRadius: 22).fill()
}
NSColor(calibratedRed: 0.83, green: 0.39, blue: 0.23, alpha: 1).setFill()
NSBezierPath(ovalIn: NSRect(x: 480, y: 846, width: 64, height: 64)).fill()
image.unlockFocus()
let folder = URL(fileURLWithPath: destination).deletingLastPathComponent().appendingPathComponent("AppIcon.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["-c", "icns", folder.path, "-o", destination]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else { exit(process.terminationStatus) }
try FileManager.default.removeItem(at: folder)
