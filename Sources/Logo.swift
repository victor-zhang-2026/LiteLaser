import AppKit

enum Logo {
    // A single handwritten L. Coordinates are in a 100-point, y-up square.
    static func stroke(in ctx: CGContext, monochrome: Bool) {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 14, y: 42))
        path.addCurve(to: CGPoint(x: 53, y: 77), control1: CGPoint(x: 29, y: 47), control2: CGPoint(x: 47, y: 83))
        path.addCurve(to: CGPoint(x: 28, y: 32), control1: CGPoint(x: 61, y: 69), control2: CGPoint(x: 34, y: 44))
        path.addCurve(to: CGPoint(x: 45, y: 30), control1: CGPoint(x: 19, y: 12), control2: CGPoint(x: 36, y: 23))
        path.addCurve(to: CGPoint(x: 84, y: 57), control1: CGPoint(x: 57, y: 39), control2: CGPoint(x: 70, y: 54))
        ctx.saveGState()
        defer { ctx.restoreGState() }
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)
        ctx.addPath(path)
        ctx.setLineWidth(monochrome ? 7.0 : 4.8)
        ctx.replacePathWithStrokedPath()
        if monochrome {
            ctx.setFillColor(gray: 0, alpha: 1)
            ctx.fillPath()
        } else {
            ctx.saveGState()
            ctx.clip()
            let colors = [CGColor(srgbRed: 0.76, green: 0.055, blue: 0.19, alpha: 1),
                          CGColor(srgbRed: 1, green: 0.18, blue: 0.26, alpha: 1),
                          CGColor(srgbRed: 1, green: 0.47, blue: 0.34, alpha: 1)]
            let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                      colors: colors as CFArray, locations: [0, 0.55, 1])!
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 14, y: 44), end: CGPoint(x: 84, y: 57),
                                   options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            ctx.restoreGState()
            ctx.setShadow(offset: .zero, blur: 4, color: CGColor(srgbRed: 1, green: 0.12, blue: 0.09, alpha: 0.7))
            ctx.setFillColor(CGColor(srgbRed: 1, green: 0.76, blue: 0.63, alpha: 1))
        }
        let r = monochrome ? 7.4 : 5.1
        ctx.fillEllipse(in: CGRect(x: 84 - r, y: 57 - r, width: 2*r, height: 2*r))
    }

    static func menuIcon() -> NSImage {
        let image = NSImage(size: NSSize(width: 19, height: 19), flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.scaleBy(x: 0.22, y: 0.22)
            ctx.translateBy(x: -7, y: -7)
            stroke(in: ctx, monochrome: true)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "LiteLaser"
        return image
    }
}
