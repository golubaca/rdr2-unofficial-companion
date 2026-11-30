#!/usr/bin/env swift
// Draws the 1024px app icon: a brass compass rose on dark leather.
// Run from the repo root: swift tools/make_icon.swift

import AppKit
import CoreGraphics
import Foundation

let side = 1024
let output = URL(fileURLWithPath: "ios/RDR2Companion/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png")

let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: side,
    height: side,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else {
    fatalError("no context")
}

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        colorSpace: colorSpace,
        components: [
            CGFloat((hex >> 16) & 0xFF) / 255,
            CGFloat((hex >> 8) & 0xFF) / 255,
            CGFloat(hex & 0xFF) / 255,
            alpha,
        ]
    )!
}

let rect = CGRect(x: 0, y: 0, width: side, height: side)
let center = CGPoint(x: side / 2, y: side / 2)

// Aged leather: warm radial light from the top-left, dark at the edges.
let background = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0x4A3823), color(0x2A2016), color(0x120E09)] as CFArray,
    locations: [0, 0.55, 1]
)!
ctx.drawRadialGradient(
    background,
    startCenter: CGPoint(x: 360, y: 680),
    startRadius: 20,
    endCenter: center,
    endRadius: 760,
    options: [.drawsAfterEndLocation]
)

// Leather grain.
var rng = SystemRandomNumberGenerator()
for _ in 0..<42_000 {
    let x = CGFloat.random(in: 0..<CGFloat(side), using: &rng)
    let y = CGFloat.random(in: 0..<CGFloat(side), using: &rng)
    let radius = CGFloat.random(in: 0.4...2.4, using: &rng)
    let light = Bool.random(using: &rng)
    ctx.setFillColor(light ? color(0xE8C574, 0.035) : color(0x000000, 0.045))
    ctx.fillEllipse(in: CGRect(x: x, y: y, width: radius, height: radius))
}

// Vignette.
let vignette = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0x000000, 0), color(0x000000, 0.10), color(0x000000, 0.55)] as CFArray,
    locations: [0, 0.58, 1]
)!
ctx.drawRadialGradient(
    vignette,
    startCenter: center,
    startRadius: 180,
    endCenter: center,
    endRadius: 720,
    options: [.drawsAfterEndLocation]
)

// Outer rings and tick marks.
func ring(radius: CGFloat, width: CGFloat, alpha: CGFloat) {
    ctx.setStrokeColor(color(0xD4A446, alpha))
    ctx.setLineWidth(width)
    ctx.strokeEllipse(in: CGRect(
        x: center.x - radius,
        y: center.y - radius,
        width: radius * 2,
        height: radius * 2
    ))
}

ring(radius: 420, width: 3, alpha: 0.28)
ring(radius: 390, width: 1.2, alpha: 0.18)
ring(radius: 322, width: 1.2, alpha: 0.16)

for index in 0..<96 {
    let angle = CGFloat(index) / 96 * .pi * 2
    let major = index % 12 == 0
    let inner = major ? 402.0 : 412.0
    let outer = 424.0
    ctx.setStrokeColor(color(0xD4A446, major ? 0.55 : 0.22))
    ctx.setLineWidth(major ? 2.4 : 1)
    ctx.beginPath()
    ctx.move(to: CGPoint(
        x: center.x + cos(angle) * inner,
        y: center.y + sin(angle) * inner
    ))
    ctx.addLine(to: CGPoint(
        x: center.x + cos(angle) * outer,
        y: center.y + sin(angle) * outer
    ))
    ctx.strokePath()
}

// Eight-point compass star.
func starPath(outer: CGFloat, inner: CGFloat, points: Int) -> CGPath {
    let path = CGMutablePath()
    for index in 0..<(points * 2) {
        let isPoint = index % 4 == 0 || index % 4 == 2
        let radius = isPoint ? outer : inner
        let angle = CGFloat(index) / CGFloat(points * 2) * .pi * 2 + .pi / 2
        let point = CGPoint(
            x: center.x + cos(angle) * radius,
            y: center.y + sin(angle) * radius
        )
        if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    path.closeSubpath()
    return path
}

// Soft halo behind the emblem.
let halo = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0xD4A446, 0.20), color(0xD4A446, 0)] as CFArray,
    locations: [0, 1]
)!
ctx.drawRadialGradient(halo, startCenter: center, startRadius: 20, endCenter: center, endRadius: 360, options: [])

