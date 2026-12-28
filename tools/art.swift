// Draws the icon and launch images: swift tools/art.swift Resources
import AppKit
let out = CommandLine.arguments[1]
func image(_ name: String, _ w: Int, _ h: Int, _ draw: (CGContext) -> Void) {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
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
for (n, s) in [("Icon-72", 72), ("Icon-144", 144)] {
    image(n, s, s) { c in
        let f = CGFloat(s), all = CGRect(x: 0, y: 0, width: f, height: f)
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
}
// Launch images show the empty first screen without the status bar, as the iPad guidelines ask.
for (n, w, h) in [("Default-Portrait~ipad", 768, 1004), ("Default-Landscape~ipad", 1024, 748)] {
    image(n, w, h) { c in
        let W = CGFloat(w), H = CGFloat(h)
        c.setFillColor(col(0x4A5361)); c.fill(CGRect(x: 0, y: 0, width: W, height: H))
        gradient(c, CGRect(x: 0, y: H - 44, width: W, height: 44), [col(0xE4E7EB), col(0xB9BEC6), col(0x9299A4)])
        c.setFillColor(col(0x0C0E11)); c.fill(CGRect(x: 0, y: 0, width: W, height: 49))
        gradient(c, CGRect(x: 0, y: 25, width: W, height: 24), [col(0x565C66), col(0x272B31)])
    }
}
