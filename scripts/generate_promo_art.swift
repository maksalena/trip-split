// Renders App Store promotional artwork (featuring nominations) from the English screenshots.
// Usage: swift scripts/generate_promo_art.swift   -> fastlane/promo/*.png
// Each size comes in two variants: with the app name and tagline, and clean (Apple often overlays its own text).
import AppKit

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let shots = root.appendingPathComponent("fastlane/screenshots/en-US")
let outDir = root.appendingPathComponent("fastlane/promo")
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func screenshot(_ name: String) -> CGImage {
    let url = shots.appendingPathComponent(name)
    guard let image = NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fatalError("Missing \(url.path) — run scripts/appstore_screenshots.sh first")
    }
    return image
}

let phones = [screenshot("iPhone6.9-03-balances.png"), screenshot("iPhone6.9-02-detail.png"), screenshot("iPhone6.9-05-stats.png")]
let teal = NSColor(srgbRed: 0.20, green: 0.52, blue: 0.48, alpha: 1)
let tealDark = NSColor(srgbRed: 0.10, green: 0.30, blue: 0.28, alpha: 1)

func roundedFont(_ size: CGFloat, _ weight: NSFont.Weight) -> NSFont {
    let base = NSFont.systemFont(ofSize: size, weight: weight)
    return NSFont(descriptor: base.fontDescriptor.withDesign(.rounded) ?? base.fontDescriptor, size: size) ?? base
}

/// Draws one screenshot as a phone: black bezel, rounded screen, soft shadow.
func drawPhone(_ image: CGImage, in ctx: CGContext, rect screen: CGRect) {
    let bezel = screen.width * 0.035
    let body = screen.insetBy(dx: -bezel, dy: -bezel)
    let bodyRadius = body.width * 0.15
    let screenRadius = screen.width * 0.13

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -screen.width * 0.04), blur: screen.width * 0.12,
                  color: NSColor.black.withAlphaComponent(0.35).cgColor)
    ctx.addPath(CGPath(roundedRect: body, cornerWidth: bodyRadius, cornerHeight: bodyRadius, transform: nil))
    ctx.setFillColor(NSColor(white: 0.08, alpha: 1).cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: screen, cornerWidth: screenRadius, cornerHeight: screenRadius, transform: nil))
    ctx.clip()
    ctx.interpolationQuality = .high
    ctx.draw(image, in: screen)
    ctx.restoreGState()
}

/// The split coin from the app icon, used as a large faint background motif.
func drawCoin(in ctx: CGContext, center: CGPoint, radius: CGFloat, alpha: CGFloat) {
    let gap = radius * 0.11
    for side in [-1.0, 1.0] {
        ctx.saveGState()
        let offset = CGFloat(side) * gap / 2
        ctx.translateBy(x: center.x + offset * 0.7071, y: center.y - offset * 0.7071)
        let clip = CGMutablePath()
        let r = radius * 2
        if side < 0 {
            clip.addLines(between: [CGPoint(x: -r, y: -r), CGPoint(x: r, y: r), CGPoint(x: -r, y: r)])
        } else {
            clip.addLines(between: [CGPoint(x: -r, y: -r), CGPoint(x: r, y: r), CGPoint(x: r, y: -r)])
        }
        clip.closeSubpath()
        ctx.addPath(clip)
        ctx.clip()
        ctx.setFillColor(NSColor.white.withAlphaComponent(side < 0 ? alpha : alpha * 0.7).cgColor)
        ctx.fillEllipse(in: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        ctx.restoreGState()
    }
}

func render(width: Int, height: Int, withText: Bool, name: String) {
    let W = CGFloat(width), H = CGFloat(height)
    let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                              colors: [teal.cgColor, tealDark.cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: H), end: CGPoint(x: W, y: 0), options: [])

    // Phones: the middle one larger and in front; they run off the bottom edge for a dynamic look.
    // With text, the phones may take at most ~55% of the width so the title fits on one line.
    let aspect = CGFloat(phones[1].width) / CGFloat(phones[1].height)
    let sideScale: CGFloat = 0.86
    let groupFactor = 1 + 2 * sideScale - 2 * 0.16
    let maxGroupWidth = withText ? W * 0.55 : W * 0.9
    let mainHeight = min(H * 0.98, maxGroupWidth / (groupFactor * aspect))
    let mainWidth = mainHeight * aspect
    let overlap = mainWidth * 0.16
    let groupWidth = mainWidth * (1 + 2 * sideScale) - 2 * overlap
    let groupCenterX = withText ? W - W * 0.06 - groupWidth / 2 : W / 2
    let topY = H * 0.5 + mainHeight * 0.42   // top edge of the middle phone

    drawCoin(in: ctx, center: CGPoint(x: groupCenterX, y: H * 0.5), radius: H * 0.62, alpha: 0.06)

    let mainRect = CGRect(x: groupCenterX - mainWidth / 2, y: topY - mainHeight, width: mainWidth, height: mainHeight)
    let sideWidth = mainWidth * sideScale, sideHeight = mainHeight * sideScale
    let sideTop = topY - H * 0.08
    let leftRect = CGRect(x: mainRect.minX - sideWidth + overlap, y: sideTop - sideHeight, width: sideWidth, height: sideHeight)
    let rightRect = CGRect(x: mainRect.maxX - overlap, y: sideTop - sideHeight, width: sideWidth, height: sideHeight)
    drawPhone(phones[0], in: ctx, rect: leftRect)
    drawPhone(phones[2], in: ctx, rect: rightRect)
    drawPhone(phones[1], in: ctx, rect: mainRect)

    if withText {
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        let left = W * 0.07
        let textWidth = leftRect.minX - left - W * 0.03
        // Largest title size (up to 13% of the height) that still fits on one line.
        var titleFont = roundedFont(H * 0.13, .bold)
        while ("TripSplit" as NSString).size(withAttributes: [.font: titleFont]).width > textWidth {
            titleFont = roundedFont(titleFont.pointSize * 0.95, .bold)
        }
        let title = NSAttributedString(string: "TripSplit", attributes: [
            .font: titleFont, .foregroundColor: NSColor.white
        ])
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineHeightMultiple = 1.05
        let tagline = NSAttributedString(string: "Split trip expenses with friends — in any currency, with the fewest payments.",
                                         attributes: [.font: roundedFont(H * 0.05, .medium),
                                                      .foregroundColor: NSColor.white.withAlphaComponent(0.85),
                                                      .paragraphStyle: paragraph])
        let titleSize = title.boundingRect(with: CGSize(width: textWidth, height: H), options: .usesLineFragmentOrigin)
        let tagSize = tagline.boundingRect(with: CGSize(width: textWidth, height: H), options: .usesLineFragmentOrigin)
        let spacing = H * 0.03
        let blockHeight = titleSize.height + spacing + tagSize.height
        let blockTop = H / 2 + blockHeight / 2
        title.draw(in: CGRect(x: left, y: blockTop - titleSize.height, width: textWidth, height: titleSize.height))
        tagline.draw(in: CGRect(x: left, y: blockTop - titleSize.height - spacing - tagSize.height,
                                width: textWidth, height: tagSize.height))
        NSGraphicsContext.restoreGraphicsState()
    }

    let url = outDir.appendingPathComponent(name)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    print("  \(url.lastPathComponent)  \(width)×\(height)")
}

for (width, height) in [(5244, 2950), (3840, 1646)] {
    render(width: width, height: height, withText: true, name: "promo-\(width)x\(height).png")
    render(width: width, height: height, withText: false, name: "promo-\(width)x\(height)-clean.png")
}