let star = starPath(outer: 315, inner: 118, points: 8)
ctx.saveGState()
ctx.addPath(star)
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: color(0x000000, 0.7))
ctx.setFillColor(color(0xD4A446))
ctx.fillPath()
ctx.restoreGState()

// Metallic gradient inside the star.
ctx.saveGState()
ctx.addPath(star)
ctx.clip()
let brass = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0xF2D68A), color(0xD4A446), color(0x8C5E1C), color(0xB98A3C)] as CFArray,
    locations: [0, 0.36, 0.74, 1]
)!
ctx.drawLinearGradient(
    brass,
    start: CGPoint(x: 260, y: 780),
    end: CGPoint(x: 760, y: 230),
    options: []
)

// A subtle engraved edge on the star.
ctx.addPath(star)
ctx.setStrokeColor(color(0x6B4613, 0.9))
ctx.setLineWidth(3)
ctx.strokePath()
ctx.restoreGState()

// Inner compass ring.
ring(radius: 176, width: 2, alpha: 0.22)
ring(radius: 116, width: 1.4, alpha: 0.45)

// Dark hub with a red enamel center.
ctx.setFillColor(color(0x171009))
ctx.fillEllipse(in: CGRect(x: center.x - 78, y: center.y - 78, width: 156, height: 156))
ctx.setStrokeColor(color(0xD4A446, 0.85))
ctx.setLineWidth(3)
ctx.strokeEllipse(in: CGRect(x: center.x - 78, y: center.y - 78, width: 156, height: 156))

let red = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0xE05A42), color(0xA3241C)] as CFArray,
    locations: [0, 1]
)!
ctx.saveGState()
ctx.addEllipse(in: CGRect(x: center.x - 33, y: center.y - 33, width: 66, height: 66))
ctx.clip()
ctx.drawLinearGradient(
    red,
    start: CGPoint(x: center.x - 20, y: center.y + 24),
    end: CGPoint(x: center.x + 24, y: center.y - 26),
    options: []
)
ctx.restoreGState()
ctx.setStrokeColor(color(0xE8C574, 0.9))
ctx.setLineWidth(2)
ctx.strokeEllipse(in: CGRect(x: center.x - 33, y: center.y - 33, width: 66, height: 66))

// Four small diamonds on the axes, echoing the map's waypoint pins.
for angle in stride(from: 0.0, to: Double.pi * 2, by: Double.pi / 2) {
    let radius = 246.0
    let point = CGPoint(
        x: center.x + cos(angle) * radius,
        y: center.y + sin(angle) * radius
    )
    ctx.saveGState()
    ctx.translateBy(x: point.x, y: point.y)
    ctx.rotate(by: angle)
    let diamond = CGMutablePath()
    diamond.move(to: CGPoint(x: 0, y: 16))
    diamond.addLine(to: CGPoint(x: 11, y: 0))
    diamond.addLine(to: CGPoint(x: 0, y: -16))
    diamond.addLine(to: CGPoint(x: -11, y: 0))
    diamond.closeSubpath()
    ctx.addPath(diamond)
    ctx.setFillColor(color(0xE8C574, 0.75))
    ctx.fillPath()
    ctx.restoreGState()
}

// Final warm light across the top.
let topLight = CGGradient(
    colorsSpace: colorSpace,
    colors: [color(0xFFE3A8, 0.14), color(0xFFE3A8, 0)] as CFArray,
    locations: [0, 1]
)!
ctx.drawLinearGradient(
    topLight,
    start: CGPoint(x: 0, y: 1024),
    end: CGPoint(x: 0, y: 520),
    options: []
)

guard let image = ctx.makeImage() else { fatalError("no image") }
let rep = NSBitmapImageRep(cgImage: image)
guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("no png") }
try png.write(to: output)
print("wrote \(output.path) — \(side)x\(side), \(png.count) bytes")
