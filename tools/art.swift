// Draws the icon and launch images: swift tools/art.swift Resources
import AppKit
let out = CommandLine.arguments[1]
func image(_ name: String, _ w: Int, _ h: Int, clear: Bool = false, _ draw: (CGContext) -> Void) {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: (clear ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast).rawValue)!
    draw(c)
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}
// Five bars that shrink into a triangle.
func mark(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ color: CGColor) {
    c.setFillColor(color)
    for i in 0..<5 {
        let len = h * (1 - CGFloat(i) * 0.2)
        c.fill(CGRect(x: x + CGFloat(i) * h * 0.207, y: y + (h - len) / 2, width: h / 7, height: len))
    }
}
func col(_ v: Int) -> CGColor { CGColor(red: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1) }
func gradient(_ c: CGContext, _ r: CGRect, _ colors: [CGColor]) {
    let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: colors as CFArray, locations: nil)!
    c.saveGState(); c.clip(to: r)
    c.drawLinearGradient(g, start: CGPoint(x: 0, y: r.maxY), end: CGPoint(x: 0, y: r.minY), options: [])
    c.restoreGState()
}
// A red glass key with the mark pressed into it.
func icon(_ c: CGContext, _ f: CGFloat) {
        let all = CGRect(x: 0, y: 0, width: f, height: f)
    gradient(c, all, [col(0xF0675C), col(0xD3271B), col(0x8E1008)])
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -f / 48), blur: f / 60, color: CGColor(red: 1, green: 0.62, blue: 0.57, alpha: 0.9))
        mark(c, f * 0.235, f * 0.22, f * 0.56, col(0x2A0503))
        c.restoreGState()
        // The gloss: a light arc over the upper half.
        c.saveGState()
        c.addEllipse(in: CGRect(x: -f * 0.35, y: f * 0.5, width: f * 1.7, height: f * 1.1)); c.clip()
        gradient(c, CGRect(x: 0, y: f * 0.5, width: f, height: f * 0.5), [CGColor(red: 1, green: 1, blue: 1, alpha: 0.6), CGColor(red: 1, green: 1, blue: 1, alpha: 0.12)])
        c.restoreGState()
}
try! FileManager.default.createDirectory(atPath: out + "/deb", withIntermediateDirectories: true)
for s in [72, 144] {
    image("Icon-\(s)", s, s) { icon($0, CGFloat(s)) }
    // iOS 5 cuts the corners of installed .ipa apps only. Apps in /Applications, where the .deb puts this one,
    // bring finished icons: 74x76 with round corners and a shadow, like those of the system.
    let k = CGFloat(s / 72), f = CGFloat(s)
    image("deb/Icon-\(s)", 74 * s / 72, 76 * s / 72, clear: true) { c in
        let r = CGRect(x: k, y: 3 * k, width: f, height: f)
        let shape = CGPath(roundedRect: r, cornerWidth: 13.5 * k, cornerHeight: 13.5 * k, transform: nil)
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -k), blur: 1.8 * k, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.55))
        c.addPath(shape); c.setFillColor(col(0x8E1008)); c.fillPath()
        c.restoreGState()
        c.addPath(shape); c.clip()
        c.translateBy(x: k, y: 3 * k)
        icon(c, f)
    }
}
// The splash: the icon and the name on the app's fabric. Without the status bar, which stays visible.
func text(_ c: CGContext, _ s: String, _ size: CGFloat, _ x: CGFloat, _ y: CGFloat, _ color: CGColor) {
    let a = [NSAttributedString.Key.font: NSFont(name: "HelveticaNeue-Bold", size: size)!, NSAttributedString.Key(kCTForegroundColorAttributeName as String): color] as [NSAttributedString.Key: Any]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: a))
    c.textPosition = CGPoint(x: x - CTLineGetTypographicBounds(line, nil, nil, nil) / 2, y: y)
    CTLineDraw(line, c)
}
for (n, w, h) in [("Default-Portrait~ipad", 768, 1004), ("Default-Landscape~ipad", 1024, 748)] {
    image(n, w, h) { c in
        let W = CGFloat(w), H = CGFloat(h), all = CGRect(x: 0, y: 0, width: W, height: H)
        c.setFillColor(col(0x4A5361)); c.fill(all)
        // The same threads as in FTSkin, repeated every 64 points.
        var seed: UInt32 = 7
        func rnd() -> CGFloat { seed = seed &* 1103515245 &+ 12345; return CGFloat((seed >> 16) & 1023) / 1023 }
        for i in 0..<64 {
            c.setFillColor(CGColor(gray: i % 2 == 1 ? 1 : 0, alpha: 0.03 + rnd() * 0.06))
            for x in stride(from: i, to: w, by: 64) { c.fill(CGRect(x: x, y: 0, width: 1, height: h)) }
            c.setFillColor(CGColor(gray: i % 2 == 1 ? 0 : 1, alpha: 0.03 + rnd() * 0.06))
            for y in stride(from: i, to: h, by: 64) { c.fill(CGRect(x: 0, y: h - 1 - y, width: w, height: 1)) }
        }
        // Lamp light from the middle.
        let g = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: [CGColor(red: 1, green: 1, blue: 1, alpha: 0.16), CGColor(red: 0, green: 0, blue: 0, alpha: 0.45)] as CFArray, locations: nil)!
        let middle = CGPoint(x: W / 2, y: H / 2 + 40)
        c.drawRadialGradient(g, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: max(W, H) * 0.62, options: .drawsAfterEndLocation)
        // Fewer shades: the threads hide the steps, and the file shrinks, so the A4 unpacks it sooner.
        let bytes = c.data!.assumingMemoryBound(to: UInt8.self)
        for i in 0..<(c.bytesPerRow * h) where i % 4 != 3 { bytes[i] = UInt8(min(255, (Int(bytes[i]) + 4) / 8 * 8)) }
        let side: CGFloat = 176, r = CGRect(x: (W - side) / 2, y: H / 2 - 30, width: side, height: side)
        let shape = CGPath(roundedRect: r, cornerWidth: side * 0.1875, cornerHeight: side * 0.1875, transform: nil)
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -5), blur: 14, color: CGColor(gray: 0, alpha: 0.75))
        c.addPath(shape); c.setFillColor(col(0x8E1008)); c.fillPath()
        c.restoreGState()
        c.saveGState()
        c.addPath(shape); c.clip()
        c.translateBy(x: r.minX, y: r.minY)
        icon(c, side)
        c.restoreGState()
        text(c, "FiveTube", 46, W / 2, H / 2 - 101, CGColor(gray: 0, alpha: 0.75))
        text(c, "FiveTube", 46, W / 2, H / 2 - 102, col(0xF1F4F7))
    }
}
