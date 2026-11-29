import AppKit
let out = CommandLine.arguments[1]
for s in [16, 32, 128, 256, 512] { for k in [1, 2] {
    let n = s * k, f = CGFloat(n)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let r = NSRect(x: f*0.1, y: f*0.1, width: f*0.8, height: f*0.8)
    NSGradient(starting: NSColor(srgbRed: 0.30, green: 0.45, blue: 1, alpha: 1), ending: NSColor(srgbRed: 0.10, green: 0.16, blue: 0.55, alpha: 1))!
        .draw(in: NSBezierPath(roundedRect: r, xRadius: f*0.18, yRadius: f*0.18), angle: -90)
    NSColor.white.setStroke()
    let a = f*0.27, b = f*0.73, l = f*0.13
    let p = NSBezierPath(); p.lineWidth = f*0.045; p.lineCapStyle = .round; p.lineJoinStyle = .round
    for (x, y, dx, dy) in [(a,a,l,l),(b,a,-l,l),(a,b,l,-l),(b,b,-l,-l)] {
        p.move(to: NSPoint(x: x+dx, y: y)); p.line(to: NSPoint(x: x, y: y)); p.line(to: NSPoint(x: x, y: y+dy))
    }
    p.stroke()
    NSColor(srgbRed: 1, green: 0.27, blue: 0.27, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: f*0.39, y: f*0.39, width: f*0.22, height: f*0.22)).fill()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/icon_\(s)x\(s)\(k == 2 ? "@2x" : "").png"))
} }
