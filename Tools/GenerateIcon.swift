#!/usr/bin/env swift
// Original LeoLumpen icon: deterministic CoreGraphics geometry, authored for this project.
// No imported, traced, generated or third-party artwork. Run from the repository root:
//   swift Tools/GenerateIcon.swift [optional-preview-directory]
// Output: Resources/AppIcon.icns. PNG source sizes and inspection sheet live outside the repo.
// Pinned geometry (1024-unit canvas): 832-square tile at (96,96), radius 184.
// A warm ivory sun above three alpine ridges; a dark lake carries its reflected light.
// At 16/32 px the lake uses fewer, heavier reflections to preserve the silhouette.

import Foundation
import CoreGraphics
import ImageIO

enum IconError: Error { case context, image, destination, encoding, iconutil(Int32) }

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ hex: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [CGFloat((hex >> 16) & 255) / 255,
        CGFloat((hex >> 8) & 255) / 255, CGFloat(hex & 255) / 255, alpha])!
}

func bitmap(width: Int, height: Int) throws -> CGContext {
    guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
        bytesPerRow: width * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { throw IconError.context }
    context.setAllowsAntialiasing(true)
    context.setShouldAntialias(true)
    return context
}

func icon(size: Int) throws -> CGImage {
    let c = try bitmap(width: size, height: size)
    c.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)
    let tile = CGPath(roundedRect: CGRect(x: 96, y: 96, width: 832, height: 832),
                      cornerWidth: 184, cornerHeight: 184, transform: nil)
    c.saveGState()
    // Quartz shadows are device-space effects, scaled for each bitmap.
    c.setShadow(offset: CGSize(width: 0, height: -CGFloat(size) * 0.006),
                blur: CGFloat(size) * 0.015, color: color(0x191B39, alpha: 0.28))
    c.addPath(tile)
    c.setFillColor(color(0xF5A177))
    c.fillPath()
    c.restoreGState()
    c.saveGState()
    c.addPath(tile)
    c.clip()

    let sky = CGGradient(colorsSpace: space,
        colors: [color(0xE87859), color(0xF7B58C), color(0xF9D8AF)] as CFArray,
        locations: [0, 0.58, 1])!
    c.drawLinearGradient(sky, start: CGPoint(x: 512, y: 340),
                        end: CGPoint(x: 512, y: 928), options: [.drawsBeforeStartLocation])

    // The oversized sun is the recognisable mark, with generous clear sky around it.
    c.setFillColor(color(0xFFF3CF))
    c.fillEllipse(in: CGRect(x: 370, y: 515, width: 310, height: 310))

    func ridge(_ vertices: [CGPoint], fill: UInt32) {
        c.beginPath()
        c.move(to: vertices[0])
        for vertex in vertices.dropFirst() { c.addLine(to: vertex) }
        c.addLine(to: CGPoint(x: 960, y: 80))
        c.addLine(to: CGPoint(x: 64, y: 80))
        c.closePath()
        c.setFillColor(color(fill))
        c.fillPath()
    }

    // Broad, deliberately asymmetric planes read as layers rather than a tiny illustration.
    ridge([CGPoint(x: 64, y: 473), CGPoint(x: 264, y: 651),
           CGPoint(x: 461, y: 451), CGPoint(x: 658, y: 590),
           CGPoint(x: 960, y: 381)], fill: 0x71658E)
    ridge([CGPoint(x: 64, y: 399), CGPoint(x: 277, y: 521),
           CGPoint(x: 442, y: 374), CGPoint(x: 731, y: 673),
           CGPoint(x: 960, y: 453)], fill: 0x3D3C66)
    ridge([CGPoint(x: 64, y: 493), CGPoint(x: 227, y: 397),
           CGPoint(x: 351, y: 432), CGPoint(x: 535, y: 316),
           CGPoint(x: 802, y: 447), CGPoint(x: 960, y: 368)], fill: 0x242C4C)

    // One uninterrupted lake plane anchors the composition.
    let lake = CGGradient(colorsSpace: space,
        colors: [color(0x161F37), color(0x303856)] as CFArray, locations: [0, 1])!
    c.saveGState()
    c.clip(to: CGRect(x: 64, y: 80, width: 896, height: 238))
    c.drawLinearGradient(lake, start: CGPoint(x: 512, y: 96), end: CGPoint(x: 512, y: 318), options: [])
    c.restoreGState()

    c.setLineCap(.round)
    let reflections: [(CGFloat, CGFloat, CGFloat)] = size <= 32
        ? [(440, 620, 265), (477, 577, 190)]
        : [(442, 628, 282), (481, 583, 239), (426, 555, 196), (487, 540, 153)]
    c.setLineWidth(size <= 16 ? 25 : (size <= 32 ? 18 : 12))
    for (index, reflection) in reflections.enumerated() {
        c.setStrokeColor(color(index == 0 ? 0xF3BE99 : 0xB68C86))
        c.move(to: CGPoint(x: reflection.0, y: reflection.2))
        c.addLine(to: CGPoint(x: reflection.1, y: reflection.2))
        c.strokePath()
    }
    c.restoreGState()
    guard let image = c.makeImage() else { throw IconError.image }
    return image
}

