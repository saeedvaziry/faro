import AppKit

let directory = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: image)!
        NSGraphicsContext.current = context
        let factor = CGFloat(pixels) / 1024
        context.cgContext.scaleBy(x: factor, y: factor)
        let base = NSBezierPath(roundedRect: NSRect(x: 86, y: 86, width: 852, height: 852), xRadius: 192, yRadius: 192)
        NSGradient(starting: NSColor(white: 0.87, alpha: 1), ending: .white)!.draw(in: base, angle: 90)
        for (radius, end, color) in [(294.0, -192.0, NSColor.systemBlue), (159.0, -120.0, NSColor.systemTeal)] {
            let ring = NSBezierPath()
            ring.appendArc(withCenter: CGPoint(x: 512, y: 512), radius: radius, startAngle: 90, endAngle: end, clockwise: true)
            ring.lineWidth = 94
            ring.lineCapStyle = .round
            color.setStroke()
            ring.stroke()
        }
        NSGraphicsContext.current = nil
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try image.representation(using: .png, properties: [:])!.write(to: directory.appending(path: name))
    }
}
