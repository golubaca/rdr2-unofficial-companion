import SwiftUI

struct MapCanvas: View {
    @Environment(TileStore.self) private var tiles
    @Environment(GameStore.self) private var store

    let camera: MapCamera
    let size: CGSize
    let markers: [MapMarker]
    let labels: [MapLabel]
    let selectedID: String?
    let showBadges: Bool

    var body: some View {
        // Reading these here registers observation; the whole map is one
        // Canvas so tiles, icons, labels and the player cannot drift apart
        // while the camera is moving.
        let revision = tiles.revision
        let trailPoints = store.trailPoints
        let trailVisible = store.showTrail
        let nearbyCount = store.nearby.count
        let speciesFilter = store.speciesFilter
        let playerPoint = store.player?.point
        let playerHeading = store.player?.heading
        let horsePoint = store.horse?.riding == true ? nil : store.horse?.point
        let companion = store.companionWaypoint
        let gameWaypoint = store.gameWaypoint

        Canvas(rendersAsynchronously: false) { context, _ in
            _ = revision
            _ = trailPoints
            _ = trailVisible
            _ = nearbyCount
            _ = speciesFilter
            _ = playerPoint
            _ = playerHeading
            _ = horsePoint
            _ = companion
            _ = gameWaypoint

            drawBase(&context)
            drawTiles(&context)
            drawRoute(&context)
            drawTrail(&context)

            if showBadges {
                drawMarkers(&context)
                drawLabels(&context)
            } else {
                drawDots(&context)
            }

            drawHorse(&context)
            drawPins(&context)
            drawPlayer(&context)
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    private func mapRect() -> CGRect {
        let origin = camera.screenPoint(
            for: WorldPoint(x: MapCamera.minX, y: MapCamera.maxY),
            in: size
        )
        let scale = camera.pointsPerWorldUnit
        return CGRect(
            x: origin.x,
            y: origin.y,
            width: MapCamera.mapWidthWorld * scale,
            height: MapCamera.mapHeightWorld * scale
        )
    }

    private func circleRect(_ center: CGPoint, _ diameter: CGFloat) -> CGRect {
        CGRect(
            x: center.x - diameter / 2,
            y: center.y - diameter / 2,
            width: diameter,
            height: diameter
        )
    }

    // MARK: Background

    private func drawBase(_ context: inout GraphicsContext) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Theme.inkDeep))

        let rect = mapRect().intersection(CGRect(origin: .zero, size: size).insetBy(dx: -600, dy: -600))
        guard !rect.isNull else { return }

        let spacing: Double = camera.zoom > 5.4 ? 100 : camera.zoom > 4.2 ? 250 : 1000
        let step = spacing * camera.pointsPerWorldUnit
        guard step > 12 else { return }

        var grid = Path()
        let visibleWorld = CGRect(
            x: MapCamera.minX, y: MapCamera.minY,
            width: MapCamera.mapWidthWorld, height: MapCamera.mapHeightWorld
        )
        let topLeft = camera.worldPoint(at: CGPoint(x: rect.minX, y: rect.minY), in: size)
        let bottomRight = camera.worldPoint(at: CGPoint(x: rect.maxX, y: rect.maxY), in: size)

        let minX = max(visibleWorld.minX, min(topLeft.x, bottomRight.x))
        let maxX = min(visibleWorld.maxX, max(topLeft.x, bottomRight.x))
        let minY = max(visibleWorld.minY, min(topLeft.y, bottomRight.y))
        let maxY = min(visibleWorld.maxY, max(topLeft.y, bottomRight.y))
        guard minX < maxX, minY < maxY else { return }

