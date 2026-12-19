#!/usr/bin/env swift
import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate-icon.swift <output-png-1024-path>\n", stderr)
    exit(1)
}

let outputPath = CommandLine.arguments[1]
let size: CGFloat = 1024
let rect = CGRect(x: 0, y: 0, width: size, height: size)

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size),
    pixelsHigh: Int(size),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
) else {
    fputs("Failed to allocate bitmap\n", stderr)
    exit(1)
}

NSGraphicsContext.saveGraphicsState()
guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else {
    fputs("Failed to create graphics context\n", stderr)
    exit(1)
}
NSGraphicsContext.current = ctx
let cg = ctx.cgContext
cg.setAllowsAntialiasing(true)
cg.setShouldAntialias(true)

// Transparent canvas
cg.clear(rect)

// macOS-style rounded icon inset (824x824 centered inside 1024x1024)
let inset: CGFloat = 100
let cardRect = rect.insetBy(dx: inset, dy: inset)
let cornerRadius: CGFloat = 185
let cardPath = NSBezierPath(roundedRect: cardRect, xRadius: cornerRadius, yRadius: cornerRadius)

// Soft drop shadow
cg.saveGState()
let shadow = NSShadow()
shadow.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.28)
shadow.shadowBlurRadius = 32
shadow.shadowOffset = NSSize(width: 0, height: -14)
shadow.set()
NSColor(calibratedRed: 0.04, green: 0.42, blue: 0.82, alpha: 1.0).setFill()
cardPath.fill()
cg.restoreGState()

// Dell-inspired blue metallic gradient background
cg.saveGState()
cardPath.addClip()
let bgGradient = NSGradient(colorsAndLocations:
    (NSColor(calibratedRed: 0.03, green: 0.28, blue: 0.62, alpha: 1.0), 0.0),
    (NSColor(calibratedRed: 0.00, green: 0.48, blue: 0.85, alpha: 1.0), 0.55),
    (NSColor(calibratedRed: 0.16, green: 0.68, blue: 0.96, alpha: 1.0), 1.0)
)!
bgGradient.draw(in: cardRect, angle: 65)

// Subtle top glossy highlight
let highlightRect = CGRect(x: cardRect.minX, y: cardRect.midY + 60, width: cardRect.width, height: cardRect.height * 0.5)
let highlightGradient = NSGradient(
    starting: NSColor(calibratedWhite: 1.0, alpha: 0.18),
    ending: NSColor(calibratedWhite: 1.0, alpha: 0.0)
)!
highlightGradient.draw(in: highlightRect, angle: -90)
cg.restoreGState()

// Subtle inner rim stroke
NSColor(calibratedWhite: 1.0, alpha: 0.24).setStroke()
cardPath.lineWidth = 6
cardPath.stroke()

// Fan housing ring
let center = CGPoint(x: size / 2, y: size / 2)
let outerRingRadius: CGFloat = 292
let ringPath = NSBezierPath(
    ovalIn: CGRect(
        x: center.x - outerRingRadius,
        y: center.y - outerRingRadius,
        width: outerRingRadius * 2,
        height: outerRingRadius * 2
    )
)
NSColor(calibratedWhite: 1.0, alpha: 0.14).setFill()
ringPath.fill()
NSColor(calibratedWhite: 1.0, alpha: 0.85).setStroke()
ringPath.lineWidth = 22
ringPath.stroke()

// Draw 7 sleek curved fan blades
let bladeCount = 7
for i in 0..<bladeCount {
    cg.saveGState()
    cg.translateBy(x: center.x, y: center.y)
    cg.rotate(by: CGFloat(i) * (2.0 * .pi / CGFloat(bladeCount)))

    let blade = NSBezierPath()
    blade.move(to: CGPoint(x: 34, y: -12))
    blade.curve(
        to: CGPoint(x: 248, y: 42),
        controlPoint1: CGPoint(x: 110, y: -56),
        controlPoint2: CGPoint(x: 220, y: -32)
    )
    blade.curve(
        to: CGPoint(x: 196, y: 128),
        controlPoint1: CGPoint(x: 264, y: 78),
        controlPoint2: CGPoint(x: 242, y: 120)
    )
    blade.curve(
        to: CGPoint(x: 22, y: 26),
        controlPoint1: CGPoint(x: 132, y: 124),
        controlPoint2: CGPoint(x: 74, y: 78)
    )
    blade.close()

    NSColor(calibratedWhite: 1.0, alpha: 0.94).setFill()
    blade.fill()
    cg.restoreGState()
}

// Center hub
let hubRadius: CGFloat = 78
let hubRect = CGRect(x: center.x - hubRadius, y: center.y - hubRadius, width: hubRadius * 2, height: hubRadius * 2)
let hubPath = NSBezierPath(ovalIn: hubRect)
NSColor(calibratedRed: 0.03, green: 0.34, blue: 0.72, alpha: 1.0).setFill()
hubPath.fill()
NSColor.white.setStroke()
hubPath.lineWidth = 14
hubPath.stroke()

let innerDotRadius: CGFloat = 24
let dotPath = NSBezierPath(
    ovalIn: CGRect(
        x: center.x - innerDotRadius,
        y: center.y - innerDotRadius,
        width: innerDotRadius * 2,
        height: innerDotRadius * 2
    )
)
NSColor(calibratedWhite: 1.0, alpha: 0.92).setFill()
dotPath.fill()

NSGraphicsContext.restoreGraphicsState()

guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fputs("Failed to encode PNG\n", stderr)
    exit(1)
}

do {
    try pngData.write(to: URL(fileURLWithPath: outputPath))
} catch {
    fputs("Failed to write PNG: \(error)\n", stderr)
    exit(1)
}
