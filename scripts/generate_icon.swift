// Generates the 1024x1024 app icon. Usage: swift scripts/generate_icon.swift <output.png>
import AppKit

let size: CGFloat = 1024
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

// Background gradient (brand teal)
let colors = [NSColor(srgbRed: 0.20, green: 0.52, blue: 0.48, alpha: 1).cgColor,
              NSColor(srgbRed: 0.12, green: 0.34, blue: 0.32, alpha: 1).cgColor] as CFArray
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: CGPoint(x: size, y: 0), options: [])

// A coin split diagonally into two halves
let radius: CGFloat = 300
let center = CGPoint(x: size / 2, y: size / 2)
let gap: CGFloat = 34
for side in [-1.0, 1.0] {
    ctx.saveGState()
    let offset = CGFloat(side) * gap / 2
    ctx.translateBy(x: offset * 0.7071, y: -offset * 0.7071)
    let clip = CGMutablePath()
    if side < 0 {
        clip.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: size, y: size), CGPoint(x: 0, y: size)])
    } else {
        clip.addLines(between: [CGPoint(x: 0, y: 0), CGPoint(x: size, y: size), CGPoint(x: size, y: 0)])
    }
    clip.closeSubpath()
    ctx.addPath(clip)
    ctx.clip()
    ctx.setFillColor(NSColor.white.withAlphaComponent(side < 0 ? 1 : 0.82).cgColor)
    ctx.fillEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    ctx.restoreGState()
}
NSGraphicsContext.restoreGraphicsState()
// App Store rejects icons with an alpha channel: flatten into an opaque RGB bitmap before saving.
let opaque = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
opaque.draw(rep.cgImage!, in: CGRect(x: 0, y: 0, width: size, height: size))
let destination = CGImageDestinationCreateWithURL(URL(fileURLWithPath: output) as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(destination, opaque.makeImage()!, nil)
CGImageDestinationFinalize(destination)
print("Icon written to \(output)")
