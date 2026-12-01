import AppKit

let n = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
let base = CGRect(x: 99, y: 104, width: 826, height: 826)
let tile = CGPath(roundedRect: base, cornerWidth: 183, cornerHeight: 183, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -9), blur: 19, color: CGColor(gray: 0, alpha: 0.27))
ctx.addPath(tile)
ctx.setFillColor(gray: 0.09, alpha: 1)
ctx.fillPath()
ctx.restoreGState()
ctx.addPath(tile)
ctx.clip()
let colors = [CGColor(srgbRed: 0.235, green: 0.14, blue: 0.18, alpha: 1),
              CGColor(srgbRed: 0.118, green: 0.09, blue: 0.12, alpha: 1),
              CGColor(srgbRed: 0.075, green: 0.060, blue: 0.079, alpha: 1)]
ctx.drawLinearGradient(CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 0.62, 1])!,
                       start: CGPoint(x: 260, y: 950), end: CGPoint(x: 660, y: 90), options: [.drawsAfterEndLocation, .drawsBeforeStartLocation])
ctx.translateBy(x: base.minX, y: base.minY)
ctx.scaleBy(x: base.width / 100, y: base.height / 100)
Logo.stroke(in: ctx, monochrome: false)
let bitmap = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "Assets/LiteLaser.png"))