        var x = (minX / spacing).rounded(.up) * spacing
        while x <= maxX {
            let point = camera.screenPoint(for: WorldPoint(x: x, y: minY), in: size)
            grid.move(to: CGPoint(x: point.x, y: rect.minY))
            grid.addLine(to: CGPoint(x: point.x, y: rect.maxY))
            x += spacing
        }
        var y = (minY / spacing).rounded(.up) * spacing
        while y <= maxY {
            let point = camera.screenPoint(for: WorldPoint(x: minX, y: y), in: size)
            grid.move(to: CGPoint(x: rect.minX, y: point.y))
            grid.addLine(to: CGPoint(x: rect.maxX, y: point.y))
            y += spacing
        }
        context.stroke(grid, with: .color(Theme.gold.opacity(0.055)), lineWidth: 0.7)
    }

    // MARK: Tiles

    private func drawTiles(_ context: inout GraphicsContext) {
        let mapRect = mapRect()
        let keys = camera.tileKeys(in: size, overscan: 1)
        guard !keys.isEmpty else { return }
        let clip = mapRect.intersection(CGRect(origin: .zero, size: size).insetBy(dx: -256, dy: -256))

        context.drawLayer { layer in
            layer.clip(to: Path(clip))
            for key in keys {
                let rect = camera.screenRect(for: key, in: size)
                if let image = tiles.image(for: key) {
                    layer.draw(Image(decorative: image, scale: 1), in: rect)
                } else if let ancestor = tiles.ancestor(for: key) {
                    let ancestorRect = camera.screenRect(for: ancestor.key, in: size)
                    layer.drawLayer { tileLayer in
                        tileLayer.clip(to: Path(rect))
                        tileLayer.draw(Image(decorative: ancestor.image, scale: 1), in: ancestorRect)
                    }
                }
            }
        }

        let border = Path(roundedRect: mapRect, cornerRadius: 1)
        context.stroke(border, with: .color(Theme.gold.opacity(0.22)), lineWidth: 1)
    }

    // MARK: Trail & route

    private func drawTrail(_ context: inout GraphicsContext) {
        guard store.showTrail, !store.trail.isEmpty else { return }
        let bounds = CGRect(origin: .zero, size: size).insetBy(dx: -80, dy: -80)

        for segment in store.trail where !segment.isEmpty {
            if segment.count == 1, let only = segment.first {
                let point = camera.screenPoint(for: only, in: size)
                guard bounds.contains(point) else { continue }
                context.fill(
                    Path(ellipseIn: CGRect(x: point.x - 2, y: point.y - 2, width: 4, height: 4)),
                    with: .color(Theme.gold.opacity(0.5))
                )
                continue
            }
            var path = Path()
            var started = false
            for point in segment {
                let screen = camera.screenPoint(for: point, in: size)
                if started {
                    path.addLine(to: screen)
                } else {
                    path.move(to: screen)
                    started = true
                }
            }
            context.stroke(
                path,
                with: .color(Theme.gold.opacity(0.15)),
                style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round)
            )
            context.stroke(
                path,
                with: .color(Theme.ink.opacity(0.28)),
                style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round)
            )
            context.stroke(
                path,
                with: .color(Theme.gold.opacity(0.82)),
                style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round)
            )
        }
    }

    private func drawRoute(_ context: inout GraphicsContext) {
        guard let player = store.player?.point, let target = store.companionWaypoint else { return }
        let start = camera.screenPoint(for: player, in: size)
        let end = camera.screenPoint(for: target, in: size)
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        context.stroke(
            path,
            with: .color(Theme.gold.opacity(0.55)),
            style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [7, 7])
        )
    }

    // MARK: Markers

    private func drawMarkers(_ context: inout GraphicsContext) {
        for marker in markers {
            let selected = marker.id == selectedID
            let diameter: CGFloat = selected ? 32 : 25
            let center = marker.screen
            let rect = circleRect(center, diameter)
            let tint = Theme.tint(marker.tint)
            let alpha: Double = marker.dead ? 0.5 : 1

            context.opacity = alpha
            if selected {
                context.stroke(
                    Path(ellipseIn: circleRect(center, diameter + 16)),
                    with: .color(tint.opacity(0.30)),
                    lineWidth: 7
                )
            }
            context.fill(
                Path(ellipseIn: rect.offsetBy(dx: 0, dy: 2)),
                with: .color(.black.opacity(0.30))
            )
            context.fill(Path(ellipseIn: rect), with: .color(Theme.ink.opacity(0.88)))
            context.stroke(
                Path(ellipseIn: rect.insetBy(dx: 0.5, dy: 0.5)),
                with: .color(tint.opacity(selected ? 1 : 0.52)),
                lineWidth: selected ? 2 : 1
            )

            if let glyph = MarkerGlyphs.image(
                symbol: marker.symbol,
                tint: tint,
                pointSize: diameter * 0.47,
                key: marker.tint.rawValue
            ) {
                context.draw(
                    Image(decorative: glyph.image, scale: glyph.scale),
                    at: center,
                    anchor: .center
                )
            }

            if marker.liveKind == .perfect {
                let starCenter = CGPoint(
                    x: center.x + diameter * 0.38,
                    y: center.y - diameter * 0.38
                )
                context.fill(
                    Path(ellipseIn: circleRect(starCenter, 11)),
                    with: .color(Theme.ink)
                )
                if let star = MarkerGlyphs.image(
                    symbol: "star.fill",
                    tint: Theme.gold,
                    pointSize: 6,
                    key: "gold"
                ) {
                    context.draw(
                        Image(decorative: star.image, scale: star.scale),
                        at: starCenter,
                        anchor: .center
                    )
                }
            }
            context.opacity = 1
        }
    }

    private func drawLabels(_ context: inout GraphicsContext) {
        for label in labels {
            let rect = label.rect
            let path = Path(roundedRect: rect, cornerRadius: rect.height / 2)
            context.fill(path, with: .color(Theme.ink.opacity(0.74)))
            context.stroke(path, with: .color(Theme.parchment.opacity(0.08)), lineWidth: 0.5)

            var attributed = AttributedString(label.marker.label)
            attributed.foregroundColor = Theme.parchment
            if let stars = label.marker.stars {
                var starText = AttributedString(" " + stars)
                starText.foregroundColor = Theme.gold
                attributed.append(starText)
            }
            let text = Text(attributed).font(.system(size: 9, weight: .semibold))
            context.draw(
                text,
                at: CGPoint(x: rect.midX, y: rect.midY),
                anchor: .center
            )
        }
    }

    // MARK: Player, horse, pins

    private func drawPlayer(_ context: inout GraphicsContext) {
        guard let player = store.player?.point else { return }
        let center = camera.screenPoint(for: player, in: size)
        let dead = store.player?.dead == true

        context.fill(
            Path(ellipseIn: circleRect(center, 46)),
            with: .color(Theme.gold.opacity(0.12))
        )
        context.stroke(
            Path(ellipseIn: circleRect(center, 34)),
            with: .color(Theme.gold.opacity(0.35)),
            lineWidth: 1
        )

        let angle = -(store.player?.heading ?? 0) * .pi / 180
        func rotated(_ point: CGPoint) -> CGPoint {
            CGPoint(
                x: center.x + point.x * cos(angle) - point.y * sin(angle),
                y: center.y + point.x * sin(angle) + point.y * cos(angle)
            )
        }
        let points = [
            CGPoint(x: 0, y: -10),
            CGPoint(x: 7.5, y: 8),
            CGPoint(x: 0, y: 4),
            CGPoint(x: -7.5, y: 8),
        ]
        var shadow = Path()
        for (index, point) in points.enumerated() {
            let p = rotated(point)
            if index == 0 { shadow.move(to: CGPoint(x: p.x, y: p.y + 1.5)) }
            else { shadow.addLine(to: CGPoint(x: p.x, y: p.y + 1.5)) }
        }
        shadow.closeSubpath()
        context.fill(shadow, with: .color(.black.opacity(0.55)))

        var arrow = Path()
        for (index, point) in points.enumerated() {
            let p = rotated(point)
            if index == 0 { arrow.move(to: p) } else { arrow.addLine(to: p) }
        }
        arrow.closeSubpath()
        context.fill(arrow, with: .color(dead ? Theme.dim : Theme.parchment))
        context.stroke(arrow, with: .color(Theme.ink), lineWidth: 1.2)
    }

    private func drawHorse(_ context: inout GraphicsContext) {
        guard let horse = store.horse, horse.riding != true else { return }
        let center = camera.screenPoint(for: horse.point, in: size)
        let rect = circleRect(center, 26)
        context.fill(
            Path(ellipseIn: rect.offsetBy(dx: 0, dy: 2)),
            with: .color(.black.opacity(0.30))
        )
        context.fill(Path(ellipseIn: rect), with: .color(Theme.ink.opacity(0.9)))
        context.stroke(Path(ellipseIn: rect), with: .color(Theme.copper.opacity(0.8)), lineWidth: 1)
        if let glyph = MarkerGlyphs.image(
            symbol: "figure.equestrian.sports",
            tint: Theme.copper,
            pointSize: 12,
            key: "copper"
        ) {
            context.draw(
                Image(decorative: glyph.image, scale: glyph.scale),
                at: center,
                anchor: .center
            )
        }
    }

    private func drawPins(_ context: inout GraphicsContext) {
        if let waypoint = store.companionWaypoint {
            let point = camera.screenPoint(for: waypoint, in: size)
            let center = CGPoint(x: point.x, y: point.y - 9)
            context.fill(
                Path(ellipseIn: circleRect(center, 27).offsetBy(dx: 0, dy: 3)),
                with: .color(.black.opacity(0.35))
            )
            context.fill(Path(ellipseIn: circleRect(center, 27)), with: .color(Theme.red))
            context.stroke(
                Path(ellipseIn: circleRect(center, 27)),
                with: .color(Theme.parchment.opacity(0.85)),
                lineWidth: 1.5
            )
            var tip = Path()
            tip.move(to: CGPoint(x: point.x - 5, y: point.y - 3))
            tip.addLine(to: CGPoint(x: point.x + 5, y: point.y - 3))
            tip.addLine(to: CGPoint(x: point.x, y: point.y + 6))
            tip.closeSubpath()
            context.fill(tip, with: .color(Theme.red))
            if let flag = MarkerGlyphs.image(
                symbol: "flag.fill",
                tint: Theme.parchment,
                pointSize: 11,
                key: "parchment"
            ) {
                context.draw(
                    Image(decorative: flag.image, scale: flag.scale),
                    at: center,
                    anchor: .center
                )
            }
        }

        if let waypoint = store.gameWaypoint {
            let center = camera.screenPoint(for: waypoint, in: size)
            var diamond = Path()
            diamond.move(to: CGPoint(x: center.x, y: center.y - 9))
            diamond.addLine(to: CGPoint(x: center.x + 9, y: center.y))
            diamond.addLine(to: CGPoint(x: center.x, y: center.y + 9))
            diamond.addLine(to: CGPoint(x: center.x - 9, y: center.y))
            diamond.closeSubpath()
            context.fill(diamond, with: .color(Theme.blue.opacity(0.92)))
            context.stroke(diamond, with: .color(Theme.parchment.opacity(0.8)), lineWidth: 1)
        }
    }

    // MARK: Overview dots

    private func drawDots(_ context: inout GraphicsContext) {
        let bounds = CGRect(origin: .zero, size: size)
        for category in StaticData.categories where store.isEnabled(category.key) {
            let color = Theme.tint(category.tint)
            for poi in category.points {
                let point = camera.screenPoint(for: poi.point, in: size)
                guard bounds.contains(point) else { continue }
                drawDot(&context, at: point, color: color, radius: 2.6)
            }
        }
        for item in store.nearby
        where store.isEnabled(item.kind.key) && store.isLiveVisible(item) {
            let point = camera.screenPoint(for: item.point, in: size)
            guard bounds.contains(point) else { continue }
            drawDot(
                &context,
                at: point,
                color: Theme.tint(item.kind.tint).opacity(item.dead ? 0.4 : 1),
                radius: item.kind == .perfect ? 3.4 : 2.8
            )
        }
    }

    private func drawDot(_ context: inout GraphicsContext, at point: CGPoint, color: Color, radius: CGFloat) {
        let halo = CGRect(x: point.x - radius - 1.6, y: point.y - radius - 1.6,
                          width: (radius + 1.6) * 2, height: (radius + 1.6) * 2)
        context.fill(Path(ellipseIn: halo), with: .color(Theme.ink.opacity(0.6)))
        let dot = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: dot), with: .color(color))
    }
}
