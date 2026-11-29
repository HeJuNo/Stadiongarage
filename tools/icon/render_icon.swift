// Renders the Stadiongarage app icon (1024×1024, opaque) with CoreGraphics.
//   swift tools/icon/render_icon.swift swift_space/Assets.xcassets/AppIcon.appiconset/AppIcon.png
//
// Concept: the white parking "P" on the app's accent red.
import AppKit
import CoreGraphics

let size: CGFloat = 1024
let out = CommandLine.arguments.dropFirst().first ?? "AppIcon.png"

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [CGFloat((hex >> 16) & 0xFF) / 255, CGFloat((hex >> 8) & 0xFF) / 255,
                                            CGFloat(hex & 0xFF) / 255, a])!
}

// 1. Background: accent red (#CC1C2E) with a subtle top-to-bottom gradient.
let bg = CGGradient(colorsSpace: space, colors: [c(0xE0283A), c(0xB01424)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

// 2. White rounded square sign.
let sign = CGRect(x: 212, y: 212, width: 600, height: 600)
ctx.addPath(CGPath(roundedRect: sign, cornerWidth: 120, cornerHeight: 120, transform: nil))
ctx.setFillColor(c(0xFFFFFF))
ctx.fillPath()

// 3. The "P", optically centred in the sign (baseline-positioned via CoreText).
let font = CTFontCreateUIFontForLanguage(.system, 520, nil)!
let heavy = CTFontCreateCopyWithSymbolicTraits(font, 520, nil, .traitBold, .traitBold) ?? font
let text = NSAttributedString(string: "P", attributes: [
    NSAttributedString.Key(kCTFontAttributeName as String): heavy,
    NSAttributedString.Key(kCTForegroundColorAttributeName as String): c(0xCC1C2E),
])
let line = CTLineCreateWithAttributedString(text)
let glyph = CTLineGetImageBounds(line, ctx)
ctx.textPosition = CGPoint(x: sign.midX - glyph.midX, y: sign.midY - glyph.midY)
CTLineDraw(line, ctx)

let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("Wrote \(out)")
