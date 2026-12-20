// Draws the My Top Feed app icon. Run: swift Design/make-icon.swift <output-dir>
// Produces icon-ios-1024.png (full-bleed, opaque) and icon-mac-1024.png (rounded shape with margin + shadow).
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

/// Draws the artwork into a square of side `s` at the context origin.
func drawArtwork(_ c: CGContext, _ s: CGFloat) {
    // Background: deep blue to bright sky blue, top-left to bottom-right.
    let bg = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                        colors: [color(0x1E3A8A), color(0x2563EB), color(0x0EA5E9)] as CFArray,
                        locations: [0, 0.55, 1])!
    c.drawLinearGradient(bg, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])

    // Soft light glow behind the page.
    let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                          colors: [color(0xFFFFFF, 0.22), color(0xFFFFFF, 0)] as CFArray, locations: [0, 1])!
    c.drawRadialGradient(glow, startCenter: CGPoint(x: s * 0.45, y: s * 0.58), startRadius: 0,
                         endCenter: CGPoint(x: s * 0.45, y: s * 0.58), endRadius: s * 0.55, options: [])

    // The newspaper page.
    let page = CGRect(x: s * 0.20, y: s * 0.17, width: s * 0.54, height: s * 0.64)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -s * 0.02), blur: s * 0.05, color: color(0x0B1E3F, 0.45))
    c.addPath(CGPath(roundedRect: page, cornerWidth: s * 0.06, cornerHeight: s * 0.06, transform: nil))
    c.setFillColor(color(0xFFFFFF))
    c.fillPath()
    c.restoreGState()

    // Headline bar and text lines.
    let inset = s * 0.065
    let left = page.minX + inset
    let width = page.width - inset * 2
    func bar(_ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ col: CGColor) {
        c.addPath(CGPath(roundedRect: CGRect(x: left, y: y, width: w, height: h),
                         cornerWidth: h / 2, cornerHeight: h / 2, transform: nil))
        c.setFillColor(col)
        c.fillPath()
    }
    bar(page.maxY - inset - s * 0.075, width, s * 0.075, color(0x1E3A8A))
    let lineH = s * 0.034
    var y = page.maxY - inset - s * 0.075 - s * 0.075
    for w in [1.0, 0.86, 0.94, 0.62] {
        bar(y, width * w, lineH, color(0xCBD5E1))
        y -= lineH + s * 0.04
    }

    // Rising market line, overlapping the page's lower right.
    let pts = [CGPoint(x: s * 0.34, y: s * 0.24), CGPoint(x: s * 0.50, y: s * 0.37),
               CGPoint(x: s * 0.60, y: s * 0.30), CGPoint(x: s * 0.80, y: s * 0.52)]
    let path = CGMutablePath()
    path.addLines(between: pts)
    c.saveGState()
    c.setLineCap(.round)
    c.setLineJoin(.round)
    c.setShadow(offset: CGSize(width: 0, height: -s * 0.01), blur: s * 0.025, color: color(0x064E3B, 0.45))
    c.setStrokeColor(color(0xFFFFFF))           // white outline so it reads on the page and the sky
    c.setLineWidth(s * 0.085)
    c.addPath(path); c.strokePath()
    c.restoreGState()
    c.setLineCap(.round); c.setLineJoin(.round)
    c.setStrokeColor(color(0x16A34A))
    c.setLineWidth(s * 0.052)
    c.addPath(path); c.strokePath()
    // Arrowhead.
    let tip = CGPoint(x: s * 0.84, y: s * 0.57)
    let head = CGMutablePath()
    head.move(to: tip)
    head.addLine(to: CGPoint(x: tip.x - s * 0.125, y: tip.y - s * 0.02))
    head.addLine(to: CGPoint(x: tip.x - s * 0.02, y: tip.y - s * 0.125))
    head.closeSubpath()
    c.addPath(head); c.setFillColor(color(0x16A34A)); c.fillPath()

    // Alert dot, top right of the page.
    let r = s * 0.075
    let dot = CGRect(x: page.maxX - r * 0.9, y: page.maxY - r * 1.1, width: r * 2, height: r * 2)
    c.setFillColor(color(0xFFFFFF)); c.fillEllipse(in: dot.insetBy(dx: -s * 0.014, dy: -s * 0.014))
    c.setFillColor(color(0xF97316)); c.fillEllipse(in: dot)
}

func render(_ name: String, mac: Bool) throws {
    let s: CGFloat = 1024
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let c = CGContext(data: nil, width: Int(s), height: Int(s), bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                      bitmapInfo: mac ? CGImageAlphaInfo.premultipliedLast.rawValue
                                      : CGImageAlphaInfo.noneSkipLast.rawValue)!
    if mac {
        // macOS icon grid: 824 pt rounded rectangle centered, with a soft drop shadow.
        let side: CGFloat = 824, origin = (s - side) / 2
        let shape = CGPath(roundedRect: CGRect(x: origin, y: origin, width: side, height: side),
                           cornerWidth: 185, cornerHeight: 185, transform: nil)
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: color(0x000000, 0.3))
        c.addPath(shape); c.setFillColor(color(0x1E3A8A)); c.fillPath()
        c.restoreGState()
        c.addPath(shape); c.clip()
        c.translateBy(x: origin, y: origin)
        drawArtwork(c, side)
    } else {
        drawArtwork(c, s)
    }
    let rep = NSBitmapImageRep(cgImage: c.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(to: out.appending(path: name))
}

try render("icon-ios-1024.png", mac: false)
try render("icon-mac-1024.png", mac: true)
print("done")
