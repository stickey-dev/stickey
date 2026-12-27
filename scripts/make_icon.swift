// Draws the SticKey app icon: a black key, pressed down, with a yellow sound wave and a small
// "on" light, on a sticky-note yellow tile. Same geometry as brand/stickey-icon.svg (100-unit grid).
// Usage: swift scripts/make_icon.swift <out.iconset>   then: iconutil -c icns <out.iconset>
import AppKit

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
let space = CGColorSpace(name: CGColorSpace.sRGB)!
func gradient(_ a: UInt32, _ b: UInt32) -> CGGradient {
    CGGradient(colorsSpace: space, colors: [rgb(a), rgb(b)] as CFArray, locations: [0, 1])!
}
func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
    CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
}

func draw(_ px: Int) -> CGImage {
    let ctx = CGContext(data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let s = CGFloat(px) / 100
    // Work in SVG-style coordinates: 100 units, y pointing down.
    ctx.translateBy(x: 0, y: CGFloat(px)); ctx.scaleBy(x: s, y: -s)
    // macOS icon grid: the tile fills 80% of the canvas (10-unit margin). The art is drawn on a 90-unit tile at 5.
    let k: CGFloat = 80 / 90
    ctx.translateBy(x: 10, y: 10); ctx.scaleBy(x: k, y: k); ctx.translateBy(x: -5, y: -5)
    let u = s * k  // device pixels per art unit, for shadows (which ignore the transform)

    func fill(_ path: CGPath, _ g: CGGradient, top: CGFloat, bottom: CGFloat) {
        ctx.saveGState(); ctx.addPath(path); ctx.clip()
        ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: top), end: CGPoint(x: 0, y: bottom), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        ctx.restoreGState()
    }

    // Tile, with the standard soft drop shadow
    let tile = rr(5, 5, 90, 90, 21)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -1.6 * u), blur: 4 * u, color: rgb(0x000000, 0.28))
    ctx.addPath(tile); ctx.setFillColor(rgb(0xFFC83D)); ctx.fillPath()
    ctx.restoreGState()
    fill(tile, gradient(0xFFE173, 0xFFB81F), top: 5, bottom: 95)

    // Key side wall (only 3 units deep: it's pressed), casting a soft warm shadow on the tile
    let side = rr(18, 21, 64, 62, 14)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -3 * u), blur: 7 * u, color: rgb(0x8A5A00, 0.5))
    ctx.addPath(side); ctx.setFillColor(rgb(0x121317)); ctx.fillPath()
    ctx.restoreGState()
    fill(side, gradient(0x1A1B20, 0x0D0E11), top: 21, bottom: 83)

    // Key top face
    fill(rr(18, 18, 64, 62, 14), gradient(0x3B3E47, 0x26282E), top: 18, bottom: 80)
    ctx.addPath(rr(21, 20.5, 58, 56, 12)); ctx.setStrokeColor(rgb(0xFFFFFF, 0.07)); ctx.setLineWidth(1); ctx.strokePath()
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: 30, y: 19.6)); ctx.addLine(to: CGPoint(x: 70, y: 19.6))
    ctx.setStrokeColor(rgb(0xFFFFFF, 0.22)); ctx.setLineWidth(1.4); ctx.strokePath()

    // Sound wave: seven rounded bars with a yellow gradient
    let wave = CGMutablePath()
    let (cx, cy, sc): (CGFloat, CGFloat, CGFloat) = (50, 51, 0.82)
    let w = 6 * sc
    for (dx, h) in [(-24, 0), (-16, 6), (-8, 14), (0, 20), (8, 11), (16, 16), (24, 4)] as [(CGFloat, CGFloat)] {
        wave.addPath(rr(cx + dx * sc - w / 2, cy - h * sc - w / 2, w, 2 * h * sc + w, w / 2 - 0.001))
    }
    fill(wave, gradient(0xFFE173, 0xFFB81F), top: cy - 20 * sc, bottom: cy + 20 * sc)

    // The "on" light, like a Caps Lock light: the key is latched
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 3 * u, color: rgb(0xFFD23F, 0.8))
    ctx.addPath(rr(43, 27, 14, 3, 1.5)); ctx.setFillColor(rgb(0xFFD23F)); ctx.fillPath()
    ctx.restoreGState()

    return ctx.makeImage()!
}

let out = CommandLine.arguments[1]
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (name, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),
                   ("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    let rep = NSBitmapImageRep(cgImage: draw(px))
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}
