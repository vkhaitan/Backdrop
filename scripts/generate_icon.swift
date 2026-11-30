#!/usr/bin/env swift
import Foundation
import AppKit

let fileManager = FileManager.default
let rootDir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let resourcesDir = rootDir.appendingPathComponent("Resources", isDirectory: true)
let iconsetDir = resourcesDir.appendingPathComponent("AppIcon.iconset", isDirectory: true)

try? fileManager.createDirectory(at: resourcesDir, withIntermediateDirectories: true)
try? fileManager.removeItem(at: iconsetDir)
try fileManager.createDirectory(at: iconsetDir, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> NSImage {
    let size = NSSize(width: pixelSize, height: pixelSize)
    let image = NSImage(size: size)
    image.lockFocus()

    guard let ctx = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    let s = CGFloat(pixelSize)
    // macOS Big Sur+ icon inset (~9.8% margin around squircle)
    let inset = s * 0.095
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = rect.width * 0.225
    let outerPath = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Subtle drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.015), blur: s * 0.03, color: NSColor.black.withAlphaComponent(0.35).cgColor)
    NSColor.black.setFill()
    outerPath.fill()
    ctx.restoreGState()

    // Clip to squircle
    ctx.saveGState()
    outerPath.addClip()

    // Rich twilight sky gradient
    let skyColors = [
        NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.24, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.22, green: 0.16, blue: 0.48, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.86, green: 0.36, blue: 0.44, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.98, green: 0.68, blue: 0.38, alpha: 1.0).cgColor
    ] as CFArray
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    if let gradient = CGGradient(colorsSpace: colorSpace, colors: skyColors, locations: [0.0, 0.38, 0.74, 1.0]) {
        ctx.drawLinearGradient(
            gradient,
            start: CGPoint(x: rect.midX, y: rect.maxY),
            end: CGPoint(x: rect.midX, y: rect.minY),
            options: []
        )
    }

    // Glowing sun/moon orb
    let orbCenter = CGPoint(x: rect.minX + rect.width * 0.68, y: rect.minY + rect.height * 0.63)
    let orbRadius = rect.width * 0.145
    let orbGlowColors = [
        NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.80, alpha: 0.95).cgColor,
        NSColor(calibratedRed: 1.0, green: 0.75, blue: 0.45, alpha: 0.0).cgColor
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: orbGlowColors, locations: [0.25, 1.0]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: orbCenter,
            startRadius: orbRadius * 0.2,
            endCenter: orbCenter,
            endRadius: orbRadius * 2.1,
            options: []
        )
    }
    let orbPath = NSBezierPath(ovalIn: CGRect(
        x: orbCenter.x - orbRadius * 0.75,
        y: orbCenter.y - orbRadius * 0.75,
        width: orbRadius * 1.5,
        height: orbRadius * 1.5
    ))
    NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.86, alpha: 0.95).setFill()
    orbPath.fill()

    // Distant mountain ridge
    let backMountain = NSBezierPath()
    backMountain.move(to: CGPoint(x: rect.minX, y: rect.minY))
    backMountain.line(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.42))
    backMountain.line(to: CGPoint(x: rect.minX + rect.width * 0.24, y: rect.minY + rect.height * 0.56))
    backMountain.line(to: CGPoint(x: rect.minX + rect.width * 0.50, y: rect.minY + rect.height * 0.39))
    backMountain.line(to: CGPoint(x: rect.minX + rect.width * 0.78, y: rect.minY + rect.height * 0.53))
    backMountain.line(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.40))
    backMountain.line(to: CGPoint(x: rect.maxX, y: rect.minY))
    backMountain.close()
    NSColor(calibratedRed: 0.19, green: 0.14, blue: 0.36, alpha: 0.78).setFill()
    backMountain.fill()

    // Foreground mountain ridge
    let frontMountain = NSBezierPath()
    frontMountain.move(to: CGPoint(x: rect.minX, y: rect.minY))
    frontMountain.line(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.26))
    frontMountain.line(to: CGPoint(x: rect.minX + rect.width * 0.34, y: rect.minY + rect.height * 0.44))
    frontMountain.line(to: CGPoint(x: rect.minX + rect.width * 0.62, y: rect.minY + rect.height * 0.24))
    frontMountain.line(to: CGPoint(x: rect.minX + rect.width * 0.86, y: rect.minY + rect.height * 0.36))
    frontMountain.line(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.22))
    frontMountain.line(to: CGPoint(x: rect.maxX, y: rect.minY))
    frontMountain.close()
    NSColor(calibratedRed: 0.08, green: 0.08, blue: 0.18, alpha: 0.96).setFill()
    frontMountain.fill()

    // Subtle top glass sheen
    let sheenRect = CGRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height * 0.5)
    let sheenColors = [
        NSColor.white.withAlphaComponent(0.16).cgColor,
        NSColor.white.withAlphaComponent(0.0).cgColor
    ] as CFArray
    if let sheen = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            sheen,
            start: CGPoint(x: sheenRect.midX, y: sheenRect.maxY),
            end: CGPoint(x: sheenRect.midX, y: sheenRect.minY),
            options: []
        )
    }

    ctx.restoreGState()

    // Crisp inner border
    NSColor.white.withAlphaComponent(0.24).setStroke()
    outerPath.lineWidth = max(1.0, s * 0.012)
    outerPath.stroke()

    image.unlockFocus()
    return image
}

func savePNG(_ image: NSImage, to url: URL, pixelSize: Int) throws {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    rep.size = NSSize(width: pixelSize, height: pixelSize)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: pixelSize, height: pixelSize))
    NSGraphicsContext.restoreGraphicsState()

    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 1)
    }
    try data.write(to: url)
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (filename, px) in specs {
    let img = renderIcon(pixelSize: px)
    try savePNG(img, to: iconsetDir.appendingPathComponent(filename), pixelSize: px)
}

print("Generated iconset at \(iconsetDir.path)")