func save(_ image: CGImage, to url: URL) throws {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)
    else { throw IconError.destination }
    let metadata: [CFString: Any] = [kCGImagePropertyPNGDictionary: [
        kCGImagePropertyPNGAuthor: "LeoLumpen project",
        kCGImagePropertyPNGSoftware: "Tools/GenerateIcon.swift · CoreGraphics",
        kCGImagePropertyPNGDescription: "Original alpine sunset: ivory sun, apricot sky, indigo ridges and lake reflections. Authored from precise CoreGraphics geometry; no third-party or generative artwork."
    ]]
    CGImageDestinationAddImage(destination, image, metadata as CFDictionary)
    guard CGImageDestinationFinalize(destination) else { throw IconError.encoding }
}

let manager = FileManager.default
let previews = CommandLine.arguments.count > 1
    ? URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    : manager.temporaryDirectory.appendingPathComponent("LeoLumpenIcon-" + UUID().uuidString, isDirectory: true)
let iconset = previews.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try manager.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 2 ? "@2x" : ""
        let image = try icon(size: points * scale)
        try save(image, to: iconset.appendingPathComponent("icon_\(points)x\(points)\(suffix).png"))
    }
}

// A geometry-only contact sheet: 128, 64, 32, 16 px at their actual sizes on light/dark grounds.
let sheet = try bitmap(width: 432, height: 320)
sheet.setFillColor(color(0xF1F4F7))
sheet.fill(CGRect(x: 0, y: 160, width: 432, height: 160))
sheet.setFillColor(color(0x0B1524))
sheet.fill(CGRect(x: 0, y: 0, width: 432, height: 160))
for row in [0, 160] {
    var x = 20
    for size in [128, 64, 32, 16] {
        sheet.draw(try icon(size: size), in: CGRect(x: x, y: row + (160 - size) / 2, width: size, height: size))
        x += size + 32
    }
}
guard let preview = sheet.makeImage() else { throw IconError.image }
try save(preview, to: previews.appendingPathComponent("inspection.png"))

let output = URL(fileURLWithPath: manager.currentDirectoryPath).appendingPathComponent("Resources/AppIcon.icns")
try manager.createDirectory(at: output.deletingLastPathComponent(), withIntermediateDirectories: true)
let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = ["--convert", "icns", "--output", output.path, iconset.path]
try process.run()
process.waitUntilExit()
guard process.terminationStatus == 0 else { throw IconError.iconutil(process.terminationStatus) }
print("Icon: \(output.path)")
print("Inspection (128, 64, 32, 16 px): \(previews.appendingPathComponent("inspection.png").path)")
